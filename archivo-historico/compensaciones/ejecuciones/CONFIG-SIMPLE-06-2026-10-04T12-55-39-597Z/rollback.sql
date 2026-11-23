BEGIN;
CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_colaborador_ficha(p_id bigint DEFAULT NULL::bigint, p_busqueda character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_id_cargo bigint DEFAULT NULL::bigint, p_fecha_referencia date DEFAULT CURRENT_DATE, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_base jsonb;
  v_items jsonb;
  v_fecha date := COALESCE(p_fecha_referencia, CURRENT_DATE);
  v_admin boolean;
  v_editar boolean;
  v_crear boolean;
  v_financiero jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('COLABORADORES', 'CONSULTAR');
  v_admin := COALESCE((v_contexto ->> 'es_super_admin')::boolean, false);
  SELECT v_admin OR COALESCE(bool_or(ac.puede_editar), false),
         v_admin OR COALESCE(bool_or(ac.puede_registrar), false)
  INTO v_editar, v_crear
  FROM public.tb_compensacion_acceso ac
  JOIN public.tb_estado e ON e.id = ac.id_estado AND UPPER(e.nombre) = 'ACTIVO'
  WHERE ac.id_usuario = (v_contexto ->> 'id_usuario')::bigint
    AND ac.recurso = 'COLABORADORES';

  IF v_admin THEN
    v_financiero := jsonb_build_object('alcance', 'GLOBAL');
  ELSE
    SELECT jsonb_build_object('alcance', ac.alcance, 'id_sucursal', ac.id_sucursal)
    INTO v_financiero
    FROM public.tb_compensacion_acceso ac
    JOIN public.tb_estado e ON e.id = ac.id_estado AND UPPER(e.nombre) = 'ACTIVO'
    WHERE ac.id_usuario = (v_contexto ->> 'id_usuario')::bigint
      AND ac.recurso = 'LIQUIDACIONES' AND ac.puede_consultar;
  END IF;

  -- Reutiliza filtros, paginacion y alcance del contrato existente, sin ampliarlos.
  v_base := public.f_get_tb_compensacion_colaborador(p_id, p_busqueda, p_id_estado,
    p_id_sucursal, p_id_cargo, v_fecha, p_pagina, p_tamano_pagina);

  SELECT COALESCE(jsonb_agg(x.item || jsonb_build_object(
    'jornada', CASE WHEN j.id IS NULL THEN NULL ELSE jsonb_build_object(
      'id', j.id, 'codigo', j.codigo, 'nombre', j.nombre, 'modalidad', j.modalidad,
      'hora_entrada', j.hora_entrada, 'hora_salida', j.hora_salida,
      'minutos_tolerancia', j.minutos_tolerancia, 'minutos_descanso', j.minutos_descanso,
      'dias_semana', j.dias_semana, 'cruza_medianoche', j.cruza_medianoche) END,
    'compensacion', CASE WHEN NOT permisos.monetario THEN jsonb_build_object(
      'estado', 'DATOS_RESTRINGIDOS', 'es_importe_liquidado', false,
      'sueldo_mensual_referencia', NULL, 'sueldo_regla', NULL,
      'reglas_referencia', '[]'::jsonb) ELSE jsonb_build_object(
      'estado', CASE WHEN a.id IS NULL THEN 'SIN_ASIGNACION'
        WHEN UPPER(ea.nombre) <> 'ACTIVO' THEN 'ASIGNACION_INACTIVA'
        WHEN pv.id IS NULL THEN 'SIN_MATRIZ_PUBLICADA'
        WHEN sueldo.regla IS NULL THEN 'SIN_REGLA_SUELDO' ELSE 'REFERENCIA_MATRIZ' END,
      'es_importe_liquidado', false,
      'id_plan_version', pv.id, 'numero_version', pv.numero_version,
      'fecha_inicio_version', pv.fecha_inicio, 'fecha_fin_version', pv.fecha_fin,
      'sueldo_regla', sueldo.regla,
      'sueldo_mensual_referencia', CASE WHEN sueldo.regla ->> 'tipo_calculo' = 'FIJO'
        THEN (sueldo.regla ->> 'monto')::numeric ELSE NULL END,
      'requiere_revision_excepcion', EXISTS (
        SELECT 1 FROM public.tb_compensacion_excepcion ex
        JOIN public.tb_estado ee ON ee.id = ex.id_estado AND UPPER(ee.nombre) = 'ACTIVO'
        WHERE ex.id_colaborador = (x.item ->> 'id')::bigint
          AND ex.estado_aprobacion = 'APROBADA' AND ex.fecha_inicio <= v_fecha
          AND (ex.fecha_fin IS NULL OR ex.fecha_fin >= v_fecha)),
      'reglas_referencia', COALESCE(reglas.items, '[]'::jsonb)) END,
    'cuentas_deposito', jsonb_build_object(
      'datos_enmascarados', true, 'total', COALESCE(cuentas.total, 0),
      'items', COALESCE(cuentas.items, '[]'::jsonb), 'principal', principal.cuenta),
    'permisos_accion', jsonb_build_object(
      'puede_ver_ficha', true,
      'puede_ver_compensacion', permisos.monetario,
      'puede_editar_ficha', v_editar AND (v_contexto ->> 'alcance' = 'GLOBAL'
        OR (v_contexto ->> 'alcance' = 'SEDE' AND EXISTS (
          SELECT 1 FROM public.tb_compensacion_asignacion ax
          WHERE ax.id_colaborador = (x.item ->> 'id')::bigint
            AND ax.id_sucursal = (v_contexto ->> 'id_sucursal_alcance')::bigint
            AND ax.fecha_inicio <= CURRENT_DATE
            AND (ax.fecha_fin IS NULL OR ax.fecha_fin >= CURRENT_DATE)))),
      'puede_ver_cuentas_completas', false)
  ) ORDER BY x.orden), '[]'::jsonb)
  INTO v_items
  FROM jsonb_array_elements(v_base -> 'items') WITH ORDINALITY x(item, orden)
  LEFT JOIN public.tb_compensacion_asignacion a ON a.id = (x.item #>> '{asignacion,id}')::bigint
  LEFT JOIN public.tb_estado ea ON ea.id = a.id_estado
  LEFT JOIN public.tb_compensacion_jornada j ON j.id = a.id_jornada
  CROSS JOIN LATERAL (
    SELECT COALESCE(v_financiero ->> 'alcance' = 'GLOBAL'
      OR (v_financiero ->> 'alcance' = 'SEDE'
        AND a.id_sucursal = (v_financiero ->> 'id_sucursal')::bigint)
      OR (v_financiero ->> 'alcance' = 'PROPIO'
        AND (x.item ->> 'id')::bigint = (v_contexto ->> 'id_colaborador')::bigint), false) AS monetario
  ) permisos
  LEFT JOIN LATERAL (
    SELECT vx.* FROM public.tb_compensacion_plan_version vx
    WHERE vx.id_plan = a.id_plan AND vx.estado_version = 'PUBLICADA'
      AND UPPER(ea.nombre) = 'ACTIVO' AND permisos.monetario
      AND vx.fecha_inicio <= v_fecha AND (vx.fecha_fin IS NULL OR vx.fecha_fin >= v_fecha)
    ORDER BY vx.fecha_inicio DESC, vx.numero_version DESC, vx.id DESC LIMIT 1
  ) pv ON true
  LEFT JOIN LATERAL (
    SELECT jsonb_agg(jsonb_build_object('id_regla', r.id, 'codigo', co.codigo,
      'nombre', co.nombre, 'categoria', co.categoria, 'naturaleza', co.naturaleza,
      'unidad', co.unidad, 'tipo_calculo', r.tipo_calculo, 'monto', r.monto,
      'prioridad', r.prioridad,
      'especificidad', ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer),
      'porcentaje', r.porcentaje, 'configuracion', r.configuracion)
      ORDER BY co.orden, co.id) AS items
    FROM (
      SELECT DISTINCT ON (rx.id_concepto) rx.*
      FROM public.tb_compensacion_regla rx
      JOIN public.tb_estado er ON er.id = rx.id_estado AND UPPER(er.nombre) = 'ACTIVO'
      WHERE rx.id_plan_version = pv.id
        AND (rx.id_cargo IS NULL OR rx.id_cargo = a.id_cargo)
        AND (rx.id_sucursal IS NULL OR rx.id_sucursal = a.id_sucursal)
      ORDER BY rx.id_concepto,
        ((rx.id_cargo IS NOT NULL)::integer + (rx.id_sucursal IS NOT NULL)::integer) DESC,
        rx.prioridad DESC, rx.id DESC
    ) r
    JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
    JOIN public.tb_estado ec ON ec.id = co.id_estado
      AND (UPPER(ec.nombre) = 'ACTIVO' OR co.categoria = 'SUELDO')
  ) reglas ON true
  LEFT JOIN LATERAL (
    SELECT value AS regla FROM jsonb_array_elements(COALESCE(reglas.items, '[]'::jsonb))
    WHERE value ->> 'categoria' = 'SUELDO'
    ORDER BY (value ->> 'especificidad')::integer DESC,
      (value ->> 'prioridad')::integer DESC, (value ->> 'id_regla')::bigint DESC LIMIT 1
  ) sueldo ON true
  LEFT JOIN LATERAL (
    SELECT COUNT(*) AS total,
      jsonb_agg(jsonb_build_object('id', cp.id, 'id_banco', cp.id_banco,
        'banco_nombre', b.nombre, 'tipo_cuenta', cp.tipo_cuenta, 'moneda', cp.moneda,
        'numero_cuenta', repeat('*', GREATEST(length(cp.numero_cuenta)-4, 0)) || right(cp.numero_cuenta, 4),
        'numero_cci', CASE WHEN cp.numero_cci IS NULL THEN NULL ELSE
          repeat('*', GREATEST(length(cp.numero_cci)-4, 0)) || right(cp.numero_cci, 4) END,
        'es_principal', cp.es_principal, 'fecha_inicio', cp.fecha_inicio, 'fecha_fin', cp.fecha_fin)
        ORDER BY cp.es_principal DESC, cp.fecha_inicio DESC, cp.id DESC) AS items
    FROM public.tb_compensacion_cuenta_pago cp
    JOIN public.tb_banco b ON b.id = cp.id_banco
    JOIN public.tb_estado ep ON ep.id = cp.id_estado AND UPPER(ep.nombre) = 'ACTIVO'
    WHERE cp.id_colaborador = (x.item ->> 'id')::bigint
      AND cp.fecha_inicio <= v_fecha AND (cp.fecha_fin IS NULL OR cp.fecha_fin >= v_fecha)
  ) cuentas ON true
  LEFT JOIN LATERAL (
    SELECT value AS cuenta FROM jsonb_array_elements(COALESCE(cuentas.items, '[]'::jsonb))
    WHERE (value ->> 'es_principal')::boolean LIMIT 1
  ) principal ON true;

  RETURN v_base || jsonb_build_object('items', v_items,
    'version_contrato', 'B2_01', 'fecha_referencia', v_fecha,
    'permisos_accion', jsonb_build_object('puede_crear', v_crear AND v_contexto ->> 'alcance' <> 'PROPIO',
      'datos_bancarios_enmascarados', true));
END;
$function$

CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_meta_sede(p_id bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_codigo_indicador character varying DEFAULT NULL::character varying, p_periodo date DEFAULT NULL::date, p_valor_meta numeric DEFAULT NULL::numeric, p_unidad character varying DEFAULT NULL::character varying, p_configuracion jsonb DEFAULT NULL::jsonb, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_actual public.tb_compensacion_meta_sede%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT m.* INTO v_actual
  FROM public.tb_compensacion_meta_sede m
  JOIN public.tb_compensacion_plan_version pv ON pv.id = m.id_plan_version
  WHERE m.id = p_id
    AND pv.estado_version = 'BORRADOR'
  FOR UPDATE OF m;

  IF v_actual.id IS NULL THEN
    RAISE EXCEPTION 'La meta no existe o su version ya no es editable';
  END IF;

  IF p_id_sucursal IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.tb_sucursal WHERE id = p_id_sucursal) THEN
    RAISE EXCEPTION 'La sucursal seleccionada no existe';
  END IF;

  IF p_codigo_indicador IS NOT NULL
     AND NULLIF(TRIM(p_codigo_indicador), '') IS NULL THEN
    RAISE EXCEPTION 'El codigo del indicador no puede estar vacio';
  END IF;

  IF p_periodo IS NOT NULL
     AND p_periodo <> date_trunc('month', p_periodo)::date THEN
    RAISE EXCEPTION 'El periodo debe ser el primer dia del mes';
  END IF;

  IF p_valor_meta IS NOT NULL AND p_valor_meta < 0 THEN
    RAISE EXCEPTION 'El valor de la meta debe ser mayor o igual a cero';
  END IF;

  UPDATE public.tb_compensacion_meta_sede
  SET id_sucursal = COALESCE(p_id_sucursal, id_sucursal),
      codigo_indicador = CASE
        WHEN p_codigo_indicador IS NULL THEN codigo_indicador
        ELSE UPPER(TRIM(p_codigo_indicador))
      END,
      periodo = COALESCE(p_periodo, periodo),
      valor_meta = COALESCE(p_valor_meta, valor_meta),
      unidad = CASE
        WHEN p_unidad IS NULL THEN unidad
        ELSE UPPER(TRIM(p_unidad))
      END,
      configuracion = COALESCE(p_configuracion, configuracion),
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT to_jsonb(m)
    FROM public.tb_compensacion_meta_sede m
    WHERE m.id = p_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe esa meta para la version, sede, indicador y periodo';
END;
$function$

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_meta_sede(p_id_plan_version bigint, p_id_sucursal bigint, p_codigo_indicador character varying, p_periodo date, p_valor_meta numeric, p_unidad character varying DEFAULT 'MONTO'::character varying, p_configuracion jsonb DEFAULT '{}'::jsonb, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_id_estado bigint;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF p_periodo IS NULL OR p_periodo <> date_trunc('month', p_periodo)::date THEN
    RAISE EXCEPTION 'El periodo debe ser el primer dia del mes';
  END IF;

  IF NULLIF(TRIM(p_codigo_indicador), '') IS NULL THEN
    RAISE EXCEPTION 'El codigo del indicador es obligatorio';
  END IF;

  IF p_valor_meta IS NULL OR p_valor_meta < 0 THEN
    RAISE EXCEPTION 'El valor de la meta debe ser mayor o igual a cero';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_plan_version
    WHERE id = p_id_plan_version
      AND estado_version = 'BORRADOR'
  ) THEN
    RAISE EXCEPTION 'Las metas solo se pueden agregar a versiones en borrador';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.tb_sucursal WHERE id = p_id_sucursal) THEN
    RAISE EXCEPTION 'La sucursal seleccionada no existe';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' ORDER BY id LIMIT 1)
  ) INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar la meta';
  END IF;

  INSERT INTO public.tb_compensacion_meta_sede (
    id_plan_version,
    id_sucursal,
    codigo_indicador,
    periodo,
    valor_meta,
    unidad,
    configuracion,
    id_estado,
    id_usuario
  ) VALUES (
    p_id_plan_version,
    p_id_sucursal,
    UPPER(TRIM(p_codigo_indicador)),
    p_periodo,
    p_valor_meta,
    UPPER(TRIM(COALESCE(p_unidad, 'MONTO'))),
    COALESCE(p_configuracion, '{}'::jsonb),
    v_id_estado,
    v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (
    SELECT to_jsonb(m)
    FROM public.tb_compensacion_meta_sede m
    WHERE m.id = v_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe esa meta para la version, sede, indicador y periodo';
END;
$function$

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_referido_resolver(p_id bigint, p_decision character varying, p_id_operacion bigint DEFAULT NULL::bigint, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_referido public.tb_compensacion_referido%ROWTYPE;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_operacion public.tb_operacion_proceso%ROWTYPE;
  v_decision character varying := UPPER(TRIM(COALESCE(p_decision, '')));
  v_porcentaje_requerido numeric(12, 6);
  v_fecha_operacion timestamp with time zone;
  v_resultado jsonb;
  v_id_actor bigint;
BEGIN
  IF v_decision NOT IN ('APROBADO', 'RECHAZADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO o RECHAZADO';
  END IF;

  SELECT * INTO v_referido
  FROM public.tb_compensacion_referido
  WHERE id = p_id
  FOR UPDATE;

  IF v_referido.id IS NULL THEN
    RAISE EXCEPTION 'El referido no existe';
  END IF;

  SELECT * INTO v_evento
  FROM public.tb_compensacion_evento
  WHERE id = v_referido.id_evento
  FOR UPDATE;

  v_id_actor := (
    public.f_private_compensacion_evento_validar_alcance(
      v_evento.id,
      CASE WHEN v_decision = 'APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,
      false
    ) ->> 'id_usuario'
  )::bigint;

  IF v_evento.estado_evento <> 'PENDIENTE'
     OR v_referido.estado_referido <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden resolver referidos pendientes y enviados';
  END IF;

  IF v_decision = 'RECHAZADO' THEN
    v_resultado := public.f_post_tb_compensacion_evento_resolver(
      v_evento.id, 'RECHAZADO', p_comentario, NULL, NULL
    );

    UPDATE public.tb_compensacion_referido
    SET estado_referido = 'RECHAZADO',
        observacion = COALESCE(NULLIF(TRIM(p_comentario), ''), observacion),
        fecha_actualizacion = now()
    WHERE id = p_id;

    RETURN v_resultado || jsonb_build_object('id_referido', p_id);
  END IF;

  IF p_id_operacion IS NULL THEN
    RAISE EXCEPTION 'Debe indicar la primera operacion elegible para aprobar';
  END IF;

  SELECT * INTO v_tipo
  FROM public.tb_compensacion_evento_tipo
  WHERE id = v_evento.id_tipo_evento;

  IF NULLIF(v_tipo.configuracion ->> 'porcentaje_operacion_requerido', '') IS NULL
     OR (v_tipo.configuracion ->> 'porcentaje_operacion_requerido')
       !~ '^[0-9]+([.][0-9]+)?$' THEN
    RAISE EXCEPTION 'El tipo de referido debe configurar porcentaje_operacion_requerido';
  END IF;

  v_porcentaje_requerido := (
    v_tipo.configuracion ->> 'porcentaje_operacion_requerido'
  )::numeric;

  SELECT * INTO v_operacion
  FROM public.tb_operacion_proceso
  WHERE id = p_id_operacion
  FOR SHARE;

  IF v_operacion.id IS NULL THEN
    RAISE EXCEPTION 'La operacion indicada no existe';
  END IF;

  v_fecha_operacion := COALESCE(
    v_operacion.fecha_pagado,
    v_operacion.fecha_deposito_cliente,
    v_operacion.fecha_registro
  );

  IF v_operacion.id_cliente IS DISTINCT FROM v_referido.id_cliente THEN
    RAISE EXCEPTION 'La operacion no pertenece al cliente referido';
  END IF;

  IF UPPER(BTRIM(COALESCE(v_operacion.nombre_estado, ''))) <> 'PAGADO' THEN
    RAISE EXCEPTION 'La operacion del referido debe estar pagada';
  END IF;

  IF v_fecha_operacion < v_referido.fecha_referencia THEN
    RAISE EXCEPTION 'La operacion es anterior al registro del referido';
  END IF;

  IF COALESCE(v_operacion.comision_servicio, 0) <> v_porcentaje_requerido THEN
    RAISE EXCEPTION
      'La operacion no cumple el porcentaje requerido de % por ciento',
      v_porcentaje_requerido;
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_operacion_proceso op
    WHERE op.id_cliente = v_referido.id_cliente
      AND op.id <> v_operacion.id
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
      AND COALESCE(op.comision_servicio, 0) = v_porcentaje_requerido
      AND COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
        >= v_referido.fecha_referencia
      AND (
        COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro),
        op.id
      ) < (v_fecha_operacion, v_operacion.id)
  ) THEN
    RAISE EXCEPTION 'La operacion indicada no es la primera operacion elegible del referido';
  END IF;

  IF COALESCE(v_operacion.monto_deposito_cliente, 0) <= 0 THEN
    RAISE EXCEPTION 'La operacion no tiene un monto de deposito valido';
  END IF;

  INSERT INTO public.tb_compensacion_evento_referencia (
    id_evento, tipo_referencia, id_cliente, id_operacion,
    identificador_externo, datos_snapshot, id_usuario
  ) VALUES (
    v_evento.id, 'OPERACION', NULL, v_operacion.id,
    NULLIF(TRIM(v_operacion.codigo_operacion_deposito_cliente), ''),
    jsonb_build_object(
      'fecha_operacion', v_fecha_operacion,
      'nombre_banco', v_operacion.nombre_banco_cliente,
      'monto_deposito', v_operacion.monto_deposito_cliente,
      'porcentaje_operacion', v_operacion.comision_servicio,
      'estado', v_operacion.nombre_estado
    ),
    v_id_actor
  );

  v_resultado := public.f_post_tb_compensacion_evento_resolver(
    v_evento.id,
    'APROBADO',
    p_comentario,
    v_operacion.monto_deposito_cliente,
    1
  );

  SELECT * INTO v_evento
  FROM public.tb_compensacion_evento
  WHERE id = v_evento.id;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_regla regla
    WHERE regla.id = v_evento.id_regla_aplicada
      AND regla.tipo_calculo = 'PORCENTAJE'
  ) THEN
    RAISE EXCEPTION 'La regla remunerativa del referido debe ser porcentual';
  END IF;

  INSERT INTO public.tb_compensacion_referido_operacion (
    id_referido, id_operacion, fecha_operacion_snapshot, banco_snapshot,
    monto_operacion_snapshot, porcentaje_operacion_snapshot,
    base_comision, tasa_referido, importe_comision,
    es_elegible, motivo_no_elegible, id_usuario
  ) VALUES (
    p_id, v_operacion.id, v_fecha_operacion, v_operacion.nombre_banco_cliente,
    v_operacion.monto_deposito_cliente, v_operacion.comision_servicio,
    v_evento.base_calculo, v_evento.tarifa_aplicada, v_evento.importe_aprobado,
    true, NULL, v_id_actor
  );

  UPDATE public.tb_compensacion_referido
  SET estado_referido = 'VALIDADO',
      observacion = COALESCE(NULLIF(TRIM(p_comentario), ''), observacion),
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN v_resultado || jsonb_build_object(
    'id_referido', p_id,
    'id_operacion', v_operacion.id,
    'porcentaje_operacion_requerido', v_porcentaje_requerido
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'La operacion ya fue consumida por otro referido';
END;
$function$

COMMIT;