-- Administracion bloque 5. Basado en snapshots post97. Sin DDL de tablas.
-- Generado localmente por scripts/prepare-administracion-bloque-5.cjs.
-- Legacy closure/review functions below are internal delegates only (ACL revoked).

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
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_validar_alcance(p_id_colaborador bigint, p_accion character varying, p_fecha_referencia date)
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
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_colaborador WHERE id = p_id_colaborador
  ) THEN
    RAISE EXCEPTION 'El colaborador no existe';
  END IF;

  v_contexto := public.f_private_compensacion_contexto('LIQUIDACIONES', p_accion);
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  IF v_alcance = 'PROPIO'
     AND p_id_colaborador IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Solo puede consultar su propia liquidacion';
  END IF;

  IF v_alcance = 'SEDE' AND NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_asignacion a
    WHERE a.id_colaborador = p_id_colaborador
      AND a.id_sucursal = v_id_sucursal_alcance
      AND a.fecha_inicio <= (
        date_trunc('month', p_fecha_referencia)::date + INTERVAL '1 month - 1 day'
      )::date
      AND (
        a.fecha_fin IS NULL
        OR a.fecha_fin >= date_trunc('month', p_fecha_referencia)::date
      )
  ) THEN
    RAISE EXCEPTION 'El colaborador no pertenece a su sede autorizada';
  END IF;

  IF upper(btrim(p_accion)) IN('APROBAR','REVISAR','PAGAR') AND EXISTS(
    SELECT 1 FROM public.tb_compensacion_colaborador c
    WHERE c.id=p_id_colaborador AND c.id_usuario=(v_contexto->>'id_usuario')::bigint) THEN
    RAISE EXCEPTION 'No puede revisar, aprobar ni pagar su propia ficha';
  END IF;
  RETURN v_contexto;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_decidir(p_id_liquidacion bigint, p_decision character varying, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_decision character varying(20) := UPPER(TRIM(COALESCE(p_decision, '')));
  v_comentario text := NULLIF(TRIM(p_comentario), '');
  v_estado_liquidacion character varying(20);
  v_estado_periodo character varying(20);
  v_id_aprobacion bigint;
  v_simulacion jsonb;
  v_firma_persistida jsonb;
  v_firma_simulada jsonb;
BEGIN
  IF length(btrim(coalesce(p_comentario,'')))<10 THEN RAISE EXCEPTION 'La justificacion requiere al menos diez caracteres'; END IF;
  IF v_decision NOT IN ('APROBADO', 'RECHAZADO', 'OBSERVADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO, RECHAZADO u OBSERVADO';
  END IF;

  IF v_decision <> 'APROBADO' AND v_comentario IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el motivo de la decision';
  END IF;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion;

  IF v_liquidacion.id IS NULL THEN
    RAISE EXCEPTION 'La liquidacion no existe';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_liquidacion.id_periodo
  FOR UPDATE;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion
  FOR UPDATE;

  IF v_periodo.estado_periodo NOT IN (
    'ABIERTO', 'EN_CALCULO', 'EN_REVISION', 'OBSERVADO', 'REABIERTO'
  ) THEN
    RAISE EXCEPTION 'El periodo no admite decisiones sobre liquidaciones';
  END IF;

  IF v_liquidacion.estado_liquidacion <> 'CALCULADA' THEN
    RAISE EXCEPTION 'Solo una liquidacion calculada puede ser revisada';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_liquidacion.id_colaborador,
    CASE WHEN v_decision = 'APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,
    v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_liquidacion.id_usuario_calcula = v_id_actor THEN
    RAISE EXCEPTION 'Quien calculo la liquidacion no puede decidirla';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_aprobacion a
    WHERE a.id_liquidacion = p_id_liquidacion
  ) THEN
    RAISE EXCEPTION 'La liquidacion ya tiene una decision registrada';
  END IF;

  IF v_decision = 'APROBADO' THEN
    v_simulacion := public.f_private_compensacion_liquidacion_simular(
      v_liquidacion.id_periodo,
      v_liquidacion.id_colaborador
    );

    IF NOT COALESCE((v_simulacion ->> 'puede_calcular')::boolean, false) THEN
      RAISE EXCEPTION
        'La liquidacion no puede aprobarse porque existen bloqueos actuales: %',
        v_simulacion -> 'bloqueos';
    END IF;

    SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'clave_origen', d.clave_origen,
      'id_concepto', d.id_concepto,
      'id_regla', d.id_regla,
      'tipo_origen', d.tipo_origen,
      'categoria', d.categoria_snapshot,
      'naturaleza', d.naturaleza_snapshot,
      'base_calculo', d.base_calculo,
      'cantidad', d.cantidad,
      'tarifa', d.tarifa,
      'importe', d.importe
    ) ORDER BY d.clave_origen), '[]'::jsonb)
    INTO v_firma_persistida
    FROM public.tb_compensacion_liquidacion_detalle d
    WHERE d.id_liquidacion = v_liquidacion.id;

    SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'clave_origen', x.linea ->> 'clave_origen',
      'id_concepto', (x.linea ->> 'id_concepto')::bigint,
      'id_regla', NULLIF(x.linea ->> 'id_regla', '')::bigint,
      'tipo_origen', x.linea ->> 'tipo_origen',
      'categoria', x.linea ->> 'categoria',
      'naturaleza', x.linea ->> 'naturaleza',
      -- Comparar con la misma precisión que persiste liquidacion_detalle.
      -- Una tarifa prorrateada (1200 / 28) no debe invalidar un cálculo intacto.
      'base_calculo', COALESCE((x.linea ->> 'base_calculo')::numeric, 0)::numeric(16, 4),
      'cantidad', COALESCE((x.linea ->> 'cantidad')::numeric, 1)::numeric(16, 4),
      'tarifa', COALESCE((x.linea ->> 'tarifa')::numeric, 0)::numeric(16, 6),
      'importe', (x.linea ->> 'importe')::numeric(14, 2)
    ) ORDER BY x.linea ->> 'clave_origen'), '[]'::jsonb)
    INTO v_firma_simulada
    FROM jsonb_array_elements(v_simulacion -> 'detalles') AS x(linea);

    IF v_firma_persistida IS DISTINCT FROM v_firma_simulada THEN
      RAISE EXCEPTION
        'El calculo quedo desactualizado; debe recalcularse antes de aprobar';
    END IF;
  END IF;

  v_estado_liquidacion := CASE v_decision
    WHEN 'APROBADO' THEN 'APROBADA'
    WHEN 'OBSERVADO' THEN 'OBSERVADA'
    WHEN 'RECHAZADO' THEN 'ANULADA'
  END;
  v_estado_periodo := CASE
    WHEN v_decision = 'APROBADO' THEN 'EN_REVISION'
    ELSE 'OBSERVADO'
  END;

  INSERT INTO public.tb_compensacion_aprobacion (
    alcance, id_liquidacion, numero_paso, etapa, decision, comentario,
    id_usuario_aprueba, datos_decision
  ) VALUES (
    'LIQUIDACION', p_id_liquidacion, 1, 'REVISION_LIQUIDACION',
    v_decision, v_comentario, v_id_actor,
    jsonb_build_object(
      'numero_calculo', v_liquidacion.numero_calculo,
      'total_sueldo', v_liquidacion.total_sueldo,
      'total_bonos', v_liquidacion.total_bonos,
      'total_comisiones', v_liquidacion.total_comisiones,
      'total_descuentos', v_liquidacion.total_descuentos,
      'total_pagar', v_liquidacion.total_pagar,
      'estado_anterior', v_liquidacion.estado_liquidacion
    )
  ) RETURNING id INTO v_id_aprobacion;

  UPDATE public.tb_compensacion_liquidacion
  SET estado_liquidacion = v_estado_liquidacion,
      observacion = COALESCE(v_comentario, observacion),
      fecha_aprobacion = CASE
        WHEN v_decision = 'APROBADO' THEN now()
        ELSE fecha_aprobacion
      END,
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id_liquidacion;

  UPDATE public.tb_compensacion_periodo
  SET estado_periodo = v_estado_periodo,
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = v_periodo.id;

  RETURN jsonb_build_object(
    'id_liquidacion', p_id_liquidacion,
    'id_aprobacion', v_id_aprobacion,
    'decision', v_decision,
    'estado_liquidacion', v_estado_liquidacion,
    'estado_periodo', v_estado_periodo,
    'mensaje', CASE v_decision
      WHEN 'APROBADO' THEN 'Liquidacion aprobada y congelada para pago'
      WHEN 'OBSERVADO' THEN 'Liquidacion observada para recalculo'
      ELSE 'Liquidacion rechazada y anulada'
    END
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_liquidacion_reabrir_revision(p_id_liquidacion bigint, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_motivo text := NULLIF(TRIM(p_motivo), '');
  v_numero_paso integer;
  v_id_aprobacion bigint;
BEGIN
  IF length(btrim(coalesce(p_motivo,'')))<10 THEN RAISE EXCEPTION 'La justificacion requiere al menos diez caracteres'; END IF;
  IF v_motivo IS NULL THEN
    RAISE EXCEPTION 'El motivo para reabrir la revision es obligatorio';
  END IF;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion;

  IF v_liquidacion.id IS NULL THEN
    RAISE EXCEPTION 'La liquidacion no existe';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_liquidacion.id_periodo
  FOR UPDATE;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion
  FOR UPDATE;

  IF v_periodo.estado_periodo NOT IN ('EN_REVISION', 'OBSERVADO', 'REABIERTO') THEN
    RAISE EXCEPTION 'El periodo no permite reabrir la revision';
  END IF;

  IF v_liquidacion.estado_liquidacion <> 'APROBADA' THEN
    RAISE EXCEPTION 'Solo una liquidacion aprobada puede volver a revision';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_pago
    WHERE id_liquidacion = p_id_liquidacion
  ) THEN
    RAISE EXCEPTION
      'Una liquidacion con movimientos de pago debe corregirse mediante ajuste posterior';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_liquidacion.id_colaborador, 'APROBAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_id_actor = v_liquidacion.id_usuario_calcula THEN
    RAISE EXCEPTION 'Quien calculo la liquidacion no puede reabrir su revision';
  END IF;

  SELECT COALESCE(MAX(a.numero_paso), 0) + 1
  INTO v_numero_paso
  FROM public.tb_compensacion_aprobacion a
  WHERE a.id_liquidacion = p_id_liquidacion;

  INSERT INTO public.tb_compensacion_aprobacion (
    alcance, id_liquidacion, numero_paso, etapa, decision, comentario,
    id_usuario_aprueba, datos_decision
  ) VALUES (
    'LIQUIDACION', p_id_liquidacion, v_numero_paso,
    'REAPERTURA_REVISION', 'OBSERVADO', v_motivo, v_id_actor,
    jsonb_build_object(
      'estado_anterior', v_liquidacion.estado_liquidacion,
      'numero_calculo', v_liquidacion.numero_calculo,
      'fecha_aprobacion_anterior', v_liquidacion.fecha_aprobacion
    )
  ) RETURNING id INTO v_id_aprobacion;

  UPDATE public.tb_compensacion_liquidacion
  SET estado_liquidacion = 'OBSERVADA',
      observacion = v_motivo,
      fecha_aprobacion = NULL,
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id_liquidacion;

  UPDATE public.tb_compensacion_periodo
  SET estado_periodo = 'OBSERVADO',
      fecha_aprobacion = NULL,
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = v_periodo.id;

  RETURN jsonb_build_object(
    'id_liquidacion', p_id_liquidacion,
    'id_aprobacion', v_id_aprobacion,
    'numero_paso', v_numero_paso,
    'estado_liquidacion', 'OBSERVADA',
    'estado_periodo', 'OBSERVADO',
    'mensaje', 'La liquidacion volvio a revision y puede recalcularse'
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_cierre_reabrir(p_id_periodo bigint, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_cierre public.tb_compensacion_cierre%ROWTYPE;
  v_motivo text := NULLIF(TRIM(p_motivo), '');
BEGIN
  IF length(btrim(coalesce(p_motivo,'')))<10 THEN RAISE EXCEPTION 'La justificacion requiere al menos diez caracteres'; END IF;
  IF v_motivo IS NULL THEN
    RAISE EXCEPTION 'El motivo de reapertura es obligatorio';
  END IF;

  v_contexto := public.f_private_compensacion_validar_periodo(
    p_id_periodo,
    'CIERRES',
    'CERRAR',
    ARRAY['CERRADO']::character varying[],
    true,
    true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_cierre
  FROM public.tb_compensacion_cierre
  WHERE id_periodo = p_id_periodo
    AND estado_cierre = 'VIGENTE'
  FOR UPDATE;

  IF v_cierre.id IS NULL THEN
    RAISE EXCEPTION 'El periodo no tiene un cierre vigente';
  END IF;

  PERFORM 1
  FROM public.tb_compensacion_liquidacion l
  WHERE l.id_periodo = p_id_periodo
    AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA')
  FOR UPDATE;

  UPDATE public.tb_compensacion_evento ev
  SET estado_evento = 'APROBADO',
      fecha_actualizacion = now()
  WHERE ev.estado_evento = 'LIQUIDADO'
    AND EXISTS (
      SELECT 1
      FROM public.tb_compensacion_cierre_liquidacion cl
      JOIN public.tb_compensacion_liquidacion_detalle d
        ON d.id_liquidacion = cl.id_liquidacion
      WHERE cl.id_cierre = v_cierre.id
        AND d.id_evento = ev.id
    );

  UPDATE public.tb_compensacion_ajuste a
  SET estado_ajuste = 'APROBADO',
      fecha_actualizacion = now()
  WHERE a.estado_ajuste = 'APLICADO'
    AND EXISTS (
      SELECT 1
      FROM public.tb_compensacion_cierre_liquidacion cl
      JOIN public.tb_compensacion_liquidacion_detalle d
        ON d.id_liquidacion = cl.id_liquidacion
      WHERE cl.id_cierre = v_cierre.id
        AND d.tipo_origen = 'AJUSTE'
        AND d.clave_origen = 'AJUSTE:' || a.id
    );

  UPDATE public.tb_compensacion_cierre
  SET estado_cierre = 'REVERTIDO',
      motivo_reapertura = v_motivo,
      id_usuario_revierte = v_id_actor,
      fecha_reversion = now()
  WHERE id = v_cierre.id;

  UPDATE public.tb_compensacion_periodo
  SET estado_periodo = 'REABIERTO',
      fecha_aprobacion = NULL,
      fecha_cierre = NULL,
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id_periodo;

  RETURN jsonb_build_object(
    'id_periodo', p_id_periodo,
    'id_cierre_revertido', v_cierre.id,
    'numero_version_revertida', v_cierre.numero_version,
    'estado_periodo', 'REABIERTO',
    'motivo', v_motivo,
    'mensaje', 'Periodo reabierto; el snapshot anterior permanece auditable'
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_ajuste_decidir(p_id_ajuste bigint, p_decision character varying, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_ajuste public.tb_compensacion_ajuste%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_decision character varying(20) := UPPER(TRIM(COALESCE(p_decision, '')));
  v_comentario text := NULLIF(TRIM(p_comentario), '');
  v_estado character varying(20);
BEGIN
  IF length(btrim(coalesce(p_comentario,'')))<10 THEN RAISE EXCEPTION 'La justificacion requiere al menos diez caracteres'; END IF;
  SELECT * INTO v_ajuste
  FROM public.tb_compensacion_ajuste
  WHERE id = p_id_ajuste;

  IF v_ajuste.id IS NULL THEN
    RAISE EXCEPTION 'El ajuste no existe';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_ajuste.id_periodo_destino
  FOR UPDATE;

  SELECT * INTO v_ajuste
  FROM public.tb_compensacion_ajuste
  WHERE id = p_id_ajuste
  FOR UPDATE;

  IF v_periodo.estado_periodo NOT IN (
    'ABIERTO', 'EN_CALCULO', 'EN_REVISION', 'OBSERVADO', 'REABIERTO'
  ) THEN
    RAISE EXCEPTION 'El periodo destino no admite decisiones de ajustes';
  END IF;

  IF v_ajuste.estado_ajuste <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo un ajuste pendiente puede decidirse';
  END IF;

  IF v_decision NOT IN ('APROBADO', 'RECHAZADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO o RECHAZADO';
  END IF;

  IF v_decision = 'RECHAZADO' AND v_comentario IS NULL THEN
    RAISE EXCEPTION 'El motivo de rechazo es obligatorio';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_ajuste.id_colaborador, 'APROBAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_id_actor = v_ajuste.id_usuario_solicita THEN
    RAISE EXCEPTION 'Quien solicito el ajuste no puede decidirlo';
  END IF;

  IF v_decision = 'APROBADO' AND EXISTS (
    SELECT 1
    FROM public.tb_compensacion_liquidacion l
    WHERE l.id_periodo = v_ajuste.id_periodo_destino
      AND l.id_colaborador = v_ajuste.id_colaborador
      AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL', 'PAGADA')
  ) THEN
    RAISE EXCEPTION
      'La liquidacion destino ya esta aprobada; use un periodo posterior para el ajuste';
  END IF;

  v_estado := CASE v_decision
    WHEN 'APROBADO' THEN 'APROBADO'
    ELSE 'RECHAZADO'
  END;

  UPDATE public.tb_compensacion_ajuste
  SET estado_ajuste = v_estado,
      id_usuario_aprueba = v_id_actor,
      fecha_aprobacion = now(),
      evidencia = CASE jsonb_typeof(evidencia)
        WHEN 'array' THEN evidencia || jsonb_build_array(jsonb_build_object(
          'tipo', 'REVISION',
          'decision', v_decision,
          'comentario', v_comentario,
          'id_usuario', v_id_actor,
          'fecha', now()
        ))
        ELSE jsonb_set(evidencia, '{revision}', jsonb_build_object(
          'decision', v_decision,
          'comentario', v_comentario,
          'id_usuario', v_id_actor,
          'fecha', now()
        ), true)
      END,
      fecha_actualizacion = now()
  WHERE id = p_id_ajuste;

  IF v_estado = 'APROBADO' THEN
    UPDATE public.tb_compensacion_periodo
    SET estado_periodo = 'OBSERVADO',
        fecha_aprobacion = NULL,
        id_usuario_actualiza = v_id_actor,
        fecha_actualizacion = now()
    WHERE id = v_periodo.id;
  END IF;

  RETURN jsonb_build_object(
    'id', p_id_ajuste,
    'estado_ajuste', v_estado,
    'id_usuario_aprueba', v_id_actor,
    'mensaje', CASE v_estado
      WHEN 'APROBADO' THEN 'Ajuste aprobado; el periodo requiere recalculo'
      ELSE 'Ajuste rechazado'
    END
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_ajuste_anular(p_id_ajuste bigint, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_ajuste public.tb_compensacion_ajuste%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_motivo text := NULLIF(TRIM(p_motivo), '');
BEGIN
  IF length(btrim(coalesce(p_motivo,'')))<10 THEN RAISE EXCEPTION 'La justificacion requiere al menos diez caracteres'; END IF;
  IF v_motivo IS NULL THEN
    RAISE EXCEPTION 'El motivo de anulacion es obligatorio';
  END IF;

  SELECT * INTO v_ajuste
  FROM public.tb_compensacion_ajuste
  WHERE id = p_id_ajuste;

  IF v_ajuste.id IS NULL THEN
    RAISE EXCEPTION 'El ajuste no existe';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_ajuste.id_periodo_destino
  FOR UPDATE;

  SELECT * INTO v_ajuste
  FROM public.tb_compensacion_ajuste
  WHERE id = p_id_ajuste
  FOR UPDATE;

  IF v_periodo.estado_periodo NOT IN (
    'ABIERTO', 'EN_CALCULO', 'EN_REVISION', 'OBSERVADO', 'REABIERTO'
  ) THEN
    RAISE EXCEPTION 'El periodo destino no permite anular ajustes';
  END IF;

  IF v_ajuste.estado_ajuste <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo un ajuste pendiente puede anularse';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_ajuste.id_colaborador, 'REGISTRAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_id_actor <> v_ajuste.id_usuario_solicita
     AND (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'Solo el solicitante o un acceso global puede anular el ajuste';
  END IF;

  UPDATE public.tb_compensacion_ajuste
  SET estado_ajuste = 'ANULADO',
      evidencia = CASE jsonb_typeof(evidencia)
        WHEN 'array' THEN evidencia || jsonb_build_array(jsonb_build_object(
          'tipo', 'ANULACION',
          'motivo', v_motivo,
          'id_usuario', v_id_actor,
          'fecha', now()
        ))
        ELSE jsonb_set(evidencia, '{anulacion}', jsonb_build_object(
          'motivo', v_motivo,
          'id_usuario', v_id_actor,
          'fecha', now()
        ), true)
      END,
      fecha_actualizacion = now()
  WHERE id = p_id_ajuste;

  RETURN jsonb_build_object(
    'id', p_id_ajuste,
    'estado_ajuste', 'ANULADO',
    'mensaje', 'Ajuste anulado'
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_sueldo_fuente_vigente(p_id_liquidacion bigint)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE; v_simulacion jsonb; v_firma_persistida jsonb; v_firma_simulada jsonb;
BEGIN
 SELECT * INTO v_liquidacion FROM public.tb_compensacion_liquidacion WHERE id=p_id_liquidacion;
 IF v_liquidacion.id IS NULL THEN RETURN false; END IF;
 -- Approved financial snapshots are frozen. Payment never depends on live recalculation.
 IF v_liquidacion.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA') THEN RETURN true; END IF;
    v_simulacion := public.f_private_compensacion_liquidacion_simular(
      v_liquidacion.id_periodo,
      v_liquidacion.id_colaborador
    );

    IF NOT COALESCE((v_simulacion ->> 'puede_calcular')::boolean, false) THEN
      RETURN false;
    END IF;

    SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'clave_origen', d.clave_origen,
      'id_concepto', d.id_concepto,
      'id_regla', d.id_regla,
      'tipo_origen', d.tipo_origen,
      'categoria', d.categoria_snapshot,
      'naturaleza', d.naturaleza_snapshot,
      'base_calculo', d.base_calculo,
      'cantidad', d.cantidad,
      'tarifa', d.tarifa,
      'importe', d.importe
    ) ORDER BY d.clave_origen), '[]'::jsonb)
    INTO v_firma_persistida
    FROM public.tb_compensacion_liquidacion_detalle d
    WHERE d.id_liquidacion = v_liquidacion.id;

    SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'clave_origen', x.linea ->> 'clave_origen',
      'id_concepto', (x.linea ->> 'id_concepto')::bigint,
      'id_regla', NULLIF(x.linea ->> 'id_regla', '')::bigint,
      'tipo_origen', x.linea ->> 'tipo_origen',
      'categoria', x.linea ->> 'categoria',
      'naturaleza', x.linea ->> 'naturaleza',
      -- Comparar con la misma precisión que persiste liquidacion_detalle.
      -- Una tarifa prorrateada (1200 / 28) no debe invalidar un cálculo intacto.
      'base_calculo', COALESCE((x.linea ->> 'base_calculo')::numeric, 0)::numeric(16, 4),
      'cantidad', COALESCE((x.linea ->> 'cantidad')::numeric, 1)::numeric(16, 4),
      'tarifa', COALESCE((x.linea ->> 'tarifa')::numeric, 0)::numeric(16, 6),
      'importe', (x.linea ->> 'importe')::numeric(14, 2)
    ) ORDER BY x.linea ->> 'clave_origen'), '[]'::jsonb)
    INTO v_firma_simulada
    FROM jsonb_array_elements(v_simulacion -> 'detalles') AS x(linea);

    IF v_firma_persistida IS DISTINCT FROM v_firma_simulada THEN
      RETURN false;
    END IF;
 RETURN true;
EXCEPTION WHEN raise_exception OR data_exception THEN RETURN false;
END; $$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_sueldo_version(p_id bigint)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT md5(jsonb_build_object('liquidacion',to_jsonb(l),'periodo',to_jsonb(p),
   'snapshot',public.f_private_compensacion_liquidacion_snapshot(l.id))::text)
 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo p ON p.id=l.id_periodo WHERE l.id=p_id;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_sueldo_revision(p_id_liquidacion bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE l public.tb_compensacion_liquidacion%ROWTYPE; p public.tb_compensacion_periodo%ROWTYPE; ctx jsonb;
 independiente boolean; vigente boolean; revisable boolean; reabrible boolean; pagable boolean; motivo text;
BEGIN
 SELECT * INTO l FROM public.tb_compensacion_liquidacion WHERE id=p_id_liquidacion;
 IF l.id IS NULL THEN RAISE EXCEPTION 'La liquidacion no existe'; END IF;
 SELECT * INTO p FROM public.tb_compensacion_periodo WHERE id=l.id_periodo;
 ctx:=public.f_private_compensacion_liquidacion_validar_alcance(l.id_colaborador,'CONSULTAR',p.fecha_fin);
 independiente:=l.id_usuario_calcula IS DISTINCT FROM (ctx->>'id_usuario')::bigint AND NOT EXISTS(
  SELECT 1 FROM public.tb_compensacion_colaborador c WHERE c.id=l.id_colaborador AND c.id_usuario=(ctx->>'id_usuario')::bigint);
 -- Never consult live operational sources for an approved/frozen financial snapshot.
 vigente:=CASE WHEN l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA') THEN true
   ELSE public.f_private_compensacion_sueldo_fuente_vigente(l.id) END;
 revisable:=independiente AND l.estado_liquidacion='CALCULADA' AND p.estado_periodo IN('ABIERTO','EN_CALCULO','EN_REVISION','OBSERVADO','REABIERTO')
  AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_aprobacion a WHERE a.id_liquidacion=l.id);
 reabrible:=independiente AND l.estado_liquidacion='APROBADA' AND p.estado_periodo IN('EN_REVISION','OBSERVADO','REABIERTO')
  AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pago pa WHERE pa.id_liquidacion=l.id);
 pagable:=NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c WHERE c.id=l.id_colaborador AND c.id_usuario=(ctx->>'id_usuario')::bigint)
  AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL') AND (public.f_private_compensacion_pago_resumen(l.id)->>'saldo_total')::numeric>0
  AND (p.estado_periodo<>'CERRADO' OR EXISTS(SELECT 1 FROM public.tb_compensacion_cierre ci WHERE ci.id_periodo=p.id AND ci.estado_cierre='VIGENTE' AND ci.snapshot_resumen->>'politica_pago'='PERMITIR_CUENTAS_POR_PAGAR'));
 motivo:=CASE WHEN l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA') THEN 'Importes aprobados conservados; correcciones mediante ajuste'
  WHEN NOT independiente THEN 'Se requiere un revisor independiente del calculador y del beneficiario'
  WHEN l.estado_liquidacion='CALCULADA' AND NOT vigente THEN 'La fuente cambio o tiene bloqueos; recalcule antes de aprobar' ELSE coalesce(l.observacion,'') END;
 RETURN jsonb_build_object('id',l.id,'version',public.f_private_compensacion_sueldo_version(l.id),'estado',l.estado_liquidacion,
  'motivo',motivo,'fuente_vigente',vigente,'puede_aprobar',revisable AND vigente,'puede_observar',revisable,
  'puede_rechazar',revisable,'puede_reabrir',reabrible,'puede_pagar',pagable);
END; $$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_sueldo_revision(p_id_liquidacion bigint,p_version text,p_accion text,p_comentario text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE l public.tb_compensacion_liquidacion%ROWTYPE; dto jsonb; accion text:=upper(btrim(coalesce(p_accion,''))); resultado jsonb;
BEGIN
 IF accion NOT IN('APROBAR','OBSERVAR','RECHAZAR','REABRIR') OR length(btrim(coalesce(p_comentario,'')))<10 THEN RAISE EXCEPTION 'Accion invalida o motivo menor a diez caracteres'; END IF;
 SELECT * INTO l FROM public.tb_compensacion_liquidacion WHERE id=p_id_liquidacion;
 IF l.id IS NULL THEN RAISE EXCEPTION 'La liquidacion no existe'; END IF;
 PERFORM id FROM public.tb_compensacion_periodo WHERE id=l.id_periodo FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_liquidacion WHERE id=l.id FOR UPDATE;
 dto:=public.f_get_compensacion_sueldo_revision(l.id);
 IF p_version IS NULL OR p_version IS DISTINCT FROM dto->>'version' THEN RAISE EXCEPTION 'La ficha cambio; actualice la revision'; END IF;
 IF NOT coalesce((dto->>('puede_'||lower(accion)))::boolean,false) THEN RAISE EXCEPTION 'La ficha no permite esta accion: %',dto->>'motivo'; END IF;
 CASE accion
 WHEN 'APROBAR' THEN resultado:=public.f_patch_tb_compensacion_liquidacion_aprobar(l.id,p_comentario);
 WHEN 'OBSERVAR' THEN resultado:=public.f_patch_tb_compensacion_liquidacion_observar(l.id,p_comentario);
 WHEN 'RECHAZAR' THEN resultado:=public.f_patch_tb_compensacion_liquidacion_rechazar(l.id,p_comentario);
 WHEN 'REABRIR' THEN resultado:=public.f_patch_tb_compensacion_liquidacion_reabrir_revision(l.id,p_comentario);
 END CASE;
 RETURN resultado||jsonb_build_object('revision',public.f_get_compensacion_sueldo_revision(l.id));
END; $$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_cierre_bloquear(p_id_periodo bigint)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE p public.tb_compensacion_periodo%ROWTYPE;
BEGIN
 SELECT * INTO p FROM public.tb_compensacion_periodo WHERE id=p_id_periodo FOR UPDATE;
 IF p.id IS NULL THEN RAISE EXCEPTION 'El periodo no existe'; END IF;
 PERFORM id FROM public.tb_compensacion_cierre WHERE id_periodo=p.id ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_liquidacion WHERE id_periodo=p.id ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_evento WHERE periodo_imputacion=p.periodo ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_ajuste WHERE id_periodo_destino=p.id ORDER BY id FOR UPDATE;
 PERFORM s.id FROM public.tb_asistencia_solicitud s JOIN public.tb_asistencia_jornada j ON j.id=s.id_jornada
  WHERE j.fecha BETWEEN p.fecha_inicio AND p.fecha_fin ORDER BY s.id FOR UPDATE OF s;
END; $$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_cierre_version(p_id_periodo bigint,p_exigir_pago_total boolean)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT md5(jsonb_build_object('periodo',to_jsonb(p),'politica',coalesce(p_exigir_pago_total,true),
  'prevalidacion',public.f_private_compensacion_cierre_prevalidar(p.id,p_exigir_pago_total,'CONSULTAR'),
  'liquidaciones',(SELECT coalesce(jsonb_agg(jsonb_build_object('fila',to_jsonb(l),'snapshot',public.f_private_compensacion_liquidacion_snapshot(l.id)) ORDER BY l.id),'[]') FROM public.tb_compensacion_liquidacion l WHERE l.id_periodo=p.id),
  'eventos',(SELECT coalesce(jsonb_agg(to_jsonb(e) ORDER BY e.id),'[]') FROM public.tb_compensacion_evento e WHERE e.periodo_imputacion=p.periodo),
  'ajustes',(SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY a.id),'[]') FROM public.tb_compensacion_ajuste a WHERE a.id_periodo_destino=p.id),
  'asistencia',(SELECT coalesce(jsonb_agg(to_jsonb(j) ORDER BY j.id),'[]') FROM public.tb_asistencia_jornada j WHERE j.fecha BETWEEN p.fecha_inicio AND p.fecha_fin),
  'solicitudes',(SELECT coalesce(jsonb_agg(to_jsonb(s) ORDER BY s.id),'[]') FROM public.tb_asistencia_solicitud s JOIN public.tb_asistencia_jornada j ON j.id=s.id_jornada WHERE j.fecha BETWEEN p.fecha_inicio AND p.fecha_fin),
  'cierres',(SELECT coalesce(jsonb_agg(to_jsonb(c) ORDER BY c.id),'[]') FROM public.tb_compensacion_cierre c WHERE c.id_periodo=p.id))::text)
 FROM public.tb_compensacion_periodo p WHERE p.id=p_id_periodo;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_cierre_prevalidar(p_id_periodo bigint,p_exigir_pago_total boolean DEFAULT true)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT public.f_private_compensacion_cierre_prevalidar(p_id_periodo,p_exigir_pago_total,'CONSULTAR')
  ||jsonb_build_object('version',public.f_private_compensacion_cierre_version(p_id_periodo,p_exigir_pago_total));
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_cierre_versionado(p_id_periodo bigint,p_version text,p_exigir_pago_total boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
BEGIN
 PERFORM public.f_private_compensacion_contexto('CIERRES','CERRAR');
 PERFORM public.f_private_compensacion_cierre_bloquear(p_id_periodo);
 IF p_version IS NULL OR p_version IS DISTINCT FROM public.f_private_compensacion_cierre_version(p_id_periodo,p_exigir_pago_total) THEN
  RAISE EXCEPTION 'La prevalidacion cambio; actualice antes de cerrar';
 END IF;
 RETURN public.f_post_tb_compensacion_cierre(p_id_periodo,p_exigir_pago_total);
END; $$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_cierre_periodos()
RETURNS SETOF jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
BEGIN
 PERFORM public.f_private_compensacion_contexto('CIERRES','CONSULTAR');
 RETURN QUERY SELECT jsonb_build_object('id',pe.id,'periodo',pe.periodo,'nombre',pe.nombre,
  'fecha_inicio',pe.fecha_inicio,'fecha_fin',pe.fecha_fin,'zona_horaria',pe.zona_horaria,'estado_periodo',pe.estado_periodo,
  'tiene_cierre_vigente',EXISTS(SELECT 1 FROM public.tb_compensacion_cierre ci WHERE ci.id_periodo=pe.id AND ci.estado_cierre='VIGENTE'))
 FROM public.tb_compensacion_periodo pe ORDER BY pe.periodo DESC,pe.id DESC;
END; $$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_pago(p_id_liquidacion bigint, p_componente character varying, p_monto numeric, p_fecha_pago timestamp with time zone, p_referencia character varying, p_medio_pago character varying DEFAULT NULL::character varying, p_id_cuenta_pago bigint DEFAULT NULL::bigint, p_observacion text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_componente character varying(20) := UPPER(TRIM(COALESCE(p_componente, '')));
  v_monto numeric(14, 2) := ROUND(COALESCE(p_monto, 0), 2);
  v_referencia text := NULLIF(TRIM(p_referencia), '');
  v_id_cuenta bigint := p_id_cuenta_pago;
  v_resumen jsonb;
  v_saldo numeric(14, 2);
  v_id_pago bigint;
  v_politica_cierre character varying(50);
  v_existente public.tb_compensacion_pago%ROWTYPE; v_payload jsonb;
BEGIN
  IF nullif(btrim(p_referencia),'') IS NULL OR p_monto IS NULL OR p_monto<>round(p_monto,2) THEN
    RAISE EXCEPTION 'Referencia y monto exacto obligatorios'; END IF;
  IF v_componente NOT IN ('SUELDO', 'COMISIONES', 'TOTAL') THEN
    RAISE EXCEPTION 'El componente debe ser SUELDO, COMISIONES o TOTAL';
  END IF;

  IF v_monto <= 0 THEN
    RAISE EXCEPTION 'El monto del pago debe ser mayor que cero';
  END IF;

  IF p_fecha_pago IS NULL OR p_fecha_pago > now() THEN
    RAISE EXCEPTION 'La fecha del pago es obligatoria y no puede ser futura';
  END IF;

  IF v_referencia IS NULL THEN
    RAISE EXCEPTION 'La referencia del pago es obligatoria';
  END IF;

  IF length(TRIM(p_referencia)) > 200 THEN
    RAISE EXCEPTION 'La referencia del pago no puede superar 200 caracteres';
  END IF;

  IF length(TRIM(COALESCE(p_medio_pago, ''))) > 50 THEN
    RAISE EXCEPTION 'El medio de pago no puede superar 50 caracteres';
  END IF;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion;

  IF v_liquidacion.id IS NULL THEN
    RAISE EXCEPTION 'La liquidacion no existe';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_liquidacion.id_periodo
  FOR UPDATE;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion
  FOR UPDATE;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_liquidacion.id_colaborador, 'PAGAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_payload:=jsonb_build_object('liquidacion',p_id_liquidacion,'componente',p_componente,'monto',p_monto,
    'fecha',extract(epoch FROM p_fecha_pago),'referencia',p_referencia,'medio',p_medio_pago,'cuenta',p_id_cuenta_pago,'observacion',p_observacion);
  PERFORM pg_advisory_xact_lock(hashtextextended('compensacion:pago:ref:'||v_referencia,0));
  SELECT * INTO v_existente FROM public.tb_compensacion_pago WHERE tipo_movimiento='PAGO' AND referencia=v_referencia;
  IF v_existente.id IS NOT NULL THEN
    IF v_existente.id_liquidacion IS DISTINCT FROM p_id_liquidacion OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_aprobacion a WHERE a.id_liquidacion=p_id_liquidacion
        AND a.etapa='SOLICITUD_PAGO_V98' AND a.datos_decision->>'id_pago'=v_existente.id::text
        AND a.datos_decision->'payload'=v_payload) THEN
      RAISE EXCEPTION 'Referencia de pago reutilizada con payload diferente'; END IF;
    RETURN jsonb_build_object('id_pago',v_existente.id,'id_liquidacion',p_id_liquidacion,'componente',v_existente.componente,
      'monto',v_existente.monto,'referencia',v_existente.referencia,'resumen',public.f_private_compensacion_pago_resumen(p_id_liquidacion),'reutilizado',true);
  END IF;
  IF v_liquidacion.estado_liquidacion NOT IN ('APROBADA', 'PAGO_PARCIAL') THEN
    RAISE EXCEPTION 'Solo se puede pagar una liquidacion aprobada';
  END IF;

  IF v_periodo.estado_periodo = 'CERRADO' THEN
    SELECT c.snapshot_resumen ->> 'politica_pago'
    INTO v_politica_cierre
    FROM public.tb_compensacion_cierre c
    WHERE c.id_periodo = v_periodo.id
      AND c.estado_cierre = 'VIGENTE';

    IF v_politica_cierre IS DISTINCT FROM 'PERMITIR_CUENTAS_POR_PAGAR' THEN
      RAISE EXCEPTION
        'El cierre del periodo no permite registrar pagos posteriores';
    END IF;
  END IF;



  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_pago
    WHERE tipo_movimiento = 'PAGO' AND referencia = v_referencia
  ) THEN
    RAISE EXCEPTION 'La referencia de pago ya fue registrada';
  END IF;

  v_resumen := public.f_private_compensacion_pago_resumen(p_id_liquidacion);

  IF v_componente = 'TOTAL'
     AND COALESCE((v_resumen ->> 'pagado_sueldo')::numeric, 0)
       + COALESCE((v_resumen ->> 'pagado_comisiones')::numeric, 0) > 0 THEN
    RAISE EXCEPTION 'La liquidacion ya usa pagos separados por componentes';
  END IF;

  IF v_componente IN ('SUELDO', 'COMISIONES')
     AND COALESCE((v_resumen ->> 'pagado_total')::numeric, 0) > 0 THEN
    RAISE EXCEPTION 'La liquidacion ya usa pagos por total';
  END IF;

  v_saldo := CASE v_componente
    WHEN 'TOTAL' THEN (v_resumen ->> 'saldo_total')::numeric
    WHEN 'SUELDO' THEN (v_resumen ->> 'saldo_sueldo')::numeric
    WHEN 'COMISIONES' THEN (v_resumen ->> 'saldo_comisiones')::numeric
  END;

  IF v_monto > v_saldo THEN
    RAISE EXCEPTION 'El monto excede el saldo del componente: %', v_saldo;
  END IF;

  IF v_id_cuenta IS NULL THEN
    SELECT cp.id INTO v_id_cuenta
    FROM public.tb_compensacion_cuenta_pago cp
    JOIN public.tb_estado e ON e.id = cp.id_estado
    WHERE cp.id_colaborador = v_liquidacion.id_colaborador
      AND cp.moneda = 'PEN'
      AND cp.es_principal
      AND UPPER(e.nombre) = 'ACTIVO'
      AND cp.fecha_inicio <= (p_fecha_pago AT TIME ZONE 'America/Lima')::date
      AND (cp.fecha_fin IS NULL OR cp.fecha_fin >= (p_fecha_pago AT TIME ZONE 'America/Lima')::date)
    ORDER BY cp.fecha_inicio DESC, cp.id DESC
    LIMIT 1;
  ELSE
    IF NOT EXISTS (
      SELECT 1
      FROM public.tb_compensacion_cuenta_pago cp
      JOIN public.tb_estado e ON e.id = cp.id_estado
      WHERE cp.id = v_id_cuenta
        AND cp.id_colaborador = v_liquidacion.id_colaborador
        AND cp.moneda = 'PEN'
        AND UPPER(e.nombre) = 'ACTIVO'
        AND cp.fecha_inicio <= (p_fecha_pago AT TIME ZONE 'America/Lima')::date
        AND (cp.fecha_fin IS NULL OR cp.fecha_fin >= (p_fecha_pago AT TIME ZONE 'America/Lima')::date)
    ) THEN
      RAISE EXCEPTION 'La cuenta no pertenece al colaborador o no estaba vigente';
    END IF;
  END IF;

  INSERT INTO public.tb_compensacion_pago (
    id_liquidacion, tipo_movimiento, componente, monto, moneda,
    fecha_pago, medio_pago, referencia, id_cuenta_pago,
    observacion, id_usuario
  ) VALUES (
    p_id_liquidacion, 'PAGO', v_componente, v_monto, 'PEN',
    p_fecha_pago, NULLIF(TRIM(p_medio_pago), ''), v_referencia,
    v_id_cuenta, NULLIF(TRIM(p_observacion), ''), v_id_actor
  ) RETURNING id INTO v_id_pago;

  INSERT INTO public.tb_compensacion_aprobacion(alcance,id_liquidacion,numero_paso,etapa,decision,comentario,id_usuario_aprueba,datos_decision)
  SELECT 'LIQUIDACION',p_id_liquidacion,coalesce(max(numero_paso),0)+1,'SOLICITUD_PAGO_V98','APROBADO',btrim(p_observacion),v_id_actor,
    jsonb_build_object('id_pago',v_id_pago,'payload',v_payload) FROM public.tb_compensacion_aprobacion WHERE id_liquidacion=p_id_liquidacion;
  v_resumen := public.f_private_compensacion_pago_sincronizar(
    p_id_liquidacion, v_id_actor
  );

  RETURN jsonb_build_object(
    'id_pago', v_id_pago,
    'id_liquidacion', p_id_liquidacion,
    'componente', v_componente,
    'monto', v_monto,
    'referencia', v_referencia,
    'resumen', v_resumen,
    'mensaje', 'Pago registrado'
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_pago_reversar(p_id_pago bigint, p_referencia character varying, p_motivo text, p_fecha_reversa timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_pago public.tb_compensacion_pago%ROWTYPE;
  v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_referencia text := NULLIF(TRIM(p_referencia), '');
  v_motivo text := NULLIF(TRIM(p_motivo), '');
  v_id_reversa bigint;
  v_resumen jsonb;
  v_cierre public.tb_compensacion_cierre%ROWTYPE;
  v_existente public.tb_compensacion_pago%ROWTYPE; v_payload jsonb;
  v_fecha_reversa timestamp with time zone:=coalesce(p_fecha_reversa,now());
BEGIN
  IF nullif(btrim(p_referencia),'') IS NULL OR length(btrim(coalesce(p_motivo,'')))<10 THEN RAISE EXCEPTION 'Referencia y motivo de al menos diez caracteres obligatorios'; END IF;
  IF v_referencia IS NULL OR v_motivo IS NULL THEN
    RAISE EXCEPTION 'La referencia y el motivo de la reversa son obligatorios';
  END IF;

  IF length(TRIM(p_referencia)) > 200 THEN
    RAISE EXCEPTION 'La referencia de reversa no puede superar 200 caracteres';
  END IF;

  IF v_fecha_reversa > now() THEN
    RAISE EXCEPTION 'La fecha de reversa no puede ser futura';
  END IF;

  SELECT * INTO v_pago
  FROM public.tb_compensacion_pago
  WHERE id = p_id_pago;

  IF v_pago.id IS NULL OR v_pago.tipo_movimiento <> 'PAGO' THEN
    RAISE EXCEPTION 'El pago de origen no existe o no es reversible';
  END IF;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = v_pago.id_liquidacion;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_liquidacion.id_periodo
  FOR UPDATE;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = v_pago.id_liquidacion
  FOR UPDATE;

  SELECT * INTO v_pago
  FROM public.tb_compensacion_pago
  WHERE id = p_id_pago
  FOR UPDATE;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_liquidacion.id_colaborador, 'PAGAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_payload:=jsonb_build_object('pago',p_id_pago,'referencia',p_referencia,'motivo',p_motivo,'fecha',extract(epoch FROM p_fecha_reversa));
  PERFORM pg_advisory_xact_lock(hashtextextended('compensacion:reversa:ref:'||v_referencia,0));
  SELECT * INTO v_existente FROM public.tb_compensacion_pago WHERE tipo_movimiento='REVERSA' AND referencia=v_referencia;
  IF v_existente.id IS NOT NULL THEN
    IF v_existente.id_pago_origen IS DISTINCT FROM p_id_pago OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_aprobacion a WHERE a.id_liquidacion=v_pago.id_liquidacion
      AND a.etapa='SOLICITUD_REVERSA_V98' AND a.datos_decision->>'id_pago'=v_existente.id::text
      AND a.datos_decision->'payload'=v_payload) THEN RAISE EXCEPTION 'Referencia de reversa reutilizada con payload diferente'; END IF;
    RETURN jsonb_build_object('id_reversa',v_existente.id,'id_pago_origen',p_id_pago,'id_liquidacion',v_pago.id_liquidacion,
      'monto',v_pago.monto,'resumen',public.f_private_compensacion_pago_resumen(v_pago.id_liquidacion),'reutilizado',true);
  END IF;
  IF v_fecha_reversa < v_pago.fecha_pago THEN
    RAISE EXCEPTION 'La reversa no puede ser anterior al pago original';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_pago
    WHERE id_pago_origen = p_id_pago AND tipo_movimiento = 'REVERSA'
  ) THEN
    RAISE EXCEPTION 'El pago ya fue reversado';
  END IF;

  IF v_periodo.estado_periodo = 'CERRADO' THEN
    SELECT * INTO v_cierre
    FROM public.tb_compensacion_cierre
    WHERE id_periodo = v_periodo.id
      AND estado_cierre = 'VIGENTE';

    IF v_cierre.id IS NULL
       OR v_cierre.snapshot_resumen ->> 'politica_pago'
         IS DISTINCT FROM 'PERMITIR_CUENTAS_POR_PAGAR' THEN
      RAISE EXCEPTION
        'El cierre del periodo no permite reversar pagos posteriores';
    END IF;

    IF v_pago.fecha_registro <= v_cierre.fecha_cierre THEN
      RAISE EXCEPTION
        'Para reversar un pago congelado por el cierre debe reabrir el periodo';
    END IF;
  END IF;



  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_pago
    WHERE tipo_movimiento = 'REVERSA' AND referencia = v_referencia
  ) THEN
    RAISE EXCEPTION 'La referencia de reversa ya fue registrada';
  END IF;

  INSERT INTO public.tb_compensacion_pago (
    id_liquidacion, tipo_movimiento, componente, monto, moneda,
    fecha_pago, medio_pago, referencia, id_cuenta_pago, id_pago_origen,
    observacion, id_usuario
  ) VALUES (
    v_pago.id_liquidacion, 'REVERSA', v_pago.componente, v_pago.monto,
    v_pago.moneda, v_fecha_reversa, v_pago.medio_pago, v_referencia,
    v_pago.id_cuenta_pago, v_pago.id, v_motivo, v_id_actor
  ) RETURNING id INTO v_id_reversa;

  INSERT INTO public.tb_compensacion_aprobacion(alcance,id_liquidacion,numero_paso,etapa,decision,comentario,id_usuario_aprueba,datos_decision)
  SELECT 'LIQUIDACION',v_pago.id_liquidacion,coalesce(max(numero_paso),0)+1,'SOLICITUD_REVERSA_V98','APROBADO',v_motivo,v_id_actor,
    jsonb_build_object('id_pago',v_id_reversa,'payload',v_payload) FROM public.tb_compensacion_aprobacion WHERE id_liquidacion=v_pago.id_liquidacion;
  v_resumen := public.f_private_compensacion_pago_sincronizar(
    v_pago.id_liquidacion, v_id_actor
  );

  RETURN jsonb_build_object(
    'id_reversa', v_id_reversa,
    'id_pago_origen', v_pago.id,
    'id_liquidacion', v_pago.id_liquidacion,
    'monto', v_pago.monto,
    'resumen', v_resumen,
    'mensaje', 'Pago reversado sin eliminar el movimiento original'
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_ajuste(p_id_periodo_destino bigint, p_id_colaborador bigint, p_id_concepto bigint, p_naturaleza character varying, p_monto numeric, p_motivo text, p_id_detalle_origen bigint DEFAULT NULL::bigint, p_evidencia jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_naturaleza character varying(20) := UPPER(TRIM(COALESCE(p_naturaleza, '')));
  v_monto numeric(14, 2) := ROUND(COALESCE(p_monto, 0), 2);
  v_motivo text := NULLIF(TRIM(p_motivo), '');
  v_id_ajuste bigint;
  v_clave uuid; v_marcadores jsonb; v_existente public.tb_compensacion_ajuste%ROWTYPE; v_evidencia_original jsonb;
  v_payload jsonb; v_evidencia_guardar jsonb:=p_evidencia;
BEGIN
  IF length(btrim(coalesce(p_motivo,'')))<10 OR p_monto IS NULL OR p_monto<>round(p_monto,2) THEN RAISE EXCEPTION 'Justificacion minima diez caracteres y monto exacto obligatorios'; END IF;
  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) NOT IN('array','object') THEN RAISE EXCEPTION 'Evidencia JSON invalida'; END IF;
  SELECT coalesce(jsonb_agg(x),'[]') INTO v_marcadores FROM jsonb_array_elements(CASE jsonb_typeof(p_evidencia) WHEN 'array' THEN p_evidencia ELSE jsonb_build_array(p_evidencia) END) x WHERE x->>'tipo'='SOLICITUD_AJUSTE';
  IF jsonb_array_length(v_marcadores)>1 THEN RAISE EXCEPTION 'Solo se admite una clave de solicitud'; END IF;
  IF jsonb_array_length(v_marcadores)=1 THEN
    IF nullif(v_marcadores->0->>'clave','') IS NULL THEN RAISE EXCEPTION 'La solicitud requiere clave UUID'; END IF;
    v_clave:=(v_marcadores->0->>'clave')::uuid;
    IF (jsonb_typeof(p_evidencia)='object' AND p_evidencia ? '_solicitud_v98') OR EXISTS(
      SELECT 1 FROM jsonb_array_elements(CASE jsonb_typeof(p_evidencia) WHEN 'array' THEN p_evidencia ELSE '[]'::jsonb END) x WHERE x->>'tipo'='SOLICITUD_PAYLOAD_V98') THEN
      RAISE EXCEPTION 'La evidencia contiene metadatos reservados del servidor'; END IF;
    v_payload:=jsonb_build_object('periodo',p_id_periodo_destino,'colaborador',p_id_colaborador,'concepto',p_id_concepto,
      'naturaleza',p_naturaleza,'monto',p_monto,'motivo',p_motivo,'detalle',p_id_detalle_origen,'evidencia',p_evidencia);
    PERFORM public.f_private_compensacion_liquidacion_validar_alcance(p_id_colaborador,'REGISTRAR',(SELECT fecha_fin FROM public.tb_compensacion_periodo WHERE id=p_id_periodo_destino));
    -- Parent before request lock: same order as all existing adjustment writers.
    PERFORM id FROM public.tb_compensacion_periodo WHERE id=p_id_periodo_destino FOR UPDATE;
    PERFORM pg_advisory_xact_lock(hashtextextended('compensacion:ajuste:solicitud:'||v_clave::text,0));
    SELECT a.* INTO v_existente FROM public.tb_compensacion_ajuste a WHERE EXISTS(
      SELECT 1 FROM jsonb_array_elements(CASE jsonb_typeof(a.evidencia) WHEN 'array' THEN a.evidencia ELSE jsonb_build_array(a.evidencia) END) x
      WHERE x->>'tipo'='SOLICITUD_AJUSTE' AND translate(lower(x->>'clave'),'-{}','')=replace(v_clave::text,'-','')) ORDER BY a.id LIMIT 1;
    IF v_existente.id IS NOT NULL THEN
      IF jsonb_typeof(v_existente.evidencia)='array' THEN
        SELECT x->'payload' INTO v_evidencia_original FROM jsonb_array_elements(v_existente.evidencia) x WHERE x->>'tipo'='SOLICITUD_PAYLOAD_V98';
      ELSE v_evidencia_original:=v_existente.evidencia->'_solicitud_v98'; END IF;
      IF v_existente.id_periodo_destino IS DISTINCT FROM p_id_periodo_destino OR v_existente.id_colaborador IS DISTINCT FROM p_id_colaborador
        OR v_existente.id_concepto IS DISTINCT FROM p_id_concepto OR v_existente.id_detalle_origen IS DISTINCT FROM p_id_detalle_origen
        OR v_existente.naturaleza IS DISTINCT FROM v_naturaleza OR v_existente.monto IS DISTINCT FROM p_monto OR v_existente.motivo IS DISTINCT FROM v_motivo
        OR v_evidencia_original IS DISTINCT FROM v_payload OR v_existente.id_usuario_solicita IS DISTINCT FROM (SELECT id FROM public.tb_usuario WHERE auth_user_id=auth.uid()) THEN
        RAISE EXCEPTION 'Clave de ajuste reutilizada con payload diferente'; END IF;
      RETURN jsonb_build_object('id',v_existente.id,'estado_ajuste',v_existente.estado_ajuste,'monto',v_existente.monto,'reutilizado',true);
    END IF;
    v_evidencia_guardar:=CASE jsonb_typeof(p_evidencia) WHEN 'object' THEN p_evidencia||jsonb_build_object('_solicitud_v98',v_payload)
      ELSE p_evidencia||jsonb_build_array(jsonb_build_object('tipo','SOLICITUD_PAYLOAD_V98','payload',v_payload)) END;
  END IF;
  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo_destino
  FOR UPDATE;

  IF v_periodo.id IS NULL THEN
    RAISE EXCEPTION 'El periodo destino no existe';
  END IF;

  IF v_periodo.estado_periodo NOT IN (
    'ABIERTO', 'EN_CALCULO', 'EN_REVISION', 'OBSERVADO', 'REABIERTO'
  ) THEN
    RAISE EXCEPTION 'El periodo destino no admite ajustes';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    p_id_colaborador, 'REGISTRAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_naturaleza NOT IN ('INGRESO', 'DESCUENTO') THEN
    RAISE EXCEPTION 'La naturaleza debe ser INGRESO o DESCUENTO';
  END IF;

  IF v_monto <= 0 THEN
    RAISE EXCEPTION 'El monto del ajuste debe ser mayor que cero';
  END IF;

  IF v_motivo IS NULL THEN
    RAISE EXCEPTION 'El motivo del ajuste es obligatorio';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_concepto WHERE id = p_id_concepto
  ) THEN
    RAISE EXCEPTION 'El concepto no existe';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) NOT IN ('array', 'object') THEN
    RAISE EXCEPTION 'La evidencia debe ser un arreglo u objeto JSON';
  END IF;

  IF p_id_detalle_origen IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_liquidacion_detalle d
    JOIN public.tb_compensacion_liquidacion l ON l.id = d.id_liquidacion
    JOIN public.tb_compensacion_cierre_liquidacion cl ON cl.id_liquidacion = l.id
    JOIN public.tb_compensacion_cierre ci ON ci.id = cl.id_cierre
    JOIN public.tb_compensacion_periodo po ON po.id = ci.id_periodo
    WHERE d.id = p_id_detalle_origen
      AND l.id_colaborador = p_id_colaborador
      AND d.id_concepto = p_id_concepto
      AND ci.estado_cierre = 'VIGENTE'
      AND po.periodo < v_periodo.periodo
  ) THEN
    RAISE EXCEPTION 'El detalle origen no pertenece a un cierre vigente anterior';
  END IF;

  IF p_id_detalle_origen IS NOT NULL THEN
    PERFORM pg_advisory_xact_lock(hashtextextended(
      'compensacion_ajuste:' || p_id_detalle_origen || ':' || v_naturaleza,
      0
    ));

    IF EXISTS (
      SELECT 1
      FROM public.tb_compensacion_ajuste a
      WHERE a.id_detalle_origen = p_id_detalle_origen
        AND a.naturaleza = v_naturaleza
        AND a.estado_ajuste IN ('PENDIENTE', 'APROBADO', 'APLICADO')
    ) THEN
      RAISE EXCEPTION 'El detalle origen ya tiene un ajuste vigente de la misma naturaleza';
    END IF;
  END IF;

  INSERT INTO public.tb_compensacion_ajuste (
    id_periodo_destino, id_colaborador, id_concepto, id_detalle_origen,
    naturaleza, monto, motivo, evidencia, estado_ajuste,
    id_usuario_solicita
  ) VALUES (
    p_id_periodo_destino, p_id_colaborador, p_id_concepto,
    p_id_detalle_origen, v_naturaleza, v_monto, v_motivo,
    v_evidencia_guardar, 'PENDIENTE', v_id_actor
  ) RETURNING id INTO v_id_ajuste;

  RETURN jsonb_build_object(
    'id', v_id_ajuste,
    'estado_ajuste', 'PENDIENTE',
    'monto', v_monto,
    'mensaje', 'Ajuste registrado para revision'
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_contexto(character varying,character varying) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liquidacion_validar_alcance(bigint,character varying,date) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liquidacion_decidir(bigint,character varying,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_patch_tb_compensacion_liquidacion_reabrir_revision(bigint,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_post_tb_compensacion_cierre_reabrir(bigint,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_tb_compensacion_cierre_reabrir(bigint,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_tb_compensacion_ajuste_decidir(bigint,character varying,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_tb_compensacion_ajuste_decidir(bigint,character varying,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_tb_compensacion_ajuste_anular(bigint,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_tb_compensacion_ajuste_anular(bigint,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_sueldo_fuente_vigente(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_sueldo_version(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_sueldo_revision(bigint) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_sueldo_revision(bigint) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_sueldo_revision(bigint,text,text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_sueldo_revision(bigint,text,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_cierre_bloquear(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_cierre_version(bigint,boolean) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_tb_compensacion_cierre_prevalidar(bigint,boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_tb_compensacion_cierre_prevalidar(bigint,boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_cierre_versionado(bigint,text,boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_cierre_versionado(bigint,text,boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_cierre_periodos() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_cierre_periodos() TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_tb_compensacion_pago(bigint,character varying,numeric,timestamp with time zone,character varying,character varying,bigint,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_tb_compensacion_pago(bigint,character varying,numeric,timestamp with time zone,character varying,character varying,bigint,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_tb_compensacion_pago_reversar(bigint,character varying,text,timestamp with time zone) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_tb_compensacion_pago_reversar(bigint,character varying,text,timestamp with time zone) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_tb_compensacion_ajuste(bigint,bigint,bigint,character varying,numeric,text,bigint,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_tb_compensacion_ajuste(bigint,bigint,bigint,character varying,numeric,text,bigint,jsonb) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_tb_compensacion_cierre(bigint,boolean) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_patch_tb_compensacion_liquidacion_aprobar(bigint,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_patch_tb_compensacion_liquidacion_observar(bigint,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_patch_tb_compensacion_liquidacion_rechazar(bigint,text) FROM PUBLIC,anon,authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
 pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_contexto','f_private_compensacion_liquidacion_validar_alcance','f_private_compensacion_liquidacion_decidir','f_patch_tb_compensacion_liquidacion_reabrir_revision','f_post_tb_compensacion_cierre_reabrir','f_post_tb_compensacion_ajuste_decidir','f_post_tb_compensacion_ajuste_anular','f_private_compensacion_sueldo_fuente_vigente','f_private_compensacion_sueldo_version','f_get_compensacion_sueldo_revision','f_post_compensacion_sueldo_revision','f_private_compensacion_cierre_bloquear','f_private_compensacion_cierre_version','f_get_tb_compensacion_cierre_prevalidar','f_post_compensacion_cierre_versionado','f_get_compensacion_cierre_periodos','f_post_tb_compensacion_pago','f_post_tb_compensacion_pago_reversar','f_post_tb_compensacion_ajuste','f_post_tb_compensacion_cierre','f_patch_tb_compensacion_liquidacion_aprobar','f_patch_tb_compensacion_liquidacion_observar','f_patch_tb_compensacion_liquidacion_rechazar')
ORDER BY n.nspname,p.proname;
