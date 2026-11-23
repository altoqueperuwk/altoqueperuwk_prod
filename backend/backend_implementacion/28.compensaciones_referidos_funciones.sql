-- ============================================================================
-- COMPENSACIONES - REFERIDOS Y EFECTIVIZACIONES
-- ============================================================================
-- Objetivo:
--   Especializar el evento REFERIDO, atribuir un cliente una sola vez y
--   valorizar cada efectivizacion una sola vez mediante eventos independientes.
--   La primera conserva su evento y tarifa; las nuevas validaciones usan el mes de la operacion.
--
-- Dependencias:
--   03.operacion_proceso_y_excel.sql
--   17.compensaciones_personal_configuracion.sql
--   18.compensaciones_asistencia_evidencias.sql
--   20.compensaciones_seguridad_personal_funciones.sql
--   27.compensaciones_evidencias_funciones.sql
-- ============================================================================

-- ============================================================================
-- 1. CONSULTA DE REFERIDOS
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_elegible(
  p_op public.tb_operacion_proceso, p_cliente bigint, p_fecha timestamptz, p_tasa numeric
)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=public
AS $$
 -- p_fecha se conserva por compatibilidad con los callers; no limita la antigüedad del pago.
 SELECT COALESCE(p_op.id_cliente=p_cliente AND upper(btrim(p_op.nombre_estado))='PAGADO'
   AND p_op.monto_deposito_cliente>0 AND p_tasa=1 AND p_op.comision_servicio=1
   AND COALESCE(p_op.comision_monto_extra_servicio,0)=0
   AND NOT COALESCE(p_op.flag_derivado,false) AND p_op.id_operacion_padre IS NULL
   -- Se permite registrar el referido después del pago; la aprobación sigue siendo administrativa.
   -- Criterio conservador: solo efectivizaciones identificadas. No POS/Link ni Pago Deuda.
   AND upper(btrim(p_op.tipo_servicio)) IN ('EFECTIVIZACION','EFECTIVIZACIÓN')
   AND NULLIF(btrim(p_op.tipo_flujo_pago_deuda),'') IS NULL
   AND lower(COALESCE(p_op.ruta_origen,'')) NOT IN ('pagodeuda','pago-deuda','pos','linkpago')
   AND lower(COALESCE(p_op.ruta_destino,'')) NOT IN ('pagodeuda','pago-deuda','pos','linkpago')
   AND upper(COALESCE(p_op.nombre_codigo_servicio,'')) !~ '(PAGO.*(DEUDA|TARJETA)|COMERCIAL)',false);
$$;

-- Invocada tambien desde la resolucion generica: no permite saltarse elegibilidad
-- ni introducir una base manual a traves de otra pantalla/RPC.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_validar(p_evento bigint,p_base numeric,p_cantidad numeric)
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_ev public.tb_compensacion_evento%ROWTYPE; v_ref public.tb_compensacion_referido%ROWTYPE;
 v_op public.tb_operacion_proceso%ROWTYPE; v_config jsonb; v_tasa numeric; v_id bigint;
BEGIN
 SELECT * INTO v_ev FROM public.tb_compensacion_evento WHERE id=p_evento;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id_evento=p_evento FOR UPDATE;
 IF NOT FOUND THEN
   IF COALESCE(v_ev.datos->>'id_referido','') !~ '^[0-9]+$' THEN RAISE EXCEPTION 'Falta el referido vinculado'; END IF;
   SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=(v_ev.datos->>'id_referido')::bigint FOR UPDATE;
   IF NOT FOUND OR v_ref.estado_referido<>'VALIDADO' THEN RAISE EXCEPTION 'Primero valida el referido'; END IF;
 ELSIF v_ref.estado_referido<>'PENDIENTE' THEN RAISE EXCEPTION 'El referido no esta pendiente';
 END IF;
 PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'CONSULTAR',false);
 IF v_ev.id_colaborador_beneficiario IS DISTINCT FROM v_ref.id_colaborador_referente THEN RAISE EXCEPTION 'El beneficiario no corresponde al referido'; END IF;
 IF v_ev.id_tipo_evento IS DISTINCT FROM (SELECT id_tipo_evento FROM public.tb_compensacion_evento WHERE id=v_ref.id_evento) THEN RAISE EXCEPTION 'El tipo no corresponde al referido'; END IF;
 IF (SELECT count(*) FROM public.tb_compensacion_evento_referencia WHERE id_evento=p_evento AND id_operacion IS NOT NULL)<>1 THEN
   RAISE EXCEPTION 'El referido requiere exactamente una operacion por evento';
 END IF;
 SELECT id_operacion INTO v_id FROM public.tb_compensacion_evento_referencia WHERE id_evento=p_evento AND id_operacion IS NOT NULL;
 SELECT * INTO v_op FROM public.tb_operacion_proceso WHERE id=v_id FOR SHARE;
 SELECT configuracion INTO v_config FROM public.tb_compensacion_evento_tipo WHERE id=v_ev.id_tipo_evento;
 IF COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida','') !~ '^[0-9]+([.][0-9]+)?$' THEN RAISE EXCEPTION 'Falta configurar el porcentaje requerido'; END IF;
 v_tasa:=COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida')::numeric;
 IF NOT public.f_private_compensacion_referido_elegible(v_op,v_ref.id_cliente,v_ref.fecha_referencia,v_tasa) THEN
   RAISE EXCEPTION 'Operacion no elegible: debe ser una efectivizacion pagada, del mismo cliente y con porcentaje de 1%%';
 END IF;
 IF p_base IS DISTINCT FROM v_op.monto_deposito_cliente OR COALESCE(p_cantidad,1)<>1 THEN RAISE EXCEPTION 'La base debe coincidir con el monto de la operacion'; END IF;
 IF (v_ev.periodo_imputacion IS DISTINCT FROM date_trunc('month',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro) AT TIME ZONE 'America/Lima')::date
   OR v_ev.fecha_evento IS DISTINCT FROM COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro)) THEN RAISE EXCEPTION 'El evento debe conservar la fecha y el periodo de la operacion'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_operacion=v_op.id AND id_evento IS DISTINCT FROM p_evento) THEN RAISE EXCEPTION 'La operacion ya fue consumida por un referido'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_operacion=v_op.id AND ro.id_evento=p_evento
   AND (ro.monto_operacion_snapshot IS DISTINCT FROM v_op.monto_deposito_cliente
     OR ro.porcentaje_operacion_snapshot IS DISTINCT FROM v_op.comision_servicio
     OR ro.banco_snapshot IS DISTINCT FROM v_op.nombre_banco_cliente
     OR ro.fecha_operacion_snapshot IS DISTINCT FROM COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro))) THEN
   RAISE EXCEPTION 'La operacion cambió respecto de su validación original; requiere revisión';
 END IF;
 IF v_ref.id_evento=p_evento AND EXISTS(SELECT 1 FROM public.tb_operacion_proceso op
   WHERE public.f_private_compensacion_referido_elegible(op,v_ref.id_cliente,v_ref.fecha_referencia,v_tasa)
   AND (COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro),op.id)
      < (COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro),v_op.id)) THEN
   RAISE EXCEPTION 'Selecciona la primera operacion elegible para validar el referido';
 END IF;
 RETURN v_ref.id;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_confirmar(p_evento bigint)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_ev public.tb_compensacion_evento%ROWTYPE; v_ref bigint; v_op public.tb_operacion_proceso%ROWTYPE;
BEGIN
 SELECT * INTO v_ev FROM public.tb_compensacion_evento WHERE id=p_evento;
 IF v_ev.estado_evento='RECHAZADO' THEN
   UPDATE public.tb_compensacion_referido SET estado_referido='RECHAZADO',fecha_actualizacion=now() WHERE id_evento=p_evento;
   RETURN;
 END IF;
 IF v_ev.estado_evento<>'APROBADO' THEN RAISE EXCEPTION 'El evento no esta aprobado'; END IF;
 IF v_ev.criterios_validacion_snapshot->>'tipo_calculo' IS DISTINCT FROM 'PORCENTAJE' THEN RAISE EXCEPTION 'La regla del referido debe ser porcentual'; END IF;
 v_ref:=public.f_private_compensacion_referido_validar(p_evento,v_ev.base_calculo,v_ev.cantidad);
 SELECT op.* INTO v_op FROM public.tb_operacion_proceso op JOIN public.tb_compensacion_evento_referencia er ON er.id_operacion=op.id WHERE er.id_evento=p_evento;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_evento=p_evento
   AND (ro.base_comision IS DISTINCT FROM v_ev.base_calculo OR ro.tasa_referido IS DISTINCT FROM v_ev.tarifa_aplicada
     OR ro.importe_comision IS DISTINCT FROM v_ev.importe_aprobado)) THEN
   RAISE EXCEPTION 'La comisión cambió respecto de su validación original; requiere un ajuste';
 END IF;
 INSERT INTO public.tb_compensacion_referido_operacion(id_referido,id_operacion,id_evento,fecha_operacion_snapshot,banco_snapshot,
   monto_operacion_snapshot,porcentaje_operacion_snapshot,base_comision,tasa_referido,importe_comision,id_usuario)
 VALUES(v_ref,v_op.id,p_evento,COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro),v_op.nombre_banco_cliente,
   v_op.monto_deposito_cliente,v_op.comision_servicio,v_ev.base_calculo,v_ev.tarifa_aplicada,v_ev.importe_aprobado,
   (public.f_private_compensacion_contexto('REFERIDOS','APROBAR')->>'id_usuario')::bigint)
 ON CONFLICT (id_operacion) DO NOTHING;
 UPDATE public.tb_compensacion_referido SET estado_referido='VALIDADO',fecha_actualizacion=now() WHERE id=v_ref AND id_evento=p_evento;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_referido(
  p_id bigint DEFAULT NULL,
  p_id_colaborador_referente bigint DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL,
  p_estado_referido character varying DEFAULT NULL,
  p_fecha_desde date DEFAULT NULL,
  p_fecha_hasta date DEFAULT NULL,
  p_busqueda character varying DEFAULT NULL,
  p_pagina integer DEFAULT 1,
  p_tamano_pagina integer DEFAULT 50
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_tamano integer := LEAST(GREATEST(COALESCE(p_tamano_pagina, 50), 1), 200);
  v_total bigint;
  v_items jsonb;
  v_resumen jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('REFERIDOS', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  WITH base AS (
    SELECT
      r.*,
      ev.estado_evento,
      ev.periodo_imputacion,
      ev.fecha_actualizacion AS version_evento,
      (ev.datos->'declaracion_referido'->>'monto')::numeric AS monto_declarado,
      ev.datos->'declaracion_referido'->>'banco' AS banco_declarado,
      CASE WHEN r.estado_referido='VALIDADO' THEN COALESCE((SELECT sum(ro.importe_comision)
        FROM public.tb_compensacion_referido_operacion ro JOIN public.tb_compensacion_evento e ON e.id=ro.id_evento
        WHERE ro.id_referido=r.id AND e.estado_evento IN ('APROBADO','LIQUIDADO')),0) ELSE ev.importe_aprobado END AS importe_aprobado,
      ev.id_regla_aplicada,
      ev.id_sucursal_origen,
      ev.id_usuario_registra,
      s.nombre AS sucursal_nombre,
      c.nombre_completo AS referente_nombre,
      c.numero_documento AS referente_documento,
      cl.nombre AS cliente_nombre_actual,
      cl.numero_documento AS cliente_documento_actual,
      (SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
        WHERE t.categoria='REFERIDO' AND e.datos->>'id_referido'=r.id::text AND e.estado_evento='PENDIENTE') AS efectivizaciones_pendientes,
      COALESCE((
        SELECT jsonb_agg(to_jsonb(ro) ORDER BY ro.fecha_operacion_snapshot, ro.id)
        FROM public.tb_compensacion_referido_operacion ro
        WHERE ro.id_referido = r.id
      ), '[]'::jsonb) AS operaciones
    FROM public.tb_compensacion_referido r
    JOIN public.tb_compensacion_evento ev ON ev.id = r.id_evento
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    JOIN public.tb_compensacion_colaborador c ON c.id = r.id_colaborador_referente
    JOIN public.tb_cliente cl ON cl.id = r.id_cliente
    LEFT JOIN public.tb_sucursal s ON s.id = ev.id_sucursal_origen
    WHERE te.categoria = 'REFERIDO'
      AND (p_id IS NULL OR r.id = p_id)
      AND (
        p_id_colaborador_referente IS NULL
        OR r.id_colaborador_referente = p_id_colaborador_referente
      )
      AND (p_id_sucursal IS NULL OR ev.id_sucursal_origen = p_id_sucursal)
      AND (
        p_estado_referido IS NULL
        OR r.estado_referido = UPPER(TRIM(p_estado_referido))
      )
      AND (p_fecha_desde IS NULL OR (r.fecha_referencia AT TIME ZONE 'America/Lima')::date >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR (r.fecha_referencia AT TIME ZONE 'America/Lima')::date <= p_fecha_hasta)
      AND (
        p_busqueda IS NULL
        OR r.nombre_referido_snapshot ILIKE '%' || TRIM(p_busqueda) || '%'
        OR r.documento_referido_snapshot ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (
          v_alcance = 'PROPIO'
          AND r.id_colaborador_referente = v_id_colaborador_actor
        )
        OR (
          v_alcance = 'SEDE'
          AND (
            ev.id_sucursal_origen = v_id_sucursal_alcance
            OR EXISTS (
              SELECT 1
              FROM public.tb_compensacion_asignacion a
              WHERE a.id_colaborador = r.id_colaborador_referente
                AND a.id_sucursal = v_id_sucursal_alcance
                AND a.fecha_inicio <= r.fecha_referencia::date
                AND (a.fecha_fin IS NULL OR a.fecha_fin >= r.fecha_referencia::date)
            )
          )
        )
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), resumen AS (
    SELECT jsonb_build_object(
      'pendientes', COUNT(*) FILTER (WHERE estado_referido = 'PENDIENTE'),
      'validados', COUNT(*) FILTER (WHERE estado_referido = 'VALIDADO'),
      'rechazados', COUNT(*) FILTER (WHERE estado_referido = 'RECHAZADO'),
      'anulados', COUNT(*) FILTER (WHERE estado_referido = 'ANULADO'),
      'efectivizaciones_pendientes', COALESCE(SUM(efectivizaciones_pendientes),0),
      'importe_validado', COALESCE(SUM(importe_aprobado) FILTER (
        WHERE estado_referido = 'VALIDADO'
      ), 0)
    ) AS datos
    FROM base
  ), pagina AS (
    SELECT * FROM base
    ORDER BY fecha_referencia DESC, id DESC
    LIMIT v_tamano OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT conteo.total, resumen.datos,
         COALESCE(
           jsonb_agg(to_jsonb(pagina) ORDER BY pagina.fecha_referencia DESC, pagina.id DESC)
             FILTER (WHERE pagina.id IS NOT NULL),
           '[]'::jsonb
         )
  INTO v_total, v_resumen, v_items
  FROM conteo
  CROSS JOIN resumen
  LEFT JOIN pagina ON true
  GROUP BY conteo.total, resumen.datos;

  RETURN jsonb_build_object(
    'items', COALESCE(v_items, '[]'::jsonb),
    'resumen', COALESCE(v_resumen, '{}'::jsonb),
    'total', COALESCE(v_total, 0),
    'pagina', v_pagina,
    'tamano_pagina', v_tamano,
    'total_paginas', CASE
      WHEN COALESCE(v_total, 0) = 0 THEN 0
      ELSE CEIL(v_total::numeric / v_tamano)::integer
    END
  );
END;
$$;

-- ============================================================================
-- 2. REGISTRO ATOMICO DEL REFERIDO Y SU EVENTO
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_referido(
  p_id_tipo_evento bigint,
  p_id_cliente bigint,
  p_id_colaborador_referente bigint,
  p_fecha_referencia timestamp with time zone DEFAULT now(),
  p_observacion text DEFAULT NULL,
  p_evidencia jsonb DEFAULT '[]'::jsonb,
  p_clave_origen character varying DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_cliente public.tb_cliente%ROWTYPE;
  v_evento jsonb;
  v_id_evento bigint;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('REFERIDOS', 'REGISTRAR');
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT t.* INTO v_tipo
  FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE t.id = p_id_tipo_evento
    AND t.categoria = 'REFERIDO'
    AND UPPER(es.nombre) = 'ACTIVO';

  IF v_tipo.id IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento de referido no existe o esta inactivo';
  END IF;

  SELECT * INTO v_cliente
  FROM public.tb_cliente
  WHERE id = p_id_cliente;

  IF v_cliente.id IS NULL THEN
    RAISE EXCEPTION 'El cliente referido no existe';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_colaborador
    WHERE id = p_id_colaborador_referente
  ) THEN
    RAISE EXCEPTION 'El colaborador referente no existe';
  END IF;

  v_evento := public.f_post_tb_compensacion_evento(
    p_id_tipo_evento => p_id_tipo_evento,
    p_fecha_evento => COALESCE(p_fecha_referencia, now()),
    p_id_colaborador_beneficiario => p_id_colaborador_referente,
    p_periodo_imputacion => date_trunc(
      'month', COALESCE(p_fecha_referencia, now())
    )::date,
    p_fuente => 'CLIENTE',
    p_clave_origen => p_clave_origen,
    p_titulo => 'Referido: ' || COALESCE(v_cliente.nombre, v_cliente.numero_documento),
    p_descripcion => p_observacion,
    p_datos => jsonb_build_object(
      'id_cliente', v_cliente.id,
      'tipo_documento', v_cliente.tipo_documento,
      'numero_documento', v_cliente.numero_documento,
      'nombre', v_cliente.nombre
    ),
    p_evidencia => COALESCE(p_evidencia, '[]'::jsonb),
    p_referencias => jsonb_build_array(
      jsonb_build_object(
        'tipo_referencia', 'CLIENTE',
        'id_cliente', v_cliente.id,
        'datos_snapshot', jsonb_build_object(
          'tipo_documento', v_cliente.tipo_documento,
          'numero_documento', v_cliente.numero_documento,
          'nombre', v_cliente.nombre
        )
      )
    )
  );
  v_id_evento := (v_evento ->> 'id')::bigint;

  INSERT INTO public.tb_compensacion_referido (
    id_evento, id_cliente, id_colaborador_referente,
    nombre_referido_snapshot, documento_referido_snapshot,
    fecha_referencia, estado_referido, observacion, id_usuario
  ) VALUES (
    v_id_evento, v_cliente.id, p_id_colaborador_referente,
    COALESCE(NULLIF(TRIM(v_cliente.nombre), ''), v_cliente.numero_documento),
    v_cliente.numero_documento, COALESCE(p_fecha_referencia, now()),
    'PENDIENTE', NULLIF(TRIM(p_observacion), ''), v_id_actor
  ) RETURNING id INTO v_id;

  RETURN jsonb_build_object(
    'id', v_id,
    'id_evento', v_id_evento,
    'estado_referido', 'PENDIENTE',
    'estado_evento', 'BORRADOR',
    'mensaje', 'Referido registrado como borrador'
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'El cliente ya fue atribuido a un referente o la clave de origen esta duplicada';
END;
$$;

-- ============================================================================
-- 3. RESOLUCION CON PRIMERA OPERACION ELEGIBLE
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_referido_resolver(
  p_id bigint, p_decision character varying,
  p_id_operacion bigint DEFAULT NULL, p_comentario text DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_referido public.tb_compensacion_referido%ROWTYPE; v_contexto jsonb; v_resultado jsonb;
 v_periodo_original date; v_periodo_operacion date; v_fecha_operacion timestamptz;
BEGIN
  SELECT * INTO v_referido FROM public.tb_compensacion_referido WHERE id=p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  SELECT periodo_imputacion INTO v_periodo_original FROM public.tb_compensacion_evento WHERE id=v_referido.id_evento;
  IF upper(btrim(p_decision))='APROBADO' THEN
    SELECT COALESCE(fecha_pagado,fecha_deposito_cliente,fecha_registro) INTO v_fecha_operacion FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
    v_periodo_operacion:=date_trunc('month',v_fecha_operacion AT TIME ZONE 'America/Lima')::date;
  END IF;
  PERFORM id FROM public.tb_compensacion_periodo WHERE periodo IN (v_periodo_original,v_periodo_operacion) ORDER BY id FOR UPDATE;
  -- Orden consistente con Cierres: periodo -> evento -> referido -> operacion.
  v_contexto:=public.f_private_compensacion_evento_validar_alcance(v_referido.id_evento,
    CASE WHEN upper(btrim(p_decision))='APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,true);
  SELECT * INTO v_referido FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
  IF v_referido.estado_referido<>'PENDIENTE' OR v_contexto->>'estado_evento'<>'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden resolver referidos pendientes y enviados';
  END IF;
  IF upper(btrim(p_decision))='APROBADO' THEN
    IF p_id_operacion IS NULL THEN RAISE EXCEPTION 'Debe indicar la primera operacion elegible para aprobar'; END IF;
    IF v_fecha_operacion IS NULL THEN RAISE EXCEPTION 'La operacion indicada no existe o no tiene fecha'; END IF;
    IF v_periodo_original IS DISTINCT FROM (SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=v_referido.id_evento) THEN RAISE EXCEPTION 'El periodo cambio. Intenta nuevamente'; END IF;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=v_periodo_original AND estado_periodo='CERRADO') THEN RAISE EXCEPTION 'El periodo original ya se encuentra cerrado'; END IF;
    PERFORM id FROM public.tb_operacion_proceso WHERE id=p_id_operacion FOR SHARE;
    IF v_fecha_operacion IS DISTINCT FROM (SELECT COALESCE(fecha_pagado,fecha_deposito_cliente,fecha_registro) FROM public.tb_operacion_proceso WHERE id=p_id_operacion) THEN RAISE EXCEPTION 'La fecha de operacion cambio. Intenta nuevamente'; END IF;
    -- Solo pendientes: la referencia y la tarifa capturada permanecen intactas.
    UPDATE public.tb_compensacion_evento SET fecha_evento=v_fecha_operacion,periodo_imputacion=v_periodo_operacion
    WHERE id=v_referido.id_evento;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=v_referido.id_evento AND id_operacion IS NOT NULL AND id_operacion<>p_id_operacion) THEN
      RAISE EXCEPTION 'El referido ya tiene una operacion vinculada';
    END IF;
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,id_usuario)
    VALUES(v_referido.id_evento,'OPERACION',p_id_operacion,(v_contexto->>'id_usuario')::bigint)
    ON CONFLICT (id_evento,id_operacion) WHERE id_operacion IS NOT NULL DO NOTHING;
    v_resultado:=public.f_post_tb_compensacion_evento_resolver(v_referido.id_evento,'APROBADO',p_comentario,
      (SELECT monto_deposito_cliente FROM public.tb_operacion_proceso WHERE id=p_id_operacion),1);
  ELSE
    v_resultado:=public.f_post_tb_compensacion_evento_resolver(v_referido.id_evento,p_decision,p_comentario);
  END IF;
  RETURN v_resultado||jsonb_build_object('id_referido',p_id,'id_operacion',p_id_operacion);
END;
$$;

-- ============================================================================
-- 4. ANULACION PREVIA A LA VALORIZACION
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_referido_anular(
  p_id bigint,
  p_motivo text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_referido public.tb_compensacion_referido%ROWTYPE;
  v_resultado jsonb;
BEGIN
  SELECT * INTO v_referido
  FROM public.tb_compensacion_referido
  WHERE id = p_id
  FOR UPDATE;

  IF v_referido.id IS NULL THEN
    RAISE EXCEPTION 'El referido no existe';
  END IF;

  PERFORM public.f_private_compensacion_evento_validar_alcance(
    v_referido.id_evento, 'EDITAR', false
  );

  IF v_referido.estado_referido NOT IN ('PENDIENTE', 'RECHAZADO') THEN
    RAISE EXCEPTION 'El referido validado o anulado no puede anularse por este flujo';
  END IF;

  v_resultado := public.f_post_tb_compensacion_evento_anular(
    v_referido.id_evento,
    p_motivo
  );

  UPDATE public.tb_compensacion_referido
  SET estado_referido = 'ANULADO',
      observacion = TRIM(p_motivo),
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN v_resultado || jsonb_build_object('id_referido', p_id);
END;
$$;

-- ============================================================================
-- PERMISOS DE EJECUCION
-- ============================================================================

-- Alta simple: identidad y fecha desde sesión; no crea clientes ni operaciones.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido(
  p_dni character varying, p_notas character varying, p_clave uuid
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, auth SET timezone = 'America/Lima'
AS $$
DECLARE
  v_contexto jsonb; v_colaborador bigint; v_cliente bigint; v_tipo bigint;
  v_clave text; v_resultado jsonb; v_existente record;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('REFERIDOS','REGISTRAR');
  v_colaborador := NULLIF(v_contexto->>'id_colaborador','')::bigint;
  IF v_colaborador IS NULL THEN RAISE EXCEPTION 'Tu usuario no tiene un colaborador activo asociado'; END IF;
  IF p_dni IS NULL OR btrim(p_dni) !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  IF length(COALESCE(p_notas,'')) > 2000 THEN RAISE EXCEPTION 'Las notas admiten hasta 2000 caracteres'; END IF;
  IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro'; END IF;
  v_clave := 'REFERIDO:' || (v_contexto->>'id_usuario') || ':' || p_clave::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_clave,0));
  SELECT r.id,r.id_evento,r.documento_referido_snapshot,e.descripcion,e.estado_evento
  INTO v_existente FROM public.tb_compensacion_referido r
  JOIN public.tb_compensacion_evento e ON e.id=r.id_evento
  WHERE e.fuente='CLIENTE' AND e.clave_origen=v_clave;
  IF FOUND THEN
    IF v_existente.documento_referido_snapshot IS DISTINCT FROM btrim(p_dni)
      OR COALESCE(v_existente.descripcion,'') IS DISTINCT FROM btrim(COALESCE(p_notas,'')) THEN
      RAISE EXCEPTION 'La clave de registro corresponde a otro referido';
    END IF;
    RETURN jsonb_build_object('id',v_existente.id,'id_evento',v_existente.id_evento,'estado_evento',v_existente.estado_evento);
  END IF;
  SELECT id INTO v_cliente FROM public.tb_cliente
  WHERE tipo_documento=1 AND numero_documento=btrim(p_dni);
  IF v_cliente IS NULL THEN RAISE EXCEPTION 'El DNI debe pertenecer a un cliente registrado en Operaciones'; END IF;
  SELECT t.id INTO v_tipo FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  WHERE t.codigo='REFERIDO' AND t.categoria='REFERIDO';
  IF v_tipo IS NULL THEN RAISE EXCEPTION 'El registro de referidos no está habilitado'; END IF;
  v_resultado := public.f_post_tb_compensacion_referido(v_tipo,v_cliente,v_colaborador,now(),
    NULLIF(btrim(p_notas),''),jsonb_build_array(jsonb_build_object('tipo','DECLARACION_REFERIDO',
      'documento',btrim(p_dni),'fecha',now(),'id_usuario_registra',(v_contexto->>'id_usuario')::bigint)),v_clave::varchar);
  PERFORM public.f_post_tb_compensacion_evento_enviar((v_resultado->>'id_evento')::bigint);
  RETURN v_resultado || jsonb_build_object('estado_evento','PENDIENTE','mensaje','Referido guardado. Pendiente de validación.');
END;
$$;

-- Previsualiza la siguiente operacion elegible no registrada, sin datos fuera de alcance.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_operacion(p_id bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, auth
AS $$
DECLARE v_referido public.tb_compensacion_referido%ROWTYPE; v_config jsonb; v_resultado jsonb; v_tasa numeric;
BEGIN
  SELECT * INTO v_referido FROM public.tb_compensacion_referido WHERE id=p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  PERFORM public.f_private_compensacion_evento_validar_alcance(v_referido.id_evento,'CONSULTAR',false);
  IF v_referido.estado_referido NOT IN ('PENDIENTE','VALIDADO') THEN RETURN NULL; END IF;
  SELECT t.configuracion INTO v_config FROM public.tb_compensacion_evento e
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE e.id=v_referido.id_evento;
  IF COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida','') !~ '^[0-9]+([.][0-9]+)?$' THEN
    RAISE EXCEPTION 'Falta configurar el porcentaje requerido del referido';
  END IF;
  v_tasa := COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida')::numeric;
  SELECT jsonb_build_object('id',op.id,'codigo',op.codigo_operacion_deposito_cliente,
    'banco',op.nombre_banco_cliente,'monto',op.monto_deposito_cliente,
    'fecha',COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro))
  INTO v_resultado FROM public.tb_operacion_proceso op
  WHERE public.f_private_compensacion_referido_elegible(op,v_referido.id_cliente,v_referido.fecha_referencia,v_tasa)
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_operacion=op.id AND (ro.id_evento IS DISTINCT FROM v_referido.id_evento OR v_referido.estado_referido<>'PENDIENTE'))
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento e ON e.id=er.id_evento
      JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
      WHERE er.id_operacion=op.id AND t.categoria='REFERIDO' AND (er.id_evento<>v_referido.id_evento OR v_referido.estado_referido<>'PENDIENTE'))
    AND (v_referido.estado_referido<>'PENDIENTE' OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er WHERE er.id_evento=v_referido.id_evento AND er.id_operacion IS NOT NULL)
      OR EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er WHERE er.id_evento=v_referido.id_evento AND er.id_operacion=op.id))
  ORDER BY COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro),op.id LIMIT 1;
  RETURN v_resultado;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_efectivizacion(p_id bigint,p_id_operacion bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth SET timezone='America/Lima'
AS $$
DECLARE v_ref public.tb_compensacion_referido%ROWTYPE; v_op public.tb_operacion_proceso%ROWTYPE;
 v_parent public.tb_compensacion_evento%ROWTYPE; v_evento jsonb; v_clave varchar; v_id bigint; v_periodo date; v_config jsonb; v_tasa numeric;
BEGIN
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
 PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'REGISTRAR',false);
 SELECT * INTO v_op FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
 v_periodo:=date_trunc('month',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro) AT TIME ZONE 'America/Lima')::date;
 PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=v_periodo ORDER BY id FOR UPDATE;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
 IF v_ref.estado_referido<>'VALIDADO' THEN RAISE EXCEPTION 'Primero valida el referido'; END IF;
 v_clave:='REFERIDO_OPERACION:'||p_id::text||':'||p_id_operacion::text;
 PERFORM pg_advisory_xact_lock(hashtextextended('referido_operacion:'||p_id_operacion::text,0));
 SELECT id INTO v_id FROM public.tb_compensacion_evento WHERE fuente='CLIENTE' AND clave_origen=v_clave;
 IF FOUND THEN RETURN jsonb_build_object('id',v_id,'reintento',true); END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=v_periodo AND estado_periodo='CERRADO') THEN RAISE EXCEPTION 'El periodo de la operacion ya se encuentra cerrado'; END IF;
 SELECT * INTO v_parent FROM public.tb_compensacion_evento WHERE id=v_ref.id_evento;
 SELECT configuracion INTO v_config FROM public.tb_compensacion_evento_tipo WHERE id=v_parent.id_tipo_evento;
 IF COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida','') !~ '^[0-9]+([.][0-9]+)?$' THEN RAISE EXCEPTION 'Falta configurar el porcentaje requerido'; END IF;
 v_tasa:=COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida')::numeric;
 SELECT * INTO v_op FROM public.tb_operacion_proceso WHERE id=p_id_operacion FOR SHARE;
 IF NOT public.f_private_compensacion_referido_elegible(v_op,v_ref.id_cliente,v_ref.fecha_referencia,v_tasa) THEN RAISE EXCEPTION 'Operacion no elegible: solo efectivizacion pagada del mismo cliente con porcentaje de 1%%'; END IF;
 IF v_periodo IS DISTINCT FROM date_trunc('month',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro) AT TIME ZONE 'America/Lima')::date THEN RAISE EXCEPTION 'La fecha de operacion cambio. Intenta nuevamente'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_operacion=p_id_operacion) OR EXISTS(
   SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento e ON e.id=er.id_evento
   JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
   WHERE er.id_operacion=p_id_operacion AND t.categoria='REFERIDO' AND e.estado_evento NOT IN ('RECHAZADO','ANULADO')) THEN
   RAISE EXCEPTION 'La operacion ya esta vinculada a un referido';
 END IF;
 v_evento:=public.f_post_tb_compensacion_evento(
   p_id_tipo_evento=>v_parent.id_tipo_evento,
   p_fecha_evento=>COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro),
   p_id_colaborador_beneficiario=>v_ref.id_colaborador_referente,p_periodo_imputacion=>v_periodo,
   p_fuente=>'CLIENTE',p_clave_origen=>v_clave,p_titulo=>'Efectivizacion de referido',
   p_datos=>jsonb_build_object('id_referido',p_id,'cliente_nombre',v_ref.nombre_referido_snapshot,'cliente_documento',v_ref.documento_referido_snapshot),
   p_evidencia=>jsonb_build_array(jsonb_build_object('tipo','OPERACION_VINCULADA','id_operacion',p_id_operacion)),
   p_referencias=>jsonb_build_array(jsonb_build_object('tipo_referencia','CLIENTE','id_cliente',v_ref.id_cliente),
     jsonb_build_object('tipo_referencia','OPERACION','id_operacion',p_id_operacion,
     'datos_snapshot',jsonb_build_object('nombre_banco',v_op.nombre_banco_cliente,'monto_deposito',v_op.monto_deposito_cliente,
       'fecha_operacion',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro)))));
 RETURN public.f_post_tb_compensacion_evento_enviar((v_evento->>'id')::bigint);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_efectivizacion_resolver(p_id bigint,p_decision varchar,p_comentario text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_base numeric;
BEGIN
 PERFORM public.f_private_compensacion_evento_validar_alcance(p_id,
   CASE WHEN upper(btrim(p_decision))='APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,true);
 IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
   WHERE e.id=p_id AND t.categoria='REFERIDO' AND e.datos ? 'id_referido') THEN RAISE EXCEPTION 'Selecciona una efectivizacion adicional'; END IF;
 SELECT op.monto_deposito_cliente INTO v_base FROM public.tb_operacion_proceso op JOIN public.tb_compensacion_evento_referencia er ON er.id_operacion=op.id WHERE er.id_evento=p_id;
 RETURN public.f_post_tb_compensacion_evento_resolver(p_id,p_decision,p_comentario,v_base,1);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_efectivizaciones(p_id bigint,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_ref public.tb_compensacion_referido%ROWTYPE; v_items jsonb; v_total bigint; v_tamano integer:=LEAST(GREATEST(COALESCE(p_tamano,20),1),100);
BEGIN
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
 PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'CONSULTAR',false);
 WITH base AS (
   SELECT e.id,e.estado_evento,e.periodo_imputacion,e.id_usuario_registra,e.importe_aprobado,e.fecha_evento,
     COALESCE(ro.banco_snapshot,er.datos_snapshot->>'nombre_banco') banco,
     COALESCE(ro.monto_operacion_snapshot,(er.datos_snapshot->>'monto_deposito')::numeric) monto,
     ro.tasa_referido
   FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.categoria='REFERIDO'
   LEFT JOIN public.tb_compensacion_referido_operacion ro ON ro.id_evento=e.id
   LEFT JOIN LATERAL(SELECT er.datos_snapshot FROM public.tb_compensacion_evento_referencia er WHERE er.id_evento=e.id AND er.id_operacion IS NOT NULL ORDER BY er.id LIMIT 1) er ON true
   WHERE e.id=v_ref.id_evento OR e.datos->>'id_referido'=p_id::text
 ), pagina AS (SELECT * FROM base ORDER BY fecha_evento DESC,id DESC LIMIT v_tamano OFFSET (GREATEST(COALESCE(p_pagina,1),1)-1)*v_tamano)
 SELECT (SELECT count(*) FROM base),COALESCE(jsonb_agg(to_jsonb(pagina) ORDER BY fecha_evento DESC,id DESC),'[]'::jsonb)
 INTO v_total,v_items FROM pagina;
 RETURN jsonb_build_object('items',v_items,'total',v_total,'total_paginas',ceil(v_total::numeric/v_tamano));
END;
$$;

DO $permissions$
DECLARE
  v_function regprocedure;
BEGIN
  FOR v_function IN
    SELECT p.oid::regprocedure
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = ANY (ARRAY[
        'f_get_tb_compensacion_referido',
        'f_post_tb_compensacion_referido',
        'f_post_tb_compensacion_referido_resolver',
        'f_post_tb_compensacion_referido_anular',
        'f_post_compensacion_referido',
        'f_get_compensacion_referido_operacion',
        'f_post_compensacion_referido_efectivizacion',
        'f_post_compensacion_referido_efectivizacion_resolver',
        'f_get_compensacion_referido_efectivizaciones'
      ])
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon', v_function);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_function);
  END LOOP;
END;
$permissions$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_referido_elegible(public.tb_operacion_proceso,bigint,timestamptz,numeric) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_referido_validar(bigint,numeric,numeric) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_referido_confirmar(bigint) FROM PUBLIC,anon,authenticated;

-- ============================================================================
-- DROP DE FIRMAS AFECTADAS PARA DESPLIEGUE CONTROLADO
-- ============================================================================

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN (
  'f_post_tb_compensacion_referido_resolver',
  'f_post_tb_compensacion_referido',
  'f_get_tb_compensacion_referido',
  'f_post_compensacion_referido',
  'f_get_compensacion_referido_operacion',
  'f_post_compensacion_referido_efectivizacion',
  'f_post_compensacion_referido_efectivizacion_resolver',
  'f_get_compensacion_referido_efectivizaciones',
  'f_private_compensacion_referido_elegible',
  'f_private_compensacion_referido_validar',
  'f_private_compensacion_referido_confirmar'
)
ORDER BY n.nspname, p.proname;
