-- SQL113. Aplicar despues de SQL112. Rutas directas y retiro del acceso antiguo de Jefatura.
-- Sin cambios estructurales ni tarifas. Conserva identificadores/permisos de las tres capturas y referencias historicas.
BEGIN;

DO $$
DECLARE v_actor bigint; v_inactivo bigint; v_old bigint; v_new bigint; v_item record; v_permiso record;
BEGIN
  SELECT u.id INTO v_actor FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado
  WHERE u.auth_user_id=auth.uid() AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false)) AND upper(btrim(e.nombre))='ACTIVO' LIMIT 1;
  IF v_actor IS NULL THEN RAISE EXCEPTION 'SQL113 requiere sesion administrativa activa'; END IF;
  SELECT id INTO v_inactivo FROM public.tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1;
  IF v_inactivo IS NULL THEN RAISE EXCEPTION 'Falta estado INACTIVO'; END IF;
  LOCK TABLE public.tb_permiso_menu IN SHARE ROW EXCLUSIVE MODE;
  FOR v_item IN SELECT * FROM (VALUES
    ('/compensaciones/auditoria-activa/mal-flujo-safetypay','/compensaciones/mal-flujo-safetypay','Mal Flujo SafetyPay'),
    ('/compensaciones/auditoria-activa/conversacion-proceso','/compensaciones/conversacion-al-aire','Conversación al Aire'),
    ('/compensaciones/auditoria-activa/error-registro','/compensaciones/error-registro-codigo','Error en Registro o Código')
  ) x(anterior,nueva,nombre) LOOP
    SELECT id INTO v_old FROM public.tb_permiso_menu WHERE ruta=v_item.anterior ORDER BY id LIMIT 1;
    SELECT id INTO v_new FROM public.tb_permiso_menu WHERE ruta=v_item.nueva ORDER BY id LIMIT 1;
    IF v_old IS NOT NULL AND v_new IS NOT NULL THEN RAISE EXCEPTION 'Rutas duplicadas; revisar permisos antes de migrar: %',v_item.nueva; END IF;
    IF coalesce(v_old,v_new) IS NULL THEN RAISE EXCEPTION 'Falta menu de SQL111: %',v_item.anterior; END IF;
    UPDATE public.tb_permiso_menu SET ruta=v_item.nueva,nombre=v_item.nombre,id_usuario=v_actor WHERE id=coalesce(v_old,v_new);
  END LOOP;
  -- Retirar solo el acceso antiguo de jefes ordinarios, preservando otros roles.
  FOR v_permiso IN SELECT pu.id FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_usuario u ON u.id=pu.id_usuario AND u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false)
    JOIN public.tb_estado e ON e.id=pu.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE pm.ruta='/compensaciones/auditoria-activa'
  LOOP
    PERFORM public.f_patch_tb_permiso_usuario(p_id=>v_permiso.id,p_id_estado=>v_inactivo,p_id_usuario_registra=>v_actor);
  END LOOP;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_jefatura_ruta_permitida(p_ruta text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
SET search_path TO 'pg_catalog'
AS $function$
  SELECT coalesce(p_ruta NOT LIKE '/compensaciones/%' OR p_ruta=ANY(ARRAY[
    '/compensaciones/resumen','/compensaciones/colaboradores','/compensaciones/asistencia','/compensaciones/calificaciones',
    '/compensaciones/llamadas','/compensaciones/atenciones','/compensaciones/referidos',
    '/compensaciones/mal-flujo-safetypay','/compensaciones/conversacion-al-aire',
    '/compensaciones/error-registro-codigo',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/tiktok_live'
  ]::text[]),false);
$function$;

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

  -- Bloque 2: el rol administrativo no sustituye la asignacion del modulo.
  IF v_es_super_admin AND NOT coalesce(v_actor.flag_super_admin,false) AND (v_recurso IN('COLABORADORES','CONFIGURACION','ASISTENCIA','EVIDENCIAS','CATALOGO_EVIDENCIAS','LLAMADAS','REFERIDOS','CALIFICACIONES','TARJETAS','AUDITORIA','INCIDENCIAS') OR v_recurso LIKE 'BONO:%') THEN
    v_ruta:=CASE v_recurso WHEN 'COLABORADORES' THEN '/compensaciones/colaboradores' WHEN 'CONFIGURACION' THEN '/compensaciones/configuracion'
      WHEN 'INCIDENCIAS' THEN '/compensaciones/incidencias' WHEN 'ASISTENCIA' THEN '/compensaciones/asistencia' WHEN 'LLAMADAS' THEN '/compensaciones/llamadas' WHEN 'REFERIDOS' THEN '/compensaciones/referidos'
      WHEN 'CALIFICACIONES' THEN '/compensaciones/calificaciones' WHEN 'TARJETAS' THEN '/compensaciones/tarjetas-erroneas' WHEN 'AUDITORIA' THEN '/compensaciones/auditoria-activa'
      WHEN 'EVIDENCIAS' THEN '/compensaciones/evidencias' WHEN 'CATALOGO_EVIDENCIAS' THEN '/compensaciones/evidencias'
      ELSE '/compensaciones/otros-bonos/'||lower(substring(v_recurso FROM 6)) END;
    IF v_recurso='BONO:CUADRE_PERFECTO' THEN v_ruta:='/compensaciones/auditoria-activa'; END IF;
    IF v_recurso='BONO:RECUPERACION_CLIENTE' AND EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO' JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=v_actor.id AND pm.ruta='/compensaciones/otros-bonos/video_viral') THEN v_ruta:='/compensaciones/otros-bonos/video_viral'; END IF;
    IF v_recurso='CATALOGO_EVIDENCIAS' AND v_accion='CONSULTAR' THEN
      SELECT pm.ruta INTO v_ruta FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO' JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=v_actor.id AND (pm.ruta IN('/compensaciones/evidencias','/compensaciones/calificaciones','/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/tarjetas-erroneas') OR pm.ruta LIKE '/compensaciones/otros-bonos/%') ORDER BY pm.id LIMIT 1;
    END IF;
    IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=v_actor.id AND pm.ruta=v_ruta) THEN RAISE EXCEPTION 'No tiene acceso administrativo a la opcion %',v_ruta; END IF;
  END IF;
  -- SQL98: exact menu permission also for administrative salaries/closing.
  IF v_es_super_admin AND NOT coalesce(v_actor.flag_super_admin,false)
     AND v_recurso IN('LIQUIDACIONES','CIERRES') THEN
    v_ruta:=CASE v_recurso WHEN 'LIQUIDACIONES' THEN '/compensaciones/liquidaciones' ELSE '/compensaciones/cierres' END;
    IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu
      JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=v_actor.id AND pm.ruta=v_ruta) THEN
      RAISE EXCEPTION 'No tiene acceso administrativo a la opcion %',v_ruta;
    END IF;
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

  IF v_actor.id_rol=6 THEN
    PERFORM public.f_private_compensacion_marketing_perfil(v_id_colaborador);
    IF v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA','CATALOGO_EVIDENCIAS','REFERIDOS','BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:VIDEO_VIRAL','BONO:RECUPERACION_CLIENTE','BONO:ALERTA_TEMPRANA') OR v_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR') THEN
      RAISE EXCEPTION 'Marketing: capturas propias con revision independiente';
    END IF;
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
  IF v_actor.id_rol IN(2,6) AND v_recurso='MIS_BONOS' THEN v_ruta:='/compensaciones/resumen'; END IF;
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
  -- JEFATURA_PDF_110: dependencias internas de lectura y captura Caza-Errores.
  IF v_actor.id_rol=3 THEN
    IF v_recurso='INCIDENCIAS' THEN
      -- Las capturas independientes autorizan el recurso compartido.
      SELECT pm.ruta INTO v_ruta FROM public.tb_permiso_usuario pu
      JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=v_actor.id AND pm.ruta IN (
        '/compensaciones/mal-flujo-safetypay','/compensaciones/conversacion-al-aire','/compensaciones/error-registro-codigo'
      ) ORDER BY pm.id LIMIT 1;
      IF v_ruta IS NULL THEN RAISE EXCEPTION 'No tiene acceso a las capturas de hallazgos'; END IF;
    END IF;
    IF v_recurso IN('MIS_BONOS','BONO:BONO_PUNTUALIDAD','BONO:LIDERAZGO_SUBORDINADO') THEN
      IF v_accion<>'CONSULTAR' THEN RAISE EXCEPTION 'El concepto automatico solo se consulta desde el resumen'; END IF;
      v_ruta:='/compensaciones/resumen';
    END IF;
    IF v_recurso='CATALOGO_EVIDENCIAS' AND v_accion='CONSULTAR' THEN
      SELECT pm.ruta INTO v_ruta FROM public.tb_permiso_usuario pu
      JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=v_actor.id AND public.f_private_compensacion_jefatura_ruta_permitida(pm.ruta)
        AND pm.ruta IN('/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/calificaciones',
          '/compensaciones/otros-bonos/tiktok_live','/compensaciones/otros-bonos/propuesta_innovacion',
          '/compensaciones/otros-bonos/meta_sede_safetypay') ORDER BY pm.id LIMIT 1;
      IF v_ruta IS NULL THEN RAISE EXCEPTION 'No tiene acceso al catalogo de capturas'; END IF;
    END IF;
  END IF;
  IF v_actor.id_rol=3 AND NOT public.f_private_compensacion_jefatura_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La opcion no corresponde a las responsabilidades de Jefatura';
  END IF;
  IF v_actor.id_rol=5 AND NOT public.f_private_compensacion_facturacion_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La opcion no corresponde a las responsabilidades de Facturacion';
  END IF;
  -- El catálogo es una dependencia de las capturas específicas, no una entrada
  -- a Todos los Registros. Resolverlo desde una ruta vigente realmente asignada.
  IF v_actor.id_rol IN(2,4,6) AND v_recurso='CATALOGO_EVIDENCIAS' AND v_accion='CONSULTAR' THEN
    SELECT pm.ruta INTO v_ruta FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_actor.id AND CASE WHEN v_actor.id_rol=6 THEN public.f_private_compensacion_marketing_ruta_permitida(pm.ruta::text) WHEN v_actor.id_rol=2 THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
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
  IF v_actor.id_rol=3 AND v_recurso IN('INCIDENCIAS','AUDITORIA') THEN
    v_capacidades:=v_capacidades||jsonb_build_object('puede_registrar',true,'puede_editar',true,
      'puede_revisar',false,'puede_aprobar',false);
  END IF;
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
  IF v_actor.id_rol=6 THEN
    v_capacidades:=jsonb_build_object('puede_consultar',true,'puede_registrar',v_recurso IN('ASISTENCIA','REFERIDOS','BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:VIDEO_VIRAL','BONO:RECUPERACION_CLIENTE','BONO:ALERTA_TEMPRANA'),
      'puede_editar',v_recurso IN('REFERIDOS','BONO:PROPUESTA_INNOVACION','BONO:VIDEO_VIRAL','BONO:RECUPERACION_CLIENTE','BONO:ALERTA_TEMPRANA'),'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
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

CREATE OR REPLACE FUNCTION public.f_private_compensacion_caza_errores_sin_evidencia(p_id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento e
    WHERE e.id=p_id AND e.datos->>'flujo'='CAZA_ERRORES_V1'
      AND EXISTS (
        SELECT 1 FROM public.tb_compensacion_evento o
        WHERE o.datos->>'flujo'='CAZA_ERRORES_V1'
          AND o.datos->>'ruta_captura' IN (
            '/compensaciones/mal-flujo-safetypay','/compensaciones/conversacion-al-aire','/compensaciones/error-registro-codigo',
            '/compensaciones/auditoria-activa/mal-flujo-safetypay',
            '/compensaciones/auditoria-activa/conversacion-proceso',
            '/compensaciones/auditoria-activa/error-registro'
          ) AND (o.id=e.id OR EXISTS (
            SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v
            WHERE v.id_evento_origen=o.id AND v.id_evento_consecuencia=e.id
          ))
      )
  );
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_caza_errores(
  p_ruta text,
  p_id_tipo_evento bigint,
  p_id_penalidad_tipo bigint,
  p_id_colaborador_responsable bigint,
  p_fecha_evento timestamptz,
  p_motivo text,
  p_titulo text,
  p_evidencia jsonb,
  p_referencias jsonb,
  p_clave_origen text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,auth
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_usuario bigint;
  v_id_colaborador bigint;
  v_codigo text;
  v_codigos text[];
  v_id_cliente bigint;
  v_documento text;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_resultado jsonb;
  v_id_evento bigint;
  v_id_comision bigint;
  v_numero_paso integer;
BEGIN
  IF p_ruta NOT IN(
    '/compensaciones/mal-flujo-safetypay',
    '/compensaciones/conversacion-al-aire',
    '/compensaciones/error-registro-codigo'
  ) THEN RAISE EXCEPTION 'La opcion de Caza de Errores no es valida'; END IF;

  v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');
  IF (v_contexto->>'alcance')<>'SEDE' THEN RAISE EXCEPTION 'Solo Jefatura puede registrar Caza de Errores'; END IF;
  v_id_usuario:=(v_contexto->>'id_usuario')::bigint;
  v_id_colaborador:=(v_contexto->>'id_colaborador')::bigint;
  IF NOT EXISTS(
    SELECT 1 FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_id_usuario AND pm.ruta=p_ruta
  ) THEN RAISE EXCEPTION 'No tiene permiso para esta opcion de registro'; END IF;

  v_codigos:=CASE p_ruta
    WHEN '/compensaciones/mal-flujo-safetypay' THEN ARRAY['ATC_MAL_FLUJO']::text[]
    WHEN '/compensaciones/conversacion-al-aire' THEN ARRAY['ATC_ABANDONO_CHAT','ATC_PROCESO_AIRE']::text[]
    WHEN '/compensaciones/error-registro-codigo' THEN ARRAY['ATC_ERROR_DATOS','ATC_ERROR_REGISTRO']::text[]
  END;
  SELECT pt.codigo INTO v_codigo
  FROM public.tb_compensacion_penalidad_tipo pt
  JOIN public.tb_estado ep ON ep.id=pt.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
  WHERE pt.id=p_id_penalidad_tipo AND pt.codigo=ANY(v_codigos) AND pt.monto_bono_reportante IS NOT NULL;
  IF v_codigo IS NULL THEN RAISE EXCEPTION 'El concepto no corresponde a la opcion o fecha seleccionada'; END IF;

  SELECT t.* INTO v_tipo FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado et ON et.id=t.id_estado AND upper(btrim(et.nombre))='ACTIVO'
  WHERE t.id=p_id_tipo_evento AND t.codigo='AUDITORIA_ACTIVA';
  IF v_tipo.id IS NULL THEN RAISE EXCEPTION 'El reporte debe ser de Auditoria Activa'; END IF;

  IF jsonb_typeof(p_referencias)<>'array' THEN RAISE EXCEPTION 'Debe incluir la referencia validada del cliente'; END IF;
  SELECT nullif(r->>'id_cliente','')::bigint, nullif(btrim(r->>'identificador_externo'),'')
    INTO v_id_cliente,v_documento
  FROM jsonb_array_elements(p_referencias) r
  WHERE r->>'tipo_referencia'='CLIENTE' LIMIT 1;
  IF v_id_cliente IS NULL OR v_documento !~ '^[0-9]{8}$' OR NOT EXISTS(
    SELECT 1 FROM public.tb_cliente c JOIN public.tb_estado ec ON ec.id=c.id_estado
    WHERE c.id=v_id_cliente AND c.numero_documento=v_documento AND upper(btrim(ec.nombre))='ACTIVO'
  ) THEN RAISE EXCEPTION 'El DNI debe pertenecer a un cliente registrado y activo'; END IF;
  IF p_fecha_evento IS NULL OR coalesce(length(btrim(p_motivo)),0)<5
     OR coalesce(length(btrim(p_titulo)),0)=0 OR coalesce(length(btrim(p_clave_origen)),0)=0 THEN
    RAISE EXCEPTION 'Completa observaciones, fecha y clave del reporte';
  END IF;
  -- Concepto, observaciones y Notas sustentan la captura; adjuntos opcionales.
  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia)<>'array' THEN
    RAISE EXCEPTION 'La evidencia debe ser un arreglo JSON';
  END IF;
  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,p_id_colaborador_responsable,(p_fecha_evento AT TIME ZONE 'America/Lima')::date,false)
     OR p_id_colaborador_responsable=v_id_colaborador THEN
    RAISE EXCEPTION 'Selecciona un colaborador ATC vigente de tu sede';
  END IF;

  SELECT * INTO v_penalidad FROM public.tb_compensacion_penalidad_tipo WHERE id=p_id_penalidad_tipo;
  v_resultado:=public.f_post_tb_compensacion_incidencia(
    p_id_tipo_evento,p_id_penalidad_tipo,p_id_colaborador_responsable,p_fecha_evento,p_motivo,
    v_id_colaborador,p_titulo::varchar,p_evidencia,p_referencias,p_clave_origen::varchar,'MANUAL'
  );
  v_id_evento:=(v_resultado->>'id')::bigint;
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=v_id_evento FOR UPDATE;
  UPDATE public.tb_compensacion_evento
  SET datos=datos||jsonb_build_object(
    'flujo','CAZA_ERRORES_V1','ruta_captura',p_ruta,'codigo_concepto',v_codigo,
    'penalidad_tipo_snapshot',coalesce(datos->'penalidad_tipo_snapshot','{}'::jsonb)||jsonb_build_object('monto_bono_reportante',0)
  )
  WHERE id=v_id_evento;

  -- La comisión es una decisión administrativa y un evento económico independiente.
  IF coalesce(v_penalidad.monto_bono_reportante,0)>0 AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v
    WHERE v.id_evento_origen=v_id_evento AND v.tipo_consecuencia='COMISION_JEFE'
  ) THEN
    INSERT INTO public.tb_compensacion_evento(
      id_tipo_evento,id_colaborador_beneficiario,id_colaborador_responsable,
      id_sucursal_origen,id_sucursal_responsable,id_penalidad_tipo,
      fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,
      estado_evento,id_usuario_registra
    ) VALUES(
      v_evento.id_tipo_evento,v_id_colaborador,v_id_colaborador,
      v_evento.id_sucursal_origen,v_evento.id_sucursal_responsable,v_penalidad.id,
      v_evento.fecha_evento,v_evento.periodo_imputacion,'MANUAL','CAZA_COMISION:'||v_id_evento::text,
      'Comisión de Auditoría Activa','Comisión prevista por el hallazgo '||v_id_evento::text,
      jsonb_build_object('flujo','CAZA_ERRORES_V1','consecuencia','COMISION_JEFE','id_evento_origen',v_id_evento,
        'penalidad_tipo_snapshot',to_jsonb(v_penalidad)||jsonb_build_object(
          'codigo','COMISION_AUDITORIA_ACTIVA','nombre','Comisión de Auditoría Activa',
          'monto_referencia',0,'monto_bono_reportante',v_penalidad.monto_bono_reportante,'requiere_respuesta',false)),
      v_evento.evidencia,'BORRADOR',v_id_usuario
    ) RETURNING id INTO v_id_comision;
    INSERT INTO public.tb_compensacion_caza_errores_vinculo(
      id_evento_origen,id_evento_consecuencia,tipo_consecuencia,id_usuario_registra
    ) VALUES(v_id_evento,v_id_comision,'COMISION_JEFE',v_id_usuario);
    SELECT coalesce(max(numero_paso),0)+1 INTO v_numero_paso
      FROM public.tb_compensacion_evento_revision WHERE id_evento=v_id_comision;
    INSERT INTO public.tb_compensacion_evento_revision(
      id_evento,numero_paso,etapa,decision,id_usuario_revisor,datos_decision
    ) VALUES(v_id_comision,v_numero_paso,'REPORTE','BORRADOR',v_id_usuario,
      jsonb_build_object('id_evento_origen',v_id_evento,'tipo_consecuencia','COMISION_JEFE'));
  END IF;
  RETURN v_resultado;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_caza_errores_enviar(p_ruta text,p_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,auth
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_usuario bigint;
  v_codigo text;
  v_codigo_evento text;
  v_resultado jsonb;
  v_hijo bigint;
  v_paso integer;
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');
  v_id_usuario:=(v_contexto->>'id_usuario')::bigint;
  IF p_ruta NOT IN('/compensaciones/mal-flujo-safetypay','/compensaciones/conversacion-al-aire','/compensaciones/error-registro-codigo')
     OR NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
       JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
       WHERE pu.id_usuario=v_id_usuario AND pm.ruta=p_ruta) THEN
    RAISE EXCEPTION 'No tiene permiso para enviar esta opcion';
  END IF;
  SELECT pt.codigo,te.codigo INTO v_codigo,v_codigo_evento
  FROM public.tb_compensacion_evento ev
  JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
  JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
  WHERE ev.id=p_id AND ev.id_usuario_registra=v_id_usuario AND ev.estado_evento='BORRADOR';
  IF v_codigo_evento IS DISTINCT FROM 'AUDITORIA_ACTIVA' THEN RAISE EXCEPTION 'El borrador no corresponde a un hallazgo propio de Caza de Errores'; END IF;
  IF NOT ((p_ruta='/compensaciones/mal-flujo-safetypay' AND v_codigo='ATC_MAL_FLUJO')
      OR (p_ruta='/compensaciones/conversacion-al-aire' AND v_codigo IN('ATC_ABANDONO_CHAT','ATC_PROCESO_AIRE'))
      OR (p_ruta='/compensaciones/error-registro-codigo' AND v_codigo IN('ATC_ERROR_DATOS','ATC_ERROR_REGISTRO'))) THEN
    RAISE EXCEPTION 'El concepto del borrador no corresponde a esta ruta';
  END IF;
  v_resultado:=public.f_post_tb_compensacion_incidencia_enviar(p_id,NULL);
  SELECT id_evento_consecuencia INTO v_hijo FROM public.tb_compensacion_caza_errores_vinculo
    WHERE id_evento_origen=p_id AND tipo_consecuencia='COMISION_JEFE';
  IF v_hijo IS NOT NULL THEN
    UPDATE public.tb_compensacion_evento SET estado_evento='PENDIENTE',fecha_actualizacion=now() WHERE id=v_hijo AND estado_evento='BORRADOR';
    SELECT coalesce(max(numero_paso),0)+1 INTO v_paso FROM public.tb_compensacion_evento_revision WHERE id_evento=v_hijo;
    INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,id_usuario_revisor,datos_decision)
    VALUES(v_hijo,v_paso,'REPORTE','ENVIADO',v_id_usuario,jsonb_build_object('id_evento_origen',p_id,'tipo_consecuencia','COMISION_JEFE'));
  END IF;
  RETURN v_resultado;
END;
$function$;

NOTIFY pgrst,'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
 pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_jefatura_ruta_permitida','f_private_compensacion_contexto','f_private_compensacion_caza_errores_sin_evidencia','f_post_compensacion_caza_errores','f_post_compensacion_caza_errores_enviar')
ORDER BY n.nspname,p.proname;
