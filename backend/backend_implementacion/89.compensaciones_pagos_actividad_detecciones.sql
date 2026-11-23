-- Pagos bloque 2. Aplicar despues de SQL88. Sin DDL, permisos asignados ni tarifas nuevas.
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
  v_alias_atc boolean := false;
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
  v_es_evidencia := v_recurso IN ('EVIDENCIAS','CATALOGO_EVIDENCIAS','LLAMADAS','REFERIDOS','CALIFICACIONES','TARJETAS','AUDITORIA')
    OR (v_recurso LIKE 'BONO:%' AND EXISTS (
      SELECT 1 FROM public.tb_compensacion_evento_tipo t
      JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE t.categoria='OTRO' AND t.codigo=substring(v_recurso FROM 6) AND t.codigo<>'META_AREA'));
  IF (v_recurso NOT IN('RESUMEN','MIS_BONOS','COLABORADORES','ASISTENCIA','INCIDENCIAS','LIQUIDACIONES','CIERRES','CONFIGURACION','REPORTES') AND NOT v_es_evidencia)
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

  IF v_actor.id_rol=2 THEN
    PERFORM public.f_private_compensacion_pagos_perfil(v_id_colaborador);
    IF v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA','CATALOGO_EVIDENCIAS','REFERIDOS','CALIFICACIONES','AUDITORIA',
      'BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:REPORTE_ABANDONO') OR
      v_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR') THEN
      RAISE EXCEPTION 'Pagos: captura y consulta propias, sin gestion administrativa';
    END IF;
  END IF;
  IF v_recurso='LIQUIDACIONES' THEN RAISE EXCEPTION 'Liquidaciones es exclusiva de administracion'; END IF;
  IF v_actor.id_rol=3 AND v_recurso IN('CIERRES','CONFIGURACION','REPORTES') THEN
    RAISE EXCEPTION 'La administracion de planillas, cierres y configuracion no corresponde a Jefatura';
  END IF;
  v_ruta := CASE v_recurso
    WHEN 'RESUMEN' THEN '/compensaciones/resumen'
    WHEN 'MIS_BONOS' THEN '/compensaciones/mis-bonos-descuentos'
    WHEN 'COLABORADORES' THEN '/compensaciones/colaboradores'
    WHEN 'ASISTENCIA' THEN '/compensaciones/asistencia'
    WHEN 'EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'CATALOGO_EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'LLAMADAS' THEN '/compensaciones/llamadas'
    WHEN 'REFERIDOS' THEN '/compensaciones/referidos'
    WHEN 'CALIFICACIONES' THEN '/compensaciones/calificaciones'
    WHEN 'TARJETAS' THEN '/compensaciones/tarjetas-erroneas'
    WHEN 'INCIDENCIAS' THEN '/compensaciones/incidencias'
    WHEN 'AUDITORIA' THEN '/compensaciones/auditoria-activa'
    WHEN 'LIQUIDACIONES' THEN '/compensaciones/liquidaciones'
    WHEN 'CIERRES' THEN '/compensaciones/cierres'
    WHEN 'CONFIGURACION' THEN '/compensaciones/configuracion'
    WHEN 'REPORTES' THEN '/compensaciones/reportes'
    ELSE CASE WHEN v_recurso LIKE 'BONO:%' THEN '/compensaciones/otros-bonos/'||lower(substring(v_recurso FROM 6)) END END;
  IF v_actor.id_rol=2 AND v_recurso='MIS_BONOS' THEN v_ruta:='/compensaciones/resumen'; END IF;
  IF v_ruta IS NULL THEN RAISE EXCEPTION 'Recurso de compensaciones inválido: %',v_recurso; END IF;
  -- Alias internos de lectura: la antigua asignacion nunca es autoridad.
  -- Colaboradores y EVIDENCIAS NO son aliases: siguen denegados a ATC.
  IF v_actor.id_rol=4 THEN
    IF v_id_colaborador IS NULL OR NOT EXISTS (
      SELECT 1 FROM public.tb_compensacion_colaborador c
      JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
      JOIN public.tb_estado ec ON ec.id=ca.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
      WHERE c.id=v_id_colaborador AND c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
        AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date)
        AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
    ) THEN RAISE EXCEPTION 'ATC requiere colaborador y asignacion vigentes'; END IF;
    v_alias_atc := v_recurso IN ('MIS_BONOS','BONO:BONO_PUNTUALIDAD',
      'BONO:LIDERAZGO_SUBORDINADO','BONO:COLABORADOR_MES_ATENCIONES');
    IF v_alias_atc THEN
      IF v_accion<>'CONSULTAR' THEN RAISE EXCEPTION 'Alias ATC exclusivo de lectura propia'; END IF;
      v_ruta := '/compensaciones/resumen';
    END IF;
    -- La URL legacy LIVE es alias; el recurso conserva captura/edicion propias
    -- con evidencia en Todos los Registros y permiso canonico para toda accion.
    -- ATC_LIVE_OPCION_80: conserva la ruta exacta BONO:TIKTOK_LIVE.
  END IF;
  IF v_actor.id_rol=3 AND NOT public.f_private_compensacion_jefatura_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La opcion no corresponde a las responsabilidades de Jefatura';
  END IF;
  IF v_actor.id_rol=5 AND NOT public.f_private_compensacion_facturacion_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La opcion no corresponde a las responsabilidades de Facturacion';
  END IF;
  -- El catálogo es una dependencia de las capturas específicas, no una entrada
  -- a Todos los Registros. Resolverlo desde una ruta vigente realmente asignada.
  IF v_actor.id_rol IN(2,4) AND v_recurso='CATALOGO_EVIDENCIAS' AND v_accion='CONSULTAR' THEN
    SELECT pm.ruta INTO v_ruta FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_actor.id AND CASE WHEN v_actor.id_rol=2 THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
        ELSE public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) END
      AND (pm.ruta IN('/compensaciones/auditoria-activa','/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/calificaciones','/compensaciones/tarjetas-erroneas')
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
    'puede_registrar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS'),
    'puede_editar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS'),
    'puede_revisar',v_jefe AND (v_es_evidencia OR v_recurso='INCIDENCIAS'),
    'puede_aprobar',v_jefe AND (v_es_evidencia OR v_recurso IN('INCIDENCIAS','ASISTENCIA')),
    'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  IF v_actor.id_rol=4 THEN
    -- Consulta no equivale a registro: premios automaticos, calificaciones y bandeja conjunta son solo lectura.
    v_capacidades := v_capacidades || jsonb_build_object(
      'puede_registrar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_editar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false
    );
  END IF;
  IF v_alias_atc THEN
    v_capacidades := jsonb_build_object('puede_consultar',true,'puede_registrar',false,
      'puede_editar',false,'puede_revisar',false,'puede_aprobar',false,
      'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  IF v_actor.id_rol=5 THEN
    v_capacidades:=v_capacidades||jsonb_build_object(
      'puede_registrar',v_recurso IN('ASISTENCIA','INCIDENCIAS','REFERIDOS','AUDITORIA','BONO:PROPUESTA_INNOVACION'),
      'puede_editar',v_recurso IN('ASISTENCIA','INCIDENCIAS','REFERIDOS','AUDITORIA','BONO:PROPUESTA_INNOVACION'),
      'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  IF v_actor.id_rol=2 THEN
    v_capacidades:=jsonb_build_object('puede_consultar',true,
      'puede_registrar',v_recurso IN('ASISTENCIA','REFERIDOS','AUDITORIA','BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:REPORTE_ABANDONO'),
      'puede_editar',v_recurso IN('REFERIDOS','BONO:PROPUESTA_INNOVACION'),'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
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
    'alcance', CASE WHEN v_jefe AND v_recurso<>'MIS_BONOS' THEN 'SEDE' ELSE 'PROPIO' END,
    'id_sucursal_alcance', CASE WHEN v_jefe AND v_recurso<>'MIS_BONOS' THEN v_actor.id_sucursal END
  ) || v_capacidades;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_ruta_permitida(p_ruta text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
 SELECT CASE WHEN p_ruta IS NULL THEN false
 WHEN p_ruta='/sistema' OR p_ruta LIKE '/sistema/%' THEN false
 WHEN p_ruta LIKE '/compensaciones/%' THEN split_part(split_part(rtrim(p_ruta,'/'), '?',1),'#',1)
 IN('/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/mis-bonos-descuentos','/compensaciones/atenciones','/compensaciones/referidos',
 '/compensaciones/calificaciones','/compensaciones/auditoria-activa','/compensaciones/otros-bonos/tiktok_live',
 '/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/reporte_abandono')
 ELSE true END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atencion_contexto()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE u public.tb_usuario%ROWTYPE; admin boolean;
BEGIN
  SELECT x.* INTO u FROM public.tb_usuario x JOIN public.tb_estado e ON e.id=x.id_estado
    WHERE x.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO';
  IF u.id IS NULL THEN RAISE EXCEPTION 'Sesion operativa requerida'; END IF;
  admin:=coalesce(u.flag_super_admin,false) OR coalesce(u.id_rol=1,false);
  IF NOT admin AND (u.id_rol NOT IN(2,3,4) OR NOT EXISTS (
    SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado ep ON ep.id=pu.id_estado JOIN public.tb_estado em ON em.id=pm.id_estado
    WHERE pu.id_usuario=u.id AND pm.ruta='/compensaciones/atenciones'
      AND upper(btrim(ep.nombre))='ACTIVO' AND upper(btrim(em.nombre))='ACTIVO'
  )) THEN RAISE EXCEPTION 'Sin acceso a Atenciones en Sistema'; END IF;
  IF NOT admin AND u.id_rol=3 AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
    JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE c.id_usuario=u.id AND a.id_sucursal=u.id_sucursal AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)) THEN
    RAISE EXCEPTION 'Jefatura requiere una asignacion laboral vigente en su sede'; END IF;
  IF NOT admin AND u.id_rol=2 THEN
    PERFORM public.f_private_compensacion_pagos_perfil((SELECT id FROM public.tb_compensacion_colaborador WHERE id_usuario=u.id));
  END IF;
  RETURN jsonb_build_object('id_usuario',u.id,'es_admin',admin,'puede_registrar',NOT admin AND u.id_rol IN(2,3,4));
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_cliente_nuevo_usuario()
 RETURNS bigint
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb;
BEGIN
  ctx:=public.f_private_compensacion_atencion_contexto();
  -- 44 valida sesion y permiso de Atenciones; aqui se limita el perfil de
  -- captura y se exige colaborador activo tambien para los consumidores 56/58.
  IF NOT coalesce((ctx->>'puede_registrar')::boolean,false) OR coalesce((ctx->>'es_admin')::boolean,false)
    OR NOT EXISTS (
      SELECT 1 FROM public.tb_usuario u
      JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
      JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
      WHERE u.id=(ctx->>'id_usuario')::bigint AND u.auth_user_id=auth.uid()
        AND NOT coalesce(u.flag_super_admin,false)
        AND (u.id_rol IN(2,4) OR (u.id_rol=3 AND EXISTS (
          SELECT 1 FROM public.tb_compensacion_asignacion a
          JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
          JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
          JOIN public.tb_estado ect ON ect.id=ca.id_estado AND upper(btrim(ect.nombre))='ACTIVO'
          WHERE a.id_colaborador=c.id
            AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
        )))
    ) THEN
    RAISE EXCEPTION 'Registro exclusivo de ATC o Jefe de Tienda con colaborador activo'; END IF;
  RETURN (ctx->>'id_usuario')::bigint;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_atc_innovacion_registrar(p_fecha date, p_titulo text, p_descripcion text, p_clave uuid, p_enviar boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; actor bigint; colaborador bigint; tipo bigint; clave text;
  evento public.tb_compensacion_evento%ROWTYPE; resultado jsonb; fecha timestamptz;
BEGIN
  ctx:=public.f_private_compensacion_contexto('BONO:PROPUESTA_INNOVACION','REGISTRAR');
  actor:=(ctx->>'id_usuario')::bigint; colaborador:=(ctx->>'id_colaborador')::bigint;
  IF colaborador IS NULL OR coalesce((ctx->>'es_super_admin')::boolean,false)
    OR NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol IN(2,3,4,5) AND auth_user_id=auth.uid()) THEN
    RAISE EXCEPTION 'Esta captura corresponde al colaborador ATC, Jefatura o Facturacion autenticado';
  END IF;
  IF p_clave IS NULL OR p_enviar IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro o la acción'; END IF;
  IF p_fecha IS NULL OR p_fecha>(now() AT TIME ZONE 'America/Lima')::date THEN
    RAISE EXCEPTION 'Ingresa una fecha válida, no futura'; END IF;
  IF coalesce(length(btrim(p_titulo)),0) NOT BETWEEN 1 AND 250
    OR coalesce(length(btrim(p_descripcion)),0) NOT BETWEEN 1 AND 2000 THEN
    RAISE EXCEPTION 'Título (hasta 250) y descripción (hasta 2000) son obligatorios'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=3)
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
      JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE a.id_colaborador=colaborador AND a.fecha_inicio<=p_fecha AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_fecha)) THEN
    RAISE EXCEPTION 'No tienes asignación de Jefatura para la fecha de la propuesta'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=5) AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='FACTURACION'
    JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
    WHERE a.id_colaborador=colaborador AND p_fecha BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
      AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN
    RAISE EXCEPTION 'Requiere cargo FACTURACION vigente en la fecha de la propuesta y al registrar'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=2) AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
    JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
    WHERE a.id_colaborador=colaborador AND ca.codigo IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS')
    AND p_fecha BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN
    RAISE EXCEPTION 'Requiere cargo de Pagos vigente en la fecha de la propuesta'; END IF;
  SELECT t.id INTO STRICT tipo FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE t.codigo='PROPUESTA_INNOVACION';
  clave:='INNOVACION_ATC:'||actor||':'||p_clave;
  PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
  SELECT * INTO evento FROM public.tb_compensacion_evento
    WHERE fuente='MANUAL' AND clave_origen=clave FOR UPDATE;
  IF FOUND THEN
    IF evento.id_usuario_registra IS DISTINCT FROM actor OR evento.id_colaborador_beneficiario IS DISTINCT FROM colaborador
      OR evento.id_tipo_evento IS DISTINCT FROM tipo OR evento.titulo IS DISTINCT FROM btrim(p_titulo)
      OR evento.descripcion IS DISTINCT FROM btrim(p_descripcion)
      OR (evento.fecha_evento AT TIME ZONE 'America/Lima')::date IS DISTINCT FROM p_fecha THEN
      RAISE EXCEPTION 'La clave de registro corresponde a otra propuesta'; END IF;
    IF evento.estado_evento NOT IN('BORRADOR','PENDIENTE') THEN
      RAISE EXCEPTION 'La propuesta ya fue resuelta; actualiza el listado'; END IF;
  ELSE
    fecha:=(p_fecha+(clock_timestamp() AT TIME ZONE 'America/Lima')::time) AT TIME ZONE 'America/Lima';
    resultado:=public.f_post_tb_compensacion_evento(
      p_id_tipo_evento=>tipo,p_fecha_evento=>fecha,p_id_colaborador_beneficiario=>colaborador,
      p_clave_origen=>clave::varchar,p_titulo=>btrim(p_titulo)::varchar,p_descripcion=>btrim(p_descripcion));
    SELECT * INTO STRICT evento FROM public.tb_compensacion_evento WHERE id=(resultado->>'id')::bigint;
  END IF;
  IF p_enviar AND evento.estado_evento='BORRADOR' THEN
    PERFORM public.f_post_tb_compensacion_evento_enviar(evento.id);
    SELECT * INTO STRICT evento FROM public.tb_compensacion_evento WHERE id=evento.id;
  END IF;
  RETURN jsonb_build_object('id',evento.id,'estado_evento',evento.estado_evento);
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_evento_contexto(p_id_tipo bigint, p_accion character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_tipo public.tb_compensacion_evento_tipo%ROWTYPE; v_recurso varchar;
BEGIN
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id=p_id_tipo;
  IF v_tipo.id IS NULL THEN RAISE EXCEPTION 'El tipo de evento no existe'; END IF;
  IF v_tipo.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA') AND p_accion<>'CONSULTAR' THEN
    RAISE EXCEPTION 'Los reportes de Facturacion se gestionan exclusivamente en su auditoria especializada';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false))
    AND v_tipo.codigo NOT IN('BONO_PUNTUALIDAD','PROPUESTA_INNOVACION','SEGURIDAD_TARJETA','META_SEDE_SAFETYPAY',
      'REGISTRO_PRESENCIAL','LIDERAZGO_SUBORDINADO','CALIFICACION_PRESENCIAL','REFERIDO','LLAMADA_CONTACTO','TIKTOK_LIVE','AUDITORIA_ACTIVA') THEN
    RAISE EXCEPTION 'El concepto no corresponde a las responsabilidades de Jefatura';
  END IF;
  IF v_tipo.codigo='LIDERAZGO_SUBORDINADO' AND p_accion<>'CONSULTAR' THEN
    RAISE EXCEPTION 'El bono de liderazgo es automatico; configura el equipo y consulta el mes anterior';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=5 AND NOT coalesce(u.flag_super_admin,false))
    AND v_tipo.codigo NOT IN('BONO_PUNTUALIDAD','PROPUESTA_INNOVACION','REFERIDO','DETECCION_ERROR_PAGO','OPERACION_EXTRA') THEN
    RAISE EXCEPTION 'El concepto no corresponde al perfil de Facturacion';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=2 AND NOT coalesce(u.flag_super_admin,false)) THEN
    IF v_tipo.codigo NOT IN('PROPUESTA_INNOVACION','REFERIDO','REGISTRO_PRESENCIAL','CALIFICACION_PRESENCIAL','TIKTOK_LIVE','REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') THEN
      RAISE EXCEPTION 'El concepto no corresponde al perfil de Pagos'; END IF;
    IF v_tipo.codigo IN('REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') AND p_accion<>'CONSULTAR' THEN
      RAISE EXCEPTION 'Las detecciones requieren la captura operativa especializada'; END IF;
  END IF;
  -- La bandeja conjunta permite abrir el detalle; sus permisos no habilitan escritura.
  IF p_accion='CONSULTAR' THEN
    BEGIN
      RETURN public.f_private_compensacion_contexto('EVIDENCIAS','CONSULTAR');
    EXCEPTION WHEN raise_exception THEN
      NULL;
    END;
  END IF;
  IF v_tipo.categoria='LLAMADA' THEN
    RETURN public.f_private_compensacion_llamada_contexto(p_accion::text);
  END IF;
  v_recurso:=CASE v_tipo.categoria
    WHEN 'LLAMADA' THEN 'LLAMADAS' WHEN 'REFERIDO' THEN 'REFERIDOS'
    WHEN 'CALIFICACION' THEN 'CALIFICACIONES' WHEN 'TARJETA_TERCERO' THEN 'TARJETAS'
    WHEN 'AUDITORIA_PAGO' THEN CASE WHEN v_tipo.codigo IN('AUDITORIA_ACTIVA','DETECCION_ERROR_PAGO','OPERACION_EXTRA','DETECCION_ERROR_MANUAL') THEN 'AUDITORIA' ELSE 'INCIDENCIAS' END
    WHEN 'OTRO' THEN 'BONO:'||v_tipo.codigo ELSE 'EVIDENCIAS' END;
  RETURN public.f_private_compensacion_contexto(v_recurso,p_accion);
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificacion_operaciones(p_id_evento bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; dni text; items jsonb; vinculadas jsonb;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id_evento,'CONSULTAR',false);
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento AND categoria='CALIFICACION')
    THEN RAISE EXCEPTION 'El registro no es una calificacion'; END IF;
  dni:=ev.datos->>'cliente_documento';
  IF dni IS NULL OR dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'La calificacion no tiene un DNI valido'; END IF;
  SELECT coalesce(jsonb_agg(r.datos_snapshot||jsonb_build_object('id',r.id_operacion,'vinculada',true) ORDER BY r.id),'[]')
    INTO vinculadas FROM public.tb_compensacion_evento_referencia r WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION';
  IF jsonb_array_length(vinculadas)>0 THEN items:=vinculadas;
  ELSE
    SELECT coalesce(jsonb_agg(d||jsonb_build_object('vinculada',false) ORDER BY (d->>'id')::bigint DESC),'[]') INTO items
    FROM public.tb_operacion_proceso o CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(o.id) d
    WHERE o.id_operacion_padre IS NULL AND btrim(o.dni_cliente)=dni AND d->>'dni'=dni AND d IS NOT NULL;
  END IF;
  RETURN jsonb_build_object('items',items,'dni',dni,'guardadas',jsonb_array_length(vinculadas)>0,
    'puede_guardar',ev.estado_evento IN('BORRADOR','PENDIENTE') AND
      NOT EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=ev.periodo_imputacion AND estado_periodo='CERRADO') AND
      (coalesce((ctx->>'es_super_admin')::boolean,false) OR EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint
        AND (id_rol IN(1,2,4) OR (id_rol=3 AND ev.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint)))),
    'pancake',(SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1));
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_clientes(p_colaborador bigint DEFAULT NULL::bigint)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
 SELECT DISTINCT ON(c.id,ev.id_colaborador_beneficiario) jsonb_build_object(
   'id',c.id,'id_evento',ev.id,'id_colaborador',ev.id_colaborador_beneficiario,'id_usuario',c.id_usuario,
   'id_sucursal',ev.id_sucursal_origen,'nombre',c.nombre,'documento',c.numero_documento,
   'tipo_documento',c.tipo_documento,'celular',c.celular,'id_comunidad',c.id_comunidad,
   'fecha_registro',c.fecha_registro,'vence',c.fecha_registro+interval '168 hours',
   'estado',CASE WHEN pagada.id IS NOT NULL AND regla.id IS NULL THEN 'EN_REVISION'
     WHEN pagada.id IS NOT NULL THEN 'BONO_HABILITADO'
     WHEN EXISTS(SELECT 1 FROM public.tb_operacion_proceso x
       WHERE x.id_cliente=c.id AND x.fecha_pagado IS NULL AND upper(btrim(x.nombre_estado))='PAGADO'
         AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(x.id)->>'es_final')::boolean) THEN 'EN_REVISION'
     WHEN now()>c.fecha_registro+interval '168 hours' THEN 'BLOQUEADO'
     WHEN pendiente.id IS NOT NULL THEN 'OPERACION_PENDIENTE' ELSE 'ESPERANDO_OPERACION' END,
   'requiere_cuota',false,'revision_cuota',ev.criterios_validacion_snapshot->'revision_cuota_tiktok',
   'motivo',NULL,
   'puede_editar',EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.id=c.id_usuario AND u.auth_user_id=auth.uid()) AND now()<=c.fecha_registro+interval '168 hours' AND NOT EXISTS(
     SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id_cliente=c.id OR regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g')=c.numero_documento),
   'id_operacion',coalesce(pagada.id,pendiente.id),
   'operacion',coalesce(pagada.codigo_operacion_deposito_cliente,pendiente.codigo_operacion_deposito_cliente),
   'servicio',coalesce(pagada.tipo_servicio,pendiente.tipo_servicio),
   'monto',coalesce(pagada.monto_deposito_cliente,pendiente.monto_deposito_cliente),
   'estado_operacion',coalesce(pagada.estado_operacion,pendiente.estado_operacion,'Sin operación'),
   'fecha_efectiva',pagada.fecha_efectiva,'ganancia',CASE WHEN pagada.id IS NULL THEN 0 ELSE regla.importe END,
   'id_regla',regla.id,'id_concepto',tipo.id_concepto,'id_asignacion',regla.id_asignacion,
   'id_plan_version',regla.id_plan_version,'regla_snapshot',regla.snapshot,'evidencia',ev.evidencia)
 FROM public.tb_compensacion_evento ev
 JOIN public.tb_compensacion_evento_tipo tipo ON tipo.id=ev.id_tipo_evento AND tipo.codigo='TIKTOK_LIVE'
 JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=ev.id AND ref.tipo_referencia='CLIENTE'
 JOIN public.tb_cliente c ON c.id=ref.id_cliente AND c.id_usuario=ev.id_usuario_registra
 LEFT JOIN LATERAL (
   SELECT op.*, (s.estado->>'fecha_pago')::timestamptz fecha_efectiva,s.estado->>'estado' estado_operacion
   FROM public.tb_operacion_proceso op
   CROSS JOIN LATERAL (SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id) estado) s
   WHERE op.id_cliente=c.id AND (s.estado->>'pagada')::boolean
     AND (NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=c.id_usuario AND id_rol=2)
       OR coalesce(op.id_usuario_gestor,op.id_usuario)=c.id_usuario)
     AND (s.estado->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
   ORDER BY (s.estado->>'fecha_pago')::timestamptz,op.id LIMIT 1
 ) pagada ON true
 LEFT JOIN LATERAL (
   SELECT op.*,s.estado->>'estado' estado_operacion FROM public.tb_operacion_proceso op
   CROSS JOIN LATERAL (SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id) estado) s
   WHERE op.id_cliente=c.id AND (s.estado->>'es_final')::boolean AND NOT (s.estado->>'pagada')::boolean
     AND op.fecha_registro BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
   ORDER BY op.fecha_registro,op.id LIMIT 1
 ) pendiente ON true
 LEFT JOIN LATERAL (
   SELECT r.id,a.id id_asignacion,r.id_plan_version,to_jsonb(r) snapshot,
     round(least(CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100 ELSE coalesce(r.monto,0) END,
       coalesce(r.tope_importe,CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100 ELSE coalesce(r.monto,0) END)),2) importe
   FROM public.tb_compensacion_asignacion a JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
   CROSS JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(a.id_plan,(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date,ev.id_colaborador_beneficiario) r
   JOIN public.tb_estado er ON er.id=r.id_estado AND upper(btrim(er.nombre))='ACTIVO'
   WHERE pagada.id IS NOT NULL AND a.id_colaborador=ev.id_colaborador_beneficiario
     AND a.fecha_inicio<=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date
     AND (a.fecha_fin IS NULL OR a.fecha_fin>=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date)
     AND r.id_concepto=tipo.id_concepto AND r.tipo_calculo IN('FIJO','POR_UNIDAD','PORCENTAJE')
     AND (r.id_cargo IS NULL OR r.id_cargo=a.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=a.id_sucursal)
     AND (r.valor_minimo IS NULL OR pagada.monto_deposito_cliente>=r.valor_minimo)
     AND (r.valor_maximo IS NULL OR pagada.monto_deposito_cliente<=r.valor_maximo)
   ORDER BY ((r.id_cargo IS NOT NULL)::integer+(r.id_sucursal IS NOT NULL)::integer) DESC,r.prioridad DESC,r.id DESC LIMIT 1
 ) regla ON true
 WHERE ev.fuente='CLIENTE' AND ev.clave_origen='TIKTOK_REGISTRO:'||c.id
   AND ev.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS'
   AND ev.estado_evento NOT IN('RECHAZADO','ANULADO')
   AND (p_colaborador IS NULL OR ev.id_colaborador_beneficiario=p_colaborador)
   AND EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e JOIN storage.objects o
     ON o.bucket_id=e->>'bucket' AND o.name=e->>'path' WHERE e->>'tipo'='IMAGEN_TIKTOK' AND o.bucket_id='compensaciones-tiktok-live')
 ORDER BY c.id,ev.id_colaborador_beneficiario,ev.id;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_calificacion_propia()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT jsonb_build_object('id_colaborador',c.id,'id_usuario',u.id,'asesor',c.nombre_completo,'sede',s.nombre)
  FROM public.tb_usuario u
  JOIN public.tb_estado ue ON ue.id=u.id_estado AND upper(btrim(ue.nombre))='ACTIVO'
  JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
  JOIN public.tb_estado ce ON ce.id=c.id_estado AND upper(btrim(ce.nombre))='ACTIVO'
  JOIN LATERAL (SELECT a.id_cargo,a.id_sucursal FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ae ON ae.id=a.id_estado AND upper(btrim(ae.nombre))='ACTIVO'
    WHERE a.id_colaborador=c.id AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1) a ON true
  JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo IN('ATENCION_CLIENTE','JEFE_TIENDA','JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS')
  JOIN public.tb_estado cae ON cae.id=ca.id_estado AND upper(btrim(cae.nombre))='ACTIVO'
  JOIN public.tb_sucursal s ON s.id=a.id_sucursal
  WHERE (u.id_rol<>2 OR public.f_private_compensacion_pagos_perfil(c.id) IS NOT NULL) AND u.auth_user_id=auth.uid() AND c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
    -- Solo ATC: Mi Enlace y QR depende de Calificaciones, no del permiso legacy.
    AND (u.id_rol NOT IN(2,4) OR coalesce(u.flag_super_admin,false) OR EXISTS (
      SELECT 1 FROM public.tb_permiso_usuario pu
      JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu AND pm.ruta='/compensaciones/calificaciones'
      JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=u.id))
    AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date);
$function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_calificacion_publica(p_token text, p_clave uuid, p_estrellas integer, p_dni text, p_comentario text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE l public.tb_compensacion_calificacion_enlace%ROWTYPE; previo public.tb_compensacion_calificacion_envio%ROWTYPE;
  info jsonb; huella bytea; tipo bigint; actor bigint; sede bigint; evento bigint; captura jsonb;
  fecha timestamptz:=now(); periodo date:=(date_trunc('month',now() AT TIME ZONE 'America/Lima'))::date;
BEGIN
  info:=public.f_get_compensacion_calificacion_publica(p_token);
  IF p_clave IS NULL OR p_estrellas IS NULL OR p_estrellas NOT BETWEEN 1 AND 5 THEN RAISE EXCEPTION 'Calificación inválida'; END IF;
  p_dni:=btrim(coalesce(p_dni,'')); p_comentario:=btrim(coalesce(p_comentario,''));
  IF length(p_comentario)>1000 OR (p_dni<>'' AND p_dni !~ '^[0-9]{8}$')
    OR (coalesce((info#>>'{politica,dni_obligatorio}')::boolean,true) AND p_dni='')
    OR (coalesce((info#>>'{politica,comentario_obligatorio}')::boolean,false) AND p_comentario='') THEN
    RAISE EXCEPTION 'Revisa el DNI y comentario';
  END IF;
  SELECT * INTO l FROM public.tb_compensacion_calificacion_enlace
    WHERE token_hash=sha256(convert_to(p_token,'UTF8')) FOR UPDATE;
  IF l.id IS NULL OR l.fecha_revocacion IS NOT NULL OR l.fecha_expiracion<=now() THEN
    RAISE EXCEPTION 'Enlace no disponible';
  END IF;
  -- Revalidar tras esperar un bloqueo: la regeneración puede haber revocado el enlace.
  info:=public.f_get_compensacion_calificacion_publica(p_token);
  huella:=sha256(convert_to(jsonb_build_array(p_estrellas,p_dni,p_comentario)::text,'UTF8'));
  SELECT * INTO previo FROM public.tb_compensacion_calificacion_envio WHERE id_enlace=l.id AND clave=p_clave;
  IF FOUND THEN
    IF previo.contenido_hash<>huella THEN RAISE EXCEPTION 'Identificador de envío reutilizado'; END IF;
    RETURN jsonb_build_object('recibido',true);
  END IF;
  IF (SELECT count(*) FROM public.tb_compensacion_calificacion_envio WHERE id_enlace=l.id
      AND fecha_registro>now()-interval '1 hour')>=60 THEN RAISE EXCEPTION 'Límite de envíos alcanzado'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo=date_trunc('month',fecha AT TIME ZONE 'America/Lima')::date AND pe.estado_periodo='CERRADO') THEN
    RAISE EXCEPTION 'El periodo está cerrado';
  END IF;
  SELECT id INTO tipo FROM public.tb_compensacion_evento_tipo WHERE codigo=CASE WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario
    WHERE c.id=l.id_colaborador AND u.id_rol=2) THEN 'REGISTRO_PRESENCIAL' ELSE 'CALIFICACION_PRESENCIAL' END;
  SELECT id_usuario INTO actor FROM public.tb_compensacion_colaborador WHERE id=l.id_colaborador;
  SELECT (public.f_private_compensacion_evento_tarifa_registro(tipo,l.id_colaborador,fecha)) INTO captura;
  SELECT id_sucursal INTO sede FROM public.tb_compensacion_asignacion WHERE id=(captura->>'id_asignacion_registro')::bigint;
  -- El usuario vinculado es el custodio interno, NO una sesión del cliente.
  -- El origen CLIENTE y los metadatos distinguen al autor externo del generador.
  INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_colaborador_responsable,
    id_sucursal_origen,id_sucursal_responsable,fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,
    descripcion,datos,evidencia,estado_evento,id_usuario_registra,criterios_validacion_snapshot)
  VALUES(tipo,l.id_colaborador,l.id_colaborador,sede,sede,fecha,periodo,'CLIENTE','CALIFICACION:'||l.id||':'||p_clave,
    'Calificación del cliente',nullif(p_comentario,''),jsonb_build_object('estrellas',p_estrellas,
      'cliente_documento',p_dni,'origen','FORMULARIO_PUBLICO','autor_externo',true,
      'id_enlace',l.id,'id_usuario_genera_enlace',l.id_usuario_genera),
    jsonb_build_array(jsonb_build_object('tipo','FORMULARIO_PUBLICO','fecha',fecha)),
    'PENDIENTE',actor,captura) RETURNING id INTO evento;
  INSERT INTO public.tb_compensacion_calificacion_envio(id_enlace,clave,contenido_hash,id_evento)
    VALUES(l.id,p_clave,huella,evento);
  RETURN jsonb_build_object('recibido',true);
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificaciones(p_busqueda character varying DEFAULT NULL::character varying, p_id_asesor bigint DEFAULT NULL::bigint, p_estrellas integer DEFAULT NULL::integer, p_estado character varying DEFAULT NULL::character varying, p_desde date DEFAULT NULL::date, p_hasta date DEFAULT NULL::date, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_contexto jsonb; v_policy jsonb; v_configurar boolean; v_result jsonb;
  v_page integer:=greatest(coalesce(p_pagina,1),1); v_size integer:=least(greatest(coalesce(p_tamano,20),1),100);
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('CALIFICACIONES','CONSULTAR');
  IF p_estrellas IS NOT NULL AND p_estrellas NOT BETWEEN 1 AND 5 THEN RAISE EXCEPTION 'Estrellas entre 1 y 5'; END IF;
  IF p_desde>p_hasta THEN RAISE EXCEPTION 'Rango de fechas inválido'; END IF;
  SELECT coalesce(configuracion->'validez_calificacion','{"dni_obligatorio":true,"comentario_obligatorio":false,"asesor_obligatorio":false}'::jsonb)
    INTO v_policy FROM public.tb_compensacion_evento_tipo WHERE codigo='CALIFICACION_PRESENCIAL';
  v_configurar:=coalesce((v_contexto->>'es_super_admin')::boolean,false);
  WITH visibles AS MATERIALIZED (
    SELECT ev.*,cb.nombre_completo beneficiario_nombre,cb.numero_documento beneficiario_documento,
      so.nombre sucursal_origen_nombre,ur.nombre usuario_registra_nombre,
      te.codigo tipo_codigo,te.nombre tipo_nombre,te.categoria,co.nombre concepto_nombre,
      public.f_private_compensacion_calificacion_valida(ev.datos,ev.descripcion,ev.id_colaborador_beneficiario,
        ev.criterios_validacion_snapshot->'validez_calificacion') valida
    FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
    LEFT JOIN public.tb_compensacion_colaborador cb ON cb.id=ev.id_colaborador_beneficiario
    LEFT JOIN public.tb_sucursal so ON so.id=ev.id_sucursal_origen
    LEFT JOIN public.tb_compensacion_concepto co ON co.id=te.id_concepto
    JOIN public.tb_usuario ur ON ur.id=ev.id_usuario_registra
    WHERE (public.f_private_compensacion_equipo_visible(v_contexto,coalesce(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable),(ev.fecha_evento AT TIME ZONE 'America/Lima')::date) OR coalesce((v_contexto->>'id_colaborador')::bigint IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable),false))
      AND te.codigo IN('CALIFICACION_PRESENCIAL','REGISTRO_PRESENCIAL')
      AND (v_contexto->>'alcance'='GLOBAL'
        OR (v_contexto->>'alcance'='PROPIO' AND (v_contexto->>'id_colaborador')::bigint IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable))
        OR (v_contexto->>'alcance'='SEDE' AND ((v_contexto->>'id_sucursal_alcance')::bigint IN(ev.id_sucursal_origen,ev.id_sucursal_responsable)
          OR EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a WHERE a.id_colaborador IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable)
            AND a.id_sucursal=(v_contexto->>'id_sucursal_alcance')::bigint
            AND a.fecha_inicio<=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date
            AND (a.fecha_fin IS NULL OR a.fecha_fin>=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date)))))
  ), asesores AS (
    SELECT DISTINCT id_colaborador_beneficiario id,beneficiario_nombre nombre FROM visibles WHERE id_colaborador_beneficiario IS NOT NULL
  ), filtradas AS MATERIALIZED (
    SELECT * FROM visibles WHERE (p_id_asesor IS NULL OR id_colaborador_beneficiario=p_id_asesor)
      AND (p_estrellas IS NULL OR datos->>'estrellas'=p_estrellas::text)
      AND (p_desde IS NULL OR (fecha_evento AT TIME ZONE 'America/Lima')::date>=p_desde)
      AND (p_hasta IS NULL OR (fecha_evento AT TIME ZONE 'America/Lima')::date<=p_hasta)
      AND (p_busqueda IS NULL OR beneficiario_nombre ILIKE '%'||btrim(p_busqueda)||'%'
        OR datos->>'cliente_documento' ILIKE '%'||btrim(p_busqueda)||'%' OR descripcion ILIKE '%'||btrim(p_busqueda)||'%')
      AND (p_estado IS NULL OR (p_estado='NO_VALIDA' AND NOT valida)
        OR (p_estado='APROBADO' AND estado_evento IN('APROBADO','LIQUIDADO')) OR estado_evento=p_estado)
  ), ranking AS (
    SELECT id_colaborador_beneficiario id,beneficiario_nombre nombre,count(*) cantidad FROM filtradas
    WHERE estado_evento IN('APROBADO','LIQUIDADO') GROUP BY id_colaborador_beneficiario,beneficiario_nombre
    ORDER BY cantidad DESC,beneficiario_nombre,id_colaborador_beneficiario LIMIT 10
  ), distribucion AS (
    SELECT s estrellas,count(f.id) cantidad FROM generate_series(1,5) s LEFT JOIN filtradas f ON f.datos->>'estrellas'=s::text GROUP BY s
  ), pagina AS (
    SELECT * FROM filtradas ORDER BY fecha_evento DESC,id DESC LIMIT v_size OFFSET (v_page-1)*v_size
  )
  SELECT jsonb_build_object(
    'politica',v_policy,'puede_configurar',v_configurar,
    'puede_administrar',coalesce((v_contexto->>'es_super_admin')::boolean,false),
    'asesores',coalesce((SELECT jsonb_agg(to_jsonb(a) ORDER BY nombre,id) FROM asesores a),'[]'::jsonb),
    'ranking',coalesce((SELECT jsonb_agg(to_jsonb(r) ORDER BY cantidad DESC,nombre,id) FROM ranking r),'[]'::jsonb),
    'distribucion',(SELECT jsonb_agg(to_jsonb(d) ORDER BY estrellas DESC) FROM distribucion d),
    'total',(SELECT count(*) FROM filtradas),'pagina',v_page,'tamano_pagina',v_size,
    'total_paginas',(SELECT ceil(count(*)::numeric/v_size)::integer FROM filtradas),
    'resumen',(SELECT jsonb_build_object('pendientes',count(*) FILTER(WHERE estado_evento='PENDIENTE'),
      'aprobados',count(*) FILTER(WHERE estado_evento IN('APROBADO','LIQUIDADO')),
      'no_validas',count(*) FILTER(WHERE NOT valida),
      'importe_aprobado',coalesce(sum(importe_aprobado) FILTER(WHERE estado_evento IN('APROBADO','LIQUIDADO')),0)) FROM filtradas),
    'items',coalesce((SELECT jsonb_agg(to_jsonb(p)||jsonb_build_object(
      'referencias',coalesce((SELECT jsonb_agg(to_jsonb(ref)) FROM public.tb_compensacion_evento_referencia ref WHERE ref.id_evento=p.id),'[]'::jsonb),
      'revisiones',coalesce((SELECT jsonb_agg(to_jsonb(rev)||jsonb_build_object('usuario_revisor_nombre',u.nombre) ORDER BY numero_paso)
        FROM public.tb_compensacion_evento_revision rev JOIN public.tb_usuario u ON u.id=rev.id_usuario_revisor WHERE rev.id_evento=p.id),'[]'::jsonb))
      ORDER BY p.fecha_evento DESC,p.id DESC) FROM pagina p),'[]'::jsonb)) INTO v_result;
  RETURN v_result;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_resolver(p_id bigint, p_decision character varying, p_comentario text DEFAULT NULL::text, p_base_calculo numeric DEFAULT NULL::numeric, p_cantidad numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_regla public.tb_compensacion_regla%ROWTYPE;
  v_id_actor bigint;
  v_decision character varying := UPPER(TRIM(COALESCE(p_decision, '')));
  v_id_asignacion bigint;
  v_id_plan_version bigint;
  v_id_cargo bigint;
  v_id_sucursal bigint;
  v_base numeric(16, 4);
  v_cantidad numeric(16, 4);
  v_valor_rango numeric(16, 4);
  v_tarifa numeric(16, 6);
  v_importe numeric(14, 2);
  v_paso integer;
  v_snapshot jsonb;
  v_meta jsonb;
  v_meta_plan bigint;
  v_tope_jefatura numeric;
  v_acumulado_jefatura numeric;
  v_economia_innovacion jsonb;
  v_chats_meta jsonb;
BEGIN
  IF v_decision NOT IN ('APROBADO', 'RECHAZADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO o RECHAZADO';
  END IF;

  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id,
    CASE WHEN v_decision = 'APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,
    true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;

  IF v_evento.estado_evento <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden resolver eventos pendientes';
  END IF;

  IF v_id_actor = v_evento.id_usuario_registra THEN
    RAISE EXCEPTION 'El usuario que registro el evento no puede resolverlo';
  END IF;

  IF v_decision = 'RECHAZADO' AND NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el motivo del rechazo';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo = v_evento.periodo_imputacion
      AND pe.estado_periodo = 'CERRADO'
  ) THEN
    RAISE EXCEPTION 'El periodo de imputacion ya se encuentra cerrado';
  END IF;

  IF v_tipo.codigo='PROPUESTA_INNOVACION' AND v_decision='APROBADO' THEN
    IF NULLIF(btrim(p_comentario),'') IS NULL THEN RAISE EXCEPTION 'Indique el motivo de aprobacion'; END IF;
    IF NOT public.f_private_compensacion_innovacion_comprobada(p_id) THEN
      -- El CHECK vigente exige un importe: cero conserva la aprobacion sin abono.
      UPDATE public.tb_compensacion_evento SET estado_evento='APROBADO', importe_aprobado=0,
        criterios_validacion_snapshot=criterios_validacion_snapshot || jsonb_build_object('innovacion_aprobacion',
          jsonb_build_object('id_usuario',v_id_actor,'fecha',clock_timestamp(),'motivo',btrim(p_comentario))),
        fecha_actualizacion=clock_timestamp() WHERE id=p_id;
      INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
        SELECT p_id,COALESCE(MAX(numero_paso),0)+1,'APROBACION_PROPUESTA','APROBADO',btrim(p_comentario),v_id_actor,
          jsonb_build_object('implementacion_pendiente',true) FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
      RETURN jsonb_build_object('id',p_id,'estado_evento','APROBADO','importe_aprobado',0,
        'mensaje','Propuesta aprobada; comision pendiente de implementacion comprobada');
    END IF;
    PERFORM public.f_private_compensacion_innovacion_distinta(p_id);
    IF COALESCE(p_cantidad,1)<>1 OR COALESCE(p_base_calculo,0)<>0 THEN
      RAISE EXCEPTION 'La innovacion reconoce una sola propuesta';
    END IF;
  END IF;

  IF v_evento.datos->>'flujo'='PAGOS_DETECCION_V1' THEN
    IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL THEN
      RAISE EXCEPTION 'La deteccion requiere revision independiente de Administracion y motivo'; END IF;
    IF coalesce(p_cantidad,1)<>1 OR coalesce(p_base_calculo,0)<>0 THEN
      RAISE EXCEPTION 'Un hecho acredita como maximo una unidad'; END IF;
    IF v_decision='APROBADO' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
      JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
      WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION'
        AND btrim(o.dni_cliente)=v_evento.datos#>>'{operacion,dni}'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id)) THEN
      RAISE EXCEPTION 'La fuente operativa fue retirada o cambio de cliente'; END IF;
  END IF;
  IF v_tipo.codigo='REGISTRO_PRESENCIAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
    JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=v_evento.id_colaborador_beneficiario AND u.id_rol=2)
    AND v_decision='APROBADO' THEN
    IF NOT public.f_private_compensacion_calificacion_valida(v_evento.datos,v_evento.descripcion,v_evento.id_colaborador_beneficiario,
       v_evento.criterios_validacion_snapshot->'validez_calificacion') OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento_referencia r
      CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(r.id_operacion) d
      WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION' AND d->>'dni'=v_evento.datos->>'cliente_documento') THEN
      RAISE EXCEPTION 'La atencion requiere calificacion valida y operacion final pagada del cliente'; END IF;
  END IF;
  IF v_decision = 'APROBADO' THEN
    IF v_tipo.codigo='CALIFICACION_PRESENCIAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
      JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=v_evento.id_colaborador_beneficiario AND u.id_rol=3) AND NOT EXISTS(
        SELECT 1 FROM public.tb_compensacion_evento_referencia ref
        CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(ref.id_operacion) d
        JOIN public.tb_operacion_proceso op ON op.id=(d->>'id')::bigint
        WHERE ref.id_evento=v_evento.id AND ref.tipo_referencia='OPERACION' AND d->>'dni'=v_evento.datos->>'cliente_documento'
          AND (d->>'servicio'='Pago Deuda' OR (op.comision_servicio IN(1,2) AND coalesce(op.comision_minima_servicio,0)=0))) THEN
      RAISE EXCEPTION 'La calificacion de Jefatura requiere Pago Deuda final o efectivizacion general de 1%% o 2%%, sin tasa fija/preferencial';
    END IF;
    PERFORM public.f_private_compensacion_atc_trazabilidad_validar(p_id);
    PERFORM public.f_private_compensacion_tiktok_validar(p_id);
    IF v_tipo.categoria='REFERIDO' THEN
      PERFORM public.f_private_compensacion_referido_validar(p_id,p_base_calculo,p_cantidad);
    END IF;
    IF v_tipo.codigo = 'CALIFICACION_PRESENCIAL' AND NOT public.f_private_compensacion_calificacion_valida(
      v_evento.datos, v_evento.descripcion, v_evento.id_colaborador_beneficiario,
      v_evento.criterios_validacion_snapshot->'validez_calificacion'
    ) THEN
      RAISE EXCEPTION 'La calificación no cumple los requisitos de validez (4 o 5 estrellas y campos requeridos)';
    END IF;
    IF v_evento.id_colaborador_beneficiario IS NULL THEN
      RAISE EXCEPTION 'No se puede aprobar un evento sin beneficiario';
    END IF;

    IF v_tipo.id_concepto IS NULL THEN
      RAISE EXCEPTION 'El tipo de evento no tiene un concepto de compensacion configurado';
    END IF;

    IF EXISTS (
      SELECT 1
      FROM public.tb_compensacion_evento_referencia actual
      JOIN public.tb_compensacion_evento_referencia otra
        ON otra.id_evento <> actual.id_evento
       AND (
         (actual.id_operacion IS NOT NULL AND otra.id_operacion = actual.id_operacion)
         OR (
           actual.identificador_externo IS NOT NULL
           AND otra.tipo_referencia = actual.tipo_referencia
           AND otra.identificador_externo = actual.identificador_externo
         )
       )
      JOIN public.tb_compensacion_evento ev_otra ON ev_otra.id = otra.id_evento
      WHERE actual.id_evento = p_id
        AND ev_otra.id_tipo_evento = v_evento.id_tipo_evento
        AND ev_otra.estado_evento IN ('APROBADO', 'LIQUIDADO')
    ) THEN
      RAISE EXCEPTION 'La evidencia ya fue aprobada para este tipo de evento';
    END IF;

    IF v_evento.criterios_validacion_snapshot ->> 'politica_tarifa' = 'REGISTRO_V1' THEN
      IF (v_evento.criterios_validacion_snapshot ->> 'id_tipo_evento_registro')::bigint IS DISTINCT FROM v_tipo.id
         OR (v_evento.criterios_validacion_snapshot ->> 'id_beneficiario_registro')::bigint IS DISTINCT FROM v_evento.id_colaborador_beneficiario THEN
        RAISE EXCEPTION 'La tarifa registrada no corresponde a esta evidencia';
      END IF;
      SELECT * INTO v_regla FROM jsonb_populate_record(
        NULL::public.tb_compensacion_regla, v_evento.criterios_validacion_snapshot -> 'regla_registro'
      );
      IF v_regla.id_concepto IS DISTINCT FROM v_tipo.id_concepto THEN
        RAISE EXCEPTION 'El concepto cambio desde el registro. Revise la evidencia';
      END IF;
      v_id_asignacion := (v_evento.criterios_validacion_snapshot ->> 'id_asignacion_registro')::bigint;
      v_id_plan_version := v_regla.id_plan_version;
    ELSE
      -- Compatibilidad explicita: no inventar snapshots de registros antiguos.
      SELECT a.id, a.id_cargo, a.id_sucursal, pv.id
      INTO v_id_asignacion, v_id_cargo, v_id_sucursal, v_id_plan_version
      FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_plan_version pv
        ON pv.id_plan = a.id_plan
       AND pv.estado_version = 'PUBLICADA'
       AND pv.fecha_inicio <= v_evento.fecha_evento::date
       AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= v_evento.fecha_evento::date)
      WHERE a.id_colaborador = v_evento.id_colaborador_beneficiario
        AND a.fecha_inicio <= v_evento.fecha_evento::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_evento.fecha_evento::date)
      ORDER BY a.fecha_inicio DESC, pv.numero_version DESC, a.id DESC
      LIMIT 1;

      IF v_id_asignacion IS NULL THEN
        RAISE EXCEPTION 'El beneficiario no tiene asignacion y matriz publicada para la fecha del evento';
      END IF;

      SELECT r.* INTO v_regla
      FROM public.tb_compensacion_regla r
      JOIN public.tb_estado es ON es.id = r.id_estado
      WHERE r.id_plan_version = v_id_plan_version
        AND r.id_concepto = v_tipo.id_concepto
        AND (r.id_cargo IS NULL OR r.id_cargo = v_id_cargo)
        AND (r.id_sucursal IS NULL OR r.id_sucursal = v_id_sucursal)
        AND UPPER(es.nombre) = 'ACTIVO'
      ORDER BY
        ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
        r.prioridad DESC,
        r.id DESC
      LIMIT 1;
    END IF;

    IF v_regla.id IS NULL THEN
      RAISE EXCEPTION 'No existe una regla activa aplicable al evento';
    END IF;

    IF v_tipo.codigo='PROPUESTA_INNOVACION' AND
      (v_regla.tipo_calculo NOT IN ('FIJO','POR_UNIDAD') OR v_regla.monto IS DISTINCT FROM 50::numeric) THEN
      RAISE EXCEPTION 'La regla de innovacion debe reconocer S/50 por propuesta implementada';
    END IF;

    IF v_tipo.codigo='META_AREA' THEN
      RAISE EXCEPTION 'La bolsa de sede se calcula automaticamente en Liquidaciones';
    END IF;
    IF v_tipo.codigo='META_SEDE_SAFETYPAY' THEN
      -- Eventos distintos del mismo beneficiario/mes comparten un lock transaccional.
      -- La consulta de duplicados se ejecuta despues de esperar al primer revisor.
      PERFORM pg_advisory_xact_lock(hashtextextended(
        'compensacion:jefatura:'||v_evento.id_colaborador_beneficiario::text||':'||
        v_evento.periodo_imputacion::text||':'||v_tipo.id_concepto::text,0));
      SELECT a.id_plan,a.id_sucursal,a.id_cargo INTO v_meta_plan,v_id_sucursal,v_id_cargo
      FROM public.tb_compensacion_asignacion a WHERE a.id=v_id_asignacion;
      IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_cargo WHERE id=v_id_cargo AND codigo='JEFE_TIENDA') THEN
        RAISE EXCEPTION 'El bono de jefatura requiere cargo Jefe de Tienda';
      END IF;
      IF v_regla.tipo_calculo<>'FIJO' OR COALESCE(p_cantidad,1)<>1 THEN
        RAISE EXCEPTION 'El bono de jefatura es un importe mensual fijo';
      END IF;
      v_meta:=public.f_private_compensacion_meta_evaluar(v_meta_plan,v_id_sucursal,v_evento.periodo_imputacion);
      IF COALESCE((v_meta->>'valor_meta')::numeric,0)<=0 OR
        COALESCE((v_meta->>'porcentaje')::numeric,0)<100 THEN
        RAISE EXCEPTION 'La sede no alcanzo la meta requerida para jefatura';
      END IF;
      v_chats_meta:=public.f_private_compensacion_meta_sede_chats(v_id_sucursal,v_evento.periodo_imputacion);
      IF (v_chats_meta->>'confirmados')::bigint>0 THEN
        RAISE EXCEPTION 'El bono no aplica: existe descuido de chats confirmado en la sede y mes';
      END IF;
      IF (v_chats_meta->>'pendientes')::bigint>0 THEN
        RAISE EXCEPTION 'El bono sigue en revision: hay reportes de chats pendientes; no esta anulado';
      END IF;
      IF jsonb_array_length(v_evento.evidencia)=0 OR NULLIF(btrim(p_comentario),'') IS NULL OR
        v_evento.criterios_validacion_snapshot#>>'{revision_meta_jefatura,id_usuario}' IS DISTINCT FROM v_id_actor::text OR
        v_evento.criterios_validacion_snapshot#>>'{revision_meta_jefatura,politica}' IS DISTINCT FROM 'META_100_CHATS_V2' OR
        v_evento.criterios_validacion_snapshot#>'{revision_meta_jefatura,sin_chats_descuidados}' IS DISTINCT FROM 'true'::jsonb THEN
        RAISE EXCEPTION 'Confirma ausencia de descuido de chats con evidencia y comentario';
      END IF;
      IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
        WHERE ev.id<>p_id AND ev.id_colaborador_beneficiario=v_evento.id_colaborador_beneficiario
          AND ev.periodo_imputacion=v_evento.periodo_imputacion AND t.id_concepto=v_tipo.id_concepto
          AND ev.estado_evento IN('APROBADO','LIQUIDADO')) THEN
        RAISE EXCEPTION 'El bono de jefatura ya fue aprobado para este mes';
      END IF;
    END IF;

    v_base := COALESCE(p_base_calculo, 0);
    v_cantidad := COALESCE(p_cantidad, 1);

    IF v_regla.tipo_calculo = 'PORCENTAJE' AND p_base_calculo IS NULL THEN
      RAISE EXCEPTION 'La regla porcentual requiere una base de calculo explicita';
    END IF;

    IF v_base < 0 OR v_cantidad < 0 THEN
      RAISE EXCEPTION 'La base y la cantidad no pueden ser negativas';
    END IF;

    v_valor_rango := CASE
      WHEN v_regla.tipo_calculo = 'PORCENTAJE' THEN v_base
      ELSE v_cantidad
    END;

    IF v_regla.valor_minimo IS NOT NULL
       AND v_valor_rango < v_regla.valor_minimo THEN
      RAISE EXCEPTION 'El valor de calculo no alcanza el minimo de la regla';
    END IF;

    IF v_regla.valor_maximo IS NOT NULL
       AND v_valor_rango > v_regla.valor_maximo THEN
      RAISE EXCEPTION 'El valor de calculo supera el maximo de la regla';
    END IF;

    CASE v_regla.tipo_calculo
      WHEN 'FIJO' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_regla.monto, 2);
      WHEN 'PORCENTAJE' THEN
        v_tarifa := v_regla.porcentaje;
        v_importe := ROUND(v_base * v_regla.porcentaje / 100, 2);
      WHEN 'POR_MINUTO' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_HORA' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_DIA' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_UNIDAD' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      ELSE
        RAISE EXCEPTION 'Las reglas FORMULA requieren un calculador especializado';
    END CASE;

    IF v_regla.tope_importe IS NOT NULL THEN
      v_importe := LEAST(v_importe, v_regla.tope_importe);
    END IF;
    IF v_tipo.codigo='PROPUESTA_INNOVACION' THEN
      -- La tarifa procede de la regla validada; el importe puede quedar limitado.
      v_economia_innovacion := jsonb_build_object('tarifa_regla',v_tarifa,
        'importe_antes_tope_jefatura',v_importe,'tope_regla',v_regla.tope_importe);
    END IF;
    IF v_tipo.codigo IN('PROPUESTA_INNOVACION','META_SEDE_SAFETYPAY') AND EXISTS(
      SELECT 1 FROM public.tb_compensacion_cargo WHERE id=(SELECT id_cargo FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion) AND codigo='JEFE_TIENDA') THEN
      PERFORM pg_advisory_xact_lock(hashtextextended('jefatura:meta-innovacion:'||v_evento.id_colaborador_beneficiario||':'||v_evento.periodo_imputacion,0));
      SELECT coalesce((v_regla.configuracion->>'acumulado_maximo_con_meta')::numeric,
        (SELECT (r.configuracion->>'acumulado_maximo_con_meta')::numeric
           FROM public.f_private_compensacion_reglas_colaborador_fecha(
             (SELECT id_plan FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion),
             (v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date,v_evento.id_colaborador_beneficiario) r
          JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto AND co.codigo='BONO_INNOVACION'
          WHERE r.id_plan_version=v_id_plan_version AND r.id_cargo=(SELECT id_cargo FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion)
            AND (r.id_sucursal IS NULL OR r.id_sucursal=(SELECT id_sucursal FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion))
          ORDER BY r.prioridad DESC,r.id DESC LIMIT 1)) INTO v_tope_jefatura;
      SELECT coalesce(sum(e.importe_aprobado),0) INTO v_acumulado_jefatura FROM public.tb_compensacion_evento e
        JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
        WHERE e.id<>v_evento.id AND e.id_colaborador_beneficiario=v_evento.id_colaborador_beneficiario
          AND e.periodo_imputacion=v_evento.periodo_imputacion AND t.codigo IN('PROPUESTA_INNOVACION','META_SEDE_SAFETYPAY')
          AND e.estado_evento IN('APROBADO','LIQUIDADO');
      IF v_tipo.codigo='PROPUESTA_INNOVACION' AND v_tope_jefatura IS NOT NULL THEN
        -- Comprobar una implementacion real no depende del margen economico.
        -- El mismo lock serializa meta e innovaciones del beneficiario/mes.
        v_importe := LEAST(v_importe,GREATEST(0,v_tope_jefatura-v_acumulado_jefatura));
        v_economia_innovacion := v_economia_innovacion || jsonb_build_object(
          'tope_jefatura',v_tope_jefatura,'acumulado_previo',v_acumulado_jefatura,
          'margen_disponible',GREATEST(0,v_tope_jefatura-v_acumulado_jefatura));
      ELSIF v_tope_jefatura IS NOT NULL AND v_importe+v_acumulado_jefatura>v_tope_jefatura THEN
        RAISE EXCEPTION 'La suma de meta e innovacion supera el tope mensual configurado de %',v_tope_jefatura;
      END IF;
    END IF;

    v_snapshot := v_evento.criterios_validacion_snapshot || jsonb_build_object(
      'id_tipo_evento', v_tipo.id,
      'tipo_codigo', v_tipo.codigo,
      'configuracion_tipo', v_tipo.configuracion,
      'id_asignacion', v_id_asignacion,
      'id_plan_version', v_id_plan_version,
      'id_regla', v_regla.id,
      'tipo_calculo', v_regla.tipo_calculo,
      'configuracion_regla', v_regla.configuracion,
      'tope_importe', v_regla.tope_importe,
      'meta_sede_aprobacion',v_meta,
      'fecha_calculo', now()
    );
    IF v_tipo.codigo='PROPUESTA_INNOVACION' THEN
      v_snapshot := v_snapshot || jsonb_build_object('innovacion_economia',v_economia_innovacion ||
        jsonb_build_object('importe_habilitado',v_importe,'estado',CASE WHEN v_importe=0 THEN 'SIN_MARGEN'
          WHEN v_importe<v_tarifa THEN 'LIMITADO_POR_TOPE' ELSE 'HABILITADO' END));
    END IF;

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'APROBADO',
        id_regla_aplicada = v_regla.id,
        base_calculo = v_base,
        cantidad = v_cantidad,
        tarifa_aplicada = v_tarifa,
        importe_aprobado = v_importe,
        criterios_validacion_snapshot = v_snapshot,
        fecha_actualizacion = now()
    WHERE id = p_id;
  ELSE
    v_snapshot := jsonb_build_object(
      'estado_anterior', 'PENDIENTE',
      'motivo', TRIM(p_comentario)
    );

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'RECHAZADO',
        fecha_actualizacion = now()
    WHERE id = p_id;
  END IF;

  IF v_tipo.categoria='REFERIDO' THEN
    PERFORM public.f_private_compensacion_referido_confirmar(p_id);
  END IF;
  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision
  WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'REVISION', v_decision, NULLIF(TRIM(p_comentario), ''),
    v_id_actor, COALESCE(v_snapshot, '{}'::jsonb)
  );

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', v_decision,
    'importe_aprobado', CASE WHEN v_decision = 'APROBADO' THEN v_importe ELSE NULL END,
    'mensaje', CASE
      WHEN v_decision = 'APROBADO' THEN 'Evento aprobado y valorizado'
      ELSE 'Evento rechazado'
    END
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_evento_tipo(p_id bigint DEFAULT NULL::bigint, p_categoria character varying DEFAULT NULL::character varying, p_busqueda character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
BEGIN
  BEGIN
    v_contexto := public.f_private_compensacion_contexto(
      'CATALOGO_EVIDENCIAS',
      'CONSULTAR'
    );
  EXCEPTION
    WHEN raise_exception THEN
      v_contexto := public.f_private_compensacion_contexto(
        'CONFIGURACION',
        'CONSULTAR'
      );
  END;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', t.id,
    'codigo', t.codigo,
    'nombre', t.nombre,
    'categoria', t.categoria,
    'id_concepto', t.id_concepto,
    'concepto_codigo', c.codigo,
    'concepto_nombre', c.nombre,
    'requiere_beneficiario', t.requiere_beneficiario,
    'requiere_responsable', t.requiere_responsable,
    'requiere_cliente', t.requiere_cliente,
    'requiere_operacion', t.requiere_operacion,
    'configuracion', t.configuracion,
    'id_estado', t.id_estado,
    'estado_nombre', es.nombre,
    'fecha_registro', t.fecha_registro,
    'fecha_actualizacion', t.fecha_actualizacion
  )
  FROM public.tb_compensacion_evento_tipo t
  LEFT JOIN public.tb_compensacion_concepto c ON c.id = t.id_concepto
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE (NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=2)
    OR t.codigo IN('PROPUESTA_INNOVACION','REFERIDO','REGISTRO_PRESENCIAL','CALIFICACION_PRESENCIAL','TIKTOK_LIVE','REPORTE_ABANDONO','DETECCION_ERROR_MANUAL'))
    AND (p_id IS NULL OR t.id = p_id)
    AND (p_id_estado IS NULL OR t.id_estado = p_id_estado)
    AND (p_categoria IS NULL OR t.categoria = UPPER(TRIM(p_categoria)))
    AND (
      p_busqueda IS NULL
      OR t.codigo ILIKE '%' || TRIM(p_busqueda) || '%'
      OR t.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
    )
  ORDER BY t.categoria, t.nombre, t.id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_operacion(p_id bigint,p_actor bigint)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT jsonb_build_object('id',o.id,'id_cliente',o.id_cliente,'dni',btrim(o.dni_cliente),'cliente',o.nombre_cliente,
   'codigo',o.codigo_operacion_deposito_cliente,'monto',o.monto_deposito_cliente,'estado',o.nombre_estado,
   'pagada',coalesce((s->>'pagada')::boolean,false),'fecha_pago',s->>'fecha_pago','servicio',o.tipo_servicio,
   'id_usuario_registro',o.id_usuario,'id_usuario_gestor',o.id_usuario_gestor,
   'transferida',EXISTS(SELECT 1 FROM public.tb_operacion_caja m WHERE upper(btrim(m.tipo_movimiento))='SALIDA' AND m.monto_salida>0
     AND (m.id_operacion_proceso=coalesce(o.id_operacion_padre,o.id) OR m.id_operacion_proceso=o.id
       OR m.id_operacion_proceso IN(SELECT h.id FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=coalesce(o.id_operacion_padre,o.id)))))
 FROM public.tb_operacion_proceso o
 CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) s
 WHERE o.id=p_id AND o.id_cliente IS NOT NULL
 AND EXISTS(SELECT 1 FROM public.tb_cliente c WHERE c.id=o.id_cliente AND btrim(c.numero_documento)=btrim(o.dni_cliente))
 AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso IN(o.id,coalesce(o.id_operacion_padre,o.id)))
 AND coalesce((s->>'es_final')::boolean,false)
 AND upper(btrim(o.nombre_estado)) IN('PENDIENTE','PAGADO')
 AND EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
   JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
   JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
   WHERE pu.id_usuario=p_actor AND pm.ruta='/operaciones/'||CASE lower(btrim(coalesce(nullif(o.ruta_destino,''),nullif(o.ruta_origen,''),
     CASE WHEN upper(o.tipo_servicio) LIKE '%DEUDA%' THEN 'pagodeuda' WHEN upper(o.tipo_servicio) LIKE '%POS%' THEN 'pos'
       WHEN upper(o.tipo_servicio) LIKE '%LINK%' THEN 'linkpago' END)))
     WHEN 'safetypay' THEN 'interbank' WHEN 'link_pago' THEN 'linkpago'
     ELSE lower(btrim(coalesce(nullif(o.ruta_destino,''),nullif(o.ruta_origen,''),
       CASE WHEN upper(o.tipo_servicio) LIKE '%DEUDA%' THEN 'pagodeuda' WHEN upper(o.tipo_servicio) LIKE '%POS%' THEN 'pos'
       WHEN upper(o.tipo_servicio) LIKE '%LINK%' THEN 'linkpago' END))) END);
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_pagos_operacion(bigint,bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_pagos_operaciones(p_dni text,p_tipo text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; items jsonb;
BEGIN
 IF p_tipo IS NULL OR p_tipo NOT IN('REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') OR coalesce(p_dni,'') !~ '^[0-9]{8}$' THEN
   RAISE EXCEPTION 'Indica concepto y DNI de ocho digitos'; END IF;
 ctx:=public.f_private_compensacion_contexto(CASE WHEN p_tipo='REPORTE_ABANDONO' THEN 'BONO:REPORTE_ABANDONO' ELSE 'AUDITORIA' END,'CONSULTAR');
 PERFORM public.f_private_compensacion_pagos_perfil((ctx->>'id_colaborador')::bigint);
 SELECT coalesce(jsonb_agg(q.d),'[]') INTO items FROM (
   SELECT d FROM public.tb_operacion_proceso o
   CROSS JOIN LATERAL public.f_private_compensacion_pagos_operacion(o.id,(ctx->>'id_usuario')::bigint) d
   WHERE btrim(o.dni_cliente)=p_dni AND d IS NOT NULL
     AND (p_tipo<>'DETECCION_ERROR_MANUAL' OR (upper(d->>'estado')='PENDIENTE' AND NOT(d->>'pagada')::boolean AND NOT(d->>'transferida')::boolean))
   ORDER BY o.fecha_registro DESC,o.id DESC LIMIT 20) q;
 RETURN jsonb_build_object('items',items);
END; $$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_pagos_operaciones(text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_pagos_operaciones(text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_pagos_deteccion(p_tipo text,p_id_operacion bigint,p_datos jsonb,p_evidencia text,p_clave uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; op jsonb; actor bigint; col bigint; tipo bigint; evento bigint; sede bigint;
   clave text; hecho text; previo public.tb_compensacion_evento%ROWTYPE; tarifa jsonb;
   inicio timestamptz; atencion timestamptz;
BEGIN
 IF p_tipo IS NULL OR p_tipo NOT IN('REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') OR p_clave IS NULL
   OR p_datos IS NULL OR jsonb_typeof(p_datos)<>'object' OR pg_column_size(p_datos)>8192 THEN RAISE EXCEPTION 'Captura incompleta o demasiado extensa'; END IF;
 ctx:=public.f_private_compensacion_contexto(CASE WHEN p_tipo='REPORTE_ABANDONO' THEN 'BONO:REPORTE_ABANDONO' ELSE 'AUDITORIA' END,'REGISTRAR');
 actor:=(ctx->>'id_usuario')::bigint; col:=(ctx->>'id_colaborador')::bigint;
 PERFORM public.f_private_compensacion_pagos_perfil(col);
 IF coalesce(length(btrim(p_datos->>'motivo')),0) NOT BETWEEN 10 AND 2000 OR p_evidencia IS NULL
   OR length(p_evidencia)>2000 OR p_evidencia !~ '^https://[^[:space:]]+$' THEN
   RAISE EXCEPTION 'Incluye detalle y evidencia HTTPS'; END IF;
 clave:='PAGOS_DETECCION:'||actor||':'||p_clave;
 PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
 SELECT * INTO previo FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=clave FOR UPDATE;
 IF FOUND THEN
   IF previo.id_usuario_registra IS DISTINCT FROM actor OR previo.datos->'captura' IS DISTINCT FROM p_datos
     OR previo.evidencia->0->>'url' IS DISTINCT FROM p_evidencia OR previo.datos->>'tipo' IS DISTINCT FROM p_tipo
     OR (previo.datos->>'id_operacion')::bigint IS DISTINCT FROM p_id_operacion THEN
     RAISE EXCEPTION 'La clave corresponde a otra captura'; END IF;
   RETURN jsonb_build_object('id',previo.id,'estado_evento',previo.estado_evento,'reintento',true);
 END IF;
 PERFORM 1 FROM public.tb_operacion_proceso WHERE id=p_id_operacion OR id=(SELECT id_operacion_padre FROM public.tb_operacion_proceso WHERE id=p_id_operacion) ORDER BY id FOR UPDATE;
 op:=public.f_private_compensacion_pagos_operacion(p_id_operacion,actor);
 IF op IS NULL THEN RAISE EXCEPTION 'Operacion no disponible en tu cartera autorizada'; END IF;
 IF p_tipo='DETECCION_ERROR_MANUAL' THEN
   IF upper(op->>'estado')<>'PENDIENTE' OR (op->>'pagada')::boolean OR op->>'fecha_pago' IS NOT NULL OR (op->>'transferida')::boolean THEN
     RAISE EXCEPTION 'El error debe corregirse antes del pago o transferencia'; END IF;
   IF coalesce(length(btrim(p_datos->>'original')),0) NOT BETWEEN 1 AND 250
     OR coalesce(length(btrim(p_datos->>'corregido')),0) NOT BETWEEN 1 AND 250
     OR btrim(p_datos->>'original')=btrim(p_datos->>'corregido') THEN
     RAISE EXCEPTION 'Conserva el dato original y el corregido, que deben ser distintos'; END IF;
   hecho:='PAGOS_ERROR_MANUAL:'||p_id_operacion;
 ELSE
   IF coalesce(length(btrim(p_datos->>'chat')),0) NOT BETWEEN 1 AND 250 THEN RAISE EXCEPTION 'Identifica la conversacion'; END IF;
   inicio:=nullif(p_datos->>'sin_respuesta_desde','')::timestamptz;
   atencion:=nullif(p_datos->>'atencion_asumida','')::timestamptz;
   IF inicio IS NULL OR atencion IS NULL OR atencion<=inicio+interval '20 minutes' OR atencion>clock_timestamp() THEN
     RAISE EXCEPTION 'Sustenta mas de veinte minutos sin respuesta y la atencion asumida, sin fechas futuras'; END IF;
   hecho:='PAGOS_ABANDONO:'||lower(btrim(p_datos->>'chat'));
 END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(hecho,0));
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.datos->>'hecho'=hecho AND e.estado_evento NOT IN('ANULADO','RECHAZADO')) THEN
   RAISE EXCEPTION 'Este hecho ya tiene un expediente; no corresponde duplicar el bono'; END IF;
 SELECT id INTO STRICT tipo FROM public.tb_compensacion_evento_tipo t WHERE t.codigo=p_tipo
   AND EXISTS(SELECT 1 FROM public.tb_estado e WHERE e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO');
 SELECT a.id_sucursal INTO sede FROM public.tb_compensacion_asignacion a JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
   WHERE a.id_colaborador=col AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date);
 PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=date_trunc('month',now() AT TIME ZONE 'America/Lima')::date ORDER BY pe.id FOR UPDATE;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=date_trunc('month',now() AT TIME ZONE 'America/Lima')::date AND estado_periodo IN('APROBADO','CERRADO')) THEN
   RAISE EXCEPTION 'El periodo esta bloqueado; corresponde un ajuste autorizado'; END IF;
 tarifa:=public.f_private_compensacion_evento_tarifa_registro(tipo,col,now());
 INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,
   fuente,clave_origen,titulo,descripcion,datos,evidencia,estado_evento,id_usuario_registra,criterios_validacion_snapshot)
 VALUES(tipo,col,sede,now(),date_trunc('month',now() AT TIME ZONE 'America/Lima')::date,'MANUAL',clave,
   CASE WHEN p_tipo='REPORTE_ABANDONO' THEN 'Abandono Comercial' ELSE 'Error en Registro Manual o Codigo' END,btrim(p_datos->>'motivo'),
   jsonb_build_object('flujo','PAGOS_DETECCION_V1','tipo',p_tipo,'hecho',hecho,'captura',p_datos,'id_operacion',p_id_operacion,'operacion',op,
     'cliente_documento',op->>'dni','cliente_nombre',op->>'cliente'),
   jsonb_build_array(jsonb_build_object('url',p_evidencia)),'PENDIENTE',actor,tarifa) RETURNING id INTO evento;
 INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,datos_snapshot,id_usuario)
   VALUES(evento,'OPERACION',p_id_operacion,op,actor);
 INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_cliente,id_usuario)
   VALUES(evento,'CLIENTE',(op->>'id_cliente')::bigint,actor);
 INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
   VALUES(evento,1,'REGISTRO','ENVIADO','Sustento sujeto a revision independiente',actor,'{}');
 RETURN jsonb_build_object('id',evento,'estado_evento','PENDIENTE');
END; $$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_pagos_deteccion(text,bigint,jsonb,text,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_pagos_deteccion(text,bigint,jsonb,text,uuid) TO authenticated;

NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_contexto','f_private_compensacion_pagos_ruta_permitida','f_private_compensacion_atencion_contexto','f_private_compensacion_cliente_nuevo_usuario','f_post_compensacion_atc_innovacion_registrar','f_private_compensacion_evento_contexto','f_get_compensacion_calificacion_operaciones','f_private_compensacion_tiktok_clientes','f_private_compensacion_calificacion_propia','f_post_compensacion_calificacion_publica','f_get_compensacion_calificaciones','f_post_tb_compensacion_evento_resolver','f_get_tb_compensacion_evento_tipo','f_private_compensacion_pagos_operacion','f_get_compensacion_pagos_operaciones','f_post_compensacion_pagos_deteccion')
ORDER BY n.nspname,p.proname;
