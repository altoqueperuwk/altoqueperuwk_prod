CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_ruta_permitida(p_ruta text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(p_ruta NOT LIKE '/compensaciones/%' OR p_ruta = ANY(ARRAY[
    '/compensaciones/resumen','/compensaciones/colaboradores','/compensaciones/asistencia',
    '/compensaciones/calificaciones','/compensaciones/otros-bonos/bono_puntualidad',
    '/compensaciones/llamadas',
    '/compensaciones/referidos','/compensaciones/tarjetas-erroneas','/compensaciones/atenciones',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/otros-bonos/propuesta_innovacion',
    '/compensaciones/otros-bonos/tiktok_live',
    '/compensaciones/liquidaciones'
  ]::text[]), false);
$function$

CREATE OR REPLACE FUNCTION public.f_private_compensacion_contexto(p_recurso character varying, p_accion character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_actor public.tb_usuario%ROWTYPE;
  v_id_colaborador bigint;
  v_es_super_admin boolean := false;
  v_permitido boolean := false;
  v_ruta text;
  v_jefe boolean;
  v_capacidades jsonb;
  v_es_evidencia boolean;
  v_recurso character varying := UPPER(TRIM(COALESCE(p_recurso, '')));
  v_accion character varying := UPPER(TRIM(COALESCE(p_accion, '')));
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Se requiere una sesion autenticada';
  END IF;

  SELECT u.*
  INTO v_actor
  FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id = u.id_estado
  WHERE u.auth_user_id = auth.uid()
    AND UPPER(e.nombre) = 'ACTIVO'
  LIMIT 1;

  IF v_actor.id IS NULL THEN
    RAISE EXCEPTION 'El usuario autenticado no tiene un perfil operativo activo';
  END IF;

  SELECT c.id
  INTO v_id_colaborador
  FROM public.tb_compensacion_colaborador c
  JOIN public.tb_estado e ON e.id = c.id_estado
  WHERE c.id_usuario = v_actor.id
    AND UPPER(e.nombre) = 'ACTIVO'
  LIMIT 1;

  -- Mantener la misma semantica administrativa del sistema actual:
  -- el rol Administrador (id_rol = 1) tambien tiene alcance global aunque
  -- su flag_super_admin no haya sido marcado de forma individual.
  v_es_super_admin := COALESCE(v_actor.flag_super_admin, false)
    OR v_actor.id_rol = 1;
  v_es_evidencia := v_recurso IN ('EVIDENCIAS','CATALOGO_EVIDENCIAS','LLAMADAS','REFERIDOS','CALIFICACIONES','TARJETAS')
    OR (v_recurso LIKE 'BONO:%' AND EXISTS (
      SELECT 1 FROM public.tb_compensacion_evento_tipo t
      JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE t.categoria='OTRO' AND t.codigo=substring(v_recurso FROM 6) AND t.codigo<>'META_AREA'));
  IF (v_recurso NOT IN('RESUMEN','COLABORADORES','ASISTENCIA','INCIDENCIAS','LIQUIDACIONES','CIERRES','CONFIGURACION','REPORTES') AND NOT v_es_evidencia)
    OR v_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR','REVISAR','APROBAR','PAGAR','CERRAR','CONFIGURAR') THEN
    RAISE EXCEPTION 'Recurso o acción de compensaciones inválido';
  END IF;
  IF NOT v_es_super_admin AND v_actor.id_rol=3 AND v_actor.id_sucursal IS NULL THEN
    RAISE EXCEPTION 'El jefe de sede debe tener una sede asignada';
  END IF;

  IF v_es_super_admin THEN
    RETURN jsonb_build_object(
      'id_usuario', v_actor.id,
      'id_sucursal_usuario', v_actor.id_sucursal,
      'id_colaborador', v_id_colaborador,
      'es_super_admin', true,
      'recurso', v_recurso,
      'accion', v_accion,
      'alcance', 'GLOBAL',
      'id_sucursal_alcance', NULL,
      'puede_consultar',true,'puede_registrar',true,'puede_editar',true,
      'puede_revisar',true,'puede_aprobar',true,'puede_pagar',true,'puede_cerrar',true,'puede_configurar',true
    );
  END IF;

  v_ruta := CASE v_recurso
    WHEN 'RESUMEN' THEN '/compensaciones/resumen'
    WHEN 'COLABORADORES' THEN '/compensaciones/colaboradores'
    WHEN 'ASISTENCIA' THEN '/compensaciones/asistencia'
    WHEN 'EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'CATALOGO_EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'LLAMADAS' THEN '/compensaciones/llamadas'
    WHEN 'REFERIDOS' THEN '/compensaciones/referidos'
    WHEN 'CALIFICACIONES' THEN '/compensaciones/calificaciones'
    WHEN 'TARJETAS' THEN '/compensaciones/tarjetas-erroneas'
    WHEN 'INCIDENCIAS' THEN '/compensaciones/incidencias'
    WHEN 'LIQUIDACIONES' THEN '/compensaciones/liquidaciones'
    WHEN 'CIERRES' THEN '/compensaciones/cierres'
    WHEN 'CONFIGURACION' THEN '/compensaciones/configuracion'
    WHEN 'REPORTES' THEN '/compensaciones/reportes'
    ELSE CASE WHEN v_recurso LIKE 'BONO:%' THEN '/compensaciones/otros-bonos/'||lower(substring(v_recurso FROM 6)) END END;
  IF v_ruta IS NULL THEN RAISE EXCEPTION 'Recurso de compensaciones inválido: %',v_recurso; END IF;
  -- El catálogo es una dependencia de las capturas específicas, no una entrada
  -- a Todos los Registros. Resolverlo desde una ruta vigente realmente asignada.
  IF v_actor.id_rol=4 AND v_recurso='CATALOGO_EVIDENCIAS' AND v_accion='CONSULTAR' THEN
    SELECT pm.ruta INTO v_ruta FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_actor.id AND public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text)
      AND (pm.ruta IN('/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/calificaciones','/compensaciones/tarjetas-erroneas')
        OR pm.ruta LIKE '/compensaciones/otros-bonos/%')
    ORDER BY pm.id LIMIT 1;
    IF v_ruta IS NULL THEN RAISE EXCEPTION 'No tiene acceso a los catalogos de capturas ATC'; END IF;
  END IF;
  IF v_actor.id_rol=4 AND NOT public.f_private_compensacion_atc_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La ruta de Compensaciones no corresponde al perfil Atencion al Cliente';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_actor.id AND (pm.ruta=v_ruta OR (
      v_recurso='CATALOGO_EVIDENCIAS' AND (
        pm.ruta IN('/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/calificaciones','/compensaciones/tarjetas-erroneas')
        OR pm.ruta LIKE '/compensaciones/otros-bonos/%')))
  ) THEN RAISE EXCEPTION 'No tiene acceso a la opción de Sistema: %',v_ruta; END IF;

  -- Sistema controla la entrada al módulo; el perfil controla acciones y alcance.
  -- No se requiere una segunda fila en tb_compensacion_acceso.
  v_jefe := coalesce(v_actor.id_rol=3,false);
  v_capacidades := jsonb_build_object(
    'puede_consultar',true,
    'puede_registrar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS') OR (v_jefe AND v_recurso='COLABORADORES'),
    'puede_editar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS') OR (v_jefe AND v_recurso='COLABORADORES'),
    'puede_revisar',v_jefe AND (v_es_evidencia OR v_recurso='INCIDENCIAS'),
    'puede_aprobar',v_jefe AND (v_es_evidencia OR v_recurso='INCIDENCIAS'),
    'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  IF v_actor.id_rol=4 THEN
    -- Consulta no equivale a registro: premios automaticos, calificaciones y bandeja conjunta son solo lectura.
    v_capacidades := v_capacidades || jsonb_build_object(
      'puede_registrar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_editar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false
    );
  END IF;
  v_permitido := coalesce((v_capacidades->>('puede_'||lower(v_accion)))::boolean,false);

  IF NOT COALESCE(v_permitido, false) THEN
    RAISE EXCEPTION
      'No tiene permiso para la accion % en el recurso %',
      v_accion,
      v_recurso;
  END IF;

  RETURN jsonb_build_object(
    'id_usuario', v_actor.id,
    'id_sucursal_usuario', v_actor.id_sucursal,
    'id_colaborador', v_id_colaborador,
    'es_super_admin', false,
    'recurso', v_recurso,
    'accion', v_accion,
    'alcance', CASE WHEN v_jefe THEN 'SEDE' ELSE 'PROPIO' END,
    'id_sucursal_alcance', CASE WHEN v_jefe THEN v_actor.id_sucursal END
  ) || v_capacidades;
END;
$function$

CREATE OR REPLACE FUNCTION public.f_get_compensacion_atc_descuentos(p_codigo text, p_mes date, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; items jsonb; total bigint;
BEGIN
  ctx:=public.f_private_compensacion_contexto('LIQUIDACIONES','CONSULTAR');
  IF ctx->>'alcance'<>'PROPIO' OR NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=4)
    THEN RAISE EXCEPTION 'Consulta exclusiva del perfil personal ATC'; END IF;
  IF p_codigo IS NULL OR p_codigo NOT IN('ATC_ERROR_DATOS','ATC_ABANDONO_CHAT','ATC_MAL_FLUJO','ATC_PROCESO_AIRE','ATC_ERROR_REGISTRO','ATC_UNIFORME','ATC_INDISCIPLINA')
    THEN RAISE EXCEPTION 'Concepto de descuento no permitido'; END IF;
  IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100)
    THEN RAISE EXCEPTION 'Periodo o paginacion invalida'; END IF;
  SELECT count(*) INTO total FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
    WHERE ev.id_colaborador_responsable=(ctx->>'id_colaborador')::bigint AND pt.codigo=p_codigo
      AND ev.estado_evento<>'BORRADOR'
      AND ev.fecha_evento>=date_trunc('month',p_mes)::timestamp AT TIME ZONE 'America/Lima'
      AND ev.fecha_evento<(date_trunc('month',p_mes)+interval '1 month')::timestamp AT TIME ZONE 'America/Lima';
  SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.fecha DESC,q.id DESC),'[]'::jsonb) INTO items FROM (
    SELECT ev.id,ev.fecha_evento fecha,ev.descripcion motivo,ev.estado_evento estado,
      CASE WHEN ev.estado_evento IN('APROBADO','LIQUIDADO') THEN ev.importe_aprobado END importe
    FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
    WHERE ev.id_colaborador_responsable=(ctx->>'id_colaborador')::bigint AND pt.codigo=p_codigo
      AND ev.estado_evento<>'BORRADOR'
      AND ev.fecha_evento>=date_trunc('month',p_mes)::timestamp AT TIME ZONE 'America/Lima'
      AND ev.fecha_evento<(date_trunc('month',p_mes)+interval '1 month')::timestamp AT TIME ZONE 'America/Lima'
    ORDER BY ev.fecha_evento DESC,ev.id DESC LIMIT p_tamano OFFSET ((p_pagina::bigint-1)*p_tamano)
  ) q;
  RETURN jsonb_build_object('items',items,'total',total);
END;
$function$

CREATE OR REPLACE FUNCTION public.f_private_compensacion_mis_bonos_datos(p_mes date, p_vista text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; col bigint; usuario bigint; mes date; periodo bigint; liquidacion bigint;
 lineas jsonb:='[]'; registros jsonb; simulacion jsonb:='{}';
BEGIN
 ctx:=public.f_private_compensacion_contexto('LIQUIDACIONES','CONSULTAR');
 col:=nullif(ctx->>'id_colaborador','')::bigint;usuario:=nullif(ctx->>'id_usuario','')::bigint;
 IF ctx->>'alcance' IS DISTINCT FROM 'PROPIO' OR col IS NULL OR NOT EXISTS(
   SELECT 1 FROM public.tb_usuario u JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
   WHERE u.id=usuario AND u.id_rol=4 AND c.id=col)
 THEN RAISE EXCEPTION 'Consulta exclusiva del perfil personal ATC'; END IF;
 IF p_mes IS NULL OR p_vista IS NULL OR p_vista NOT IN('SEGUIMIENTO','LIQUIDADO') THEN RAISE EXCEPTION 'Periodo o vista invalida'; END IF;
 mes:=date_trunc('month',p_mes)::date;
 SELECT id INTO periodo FROM public.tb_compensacion_periodo WHERE tb_compensacion_periodo.periodo=mes;
 SELECT id INTO liquidacion FROM public.tb_compensacion_liquidacion l WHERE l.id_periodo=periodo AND l.id_colaborador=col
   AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA');
 IF p_vista='SEGUIMIENTO' AND periodo IS NOT NULL THEN
   simulacion:=public.f_private_compensacion_liquidacion_simular(periodo,col);
   lineas:=coalesce(simulacion->'detalles','[]');
 ELSIF p_vista='LIQUIDADO' AND liquidacion IS NOT NULL THEN
   SELECT coalesce(jsonb_agg(jsonb_build_object('concepto_codigo',d.concepto_codigo_snapshot,
     'concepto_nombre',d.concepto_nombre_snapshot,'categoria',d.categoria_snapshot,'naturaleza',d.naturaleza_snapshot,
     'clave_origen',d.clave_origen,'id_evento',d.id_evento,'id_operacion',d.id_operacion,
     'tipo_origen',d.tipo_origen,'cantidad',d.cantidad,'importe',d.importe,
     'datos_origen',d.datos_origen_snapshot,'fecha',l.fecha_aprobacion,'estado',l.estado_liquidacion)),'[]')
   INTO lineas FROM public.tb_compensacion_liquidacion_detalle d
   JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion WHERE d.id_liquidacion=liquidacion;
 END IF;
 WITH confirmadas AS (
   SELECT ca.codigo, j->>'clave_origen' clave,
     coalesce(j->'datos_origen'->>'fecha_atribucion',j->'datos_origen'->>'fecha_efectiva',j->'datos_origen'->>'fecha_evento',ev.fecha_evento::text,j->>'fecha',mes::text) fecha,
     coalesce(nullif(ev.titulo,''),j->>'concepto_nombre',ca.concepto) descripcion,
     coalesce(j->>'estado','PROVISIONAL') estado,coalesce((j->>'cantidad')::numeric,1) cantidad,
     (j->>'importe')::numeric importe,false pendiente,j->>'tipo_origen' origen,
     coalesce(j->'datos_origen'->>'dni_cliente',j->'datos_origen'->>'documento') documento,
     coalesce(j->'datos_origen'->>'nombre_cliente',j->'datos_origen'->>'nombre') cliente,
     coalesce(j->'datos_origen'->>'codigo_operacion',j->'datos_origen'->>'codigo',j->>'id_operacion') operacion
   FROM jsonb_array_elements(lineas) j
   LEFT JOIN public.tb_compensacion_evento ev ON ev.id=nullif(j->>'id_evento','')::bigint
   LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=coalesce(nullif(j->'datos_origen'->>'id_penalidad_tipo','')::bigint,ev.id_penalidad_tipo)
   JOIN public.f_private_compensacion_mis_bonos_catalogo() ca ON
     CASE WHEN j->>'naturaleza'='DESCUENTO' AND pt.codigo IS NOT NULL THEN pt.codigo ELSE j->>'concepto_codigo' END=ANY(ca.fuentes)
   WHERE j->>'categoria'<>'SUELDO'
 ), pendientes_evento AS (
   SELECT ca.codigo,'EVENTO_PENDIENTE:'||ev.id clave,ev.fecha_evento::text fecha,
     coalesce(nullif(ev.titulo,''),ca.concepto) descripcion,ev.estado_evento::text estado,
     0::numeric cantidad,NULL::numeric importe,true pendiente,'EVENTO'::text origen,
     NULL::text documento,NULL::text cliente,NULL::text operacion
   FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
   LEFT JOIN public.tb_compensacion_concepto co ON co.id=te.id_concepto
   LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
   JOIN public.f_private_compensacion_mis_bonos_catalogo() ca ON
     (CASE WHEN pt.codigo IS NOT NULL AND ev.id_colaborador_responsable=col THEN pt.codigo ELSE co.codigo END)=ANY(ca.fuentes)
   WHERE p_vista='SEGUIMIENTO' AND ev.estado_evento='PENDIENTE'
     AND CASE WHEN pt.codigo IS NOT NULL THEN ev.id_colaborador_responsable=col ELSE ev.id_colaborador_beneficiario=col END
     AND coalesce(ev.periodo_imputacion,date_trunc('month',ev.fecha_evento AT TIME ZONE 'America/Lima')::date)=mes
     AND ev.datos->>'flujo' IS DISTINCT FROM 'TIKTOK_CLIENTE_NUEVO_7_DIAS'
 ), pendientes_tiktok AS (
   SELECT 'COMISION_TIKTOK_LIVE'::text codigo,'TIKTOK_PENDIENTE:'||(t->>'id') clave,t->>'fecha_registro' fecha,
     'Registro de cliente TikTok Live'::text descripcion,t->>'estado' estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'CLIENTE'::text origen,t->>'documento' documento,t->>'nombre' cliente,t->>'id_operacion' operacion
   FROM public.f_private_compensacion_tiktok_clientes(col) t WHERE p_vista='SEGUIMIENTO'
     AND t->>'estado' IN('ESPERANDO_OPERACION','OPERACION_PENDIENTE')
     AND date_trunc('month',(t->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date=mes
 ), pendientes_cliente AS (
   SELECT 'COMISION_REGISTRO_EFECTIVIZACION'::text codigo,'CLIENTE_PENDIENTE:'||c.id clave,c.fecha_registro::text fecha,
     'Registro de cliente nuevo'::text descripcion,'ESPERANDO_OPERACION'::text estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'CLIENTE'::text origen,c.numero_documento::text documento,c.nombre::text cliente,NULL::text operacion
   FROM public.tb_cliente c WHERE p_vista='SEGUIMIENTO' AND c.id_usuario=usuario
     AND date_trunc('month',c.fecha_registro AT TIME ZONE 'America/Lima')::date=mes AND now()<=c.fecha_registro+interval '168 hours'
     AND NOT EXISTS(
       -- Acotar por cliente antes de resolver el estado financiero. Sin esta
       -- barrera el plan puede evaluar el helper para operaciones de toda la tabla.
       WITH candidatas AS MATERIALIZED (
         SELECT op.id FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
           AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
       ), estados AS MATERIALIZED (
         SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id) estado FROM candidatas op
       )
       SELECT 1 FROM estados WHERE (estado->>'pagada')::boolean
         AND (estado->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours')
 ), todas AS(SELECT * FROM confirmadas UNION ALL SELECT * FROM pendientes_evento UNION ALL SELECT * FROM pendientes_tiktok UNION ALL SELECT * FROM pendientes_cliente)
 SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY codigo,clave),'[]') INTO registros FROM todas t;
 RETURN jsonb_build_object('registros',registros,'periodo',mes,'vista',p_vista,'periodo_disponible',periodo IS NOT NULL,
   'liquidacion_disponible',liquidacion IS NOT NULL,'advertencias',coalesce(simulacion->'bloqueos','[]'));
END;
$function$
