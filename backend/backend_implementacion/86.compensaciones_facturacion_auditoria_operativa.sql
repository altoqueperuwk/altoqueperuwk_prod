-- Facturacion bloque 2. Aplicar despues de SQL85. No DDL, tarifas ni pagos.
-- Los reportes permanecen sujetos a revision independiente, sin descuento automatico.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_concepto_operativo(p_codigo text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
 SELECT coalesce(p_codigo IN('ATC_ERROR_DATOS','ATC_ERROR_REGISTRO','ATC_MAL_FLUJO','JEFE_ERROR_SUPERVISION','JEFE_ERROR_CUADRO')
   OR p_codigo ~ '^PAG_[A-Z_]+_(DESCUADRE|ERROR_CUADRO|ERROR_PAGO_CRITICO|RETRASO_VOUCHER|CIERRE_INCOMPLETO)$',false);
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_operacion(p_id bigint,p_dni varchar)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
  SELECT jsonb_build_object('id',o.id,'id_cliente',o.id_cliente,'dni',btrim(o.dni_cliente),
    'cliente',o.nombre_cliente,'codigo',o.codigo_operacion_deposito_cliente,
    'monto',o.monto_deposito_cliente,'estado',s->>'estado','pagada',(s->>'pagada')::boolean,
    'fecha_registro',o.fecha_registro,'fecha_pago',s->>'fecha_pago','servicio',o.tipo_servicio)
  FROM public.tb_operacion_proceso o
  CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) s
  CROSS JOIN LATERAL public.f_private_compensacion_facturacion_auditoria_contexto('CONSULTAR') ctx
  WHERE o.id=p_id AND btrim(o.dni_cliente)=p_dni AND o.id_cliente IS NOT NULL
    AND (coalesce((ctx->>'es_admin')::boolean,false) OR nullif(ctx->>'id_asignacion','')::bigint IS NOT NULL OR EXISTS(
      SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=(ctx->>'id_usuario')::bigint
        AND pm.ruta='/operaciones/'||CASE lower(btrim(coalesce(nullif(o.ruta_destino,''),nullif(o.ruta_origen,''),
          CASE WHEN upper(o.tipo_servicio) LIKE '%DEUDA%' THEN 'pagodeuda'
            WHEN upper(o.tipo_servicio) LIKE '%POS%' THEN 'pos'
            WHEN upper(o.tipo_servicio) LIKE '%LINK%' THEN 'linkpago' END)))
          WHEN 'safetypay' THEN 'interbank' WHEN 'link_pago' THEN 'linkpago'
          ELSE lower(btrim(coalesce(nullif(o.ruta_destino,''),nullif(o.ruta_origen,''),
            CASE WHEN upper(o.tipo_servicio) LIKE '%DEUDA%' THEN 'pagodeuda'
              WHEN upper(o.tipo_servicio) LIKE '%POS%' THEN 'pos'
              WHEN upper(o.tipo_servicio) LIKE '%LINK%' THEN 'linkpago' END))) END
    ))
    AND coalesce((s->>'es_final')::boolean,false)
    AND upper(btrim(o.nombre_estado)) IN('PENDIENTE','PAGADO')
    AND upper(btrim(coalesce(o.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
    AND upper(coalesce(o.tipo_servicio,'')) NOT LIKE '%CUOTA%'
    AND upper(coalesce(o.tipo_servicio,'')) NOT LIKE '%PLAN%'
    AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=o.id)
    AND EXISTS(SELECT 1 FROM public.tb_cliente c WHERE c.id=o.id_cliente AND btrim(c.numero_documento)=p_dni);
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_incidencia_catalogo(
  p_id_colaborador_responsable bigint DEFAULT NULL,
  p_fecha_evento date DEFAULT CURRENT_DATE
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
  v_fecha date := COALESCE(p_fecha_evento, CURRENT_DATE);
  v_tipos jsonb;
  v_reportantes jsonb;
  v_responsables jsonb;
  v_penalidades jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('INCIDENCIAS', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', t.id,
    'codigo', t.codigo,
    'nombre', t.nombre,
    'categoria', t.categoria,
    'requiere_cliente', t.requiere_cliente,
    'requiere_operacion', t.requiere_operacion
  ) ORDER BY t.categoria, t.nombre), '[]'::jsonb)
  INTO v_tipos
  FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado et ON et.id = t.id_estado
  WHERE t.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND (v_alcance<>'SEDE' OR t.codigo IN('REPORTE_PENALIDAD','AUDITORIA_ACTIVA'))
    AND (NOT EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=5 AND NOT coalesce(u.flag_super_admin,false)) OR t.codigo='REPORTE_PENALIDAD')
    AND UPPER(et.nombre) = 'ACTIVO';

  WITH vigentes AS (
    SELECT DISTINCT ON (a.id_colaborador)
      a.id_colaborador, a.id_sucursal, a.id_cargo
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ea ON ea.id = a.id_estado
    WHERE a.fecha_inicio <= v_fecha
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
      AND UPPER(ea.nombre) = 'ACTIVO'
    ORDER BY a.id_colaborador, a.fecha_inicio DESC, a.id DESC
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', c.id,
    'nombre', c.nombre_completo,
    'documento', c.numero_documento,
    'id_sucursal', v.id_sucursal,
    'sucursal', s.nombre
  ) ORDER BY c.nombre_completo), '[]'::jsonb)
  INTO v_reportantes
  FROM vigentes v
  JOIN public.tb_compensacion_colaborador c ON c.id = v.id_colaborador
  JOIN public.tb_estado ec ON ec.id = c.id_estado
  JOIN public.tb_sucursal s ON s.id = v.id_sucursal
  WHERE UPPER(ec.nombre) = 'ACTIVO'
    AND (v_alcance<>'SEDE' OR c.id=v_id_colaborador_actor)
    AND (
      v_alcance = 'GLOBAL'
      OR (v_alcance = 'SEDE' AND v.id_sucursal = v_id_sucursal_alcance)
      OR (v_alcance = 'PROPIO' AND c.id = v_id_colaborador_actor)
    );

  WITH vigentes AS (
    SELECT DISTINCT ON (a.id_colaborador)
      a.id_colaborador, a.id_sucursal, a.id_cargo
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ea ON ea.id = a.id_estado
    WHERE a.fecha_inicio <= v_fecha
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
      AND UPPER(ea.nombre) = 'ACTIVO'
    ORDER BY a.id_colaborador, a.fecha_inicio DESC, a.id DESC
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', c.id,
    'nombre', c.nombre_completo,
    'documento', c.numero_documento,
    'id_sucursal', v.id_sucursal,
    'sucursal', s.nombre
  ) ORDER BY c.nombre_completo), '[]'::jsonb)
  INTO v_responsables
  FROM vigentes v
  JOIN public.tb_compensacion_colaborador c ON c.id = v.id_colaborador
  JOIN public.tb_estado ec ON ec.id = c.id_estado
  JOIN public.tb_sucursal s ON s.id = v.id_sucursal
  WHERE UPPER(ec.nombre) = 'ACTIVO'
    AND public.f_private_compensacion_equipo_visible(v_contexto,c.id,v_fecha,false)
    AND (v_alcance<>'SEDE' OR (v.id_sucursal=v_id_sucursal_alcance AND (c.id=v_id_colaborador_actor
      OR EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.id=c.id_usuario AND u.id_rol NOT IN (1,3)))));

  IF p_id_colaborador_responsable IS NOT NULL AND NOT public.f_private_compensacion_equipo_visible(v_contexto,p_id_colaborador_responsable,v_fecha,false) THEN
    RAISE EXCEPTION 'El responsable no pertenece a su equipo vigente';
  END IF;
  WITH asignacion_responsable AS (
    SELECT a.id_cargo, a.id_plan
    FROM public.tb_compensacion_asignacion a
    WHERE a.id_colaborador = p_id_colaborador_responsable
      AND a.fecha_inicio <= v_fecha
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
    ORDER BY a.fecha_inicio DESC, a.id DESC
    LIMIT 1
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', pt.id,
    'codigo', pt.codigo,
    'nombre', pt.nombre,
    'descripcion', pt.descripcion,
    'monto_referencia', pt.monto_referencia,
    'monto_bono_reportante', pt.monto_bono_reportante,
    'requiere_respuesta', pt.requiere_respuesta
  ) ORDER BY pt.nombre), '[]'::jsonb)
  INTO v_penalidades
  FROM asignacion_responsable ar
  JOIN LATERAL public.f_private_compensacion_penalidades_fecha(ar.id_plan, v_fecha) pt
    ON (pt.id_cargo IS NULL OR pt.id_cargo = ar.id_cargo)
  JOIN public.tb_estado ep ON ep.id = pt.id_estado
  WHERE UPPER(ep.nombre) = 'ACTIVO'
    AND (NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=5 AND NOT coalesce(flag_super_admin,false))
      OR public.f_private_compensacion_facturacion_concepto_operativo(pt.codigo));

  RETURN jsonb_build_object(
    'tipos', v_tipos,
    'reportantes', v_reportantes,
    'responsables', v_responsables,
    'penalidades', v_penalidades
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia(
  p_id_tipo_evento bigint,
  p_id_penalidad_tipo bigint,
  p_id_colaborador_responsable bigint,
  p_fecha_evento timestamp with time zone,
  p_motivo text,
  p_id_colaborador_reportante bigint DEFAULT NULL,
  p_titulo character varying DEFAULT NULL,
  p_evidencia jsonb DEFAULT '[]'::jsonb,
  p_referencias jsonb DEFAULT '[]'::jsonb,
  p_clave_origen character varying DEFAULT NULL,
  p_fuente character varying DEFAULT 'MANUAL'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_id_reportante bigint;
  v_id_sucursal_origen bigint;
  v_id_sucursal_responsable bigint;
  v_id_plan bigint;
  v_id_cargo_responsable bigint;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_id bigint;
  v_ref jsonb;
  v_fecha date := (p_fecha_evento AT TIME ZONE 'America/Lima')::date;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('INCIDENCIAS', 'REGISTRAR');
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;
  v_id_reportante := COALESCE(p_id_colaborador_reportante, v_id_colaborador_actor);

  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,p_id_colaborador_responsable,v_fecha,false) THEN
    RAISE EXCEPTION 'Solo puede reportar sobre su equipo vigente; su propio caso corresponde a Administracion';
  END IF;
  IF v_id_reportante IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el colaborador reportante';
  END IF;

  IF p_fecha_evento IS NULL OR NULLIF(TRIM(p_motivo), '') IS NULL THEN
    RAISE EXCEPTION 'La fecha y el motivo de la incidencia son obligatorios';
  END IF;

  IF v_id_reportante = p_id_colaborador_responsable THEN
    RAISE EXCEPTION 'El reportante y el responsable no pueden ser la misma persona';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) <> 'array'
     OR p_referencias IS NULL OR jsonb_typeof(p_referencias) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia y las referencias deben ser arreglos JSON';
  END IF;

  SELECT t.* INTO v_tipo
  FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE t.id = p_id_tipo_evento
    AND t.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND UPPER(es.nombre) = 'ACTIVO';

  IF v_tipo.id IS NULL THEN
    RAISE EXCEPTION 'El tipo de incidencia no existe o esta inactivo';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.id=v_id_actor AND u.id_rol=5 AND NOT coalesce(u.flag_super_admin,false))
     AND v_tipo.codigo<>'REPORTE_PENALIDAD' THEN
    RAISE EXCEPTION 'Los bonos de deteccion y operacion extra usan Auditoria de Facturacion, no penalidades';
  END IF;

  SELECT a.id_sucursal
  INTO v_id_sucursal_origen
  FROM public.tb_compensacion_asignacion a
  WHERE a.id_colaborador = v_id_reportante
    AND a.fecha_inicio <= v_fecha
    AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
  ORDER BY a.fecha_inicio DESC, a.id DESC
  LIMIT 1;

  SELECT a.id_sucursal, a.id_cargo, a.id_plan
  INTO v_id_sucursal_responsable, v_id_cargo_responsable, v_id_plan
  FROM public.tb_compensacion_asignacion a
  WHERE a.id_colaborador = p_id_colaborador_responsable
    AND a.fecha_inicio <= v_fecha
    AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
  ORDER BY a.fecha_inicio DESC, a.id DESC
  LIMIT 1;

  IF v_id_sucursal_origen IS NULL THEN
    RAISE EXCEPTION 'El reportante no tiene asignacion vigente para la fecha';
  END IF;

  IF v_id_sucursal_responsable IS NULL THEN
    RAISE EXCEPTION 'El responsable no tiene asignacion vigente para la fecha';
  END IF;

  IF v_alcance = 'PROPIO' AND v_id_reportante IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Solo puede registrar incidencias como reportante';
  END IF;

  IF v_alcance = 'SEDE' AND v_id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance THEN
    RAISE EXCEPTION 'El reportante no pertenece a su sede autorizada';
  END IF;
  IF v_alcance='SEDE' AND (v_id_reportante IS DISTINCT FROM v_id_colaborador_actor
     OR v_id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance
     OR (p_id_colaborador_responsable IS DISTINCT FROM v_id_colaborador_actor AND NOT EXISTS(
       SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario
       WHERE c.id=p_id_colaborador_responsable AND u.id_rol NOT IN (1,3)))) THEN
    RAISE EXCEPTION 'Jefatura reporta como titular y solo sobre su personal ATC o sobre si misma';
  END IF;
  IF v_alcance='SEDE' AND v_tipo.codigo NOT IN('REPORTE_PENALIDAD','AUDITORIA_ACTIVA') THEN
    RAISE EXCEPTION 'El tipo de incidencia no corresponde a Jefatura';
  END IF;

  SELECT pt.* INTO v_penalidad
  FROM public.f_private_compensacion_penalidades_fecha(v_id_plan, v_fecha) pt
  JOIN public.tb_estado es ON es.id = pt.id_estado
  WHERE pt.id = p_id_penalidad_tipo
    AND (pt.id_cargo IS NULL OR pt.id_cargo = v_id_cargo_responsable)
    AND UPPER(es.nombre) = 'ACTIVO';

  IF v_penalidad.codigo ~ '(UNIFORME|INDISCIPLINA)$' AND NOT EXISTS (
      SELECT 1 FROM public.tb_usuario u WHERE u.id=v_id_actor
        AND (u.id_rol IN(1,3) OR coalesce(u.flag_super_admin,false))) THEN
    RAISE EXCEPTION 'Uniforme e indisciplina se registran por Jefatura o Administracion';
  END IF;
  IF v_penalidad.id IS NULL THEN
    RAISE EXCEPTION 'La penalidad no aplica a la fecha o cargo del responsable';
  END IF;

  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=v_id_actor AND id_rol=5 AND NOT coalesce(flag_super_admin,false)) THEN
    PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=date_trunc('month',v_fecha)::date ORDER BY pe.id FOR UPDATE;
    IF NOT public.f_private_compensacion_facturacion_concepto_operativo(v_penalidad.codigo) THEN
      RAISE EXCEPTION 'Este concepto requiere Jefatura o Administracion; Facturacion reporta hallazgos operativos'; END IF;
    IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(p_referencias) ref
      JOIN public.tb_operacion_proceso o ON o.id=nullif(ref->>'id_operacion','')::bigint
      WHERE ref->>'tipo_referencia'='OPERACION'
        AND public.f_private_compensacion_facturacion_auditoria_operacion(o.id,btrim(o.dni_cliente)) IS NOT NULL) THEN
      RAISE EXCEPTION 'El hallazgo de Facturacion requiere una operacion real autorizada'; END IF;
    IF EXISTS(SELECT 1 FROM jsonb_array_elements(p_referencias) cli
      WHERE cli->>'tipo_referencia'='CLIENTE' AND NOT EXISTS(
        SELECT 1 FROM jsonb_array_elements(p_referencias) ref
        JOIN public.tb_operacion_proceso o ON o.id=nullif(ref->>'id_operacion','')::bigint
        WHERE ref->>'tipo_referencia'='OPERACION'
          AND (nullif(cli->>'id_cliente','') IS NULL OR o.id_cliente=(cli->>'id_cliente')::bigint)
          AND (nullif(btrim(cli->>'identificador_externo'),'') IS NULL OR btrim(o.dni_cliente)=btrim(cli->>'identificador_externo')))) THEN
      RAISE EXCEPTION 'El cliente no corresponde a las operaciones del hallazgo'; END IF;
    -- Un expediente por concepto y operacion, incluso si se cambia la clave de captura.
    FOR v_ref IN SELECT value FROM jsonb_array_elements(p_referencias) WHERE value->>'tipo_referencia'='OPERACION'
      ORDER BY (value->>'id_operacion')::bigint LOOP
      IF NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id=(v_ref->>'id_operacion')::bigint
        AND public.f_private_compensacion_facturacion_auditoria_operacion(o.id,btrim(o.dni_cliente)) IS NOT NULL) THEN
        RAISE EXCEPTION 'La referencia operativa no esta autorizada'; END IF;
      PERFORM pg_advisory_xact_lock(hashtextextended('facturacion:incidencia:'||v_penalidad.codigo||':'||(v_ref->>'id_operacion'),0));
      IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
        JOIN public.tb_compensacion_evento e ON e.id=r.id_evento
        LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=e.id_penalidad_tipo
        WHERE r.id_operacion=(v_ref->>'id_operacion')::bigint
          AND coalesce(e.datos#>>'{penalidad_tipo_snapshot,codigo}',e.criterios_validacion_snapshot->>'codigo_penalidad',pt.codigo)=v_penalidad.codigo
          AND e.estado_evento IN('BORRADOR','PENDIENTE','APROBADO','LIQUIDADO')) THEN
        RAISE EXCEPTION 'Ya existe un expediente de este concepto para la operacion'; END IF;
    END LOOP;
  END IF;

  IF v_tipo.categoria = 'AUDITORIA_PAGO'
     AND (
       v_penalidad.id_concepto_bono_reportante IS NULL
       OR v_penalidad.monto_bono_reportante IS NULL
     ) THEN
    RAISE EXCEPTION 'La auditoria de pagos requiere concepto y monto de bono al reportante';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo = date_trunc('month', v_fecha)::date
      AND pe.estado_periodo = 'CERRADO'
  ) THEN
    RAISE EXCEPTION 'No se pueden registrar incidencias en un periodo cerrado';
  END IF;

  INSERT INTO public.tb_compensacion_evento (
    id_tipo_evento, id_colaborador_beneficiario, id_colaborador_responsable,
    id_sucursal_origen, id_sucursal_responsable, id_penalidad_tipo,
    fecha_evento, periodo_imputacion, fuente, clave_origen,
    titulo, descripcion, datos, evidencia, estado_evento, id_usuario_registra
  ) VALUES (
    v_tipo.id, v_id_reportante, p_id_colaborador_responsable,
    v_id_sucursal_origen, v_id_sucursal_responsable, v_penalidad.id,
    p_fecha_evento, date_trunc('month', v_fecha)::date,
    UPPER(TRIM(COALESCE(p_fuente, 'MANUAL'))), NULLIF(TRIM(p_clave_origen), ''),
    COALESCE(NULLIF(TRIM(p_titulo), ''), v_penalidad.nombre), TRIM(p_motivo),
    jsonb_build_object(
      'penalidad_tipo_snapshot', to_jsonb(v_penalidad),
      'rol_reportante_registro', (SELECT u.id_rol FROM public.tb_compensacion_colaborador c
        JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=v_id_reportante),
      'politica_penalidad', 'REGISTRO_V1'
    ),
    p_evidencia, 'BORRADOR', v_id_actor
  ) RETURNING id INTO v_id;

  FOR v_ref IN SELECT value FROM jsonb_array_elements(p_referencias)
  LOOP
    IF jsonb_typeof(v_ref) <> 'object' THEN
      RAISE EXCEPTION 'Cada referencia debe ser un objeto JSON';
    END IF;

    INSERT INTO public.tb_compensacion_evento_referencia (
      id_evento, tipo_referencia, id_cliente, id_operacion,
      identificador_externo, datos_snapshot, id_usuario
    ) VALUES (
      v_id, UPPER(TRIM(COALESCE(v_ref ->> 'tipo_referencia', 'OTRA'))),
      NULLIF(v_ref ->> 'id_cliente', '')::bigint,
      NULLIF(v_ref ->> 'id_operacion', '')::bigint,
      NULLIF(TRIM(v_ref ->> 'identificador_externo'), ''),
      COALESCE(v_ref -> 'datos_snapshot', '{}'::jsonb), v_id_actor
    );
  END LOOP;

  RETURN jsonb_build_object(
    'id', v_id,
    'estado_evento', 'BORRADOR',
    'categoria', v_tipo.categoria,
    'mensaje', 'Incidencia registrada como borrador'
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'La incidencia o alguna referencia ya fue registrada';
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_facturacion_auditoria_guardar(
  p_tipo varchar,p_dni varchar,p_codigo_externo varchar,p_evidencia varchar,p_descripcion text,
  p_error varchar DEFAULT NULL,p_id_operacion bigint DEFAULT NULL,p_id bigint DEFAULT NULL,p_clave uuid DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  op jsonb; snap jsonb; asig public.tb_compensacion_asignacion%ROWTYPE;
  actor bigint; col bigint; mes date; instante timestamptz:=statement_timestamp(); clave text; datos_reporte jsonb;
BEGIN
  ctx:=public.f_private_compensacion_facturacion_auditoria_contexto(CASE WHEN p_id IS NULL THEN 'REGISTRAR' ELSE 'EDITAR' END);
  actor:=(ctx->>'id_usuario')::bigint; col:=(ctx->>'id_colaborador')::bigint;
  IF p_tipo IS NULL OR p_tipo NOT IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA') OR p_dni IS NULL OR p_dni !~ '^[0-9]{8}$'
    OR nullif(btrim(p_descripcion),'') IS NULL OR length(p_descripcion)>4000
    OR nullif(btrim(p_evidencia),'') IS NULL OR length(p_evidencia)>2000 THEN
    RAISE EXCEPTION 'Tipo, DNI, descripcion y evidencia son obligatorios';
  END IF;
  IF p_tipo='DETECCION_ERROR_PAGO' AND (p_error IS NULL OR p_error NOT IN('MONTO','CUENTA') OR p_id_operacion IS NULL) THEN
    RAISE EXCEPTION 'Selecciona error de monto/cuenta y una operacion real';
  END IF;
  IF p_tipo='OPERACION_EXTRA' AND (public.f_private_compensacion_facturacion_auditoria_codigo(p_codigo_externo) IS NULL OR length(p_codigo_externo)>200) THEN
    RAISE EXCEPTION 'Operacion extra requiere codigo del comprobante externo';
  END IF;
  SELECT t.* INTO tipo FROM public.tb_compensacion_evento_tipo t JOIN public.tb_estado e ON e.id=t.id_estado
  WHERE t.codigo=p_tipo AND t.categoria='AUDITORIA_PAGO' AND upper(btrim(e.nombre))='ACTIVO';
  IF tipo.id_concepto IS NULL THEN RAISE EXCEPTION 'Tipo o concepto no configurado'; END IF;
  IF p_id IS NULL THEN
    IF (ctx->>'es_admin')::boolean THEN RAISE EXCEPTION 'El reporte debe registrarlo Facturacion en su propio nombre'; END IF;
    IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta clave de registro'; END IF;
    clave:='FACTURACION_AUDITORIA:'||actor||':'||p_clave;
    PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
    SELECT * INTO ev FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=clave;
    IF ev.id IS NOT NULL THEN
      IF ev.datos->'solicitud' IS DISTINCT FROM jsonb_build_object('tipo',p_tipo,'dni',p_dni,'codigo',btrim(p_codigo_externo),
        'evidencia',btrim(p_evidencia),'descripcion',btrim(p_descripcion),'error',p_error,'operacion',p_id_operacion) THEN
        RAISE EXCEPTION 'La clave ya corresponde a otro reporte';
      END IF;
      RETURN to_jsonb(ev);
    END IF;
    mes:=date_trunc('month',instante AT TIME ZONE 'America/Lima')::date;
    PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=mes ORDER BY id FOR UPDATE;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=mes AND estado_periodo='CERRADO') THEN RAISE EXCEPTION 'Periodo cerrado'; END IF;
    SELECT * INTO asig FROM public.tb_compensacion_asignacion WHERE id=(ctx->>'id_asignacion')::bigint;
    snap:=public.f_private_compensacion_evento_tarifa_registro(tipo.id,col,instante);
    IF (snap->>'id_asignacion_registro')::bigint IS DISTINCT FROM asig.id THEN RAISE EXCEPTION 'La tarifa requiere la asignacion vigente de Facturacion'; END IF;
    IF snap#>>'{regla_registro,tipo_calculo}' NOT IN('FIJO','POR_UNIDAD') THEN RAISE EXCEPTION 'Tarifa de auditoria incompatible'; END IF;
    datos_reporte:=jsonb_build_object('flujo','FACTURACION_AUDITORIA_V1','cliente_documento',p_dni,'codigo_externo',btrim(p_codigo_externo),
      'error',p_error,'solicitud',jsonb_build_object('tipo',p_tipo,'dni',p_dni,'codigo',btrim(p_codigo_externo),
        'evidencia',btrim(p_evidencia),'descripcion',btrim(p_descripcion),'error',p_error,'operacion',p_id_operacion));
    IF p_tipo='OPERACION_EXTRA' THEN
      PERFORM pg_advisory_xact_lock(hashtextextended('facturacion:externo:'||p_dni||':'||public.f_private_compensacion_facturacion_auditoria_codigo(p_codigo_externo),0));
      IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
        AND e.datos->>'cliente_documento'=p_dni
        AND public.f_private_compensacion_facturacion_auditoria_codigo(e.datos->>'codigo_externo')=public.f_private_compensacion_facturacion_auditoria_codigo(p_codigo_externo)
        AND e.estado_evento NOT IN('RECHAZADO','ANULADO')) THEN RAISE EXCEPTION 'Comprobante ya reportado'; END IF;
      IF p_id_operacion IS NOT NULL THEN RAISE EXCEPTION 'Reporta la operacion extra antes de ingresarla al sistema'; END IF;
      IF EXISTS(SELECT 1 FROM public.tb_operacion_proceso o
        WHERE btrim(o.dni_cliente)=p_dni
          AND public.f_private_compensacion_facturacion_auditoria_codigo(o.codigo_operacion_deposito_cliente)=public.f_private_compensacion_facturacion_auditoria_codigo(p_codigo_externo)
          AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id)->>'es_final')::boolean,false)
          AND upper(btrim(o.nombre_estado)) IN('PENDIENTE','PAGADO')
          AND upper(btrim(coalesce(o.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
          AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=o.id)) THEN
        RAISE EXCEPTION 'El comprobante ya tiene una operacion real registrada; no es operacion extra';
      END IF;
    END IF;
    INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,
      fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,criterios_validacion_snapshot,
      estado_evento,id_usuario_registra,fecha_registro)
    VALUES(tipo.id,col,asig.id_sucursal,instante,mes,'MANUAL',clave,tipo.nombre,btrim(p_descripcion),datos_reporte,
      jsonb_build_array(jsonb_build_object('evidencia',btrim(p_evidencia),'codigo_externo',btrim(p_codigo_externo),'fecha',instante)),
      snap,'PENDIENTE',actor,instante) RETURNING * INTO ev;
    INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,id_usuario_revisor)
      VALUES(ev.id,1,'FACTURACION_REGISTRO','ENVIADO',actor);
  ELSE
    ev:=public.f_private_compensacion_facturacion_auditoria_bloquear(p_id);
    IF NOT (ctx->>'es_admin')::boolean AND (ev.id_usuario_registra<>actor OR ev.id_colaborador_beneficiario IS DISTINCT FROM col) THEN
      RAISE EXCEPTION 'Solo puedes editar tus reportes';
    END IF;
    IF ev.id_tipo_evento<>tipo.id OR ev.datos->>'cliente_documento' IS DISTINCT FROM p_dni
      OR ev.datos->>'codigo_externo' IS DISTINCT FROM btrim(p_codigo_externo)
      OR ev.evidencia->0->>'evidencia' IS DISTINCT FROM btrim(p_evidencia)
      OR ev.datos->>'error' IS DISTINCT FROM p_error THEN RAISE EXCEPTION 'La identidad y evidencia inicial son inmutables'; END IF;
    IF (ctx->>'es_admin')::boolean AND ev.descripcion IS DISTINCT FROM btrim(p_descripcion) THEN
      RAISE EXCEPTION 'Administracion vincula y revisa; no reescribe la declaracion';
    END IF;
    UPDATE public.tb_compensacion_evento SET descripcion=btrim(p_descripcion),fecha_actualizacion=now() WHERE id=ev.id;
  END IF;
  IF p_id_operacion IS NOT NULL THEN
    -- Bloquear operacion y raiz antes de releer su estado real.
    PERFORM id FROM public.tb_operacion_proceso WHERE id=p_id_operacion OR id=(SELECT id_operacion_padre FROM public.tb_operacion_proceso WHERE id=p_id_operacion) ORDER BY id FOR UPDATE;
    op:=public.f_private_compensacion_facturacion_auditoria_operacion(p_id_operacion,p_dni);
    IF op IS NULL THEN RAISE EXCEPTION 'Operacion inexistente, intermedia o de otro cliente'; END IF;
    IF p_tipo='OPERACION_EXTRA' AND (op->>'fecha_registro')::timestamptz<ev.fecha_registro THEN
      RAISE EXCEPTION 'La operacion extra debe registrarse despues del reporte';
    END IF;
    IF p_tipo='OPERACION_EXTRA' AND public.f_private_compensacion_facturacion_auditoria_codigo(op->>'codigo')
      IS DISTINCT FROM public.f_private_compensacion_facturacion_auditoria_codigo(ev.datos->>'codigo_externo') THEN
      RAISE EXCEPTION 'El codigo de la operacion debe coincidir con el comprobante externo';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('facturacion:operacion:'||p_tipo||':'||p_id_operacion,0));
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r JOIN public.tb_compensacion_evento e ON e.id=r.id_evento
      WHERE r.id_operacion=p_id_operacion AND e.id_tipo_evento=tipo.id AND e.id<>ev.id
      AND e.estado_evento NOT IN('RECHAZADO','ANULADO')) THEN RAISE EXCEPTION 'Operacion ya reportada para este concepto'; END IF;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND id_operacion IS NOT NULL AND id_operacion<>p_id_operacion) THEN
      RAISE EXCEPTION 'La operacion vinculada no se puede sustituir';
    END IF;
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_cliente,id_operacion,datos_snapshot,id_usuario)
      VALUES(ev.id,'OPERACION',(op->>'id_cliente')::bigint,p_id_operacion,op,actor) ON CONFLICT DO NOTHING;
    UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('operacion',op,
      'momento_reporte',CASE WHEN p_tipo='OPERACION_EXTRA' THEN 'ANTES_REGISTRO' WHEN (op->>'pagada')::boolean THEN 'DESPUES_PAGO' ELSE 'ANTES_PAGO' END),
      fecha_actualizacion=now() WHERE id=ev.id AND NOT (datos ? 'operacion');
  END IF;
  RETURN (SELECT to_jsonb(e) FROM public.tb_compensacion_evento e WHERE e.id=ev.id);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_facturacion_auditoria(
  p_desde date,p_hasta date,p_estado varchar DEFAULT NULL,p_dni varchar DEFAULT NULL,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE ctx jsonb; resultado jsonb;
BEGIN
  ctx:=public.f_private_compensacion_facturacion_auditoria_contexto('CONSULTAR');
  IF p_desde IS NULL OR p_hasta IS NULL OR p_hasta<p_desde OR p_hasta-p_desde>366 THEN RAISE EXCEPTION 'Rango de fechas invalido (maximo 366 dias)'; END IF;
  IF p_dni IS NOT NULL AND p_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'DNI invalido'; END IF;
  IF p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100)
    OR (p_estado IS NOT NULL AND p_estado NOT IN('PENDIENTE','APROBADO','RECHAZADO','LIQUIDADO')) THEN
    RAISE EXCEPTION 'Estado o paginacion invalida'; END IF;
  WITH base AS (
    SELECT e.*,t.codigo tipo,c.nombre_completo beneficiario,
      coalesce(e.datos->'operacion'->>'cliente','Sin operacion vinculada') cliente,
      (SELECT jsonb_agg(to_jsonb(r) ORDER BY r.numero_paso) FROM public.tb_compensacion_evento_revision r WHERE r.id_evento=e.id) revisiones
    FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
    JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario
    WHERE e.datos->>'flujo'='FACTURACION_AUDITORIA_V1' AND t.categoria='AUDITORIA_PAGO'
      AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA')
      AND ((ctx->>'es_admin')::boolean OR (e.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint AND e.id_usuario_registra=(ctx->>'id_usuario')::bigint))
      AND e.fecha_evento>=(p_desde::timestamp AT TIME ZONE 'America/Lima') AND e.fecha_evento<((p_hasta+1)::timestamp AT TIME ZONE 'America/Lima')
      AND (p_estado IS NULL OR e.estado_evento=p_estado) AND (p_dni IS NULL OR e.datos->>'cliente_documento'=p_dni)
  ), pag AS (SELECT base.*,
      public.f_private_compensacion_facturacion_auditoria_operacion(
        (datos->'operacion'->>'id')::bigint,datos->>'cliente_documento') operacion_actual FROM base ORDER BY fecha_evento DESC,id DESC
    LIMIT least(greatest(coalesce(p_tamano,20),1),100) OFFSET (greatest(coalesce(p_pagina,1),1)-1)*least(greatest(coalesce(p_tamano,20),1),100))
  SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(to_jsonb(pag) ORDER BY fecha_evento DESC,id DESC) FROM pag),'[]'::jsonb),
    'total',(SELECT count(*) FROM base),'pendientes',(SELECT count(*) FROM base WHERE estado_evento='PENDIENTE'),
    'aprobado',(SELECT coalesce(sum(importe_aprobado),0) FROM base WHERE estado_evento IN('APROBADO','LIQUIDADO'))) INTO resultado;
  RETURN resultado;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_facturacion_auditoria_resolver(p_id bigint,p_decision varchar,p_comentario text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  regla public.tb_compensacion_regla%ROWTYPE; op jsonb; idop bigint; importe numeric; paso integer;
BEGIN
  ctx:=public.f_private_compensacion_facturacion_auditoria_contexto(CASE WHEN p_decision='APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END);
  IF NOT (ctx->>'es_admin')::boolean THEN RAISE EXCEPTION 'Solo administracion revisa estos reportes'; END IF;
  IF p_decision IS NULL OR p_decision NOT IN('APROBADO','RECHAZADO') OR nullif(btrim(p_comentario),'') IS NULL THEN
    RAISE EXCEPTION 'Decision y justificacion son obligatorias';
  END IF;
  ev:=public.f_private_compensacion_facturacion_auditoria_bloquear(p_id);
  IF ev.id_usuario_registra=(ctx->>'id_usuario')::bigint OR ev.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint THEN
    RAISE EXCEPTION 'La revision debe ser independiente del reportante y beneficiario';
  END IF;
  SELECT * INTO tipo FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento;
  IF p_decision='APROBADO' THEN
    SELECT id_operacion INTO idop FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='OPERACION';
    IF idop IS NULL THEN RAISE EXCEPTION 'Vincula una operacion real antes de aprobar'; END IF;
    PERFORM id FROM public.tb_operacion_proceso WHERE id=idop OR id=(SELECT id_operacion_padre FROM public.tb_operacion_proceso WHERE id=idop) ORDER BY id FOR UPDATE;
    op:=public.f_private_compensacion_facturacion_auditoria_operacion(idop,ev.datos->>'cliente_documento');
    IF op IS NULL OR (tipo.codigo='OPERACION_EXTRA' AND (op->>'fecha_registro')::timestamptz<ev.fecha_registro) THEN
      RAISE EXCEPTION 'La operacion ya no acredita el reporte';
    END IF;
    IF tipo.codigo='OPERACION_EXTRA' AND public.f_private_compensacion_facturacion_auditoria_codigo(op->>'codigo')
      IS DISTINCT FROM public.f_private_compensacion_facturacion_auditoria_codigo(ev.datos->>'codigo_externo') THEN
      RAISE EXCEPTION 'El codigo de la operacion debe coincidir con el comprobante externo';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('facturacion:operacion:'||tipo.codigo||':'||idop,0));
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r JOIN public.tb_compensacion_evento e ON e.id=r.id_evento
      WHERE r.id_operacion=idop AND e.id_tipo_evento=tipo.id AND e.id<>ev.id AND e.estado_evento IN('APROBADO','LIQUIDADO')) THEN
      RAISE EXCEPTION 'Operacion ya remunerada por este concepto';
    END IF;
    IF tipo.codigo='OPERACION_EXTRA' AND EXISTS(SELECT 1 FROM public.tb_operacion_proceso previa
      WHERE btrim(previa.dni_cliente)=ev.datos->>'cliente_documento' AND previa.id<>idop
        AND previa.fecha_registro<ev.fecha_registro
        AND public.f_private_compensacion_facturacion_auditoria_codigo(previa.codigo_operacion_deposito_cliente)
          =public.f_private_compensacion_facturacion_auditoria_codigo(ev.datos->>'codigo_externo')
        AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(previa.id)->>'es_final')::boolean,false)
        AND upper(btrim(previa.nombre_estado)) IN('PENDIENTE','PAGADO')
        AND upper(btrim(coalesce(previa.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=previa.id)) THEN
      RAISE EXCEPTION 'El comprobante ya tenia una operacion antes del reporte; requiere regularizacion'; END IF;
    IF ev.criterios_validacion_snapshot->>'politica_tarifa' IS DISTINCT FROM 'REGISTRO_V1'
      OR (ev.criterios_validacion_snapshot->>'id_tipo_evento_registro')::bigint IS DISTINCT FROM tipo.id
      OR (ev.criterios_validacion_snapshot->>'id_beneficiario_registro')::bigint IS DISTINCT FROM ev.id_colaborador_beneficiario THEN
      RAISE EXCEPTION 'Snapshot de tarifa invalido';
    END IF;
    SELECT * INTO regla FROM jsonb_populate_record(NULL::public.tb_compensacion_regla,ev.criterios_validacion_snapshot->'regla_registro');
    IF regla.id IS NULL OR regla.id_concepto IS DISTINCT FROM tipo.id_concepto OR regla.tipo_calculo NOT IN('FIJO','POR_UNIDAD')
      OR regla.monto IS NULL OR regla.monto<0 OR (regla.valor_minimo IS NOT NULL AND regla.valor_minimo>1)
      OR (regla.valor_maximo IS NOT NULL AND regla.valor_maximo<1) THEN RAISE EXCEPTION 'Regla congelada incompatible'; END IF;
    importe:=round(least(regla.monto,coalesce(regla.tope_importe,regla.monto)),2);
  END IF;
  UPDATE public.tb_compensacion_evento SET estado_evento=p_decision,
    id_regla_aplicada=CASE WHEN p_decision='APROBADO' THEN regla.id END,
    base_calculo=CASE WHEN p_decision='APROBADO' THEN 0 END,cantidad=CASE WHEN p_decision='APROBADO' THEN 1 END,
    tarifa_aplicada=CASE WHEN p_decision='APROBADO' THEN regla.monto END,importe_aprobado=importe,
    fecha_actualizacion=now() WHERE id=ev.id;
  SELECT coalesce(max(numero_paso),0)+1 INTO paso FROM public.tb_compensacion_evento_revision WHERE id_evento=ev.id;
  INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
    VALUES(ev.id,paso,'ADMIN_FACTURACION',p_decision,btrim(p_comentario),(ctx->>'id_usuario')::bigint,
      jsonb_build_object('operacion_verificada',op,'importe_aprobado',importe,'pago_ejecutado',false));
  RETURN (SELECT to_jsonb(e) FROM public.tb_compensacion_evento e WHERE e.id=ev.id);
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_facturacion_concepto_operativo(text) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_facturacion_concepto_operativo','f_private_compensacion_facturacion_auditoria_operacion','f_get_tb_compensacion_incidencia_catalogo','f_post_tb_compensacion_incidencia','f_post_compensacion_facturacion_auditoria_guardar','f_get_compensacion_facturacion_auditoria','f_post_compensacion_facturacion_auditoria_resolver')
ORDER BY n.nspname,p.proname;
