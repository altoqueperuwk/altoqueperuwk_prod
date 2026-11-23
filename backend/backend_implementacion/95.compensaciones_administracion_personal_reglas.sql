-- Administracion bloque 2. Requiere SQL94. Sin nuevas tablas ni tarifas.
CREATE OR REPLACE FUNCTION public.f_get_tb_navegacion_x_usuario(p_id_usuario bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_es_super_admin boolean := false;
  v_es_jefe_tienda boolean := false;
  v_usuario jsonb := '{}'::jsonb;
  v_nombres text[];
  v_rutas text[];
  v_menus jsonb := '[]'::jsonb;
BEGIN
  IF p_id_usuario IS NULL OR (
    coalesce(auth.role(), '') <> 'service_role'
    AND NOT EXISTS (
      SELECT 1 FROM public.tb_usuario actor
      JOIN public.tb_estado estado ON estado.id=actor.id_estado AND upper(btrim(estado.nombre))='ACTIVO'
      WHERE actor.id=p_id_usuario
        AND (actor.auth_user_id=auth.uid() OR lower(actor.email)=lower(coalesce(auth.jwt()->>'email','')))
    )
  ) THEN
    RAISE EXCEPTION 'Solo puedes consultar la navegación de tu propia sesión';
  END IF;

  SELECT jsonb_build_object('id',u.id,'nombre',u.nombre,'email',u.email,'flag_super_admin',u.flag_super_admin),
    coalesce(u.flag_super_admin,false),(u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false))
  INTO v_usuario,v_es_super_admin,v_es_jefe_tienda
  FROM public.tb_usuario u WHERE u.id=p_id_usuario;
  IF v_usuario='{}'::jsonb THEN RETURN jsonb_build_object('usuario',NULL,'menus','[]'::jsonb,'rutas_permitidas','[]'::jsonb,'nombres_permitidos','[]'::jsonb); END IF;

  -- Rama exclusiva ATC: permisos por ID/ruta, sin expandir por nombre compartido.
  -- Los aliases URL se resuelven antes de cargar la pagina antigua en frontend.
  IF NOT v_es_super_admin AND EXISTS (
    SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol IN(1,2,4,6)
  ) THEN
    WITH permitidos AS (
      SELECT pm.* FROM public.tb_permiso_menu pm
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE (pm.ruta IS NULL OR (pm.ruta<>'/atencion/mi-enlace-qr'
        AND (CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=1) THEN true WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=6)
        THEN public.f_private_compensacion_marketing_ruta_permitida(pm.ruta::text)
        WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=2)
        THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
        ELSE public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) END)))
        AND EXISTS (SELECT 1 FROM public.tb_permiso_usuario pu
          JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
          WHERE pu.id_usuario=p_id_usuario AND pu.id_permiso_menu=pm.id)
    ), visibles AS (
      SELECT p.* FROM permitidos p
      UNION
      SELECT pm.* FROM public.tb_permiso_menu pm
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pm.ruta IS NULL AND EXISTS(SELECT 1 FROM permitidos c WHERE c.id_padre=pm.id)
    )
    SELECT coalesce(jsonb_agg(jsonb_build_object('id',r.id,'nombre',r.nombre,'ruta',r.ruta,
      'icono',r.icono,'orden',r.orden,'children',coalesce((
        SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre,'ruta',c.ruta,
          'icono',c.icono,'orden',c.orden) ORDER BY c.orden,c.id)
        FROM visibles c WHERE c.id_padre=r.id),'[]'::jsonb)) ORDER BY r.orden,r.id),'[]'::jsonb)
    INTO v_menus FROM visibles r WHERE r.id_padre IS NULL;
    SELECT array_agg(pm.nombre ORDER BY pm.orden,pm.id),array_agg(pm.ruta ORDER BY pm.orden,pm.id)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pm.ruta<>'/atencion/mi-enlace-qr'
      AND (CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=1) THEN true WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=6)
        THEN public.f_private_compensacion_marketing_ruta_permitida(pm.ruta::text)
        WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=2)
        THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
        ELSE public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) END)
      AND EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu
        JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
        WHERE pu.id_usuario=p_id_usuario AND pu.id_permiso_menu=pm.id);
    RETURN jsonb_build_object('usuario',v_usuario,'menus',v_menus,
      'rutas_permitidas',to_jsonb(coalesce(v_rutas,ARRAY[]::text[])),
      'nombres_permitidos',to_jsonb(coalesce(v_nombres,ARRAY[]::text[])));
  END IF;

  IF v_es_super_admin THEN
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden,pm.id),NULL),array_remove(array_agg(pm.ruta ORDER BY pm.orden,pm.id),NULL)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO');
  ELSE
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden,pm.id),NULL),array_remove(array_agg(pm.ruta ORDER BY pm.orden,pm.id),NULL)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    LEFT JOIN public.tb_permiso_usuario pu ON pu.id_permiso_menu=pm.id AND pu.id_usuario=p_id_usuario
      AND pu.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
      AND (pu.id IS NOT NULL OR (v_es_jefe_tienda AND pm.ruta='/sistema/permiso-usuario'));
  END IF;

  WITH permitidos AS (
    SELECT DISTINCT pm.* FROM public.tb_permiso_menu pm
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
      AND (v_es_super_admin OR pm.nombre=ANY(coalesce(v_nombres,ARRAY[]::text[])) OR pm.id IN (
        SELECT child.id_padre FROM public.tb_permiso_menu child
        WHERE child.nombre=ANY(coalesce(v_nombres,ARRAY[]::text[])) AND child.id_padre IS NOT NULL))
  ), raices AS (SELECT p.* FROM permitidos p WHERE p.id_padre IS NULL)
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',r.id,'nombre',r.nombre,'ruta',r.ruta,'icono',r.icono,'orden',r.orden,
    'children',coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre,'ruta',c.ruta,'icono',c.icono,'orden',c.orden)
      ORDER BY c.orden,c.id) FROM permitidos c WHERE c.id_padre=r.id),'[]'::jsonb)) ORDER BY r.orden,r.id),'[]'::jsonb)
  INTO v_menus FROM raices r;
  RETURN jsonb_build_object('usuario',v_usuario,'menus',coalesce(v_menus,'[]'::jsonb),
    'rutas_permitidas',to_jsonb(coalesce(v_rutas,ARRAY[]::text[])),
    'nombres_permitidos',to_jsonb(coalesce(v_nombres,ARRAY[]::text[])));
END;
$function$
;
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
  IF v_es_super_admin AND NOT coalesce(v_actor.flag_super_admin,false) AND v_recurso IN('COLABORADORES','CONFIGURACION','ASISTENCIA') THEN
    v_ruta:=CASE v_recurso WHEN 'COLABORADORES' THEN '/compensaciones/colaboradores' WHEN 'CONFIGURACION' THEN '/compensaciones/configuracion' ELSE '/compensaciones/asistencia' END;
    IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=v_actor.id AND pm.ruta=v_ruta) THEN RAISE EXCEPTION 'No tiene acceso administrativo a la opcion %',v_ruta; END IF;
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
$function$
;
CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_asignacion_cambio(p_id_colaborador bigint, p_id_cargo bigint, p_id_sucursal bigint, p_id_jornada bigint, p_id_plan bigint, p_fecha_inicio date, p_modalidad character varying DEFAULT 'PRESENCIAL'::character varying, p_observacion text DEFAULT NULL::text, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_alcance character varying;
  v_id_sucursal_alcance bigint;
  v_colaborador public.tb_compensacion_colaborador%ROWTYPE;
  v_actual public.tb_compensacion_asignacion%ROWTYPE;
  v_id_estado bigint;
  v_id bigint;
BEGIN
  IF p_fecha_inicio IS NULL THEN
    RAISE EXCEPTION 'La fecha de inicio es obligatoria';
  END IF;

  SELECT *
  INTO v_colaborador
  FROM public.tb_compensacion_colaborador
  WHERE id = p_id_colaborador
  FOR UPDATE;

  IF v_colaborador.id IS NULL THEN
    RAISE EXCEPTION 'El colaborador no existe';
  END IF;

  v_contexto := public.f_private_compensacion_contexto(
    'COLABORADORES',
    'EDITAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  IF v_alcance = 'PROPIO' THEN
    RAISE EXCEPTION 'Un acceso propio no puede modificar asignaciones laborales';
  END IF;

  IF p_fecha_inicio < v_colaborador.fecha_ingreso THEN
    RAISE EXCEPTION 'La asignacion no puede iniciar antes del ingreso del colaborador';
  END IF;

  IF v_colaborador.fecha_cese IS NOT NULL
     AND p_fecha_inicio > v_colaborador.fecha_cese THEN
    RAISE EXCEPTION 'La asignacion no puede iniciar despues del cese del colaborador';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.estado_periodo IN('APROBADO','CERRADO')
      AND p_fecha_inicio BETWEEN pe.fecha_inicio AND pe.fecha_fin
  ) THEN
    RAISE EXCEPTION 'No se puede modificar una asignacion dentro de un periodo cerrado';
  END IF;

  SELECT a.*
  INTO v_actual
  FROM public.tb_compensacion_asignacion a
  WHERE a.id_colaborador = p_id_colaborador
    AND a.fecha_inicio <= p_fecha_inicio
    AND (a.fecha_fin IS NULL OR a.fecha_fin >= p_fecha_inicio)
  ORDER BY a.fecha_inicio DESC, a.id DESC
  LIMIT 1
  FOR UPDATE;

  IF v_actual.id IS NOT NULL
     AND v_actual.fecha_inicio = p_fecha_inicio
     AND EXISTS (
       SELECT 1
       FROM public.tb_compensacion_periodo pe
       WHERE pe.estado_periodo IN('APROBADO','CERRADO')
         AND daterange(pe.fecha_inicio, pe.fecha_fin, '[]')
             && daterange(
               v_actual.fecha_inicio,
               COALESCE(v_actual.fecha_fin, 'infinity'::date),
               '[]'
             )
     ) THEN
    RAISE EXCEPTION 'No se puede corregir una asignacion que alcanza periodos cerrados';
  END IF;

  IF EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo pe ON pe.id=l.id_periodo
    WHERE l.id_colaborador=p_id_colaborador AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA') AND pe.fecha_fin>=p_fecha_inicio) THEN
    RAISE EXCEPTION 'La asignacion afecta un sueldo aprobado; usa una vigencia posterior';
  END IF;
  IF v_actual.id IS NOT NULL AND v_actual.fecha_inicio=p_fecha_inicio AND EXISTS(
    SELECT 1 FROM public.tb_asistencia_jornada WHERE id_asignacion=v_actual.id) THEN
    RAISE EXCEPTION 'La asignacion ya tiene asistencia; registra un cambio con vigencia posterior';
  END IF;
  IF v_alcance = 'SEDE' AND (
    v_actual.id IS NULL
    OR v_actual.id_sucursal IS DISTINCT FROM v_id_sucursal_alcance
    OR p_id_sucursal IS DISTINCT FROM v_id_sucursal_alcance
  ) THEN
    RAISE EXCEPTION 'Un acceso de sede no puede trasladar colaboradores entre sedes';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_cargo WHERE id = p_id_cargo AND id_estado IN(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO')
  ) THEN
    RAISE EXCEPTION 'El cargo seleccionado no existe';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_sucursal WHERE id = p_id_sucursal AND id_estado IN(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO')
  ) THEN
    RAISE EXCEPTION 'La sucursal seleccionada no existe';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_jornada WHERE id = p_id_jornada AND id_estado IN(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO')
  ) THEN
    RAISE EXCEPTION 'La jornada seleccionada no existe';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_plan WHERE id = p_id_plan AND id_estado IN(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO')
  ) THEN
    RAISE EXCEPTION 'El plan seleccionado no existe';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (
      SELECT e.id
      FROM public.tb_estado e
      WHERE UPPER(e.nombre) = 'ACTIVO'
      ORDER BY e.id
      LIMIT 1
    )
  )
  INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar la asignacion';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_asignacion a
    WHERE a.id_colaborador = p_id_colaborador
      AND a.id IS DISTINCT FROM v_actual.id
      AND daterange(
        a.fecha_inicio,
        COALESCE(a.fecha_fin, 'infinity'::date),
        '[]'
      ) && daterange(p_fecha_inicio, 'infinity'::date, '[]')
  ) THEN
    RAISE EXCEPTION 'Existe otra asignacion que se superpone con la nueva vigencia';
  END IF;

  IF v_actual.id IS NOT NULL AND v_actual.fecha_inicio = p_fecha_inicio THEN
    UPDATE public.tb_compensacion_asignacion
    SET id_cargo = p_id_cargo,
        id_sucursal = p_id_sucursal,
        id_jornada = p_id_jornada,
        id_plan = p_id_plan,
        modalidad = UPPER(TRIM(COALESCE(p_modalidad, modalidad))),
        observacion = NULLIF(TRIM(p_observacion), ''),
        id_estado = v_id_estado,
        id_usuario = v_id_actor,
        fecha_actualizacion = now()
    WHERE id = v_actual.id
    RETURNING id INTO v_id;
  ELSE
    IF v_actual.id IS NOT NULL THEN
      UPDATE public.tb_compensacion_asignacion
      SET fecha_fin = p_fecha_inicio - 1,
          id_usuario = v_id_actor,
          fecha_actualizacion = now()
      WHERE id = v_actual.id;
    END IF;

    INSERT INTO public.tb_compensacion_asignacion (
      id_colaborador,
      id_cargo,
      id_sucursal,
      id_jornada,
      id_plan,
      fecha_inicio,
      modalidad,
      observacion,
      id_estado,
      id_usuario
    ) VALUES (
      p_id_colaborador,
      p_id_cargo,
      p_id_sucursal,
      p_id_jornada,
      p_id_plan,
      p_fecha_inicio,
      UPPER(TRIM(COALESCE(p_modalidad, 'PRESENCIAL'))),
      NULLIF(TRIM(p_observacion), ''),
      v_id_estado,
      v_id_actor
    )
    RETURNING id INTO v_id;
  END IF;

  RETURN (
    SELECT jsonb_build_object(
      'id', a.id,
      'id_colaborador', a.id_colaborador,
      'id_cargo', a.id_cargo,
      'id_sucursal', a.id_sucursal,
      'id_jornada', a.id_jornada,
      'id_plan', a.id_plan,
      'fecha_inicio', a.fecha_inicio,
      'fecha_fin', a.fecha_fin,
      'modalidad', a.modalidad,
      'id_estado', a.id_estado,
      'mensaje', CASE
        WHEN v_actual.id IS NOT NULL AND v_actual.fecha_inicio = p_fecha_inicio
          THEN 'Asignacion corregida correctamente'
        ELSE 'Cambio de asignacion registrado correctamente'
      END
    )
    FROM public.tb_compensacion_asignacion a
    WHERE a.id = v_id
  );
END;
$function$
;
CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_solicitud_resolver(p_id bigint, p_decision character varying, p_motivo_resolucion text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_solicitud public.tb_asistencia_solicitud%ROWTYPE;
  v_jornada public.tb_asistencia_jornada%ROWTYPE;
  v_horario public.tb_compensacion_jornada%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_decision character varying := UPPER(TRIM(p_decision));
  v_entrada_real timestamp with time zone;
  v_salida_real timestamp with time zone;
  v_estado_dia character varying;
  v_observacion text;
  v_minutos_tardanza integer;
  v_minutos_trabajados integer;
  v_cambio_horario boolean;
BEGIN
  SELECT * INTO v_solicitud
  FROM public.tb_asistencia_solicitud
  WHERE id = p_id
  FOR UPDATE;

  IF v_solicitud.id IS NULL THEN
    RAISE EXCEPTION 'La solicitud de asistencia no existe';
  END IF;

  IF v_solicitud.estado_solicitud <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'La solicitud ya fue resuelta o anulada';
  END IF;

  IF v_decision IS NULL OR v_decision NOT IN ('APROBADA', 'RECHAZADA') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADA o RECHAZADA';
  END IF;

  IF NULLIF(TRIM(p_motivo_resolucion), '') IS NULL THEN
    RAISE EXCEPTION 'El motivo de resolucion es obligatorio';
  END IF;

  SELECT * INTO v_jornada
  FROM public.tb_asistencia_jornada
  WHERE id = v_solicitud.id_jornada
  FOR UPDATE;

  IF v_jornada.id IS NULL THEN
    RAISE EXCEPTION 'La jornada asociada ya no existe';
  END IF;

  v_contexto := public.f_private_asistencia_validar_colaborador(
    v_solicitud.id_colaborador,
    'APROBAR',
    v_jornada.fecha
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_solicitud.id_usuario_solicita = v_id_actor OR v_solicitud.id_colaborador = nullif(v_contexto->>'id_colaborador','')::bigint THEN
    RAISE EXCEPTION 'El solicitante no puede resolver su propia correccion';
  END IF;

  IF NOT COALESCE((v_contexto ->> 'es_super_admin')::boolean,false) AND NOT (
      v_contexto->>'alcance'='SEDE' AND v_solicitud.id_colaborador IS DISTINCT FROM (v_contexto->>'id_colaborador')::bigint
      AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario
        WHERE c.id=v_solicitud.id_colaborador AND u.id_rol NOT IN (1,3))) THEN
    RAISE EXCEPTION 'Solo administracion o Jefatura para su equipo vigente puede resolver correcciones';
  END IF;

  IF v_decision = 'APROBADA' AND EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.estado_periodo IN('APROBADO','CERRADO')
      AND v_jornada.fecha BETWEEN pe.fecha_inicio AND pe.fecha_fin
  ) THEN
    RAISE EXCEPTION 'No se puede aprobar una correccion sobre un periodo cerrado';
  END IF;

  IF v_decision = 'APROBADA'
     AND COALESCE((v_solicitud.valores_actuales ->> 'version')::integer, 0)
         <> v_jornada.version THEN
    RAISE EXCEPTION
      'La jornada cambio despues de crear la solicitud; anule y registre una nueva correccion';
  END IF;

  IF v_decision = 'APROBADA' THEN
    IF EXISTS (SELECT 1 FROM jsonb_each(v_solicitud.valores_solicitados) x
      WHERE x.key IN ('ingreso_justificado','salida_justificada','dia_justificado')
        AND jsonb_typeof(x.value) <> 'boolean') THEN
      RAISE EXCEPTION 'Las justificaciones deben ser valores booleanos';
    END IF;
    v_horario := public.f_private_compensacion_horario_asignacion(v_jornada.id_asignacion,v_jornada.fecha);

    IF v_horario.id IS NULL THEN
      RAISE EXCEPTION 'No se encontro el horario de la jornada';
    END IF;

    v_cambio_horario := v_solicitud.valores_solicitados ? 'entrada_real'
      OR v_solicitud.valores_solicitados ? 'salida_real';

    IF v_solicitud.valores_solicitados ? 'entrada_real' THEN
      IF v_solicitud.valores_solicitados ->> 'entrada_real' IS NULL THEN
        v_entrada_real := NULL;
      ELSE
        IF (v_solicitud.valores_solicitados ->> 'entrada_real')
           !~ '(Z|[+-][0-9]{2}:[0-9]{2})$' THEN
          RAISE EXCEPTION 'La entrada solicitada debe incluir zona horaria';
        END IF;
        BEGIN
          v_entrada_real := (
            v_solicitud.valores_solicitados ->> 'entrada_real'
          )::timestamp with time zone;
        EXCEPTION WHEN OTHERS THEN
          RAISE EXCEPTION 'La entrada solicitada no tiene un formato valido';
        END;
      END IF;
    ELSE
      v_entrada_real := v_jornada.entrada_real;
    END IF;

    IF v_solicitud.valores_solicitados ? 'salida_real' THEN
      IF v_solicitud.valores_solicitados ->> 'salida_real' IS NULL THEN
        v_salida_real := NULL;
      ELSE
        IF (v_solicitud.valores_solicitados ->> 'salida_real')
           !~ '(Z|[+-][0-9]{2}:[0-9]{2})$' THEN
          RAISE EXCEPTION 'La salida solicitada debe incluir zona horaria';
        END IF;
        BEGIN
          v_salida_real := (
            v_solicitud.valores_solicitados ->> 'salida_real'
          )::timestamp with time zone;
        EXCEPTION WHEN OTHERS THEN
          RAISE EXCEPTION 'La salida solicitada no tiene un formato valido';
        END;
      END IF;
    ELSE
      v_salida_real := v_jornada.salida_real;
    END IF;

    IF v_entrada_real IS NOT NULL
       AND v_salida_real IS NOT NULL
       AND v_salida_real < v_entrada_real THEN
      RAISE EXCEPTION 'La salida corregida no puede ser anterior a la entrada';
    END IF;

    IF v_solicitud.valores_solicitados ? 'estado_dia' THEN
      v_estado_dia := UPPER(NULLIF(TRIM(
        v_solicitud.valores_solicitados ->> 'estado_dia'
      ), ''));

      IF v_estado_dia IS NULL OR v_estado_dia NOT IN (
        'COMPLETO', 'FALTA_ENTRADA', 'FALTA_SALIDA', 'AUSENTE',
        'DESCANSO', 'VACACIONES', 'LICENCIA', 'JUSTIFICADO', 'PENDIENTE'
      ) THEN
        RAISE EXCEPTION 'El estado solicitado para la jornada no es valido';
      END IF;
    ELSIF v_cambio_horario THEN
      v_estado_dia := CASE
        WHEN v_entrada_real IS NOT NULL AND v_salida_real IS NOT NULL THEN 'COMPLETO'
        WHEN v_entrada_real IS NOT NULL THEN 'FALTA_SALIDA'
        WHEN v_salida_real IS NOT NULL THEN 'FALTA_ENTRADA'
        ELSE 'AUSENTE'
      END;
    ELSE
      v_estado_dia := v_jornada.estado_dia;
    END IF;

    IF v_estado_dia = 'COMPLETO'
       AND (v_entrada_real IS NULL OR v_salida_real IS NULL) THEN
      RAISE EXCEPTION 'Una jornada COMPLETO requiere entrada y salida';
    END IF;

    IF v_estado_dia = 'FALTA_ENTRADA'
       AND (v_entrada_real IS NOT NULL OR v_salida_real IS NULL) THEN
      RAISE EXCEPTION 'FALTA_ENTRADA requiere salida y ausencia de entrada';
    END IF;

    IF v_estado_dia = 'FALTA_SALIDA'
       AND (v_entrada_real IS NULL OR v_salida_real IS NOT NULL) THEN
      RAISE EXCEPTION 'FALTA_SALIDA requiere entrada y ausencia de salida';
    END IF;

    IF v_estado_dia IN ('AUSENTE', 'DESCANSO', 'VACACIONES', 'LICENCIA')
       AND (v_entrada_real IS NOT NULL OR v_salida_real IS NOT NULL) THEN
      RAISE EXCEPTION 'El estado % no admite marcaciones de entrada o salida', v_estado_dia;
    END IF;

    IF v_solicitud.valores_solicitados ? 'observacion' THEN
      v_observacion := NULLIF(TRIM(
        v_solicitud.valores_solicitados ->> 'observacion'
      ), '');
    ELSE
      v_observacion := v_jornada.observacion;
    END IF;

    v_minutos_tardanza := public.f_private_asistencia_minutos_tardanza(
      v_jornada.entrada_programada, v_entrada_real, v_horario.minutos_tolerancia
    );

    v_minutos_trabajados := CASE
      WHEN v_entrada_real IS NULL OR v_salida_real IS NULL THEN 0
      ELSE GREATEST(
        FLOOR(EXTRACT(EPOCH FROM (v_salida_real - v_entrada_real)) / 60)::integer
          - v_horario.minutos_descanso,
        0
      )
    END;

    UPDATE public.tb_asistencia_jornada
    SET entrada_real = v_entrada_real,
        ingreso_justificado = COALESCE((v_solicitud.valores_solicitados ->> 'ingreso_justificado')::boolean, v_jornada.ingreso_justificado),
        salida_justificada = COALESCE((v_solicitud.valores_solicitados ->> 'salida_justificada')::boolean, v_jornada.salida_justificada),
        dia_justificado = COALESCE((v_solicitud.valores_solicitados ->> 'dia_justificado')::boolean, v_jornada.dia_justificado),
        horario_snapshot = COALESCE(horario_snapshot,to_jsonb(v_horario)),
        salida_real = v_salida_real,
        minutos_tardanza = v_minutos_tardanza,
        minutos_extra = public.f_private_asistencia_minutos_extra(
          v_jornada.salida_programada, v_entrada_real, v_salida_real, v_estado_dia
        ),
        minutos_trabajados = v_minutos_trabajados,
        estado_dia = v_estado_dia,
        fuente = 'CORRECCION',
        version = version + 1,
        observacion = v_observacion,
        id_usuario = v_id_actor,
        fecha_actualizacion = now()
    WHERE id = v_jornada.id;
  END IF;

  UPDATE public.tb_asistencia_solicitud
  SET estado_solicitud = v_decision,
      id_usuario_resuelve = v_id_actor,
      fecha_resolucion = now(),
      motivo_resolucion = TRIM(p_motivo_resolucion),
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT jsonb_build_object(
      'id', so.id,
      'id_jornada', so.id_jornada,
      'estado_solicitud', so.estado_solicitud,
      'id_usuario_resuelve', so.id_usuario_resuelve,
      'fecha_resolucion', so.fecha_resolucion,
      'jornada_version', aj.version,
      'jornada_fuente', aj.fuente,
      'mensaje', CASE
        WHEN v_decision = 'APROBADA' THEN 'Correccion aprobada y aplicada'
        ELSE 'Correccion rechazada'
      END
    )
    FROM public.tb_asistencia_solicitud so
    JOIN public.tb_asistencia_jornada aj ON aj.id = so.id_jornada
    WHERE so.id = p_id
  );
END;
$function$
;
CREATE OR REPLACE FUNCTION public.f_get_tb_asistencia_solicitud(p_id bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint, p_estado_solicitud character varying DEFAULT NULL::character varying, p_fecha_desde date DEFAULT NULL::date, p_fecha_hasta date DEFAULT NULL::date, p_busqueda character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 50)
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
  v_contexto := public.f_private_compensacion_contexto(
    'ASISTENCIA',
    'CONSULTAR'
  );
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(
    v_contexto ->> 'id_colaborador',
    ''
  )::bigint;
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  WITH base AS (
    SELECT
      so.*,
      (so.id_usuario_solicita = (v_contexto ->> 'id_usuario')::bigint OR so.id_colaborador = v_id_colaborador_actor) AS es_solicitud_propia,
      (COALESCE((v_contexto ->> 'es_super_admin')::boolean,false) OR (v_alcance='SEDE' AND so.id_colaborador IS DISTINCT FROM v_id_colaborador_actor
        AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=so.id_colaborador AND u.id_rol NOT IN (1,3))))
        AND so.id_usuario_solicita <> (v_contexto ->> 'id_usuario')::bigint AND so.id_colaborador IS DISTINCT FROM v_id_colaborador_actor AS puede_resolver,
      aj.fecha,
      aj.entrada_real,
      aj.salida_real,
      aj.estado_dia,
      aj.version AS jornada_version,
      c.nombre_completo AS colaborador_nombre,
      c.numero_documento AS colaborador_documento,
      a.id_sucursal,
      s.nombre AS sucursal_nombre,
      us.nombre AS usuario_solicita_nombre,
      ur.nombre AS usuario_resuelve_nombre
    FROM public.tb_asistencia_solicitud so
    JOIN public.tb_asistencia_jornada aj ON aj.id = so.id_jornada
    JOIN public.tb_compensacion_colaborador c ON c.id = so.id_colaborador
    JOIN public.tb_compensacion_asignacion a ON a.id = aj.id_asignacion
    JOIN public.tb_sucursal s ON s.id = a.id_sucursal
    JOIN public.tb_usuario us ON us.id = so.id_usuario_solicita
    LEFT JOIN public.tb_usuario ur ON ur.id = so.id_usuario_resuelve
    WHERE (p_id IS NULL OR so.id = p_id)
      AND (p_id_colaborador IS NULL OR so.id_colaborador = p_id_colaborador)
      AND (
        p_estado_solicitud IS NULL
        OR so.estado_solicitud = UPPER(TRIM(p_estado_solicitud))
      )
      AND (p_fecha_desde IS NULL OR aj.fecha >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR aj.fecha <= p_fecha_hasta)
      AND (
        p_busqueda IS NULL
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
        OR so.motivo ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (v_alcance = 'SEDE' AND a.id_sucursal = v_id_sucursal_alcance
          AND public.f_private_compensacion_equipo_visible(v_contexto,so.id_colaborador,aj.fecha))
        OR (v_alcance = 'PROPIO' AND so.id_colaborador = v_id_colaborador_actor)
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), resumen AS (
    SELECT jsonb_build_object(
      'pendientes', COUNT(*) FILTER (WHERE estado_solicitud = 'PENDIENTE'),
      'aprobadas', COUNT(*) FILTER (WHERE estado_solicitud = 'APROBADA'),
      'rechazadas', COUNT(*) FILTER (WHERE estado_solicitud = 'RECHAZADA'),
      'anuladas', COUNT(*) FILTER (WHERE estado_solicitud = 'ANULADA')
    ) AS datos
    FROM base
  ), pagina AS (
    SELECT *
    FROM base
    ORDER BY fecha_solicitud DESC, id DESC
    LIMIT v_tamano
    OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT
    conteo.total,
    resumen.datos,
    COALESCE(
      jsonb_agg(to_jsonb(pagina) ORDER BY pagina.fecha_solicitud DESC, pagina.id DESC)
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
;
CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_colaborador(p_id bigint, p_id_usuario bigint DEFAULT NULL::bigint, p_tipo_documento character varying DEFAULT NULL::character varying, p_numero_documento character varying DEFAULT NULL::character varying, p_nombres character varying DEFAULT NULL::character varying, p_apellido_paterno character varying DEFAULT NULL::character varying, p_apellido_materno character varying DEFAULT NULL::character varying, p_nombre_completo character varying DEFAULT NULL::character varying, p_email character varying DEFAULT NULL::character varying, p_celular character varying DEFAULT NULL::character varying, p_codigo_huellero character varying DEFAULT NULL::character varying, p_fecha_ingreso date DEFAULT NULL::date, p_fecha_cese date DEFAULT NULL::date, p_motivo_cese text DEFAULT NULL::text, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_alcance character varying;
  v_id_sucursal_alcance bigint;
  v_actual public.tb_compensacion_colaborador%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'COLABORADORES',
    'EDITAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  SELECT * INTO v_actual
  FROM public.tb_compensacion_colaborador
  WHERE id = p_id FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RAISE EXCEPTION 'El colaborador no existe';
  END IF;

  IF v_alcance = 'PROPIO' THEN
    RAISE EXCEPTION 'La edicion de la ficha laboral requiere alcance de sede o global';
  END IF;

  IF v_alcance = 'SEDE' AND NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_asignacion a
    WHERE a.id_colaborador = p_id
      AND a.id_sucursal = v_id_sucursal_alcance
      AND a.fecha_inicio <= CURRENT_DATE
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= CURRENT_DATE)
  ) THEN
    RAISE EXCEPTION 'El colaborador no pertenece a su sede autorizada';
  END IF;

  IF p_numero_documento IS NOT NULL
     AND NULLIF(TRIM(p_numero_documento), '') IS NULL THEN
    RAISE EXCEPTION 'El numero de documento no puede quedar vacio';
  END IF;

  IF p_nombre_completo IS NOT NULL
     AND NULLIF(TRIM(p_nombre_completo), '') IS NULL THEN
    RAISE EXCEPTION 'El nombre completo no puede quedar vacio';
  END IF;

  IF p_fecha_cese IS NOT NULL
     AND p_fecha_cese < COALESCE(p_fecha_ingreso, v_actual.fecha_ingreso) THEN
    RAISE EXCEPTION 'La fecha de cese no puede ser anterior a la fecha de ingreso';
  END IF;

  IF EXISTS(WITH cambios AS(
    SELECT least(p_fecha_ingreso,v_actual.fecha_ingreso) desde,greatest(p_fecha_ingreso,v_actual.fecha_ingreso)-1 hasta
     WHERE p_fecha_ingreso IS NOT NULL AND p_fecha_ingreso<>v_actual.fecha_ingreso
    UNION ALL SELECT least(p_fecha_cese,coalesce(v_actual.fecha_cese,'infinity'::date))+1,
      greatest(p_fecha_cese,coalesce(v_actual.fecha_cese,'infinity'::date))
     WHERE p_fecha_cese IS NOT NULL AND p_fecha_cese IS DISTINCT FROM v_actual.fecha_cese
   ) SELECT 1 FROM cambios d JOIN public.tb_compensacion_periodo pe ON daterange(pe.fecha_inicio,pe.fecha_fin,'[]') && daterange(d.desde,greatest(d.desde,d.hasta),'[]')
    WHERE pe.estado_periodo IN('APROBADO','CERRADO') OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l
      WHERE l.id_periodo=pe.id AND l.id_colaborador=p_id AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'))) THEN
    RAISE EXCEPTION 'La fecha laboral afecta un periodo o sueldo aprobado';
  END IF;
  IF p_id_usuario IS NOT NULL AND p_id_usuario IS DISTINCT FROM v_actual.id_usuario AND (
    EXISTS(SELECT 1 FROM public.tb_asistencia_jornada WHERE id_colaborador=p_id) OR
    EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion WHERE id_colaborador=p_id) OR
    EXISTS(SELECT 1 FROM public.tb_compensacion_evento WHERE p_id IN(id_colaborador_beneficiario,id_colaborador_responsable))) THEN
    RAISE EXCEPTION 'La ficha tiene historial operativo; no se puede reasignar su usuario';
  END IF;
  PERFORM public.f_private_compensacion_usuario_vincular_auth(COALESCE(p_id_usuario,v_actual.id_usuario));

  UPDATE public.tb_compensacion_colaborador
  SET id_usuario = COALESCE(p_id_usuario, id_usuario),
      tipo_documento = CASE WHEN p_tipo_documento IS NULL THEN tipo_documento ELSE UPPER(TRIM(p_tipo_documento)) END,
      numero_documento = CASE WHEN p_numero_documento IS NULL THEN numero_documento ELSE TRIM(p_numero_documento) END,
      nombres = CASE WHEN p_nombres IS NULL THEN nombres ELSE TRIM(p_nombres) END,
      apellido_paterno = CASE WHEN p_apellido_paterno IS NULL THEN apellido_paterno ELSE NULLIF(TRIM(p_apellido_paterno), '') END,
      apellido_materno = CASE WHEN p_apellido_materno IS NULL THEN apellido_materno ELSE NULLIF(TRIM(p_apellido_materno), '') END,
      nombre_completo = CASE WHEN p_nombre_completo IS NULL THEN nombre_completo ELSE TRIM(p_nombre_completo) END,
      email = CASE WHEN p_email IS NULL THEN email ELSE NULLIF(LOWER(TRIM(p_email)), '') END,
      celular = CASE WHEN p_celular IS NULL THEN celular ELSE NULLIF(TRIM(p_celular), '') END,
      codigo_huellero = CASE WHEN p_codigo_huellero IS NULL THEN codigo_huellero ELSE NULLIF(TRIM(p_codigo_huellero), '') END,
      fecha_ingreso = COALESCE(p_fecha_ingreso, fecha_ingreso),
      fecha_cese = COALESCE(p_fecha_cese, fecha_cese),
      motivo_cese = CASE WHEN p_motivo_cese IS NULL THEN motivo_cese ELSE NULLIF(TRIM(p_motivo_cese), '') END,
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario_registra = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT jsonb_build_object(
      'id', c.id,
      'id_usuario', c.id_usuario,
      'tipo_documento', c.tipo_documento,
      'numero_documento', c.numero_documento,
      'nombre_completo', c.nombre_completo,
      'email', c.email,
      'celular', c.celular,
      'codigo_huellero', c.codigo_huellero,
      'fecha_ingreso', c.fecha_ingreso,
      'fecha_cese', c.fecha_cese,
      'motivo_cese', c.motivo_cese,
      'id_estado', c.id_estado,
      'fecha_actualizacion', c.fecha_actualizacion
    )
    FROM public.tb_compensacion_colaborador c
    WHERE c.id = p_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'El documento, usuario o codigo de huellero ya pertenece a otro colaborador';
END;
$function$
;
-- Contratos de Personal: gestion administrativa explicita, sin asignar equipos por sede.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_personal_catalogos()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; rutas text[];
BEGIN
  -- Catalogos laborales: dependencia tanto de Colaboradores como de Configuracion.
  SELECT array_agg(x) INTO rutas FROM jsonb_array_elements_text(public.f_get_tb_navegacion_x_usuario((SELECT id FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_estado IN(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO') LIMIT 1))->'rutas_permitidas') x;
  IF '/compensaciones/colaboradores'=ANY(rutas) THEN ctx:=public.f_private_compensacion_contexto('COLABORADORES','CONSULTAR');
  ELSE ctx:=public.f_private_compensacion_contexto('CONFIGURACION','CONSULTAR'); END IF;
  IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN RAISE EXCEPTION 'Catalogos de gestion exclusivos de Administracion'; END IF;
  RETURN jsonb_build_object(
    'cargos',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',id,'codigo',codigo,'nombre',nombre,'id_estado',id_estado) ORDER BY nombre),'[]') FROM public.tb_compensacion_cargo WHERE id_estado IN(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO')),
    'jornadas',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',id,'codigo',codigo,'nombre',nombre,'id_estado',id_estado) ORDER BY nombre),'[]') FROM public.tb_compensacion_jornada WHERE id_estado IN(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO')),
    'planes',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',id,'codigo',codigo,'nombre',nombre,'id_estado',id_estado) ORDER BY nombre),'[]') FROM public.tb_compensacion_plan WHERE id_estado IN(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO')),
    'sedes',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',id,'nombre',nombre,'id_estado',id_estado) ORDER BY nombre),'[]') FROM public.tb_sucursal WHERE id_estado IN(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO')));
END; $$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_equipo_administracion(p_fecha date,p_id_jefe bigint DEFAULT NULL,p_id_subordinado bigint DEFAULT NULL,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; resultado jsonb;
BEGIN
 ctx:=public.f_private_compensacion_contexto('COLABORADORES','CONSULTAR');
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN RAISE EXCEPTION 'Solo Administracion consulta la gestion de equipos'; END IF;
 IF p_fecha IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Fecha o paginacion invalida'; END IF;
 WITH base AS MATERIALIZED(
  SELECT eq.id,eq.id_jefe,j.nombre_completo jefe_nombre,eq.id_subordinado,s.nombre_completo subordinado_nombre,eq.fecha_desde,eq.fecha_hasta
  FROM public.tb_compensacion_equipo_liderazgo eq JOIN public.tb_compensacion_colaborador j ON j.id=eq.id_jefe
  JOIN public.tb_compensacion_colaborador s ON s.id=eq.id_subordinado
  WHERE p_fecha BETWEEN eq.fecha_desde AND coalesce(eq.fecha_hasta,'infinity'::date)
   AND (p_id_jefe IS NULL OR eq.id_jefe=p_id_jefe) AND (p_id_subordinado IS NULL OR eq.id_subordinado=p_id_subordinado)
 ), pagina AS(SELECT * FROM base ORDER BY jefe_nombre,subordinado_nombre,id LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(to_jsonb(pagina)) FROM pagina),'[]'),
  'total',(SELECT count(*) FROM base),'total_paginas',greatest(1,ceil((SELECT count(*) FROM base)::numeric/p_tamano)::integer),
  'jefes',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre_completo) ORDER BY c.nombre_completo),'[]')
    FROM public.tb_compensacion_colaborador c JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
    WHERE c.fecha_ingreso<=p_fecha AND coalesce(c.fecha_cese,'infinity'::date)>=p_fecha AND EXISTS(
      SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      JOIN public.tb_estado eca ON eca.id=ca.id_estado AND upper(btrim(eca.nombre))='ACTIVO'
      WHERE a.id_colaborador=c.id AND p_fecha BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date))),
  'colaboradores',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre_completo) ORDER BY c.nombre_completo),'[]')
    FROM public.tb_compensacion_colaborador c JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
    WHERE c.fecha_ingreso<=p_fecha AND coalesce(c.fecha_cese,'infinity'::date)>=p_fecha)) INTO resultado;
 RETURN resultado;
END; $$;

CREATE OR REPLACE FUNCTION public.f_put_compensacion_equipo_liderazgo(p_id_jefe bigint,p_id_subordinado bigint,p_desde date,p_hasta date DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; existente public.tb_compensacion_equipo_liderazgo%ROWTYPE; anterior public.tb_compensacion_equipo_liderazgo%ROWTYPE; relacion_id bigint; fin date;
BEGIN
 ctx:=public.f_private_compensacion_contexto('COLABORADORES','CONFIGURAR');
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN RAISE EXCEPTION 'Solo Administracion configura equipos'; END IF;
 IF p_desde IS NULL OR NOT isfinite(p_desde) OR p_desde<>date_trunc('month',p_desde)::date OR
  (p_hasta IS NOT NULL AND (NOT isfinite(p_hasta) OR p_hasta<p_desde OR p_hasta<>(date_trunc('month',p_hasta)+interval '1 month - 1 day')::date)) THEN RAISE EXCEPTION 'La vigencia debe cubrir meses completos'; END IF;
 IF p_id_jefe IS NULL OR p_id_subordinado IS NULL OR p_id_jefe=p_id_subordinado THEN RAISE EXCEPTION 'Selecciona jefe y colaborador distintos'; END IF;
 -- Orden fijo para cambios concurrentes; ninguna prueba debe bloquear el job mensual.
 PERFORM id FROM public.tb_compensacion_periodo WHERE fecha_fin>=p_desde ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_colaborador WHERE id IN(p_id_jefe,p_id_subordinado) ORDER BY id FOR UPDATE;
 IF (SELECT count(*) FROM public.tb_compensacion_colaborador c JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
   WHERE c.id IN(p_id_jefe,p_id_subordinado) AND c.fecha_ingreso<=p_desde AND coalesce(c.fecha_cese,'infinity'::date)>=coalesce(p_hasta,p_desde))<>2 THEN RAISE EXCEPTION 'Jefe y colaborador deben estar activos durante la vigencia'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
   JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
   JOIN public.tb_estado ec ON ec.id=ca.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
   WHERE a.id_colaborador=p_id_jefe AND p_desde BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
     AND coalesce(a.fecha_fin,'infinity'::date)>=coalesce(p_hasta,p_desde)) THEN RAISE EXCEPTION 'El responsable no tiene cargo de jefe vigente'; END IF;
 SELECT * INTO existente FROM public.tb_compensacion_equipo_liderazgo WHERE id_subordinado=p_id_subordinado AND fecha_desde=p_desde FOR UPDATE;
 IF existente.id IS NOT NULL AND existente.id_jefe=p_id_jefe AND existente.fecha_hasta IS NOT DISTINCT FROM p_hasta THEN RETURN jsonb_build_object('id',existente.id); END IF;
 SELECT * INTO anterior FROM public.tb_compensacion_equipo_liderazgo WHERE id_subordinado=p_id_subordinado AND fecha_desde<p_desde
  AND coalesce(fecha_hasta,'infinity'::date)>=p_desde ORDER BY fecha_desde DESC LIMIT 1 FOR UPDATE;
 fin:=CASE WHEN existente.id IS NOT NULL AND (existente.fecha_hasta IS NULL OR p_hasta IS NULL) THEN 'infinity'::date ELSE greatest(coalesce(p_hasta,'infinity'::date),existente.fecha_hasta) END;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo pe WHERE pe.estado_periodo IN('APROBADO','CERRADO')
   AND daterange(pe.fecha_inicio,pe.fecha_fin,'[]') && daterange(p_desde,fin,'[]')) OR
 EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo pe ON pe.id=l.id_periodo
   WHERE l.id_colaborador IN(p_id_jefe,p_id_subordinado,existente.id_jefe,anterior.id_jefe) AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')
    AND daterange(pe.fecha_inicio,pe.fecha_fin,'[]') && daterange(p_desde,fin,'[]')) THEN RAISE EXCEPTION 'La vigencia afecta un periodo o sueldo aprobado; usa una vigencia posterior'; END IF;
 -- Un cambio en un mes posterior termina la relacion previa, conserva el historial.
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_equipo_liderazgo WHERE id_subordinado=p_id_subordinado AND id<>coalesce(existente.id,0) AND id<>coalesce(anterior.id,0)
  AND daterange(fecha_desde,coalesce(fecha_hasta,'infinity'::date),'[]') && daterange(p_desde,coalesce(p_hasta,'infinity'::date),'[]')) THEN RAISE EXCEPTION 'Existe otro equipo que se superpone con la vigencia'; END IF;
 IF EXISTS(WITH RECURSIVE cadena AS(
  SELECT id_jefe,ARRAY[p_id_subordinado,id_jefe] camino,greatest(fecha_desde,p_desde) inicio,least(coalesce(fecha_hasta,'infinity'::date),coalesce(p_hasta,'infinity'::date)) hasta
   FROM public.tb_compensacion_equipo_liderazgo WHERE id_subordinado=p_id_jefe
    AND daterange(fecha_desde,coalesce(fecha_hasta,'infinity'::date),'[]') && daterange(p_desde,coalesce(p_hasta,'infinity'::date),'[]')
  UNION ALL SELECT e.id_jefe,c.camino||e.id_jefe,greatest(c.inicio,e.fecha_desde),least(c.hasta,coalesce(e.fecha_hasta,'infinity'::date))
   FROM cadena c JOIN public.tb_compensacion_equipo_liderazgo e ON e.id_subordinado=c.id_jefe
   WHERE NOT c.id_jefe=ANY(c.camino[1:array_length(c.camino,1)-1])
    AND daterange(e.fecha_desde,coalesce(e.fecha_hasta,'infinity'::date),'[]') && daterange(c.inicio,c.hasta,'[]')
 ) SELECT 1 FROM cadena WHERE id_jefe=p_id_subordinado) THEN RAISE EXCEPTION 'La relacion genera un ciclo de jefatura'; END IF;
 IF anterior.id IS NOT NULL THEN UPDATE public.tb_compensacion_equipo_liderazgo SET fecha_hasta=p_desde-1,id_usuario=(ctx->>'id_usuario')::bigint WHERE id=anterior.id; END IF;
 INSERT INTO public.tb_compensacion_equipo_liderazgo(id_jefe,id_subordinado,fecha_desde,fecha_hasta,id_usuario)
 VALUES(p_id_jefe,p_id_subordinado,p_desde,p_hasta,(ctx->>'id_usuario')::bigint)
 ON CONFLICT(id_subordinado,fecha_desde) DO UPDATE SET id_jefe=excluded.id_jefe,fecha_hasta=excluded.fecha_hasta,id_usuario=excluded.id_usuario RETURNING id INTO relacion_id;
 RETURN jsonb_build_object('id',relacion_id);
END; $$;


REVOKE ALL ON FUNCTION public.f_get_compensacion_personal_catalogos() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.f_get_compensacion_equipo_administracion(date,bigint,bigint,integer,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_personal_catalogos() TO authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_equipo_administracion(date,bigint,bigint,integer,integer) TO authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_get_tb_navegacion_x_usuario','f_private_compensacion_contexto','f_post_tb_compensacion_asignacion_cambio','f_get_compensacion_personal_catalogos','f_get_compensacion_equipo_administracion','f_put_compensacion_equipo_liderazgo','f_post_tb_asistencia_solicitud_resolver','f_get_tb_asistencia_solicitud','f_patch_tb_compensacion_colaborador') ORDER BY n.nspname,p.proname;
