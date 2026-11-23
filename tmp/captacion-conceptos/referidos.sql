CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_coincidencias(p_id bigint)
RETURNS SETOF jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public' AS $function$
 SELECT jsonb_build_object('id',op.id,'codigo',op.codigo_operacion_deposito_cliente,'banco',op.nombre_banco_cliente,
 'monto',op.monto_deposito_cliente,'fecha',op.fecha_pagado,'porcentaje',op.comision_servicio)
 FROM public.tb_compensacion_referido r JOIN public.tb_compensacion_evento ev ON ev.id=r.id_evento
 JOIN public.tb_operacion_proceso op ON op.id_cliente=r.id_cliente
 WHERE r.id=p_id AND public.f_private_compensacion_referido_elegible(op,r.id_cliente,r.fecha_referencia,1)
 AND op.fecha_pagado BETWEEN r.fecha_referencia AND r.fecha_referencia+interval '168 hours'
 AND op.monto_deposito_cliente=(ev.datos#>>'{declaracion_referido,monto}')::numeric
 AND op.id_banco_cliente=(ev.datos#>>'{declaracion_referido,id_banco}')::bigint
 AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada el WHERE el.id_operacion_proceso=op.id)
 AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_operacion=op.id AND ro.id_evento<>r.id_evento)
 AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento e ON e.id=er.id_evento
 JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE er.id_operacion=op.id AND t.categoria='REFERIDO'
 AND er.id_evento<>r.id_evento AND e.estado_evento IN('PENDIENTE','APROBADO','LIQUIDADO'))
 ORDER BY op.fecha_pagado,op.id;
 $function$;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_match(p_id bigint)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public' AS $function$
 WITH candidatos AS MATERIALIZED(SELECT j FROM public.f_private_compensacion_referido_coincidencias(p_id) j),
 resumen AS(SELECT count(*) n,coalesce(jsonb_agg(j),'[]') items FROM candidatos)
 SELECT jsonb_build_object('estado',CASE WHEN ev.datos->'declaracion_referido' IS NULL THEN 'REQUIERE_DATOS'
 WHEN n=1 THEN 'ENCONTRADO' WHEN n>1 THEN 'AMBIGUO' WHEN now()>r.fecha_referencia+interval '168 hours' THEN 'VENCIDO' ELSE 'ESPERANDO' END,
 'cantidad',n,'operacion',CASE WHEN n=1 THEN items->0 ELSE NULL END)
 FROM resumen CROSS JOIN public.tb_compensacion_referido r JOIN public.tb_compensacion_evento ev ON ev.id=r.id_evento WHERE r.id=p_id;
 $function$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_referido(p_id_tipo_evento bigint, p_id_cliente bigint, p_id_colaborador_referente bigint, p_fecha_referencia timestamp with time zone DEFAULT now(), p_observacion text DEFAULT NULL::text, p_evidencia jsonb DEFAULT '[]'::jsonb, p_clave_origen character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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
  p_fecha_referencia:=now(); -- El plazo nace al registrar, no de una fecha elegida por el cliente.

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
      'flujo_referido','MATCH_7_DIAS_V2',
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
$function$


CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_declaracion(p_dni character varying, p_notas character varying, p_clave uuid, p_nombre character varying, p_monto numeric, p_id_banco bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_resultado jsonb; v_banco varchar; v_declaracion jsonb; v_anterior jsonb; v_ctx jsonb; v_nuevo boolean:=false; v_cliente bigint;
BEGIN
  v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','REGISTRAR');
  IF btrim(coalesce(p_dni,'')) !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 digitos'; END IF;
  IF NULLIF(btrim(p_nombre),'') IS NULL OR length(btrim(p_nombre))>250 THEN
    RAISE EXCEPTION 'Ingresa el nombre del referido (hasta 250 caracteres)';
  END IF;
  IF p_monto IS NULL OR p_monto::text IN ('NaN','Infinity','-Infinity') OR p_monto<=0
    OR p_monto<>round(p_monto,2) OR p_monto>999999999999.99 THEN
    RAISE EXCEPTION 'Ingresa un monto mayor a cero, con hasta dos decimales';
  END IF;
  SELECT nombre INTO v_banco FROM public.tb_banco WHERE id=p_id_banco AND id_estado=1;
  IF v_banco IS NULL THEN RAISE EXCEPTION 'Selecciona un banco activo'; END IF;
  -- Serializa altas por documento; un cliente antiguo nunca cambia de captador.
  PERFORM pg_advisory_xact_lock(hashtextextended('CLIENTE:DNI:'||btrim(p_dni),0));
  SELECT id INTO v_cliente FROM public.tb_cliente WHERE tipo_documento=1 AND numero_documento=btrim(p_dni);
  IF v_cliente IS NULL THEN
    BEGIN
      PERFORM public.f_post_tb_cliente(1,btrim(p_dni),btrim(p_nombre),NULL,
       (SELECT id FROM public.tb_comunidad WHERE upper(btrim(nombre))='ATK1' LIMIT 1),
       (SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' LIMIT 1),(v_ctx->>'id_usuario')::bigint);
      v_nuevo:=true;
    EXCEPTION WHEN unique_violation THEN
      IF NOT EXISTS(SELECT 1 FROM public.tb_cliente WHERE tipo_documento=1 AND numero_documento=btrim(p_dni)) THEN RAISE; END IF;
    END;
  END IF;
  -- La función base serializa por usuario/clave y conserva la autorización y el estado pendiente.
  v_resultado := public.f_post_compensacion_referido(p_dni,p_notas,p_clave);
  v_declaracion := jsonb_build_object('nombre',btrim(p_nombre),'monto',p_monto,'id_banco',p_id_banco,'banco',v_banco);
  SELECT datos->'declaracion_referido' INTO v_anterior FROM public.tb_compensacion_evento
    WHERE id=(v_resultado->>'id_evento')::bigint FOR UPDATE;
  IF v_anterior IS NOT NULL THEN
    IF (v_anterior - 'banco') IS DISTINCT FROM (v_declaracion - 'banco') THEN
      RAISE EXCEPTION 'La clave de registro corresponde a otra declaración';
    END IF;
    RETURN v_resultado;
  END IF;
  UPDATE public.tb_compensacion_evento SET datos=COALESCE(datos,'{}'::jsonb)||jsonb_build_object('declaracion_referido',v_declaracion,'cliente_creado_en_referido',v_nuevo,'flujo_referido','MATCH_7_DIAS_V2')
    WHERE id=(v_resultado->>'id_evento')::bigint AND estado_evento='PENDIENTE';
  IF NOT FOUND THEN RAISE EXCEPTION 'Solo se puede declarar un referido pendiente'; END IF;
  UPDATE public.tb_compensacion_referido SET nombre_referido_snapshot=btrim(p_nombre)
    WHERE id=(v_resultado->>'id')::bigint;
  RETURN v_resultado;
END;
$function$


CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_referido(p_id bigint DEFAULT NULL::bigint, p_id_colaborador_referente bigint DEFAULT NULL::bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_estado_referido character varying DEFAULT NULL::character varying, p_fecha_desde date DEFAULT NULL::date, p_fecha_hasta date DEFAULT NULL::date, p_busqueda character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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
      public.f_private_compensacion_referido_match(r.id) AS coincidencia,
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
    WHERE public.f_private_compensacion_equipo_visible(v_contexto,r.id_colaborador_referente,(r.fecha_referencia AT TIME ZONE 'America/Lima')::date)
      AND te.categoria = 'REFERIDO'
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
$function$


CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_operacion(p_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_referido public.tb_compensacion_referido%ROWTYPE; v_config jsonb; v_resultado jsonb; v_tasa numeric;
BEGIN
  SELECT * INTO v_referido FROM public.tb_compensacion_referido WHERE id=p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  PERFORM public.f_private_compensacion_evento_validar_alcance(v_referido.id_evento,'CONSULTAR',false);
  IF v_referido.estado_referido NOT IN ('PENDIENTE','VALIDADO') THEN RETURN NULL; END IF;
  IF v_referido.estado_referido='PENDIENTE' THEN
    RETURN public.f_private_compensacion_referido_match(p_id)->'operacion';
  END IF;
  SELECT t.configuracion INTO v_config FROM public.tb_compensacion_evento e
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE e.id=v_referido.id_evento;
  IF COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida','') !~ '^[0-9]+([.][0-9]+)?$' THEN
    RAISE EXCEPTION 'Falta configurar el porcentaje requerido del referido';
  END IF;
  v_tasa := COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida')::numeric;
  SELECT jsonb_build_object('id',op.id,'codigo',op.codigo_operacion_deposito_cliente,
    'banco',op.nombre_banco_cliente,'monto',op.monto_deposito_cliente,
    'conversacion',(SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=v_referido.id_evento AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1),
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
$function$


CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_referido_resolver(p_id bigint, p_decision character varying, p_id_operacion bigint DEFAULT NULL::bigint, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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
    PERFORM pg_advisory_xact_lock(hashtextextended('REFERIDO:OPERACION:'||p_id_operacion,0));
    IF NOT EXISTS(SELECT 1 FROM public.f_private_compensacion_referido_coincidencias(p_id) j WHERE (j->>'id')::bigint=p_id_operacion) THEN
      RAISE EXCEPTION 'No coincide: requiere DNI, monto, banco y efectivizacion pagada al 1%% dentro de los siete dias posteriores al registro'; END IF;
    UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('flujo_referido','MATCH_7_DIAS_V2') WHERE id=v_referido.id_evento;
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
$function$


CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_validar(p_evento bigint, p_base numeric, p_cantidad numeric)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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
 IF v_ev.datos->>'flujo_referido'='MATCH_7_DIAS_V2' OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_evento=p_evento) THEN
   IF NOT EXISTS(SELECT 1 FROM public.f_private_compensacion_referido_coincidencias(v_ref.id) j WHERE (j->>'id')::bigint=v_op.id) THEN RAISE EXCEPTION 'La operacion no coincide con la declaracion dentro de siete dias'; END IF;
 ELSIF v_ref.id_evento=p_evento AND EXISTS(SELECT 1 FROM public.tb_operacion_proceso op
   WHERE public.f_private_compensacion_referido_elegible(op,v_ref.id_cliente,v_ref.fecha_referencia,v_tasa)
   AND (COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro),op.id)
      < (COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro),v_op.id)) THEN
   RAISE EXCEPTION 'Selecciona la primera operacion elegible para validar el referido';
 END IF;
 RETURN v_ref.id;
END;
$function$


CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_validar(p_id bigint, p_id_operacion bigint, p_conversacion text DEFAULT NULL::text, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE caso public.tb_compensacion_referido%ROWTYPE; ctx jsonb; existente text; enlace text:=nullif(btrim(p_conversacion),'');
  fecha_operacion timestamptz; periodo_original date;
BEGIN
  SELECT * INTO caso FROM public.tb_compensacion_referido WHERE id=p_id;
  IF caso.id IS NULL THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  IF p_id_operacion IS NULL THEN p_id_operacion:=(public.f_private_compensacion_referido_match(p_id)#>>'{operacion,id}')::bigint; END IF;
  IF p_id_operacion IS NULL THEN RAISE EXCEPTION 'No hay una coincidencia unica; revisa la declaracion'; END IF;
  SELECT periodo_imputacion INTO periodo_original FROM public.tb_compensacion_evento WHERE id=caso.id_evento;
  SELECT coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) INTO fecha_operacion FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
  PERFORM id FROM public.tb_compensacion_periodo WHERE periodo IN(periodo_original,date_trunc('month',fecha_operacion AT TIME ZONE 'America/Lima')::date) ORDER BY id FOR UPDATE;
  ctx:=public.f_private_compensacion_evento_validar_alcance(caso.id_evento,'APROBAR',true);
  SELECT * INTO caso FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
  PERFORM id FROM public.tb_operacion_proceso WHERE id=p_id_operacion FOR SHARE;
  IF periodo_original IS DISTINCT FROM (SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=caso.id_evento)
    OR fecha_operacion IS DISTINCT FROM (SELECT coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) FROM public.tb_operacion_proceso WHERE id=p_id_operacion) THEN
    RAISE EXCEPTION 'El referido o la operacion cambiaron; actualiza antes de validar';
  END IF;
  IF caso.estado_referido<>'PENDIENTE' THEN RAISE EXCEPTION 'Solo se valida un referido pendiente'; END IF;
  SELECT identificador_externo INTO existente FROM public.tb_compensacion_evento_referencia
    WHERE id_evento=caso.id_evento AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1;
  IF enlace IS NULL THEN enlace:=existente; END IF;
  IF enlace IS NOT NULL AND (length(enlace)>250 OR enlace !~ '^https://[^[:space:]]+$') THEN
    RAISE EXCEPTION 'Adjunta el enlace HTTPS de la conversacion que sustenta el referido';
  END IF;
  IF existente IS NOT NULL AND existente IS DISTINCT FROM enlace THEN RAISE EXCEPTION 'El referido ya tiene otra conversacion vinculada'; END IF;
  IF existente IS NULL AND enlace IS NOT NULL THEN
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,identificador_externo,id_usuario)
    VALUES(caso.id_evento,'PANCAKE',enlace,(ctx->>'id_usuario')::bigint);
  END IF;
  RETURN public.f_post_tb_compensacion_referido_resolver(p_id,'APROBADO',p_id_operacion,p_comentario);
END;
$function$


CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_trazabilidad_validar(p_id_evento bigint)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE; dni text;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  SELECT * INTO tipo FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento;
  IF tipo.categoria IN('LLAMADA','TARJETA_TERCERO') THEN
    IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e
      WHERE e->>'tipo'='SUSTENTO_ATC' AND e->>'url' ~ '^https://[^[:space:]]+$' AND length(e->>'url')<=2000) THEN
      RAISE EXCEPTION 'Adjunta evidencia del contacto o deteccion antes de aprobar'; END IF;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
      LEFT JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
      WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION' AND
        (o.id IS NULL OR btrim(o.dni_cliente) IS DISTINCT FROM ev.datos->>'cliente_documento'
         OR EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id))) THEN
      RAISE EXCEPTION 'La operacion vinculada no esta disponible o no corresponde al cliente'; END IF;
    RETURN;
  END IF;
  IF (tipo.categoria NOT IN('TARJETA_TERCERO','CALIFICACION','REFERIDO') AND tipo.codigo<>'TIKTOK_LIVE')
    OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=ev.id_colaborador_beneficiario AND u.id_rol=4)
    THEN RETURN; END IF;
  dni:=coalesce(nullif(ev.datos->>'cliente_documento',''),nullif(ev.datos->>'numero_documento',''),
    (SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='CLIENTE' ORDER BY id LIMIT 1));
  IF dni IS NULL OR NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_evento_referencia r
    CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(r.id_operacion) d
    WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION' AND (d->>'pagada')::boolean AND d->>'dni'=dni)
    THEN RAISE EXCEPTION 'Vincula una operacion pagada del cliente antes de aprobar el bono'; END IF;
  IF tipo.categoria='REFERIDO' AND ev.datos->>'flujo_referido'='MATCH_7_DIAS_V2' THEN
    IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido rr
      CROSS JOIN LATERAL public.f_private_compensacion_referido_coincidencias(rr.id) j
      JOIN public.tb_compensacion_evento_referencia er ON er.id_operacion=(j->>'id')::bigint AND er.id_evento=ev.id
      WHERE rr.id_evento=ev.id) THEN RAISE EXCEPTION 'El referido no coincide con su efectivizacion dentro de siete dias'; END IF;
    RETURN;
  END IF;
  IF tipo.categoria<>'CALIFICACION' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' AND identificador_externo ~ '^https://[^[:space:]]+$')
    THEN RAISE EXCEPTION 'Vincula la conversacion de Pancake antes de aprobar el bono'; END IF;
END;
$function$


CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_confirmar(p_evento bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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
 IF NOT FOUND AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_operacion=v_op.id AND id_evento=p_evento) THEN
  RAISE EXCEPTION 'La operacion ya fue consumida por otro referido'; END IF;
 UPDATE public.tb_compensacion_referido SET estado_referido='VALIDADO',fecha_actualizacion=now() WHERE id=v_ref AND id_evento=p_evento;
END;
$function$


CREATE OR REPLACE FUNCTION public.f_private_compensacion_administracion_revision(p_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE actor public.tb_usuario%ROWTYPE; e public.tb_compensacion_evento%ROWTYPE; t public.tb_compensacion_evento_tipo%ROWTYPE;
 rutas text[]; destino text; fuentes jsonb; huella text; propio boolean; protegido boolean; automatico boolean; disponible boolean; permiso boolean; fuente_valida boolean:=true; motivo text:='';
BEGIN
 SELECT u.* INTO actor FROM public.tb_usuario u JOIN public.tb_estado es ON es.id=u.id_estado AND upper(btrim(es.nombre))='ACTIVO'
 WHERE u.auth_user_id=auth.uid();
 IF actor.id IS NULL OR NOT(coalesce(actor.flag_super_admin,false) OR actor.id_rol=1) THEN RAISE EXCEPTION 'Revision exclusiva de Administracion'; END IF;
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 IF e.id IS NULL THEN RAISE EXCEPTION 'El expediente no existe'; END IF;
 SELECT * INTO t FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento;
 SELECT coalesce(array_agg(x),'{}'::text[]) INTO rutas FROM jsonb_array_elements_text(public.f_get_tb_navegacion_x_usuario(actor.id)->'rutas_permitidas') x;
 destino:=CASE WHEN e.id_penalidad_tipo IS NOT NULL THEN '/compensaciones/incidencias'
  WHEN t.codigo IN('AUDITORIA_ACTIVA','DETECCION_ERROR_PAGO','OPERACION_EXTRA','DETECCION_ERROR_MANUAL','CUADRE_PERFECTO') THEN '/compensaciones/auditoria-activa'
  WHEN t.categoria='LLAMADA' THEN '/compensaciones/llamadas' WHEN t.categoria='REFERIDO' THEN '/compensaciones/referidos'
  WHEN t.categoria='CALIFICACION' OR t.codigo='REGISTRO_PRESENCIAL' THEN '/compensaciones/calificaciones'
  WHEN t.categoria='TARJETA_TERCERO' THEN '/compensaciones/tarjetas-erroneas'
  WHEN t.codigo='RECUPERACION_CLIENTE' AND NOT '/compensaciones/otros-bonos/video_viral'=ANY(rutas) THEN '/compensaciones/otros-bonos/recuperacion_cliente'
  WHEN t.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE') THEN '/compensaciones/otros-bonos/video_viral'
  WHEN t.categoria='OTRO' THEN '/compensaciones/otros-bonos/'||lower(t.codigo) ELSE '/compensaciones/evidencias' END;
 permiso:=coalesce(actor.flag_super_admin,false) OR destino=ANY(rutas);
 IF NOT permiso AND NOT '/compensaciones/evidencias'=ANY(rutas) THEN RAISE EXCEPTION 'No tiene acceso al expediente de esta opcion'; END IF;
 propio:=e.id_usuario_registra=actor.id OR EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador WHERE id_usuario=actor.id AND id IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable));
 protegido:=e.estado_evento='LIQUIDADO' OR EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=e.periodo_imputacion AND estado_periodo IN('APROBADO','CERRADO'))
  OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion_detalle d JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion WHERE d.id_evento=p_id AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'));
 automatico:=coalesce(e.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS',false) OR t.codigo IN('BONO_PUNTUALIDAD','LIDERAZGO_SUBORDINADO','COLABORADOR_MES_ATENCIONES','COLABORADOR_MES_CALIFICACIONES')
  OR e.fuente='CLIENTE' AND t.codigo NOT IN('TIKTOK_LIVE','REFERIDO');
 disponible:=permiso AND NOT propio AND NOT protegido AND NOT automatico;
 IF NOT permiso THEN motivo:='La consulta conjunta no permite decidir sin el permiso de la opcion';
 ELSIF propio THEN motivo:='El expediente requiere otro revisor: eres autor, beneficiario o responsable';
 ELSIF protegido THEN motivo:='Periodo o sueldo consolidado; corresponde un ajuste auditado';
 ELSIF automatico THEN motivo:='Seguimiento automatico: se evalua desde sus fuentes, sin aprobacion manual';
 ELSIF e.estado_evento NOT IN('PENDIENTE','APROBADO') THEN motivo:='El estado actual no admite aprobacion'; END IF;
 IF disponible AND e.estado_evento='PENDIENTE' THEN
  BEGIN
   PERFORM public.f_private_compensacion_atc_trazabilidad_validar(p_id);
   IF t.categoria='CALIFICACION' AND NOT public.f_private_compensacion_calificacion_valida(e.datos,e.descripcion,e.id_colaborador_beneficiario,e.criterios_validacion_snapshot->'validez_calificacion') THEN
    RAISE EXCEPTION 'La calificacion no cumple estrellas o requisitos de validez'; END IF;
   IF t.categoria='CALIFICACION' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
    CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(r.id_operacion) d
    WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION' AND d->>'dni'=e.datos->>'cliente_documento') THEN
    RAISE EXCEPTION 'Vincula Efectivizacion pagada o Pago Deuda final con comision cobrada del mismo cliente'; END IF;
   IF e.datos->>'flujo'='MARKETING_CAPTURA_V1' THEN PERFORM public.f_private_compensacion_marketing_validar(p_id); END IF;
  EXCEPTION WHEN raise_exception THEN fuente_valida:=false;motivo:=SQLERRM;
  END;
 END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('tipo',coalesce(o.tipo_servicio,r.tipo_referencia),'codigo',coalesce(nullif(o.codigo_operacion_deposito_cliente,''),r.identificador_externo,'Sin codigo'),
  'estado',CASE WHEN o.id IS NULL THEN 'Sin operacion enlazada' ELSE coalesce(s.valor->>'estado','Pendiente') END,'monto',o.monto_deposito_cliente) ORDER BY r.id),'[]'),
  md5(coalesce(string_agg(to_jsonb(r)::text||coalesce(to_jsonb(o)::text,'')||coalesce(s.valor::text,''),'|' ORDER BY r.id),''))
 INTO fuentes,huella FROM public.tb_compensacion_evento_referencia r LEFT JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
 LEFT JOIN LATERAL(SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) valor) s ON o.id IS NOT NULL
 WHERE r.id_evento=p_id;
 RETURN jsonb_build_object('id',e.id,'version',md5(to_jsonb(e)::text||huella),'estado',e.estado_evento,'destino',destino,
  'puede_revisar',disponible AND e.estado_evento='PENDIENTE','puede_aprobar',disponible AND fuente_valida AND (e.estado_evento='PENDIENTE' OR t.codigo='PROPUESTA_INNOVACION' AND e.estado_evento='APROBADO'),
  'puede_observar',disponible AND e.estado_evento='PENDIENTE','puede_anular',permiso AND NOT propio AND NOT protegido AND NOT automatico AND t.categoria<>'LLAMADA' AND t.codigo<>'PROPUESTA_INNOVACION' AND e.estado_evento IN('BORRADOR','PENDIENTE','RECHAZADO'),
  'bloqueado',NOT permiso OR propio OR protegido OR automatico,'permiso_decision',permiso,'protegido',protegido,'propio',propio,'motivo',motivo,'automatico',automatico,
  'requiere_implementacion',t.codigo='PROPUESTA_INNOVACION' AND NOT public.f_private_compensacion_innovacion_comprobada(p_id),'fuentes',fuentes);
END; $function$


CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_efectivizacion(p_id bigint, p_id_operacion bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
 SET "TimeZone" TO 'America/Lima'
AS $function$ BEGIN RAISE EXCEPTION 'Registra un nuevo referido para otra visita u operacion; cada declaracion tiene su plazo de siete dias'; END; $function$;