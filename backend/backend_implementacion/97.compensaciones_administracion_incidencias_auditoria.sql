-- Administracion bloque 4. Requiere SQL96. Sin tablas nuevas ni tarifas modificadas.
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
  OR e.fuente='CLIENTE' AND t.codigo<>'TIKTOK_LIVE';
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
;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_incidencia_validar_alcance(p_id_evento bigint, p_accion character varying, p_bloquear boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_contexto jsonb;
  v_alcance character varying;
  v_accion character varying := UPPER(TRIM(COALESCE(p_accion, '')));
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
BEGIN
  IF COALESCE(p_bloquear,false) THEN
    PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=(SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=p_id_evento) ORDER BY pe.id FOR UPDATE;
  END IF;
  IF COALESCE(p_bloquear, false) THEN
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento
    FOR UPDATE;
  ELSE
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento;
  END IF;

  IF v_evento.id IS NULL THEN
    RAISE EXCEPTION 'La incidencia no existe';
  END IF;

  IF v_evento.datos->>'flujo'='FACTURACION_AUDITORIA_V1' AND v_accion<>'CONSULTAR' THEN
    RAISE EXCEPTION 'El reporte se modifica y revisa exclusivamente en Auditoria de Facturacion';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento_tipo t
    WHERE t.id = v_evento.id_tipo_evento
      AND t.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
  ) THEN
    RAISE EXCEPTION 'El evento no corresponde al flujo de incidencias';
  END IF;

  v_contexto := public.f_private_compensacion_contexto('INCIDENCIAS', v_accion);
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,v_evento.id_colaborador_responsable,(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date) THEN
    RAISE EXCEPTION 'La incidencia no corresponde a su equipo vigente';
  END IF;
  IF v_alcance='SEDE' AND v_accion IN ('EDITAR','REGISTRAR')
      AND v_evento.id_usuario_registra IS DISTINCT FROM (v_contexto->>'id_usuario')::bigint THEN
    RAISE EXCEPTION 'Solo el registrador puede modificar o enviar el reporte';
  END IF;
  IF v_accion<>'CONSULTAR' THEN
    PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
    IF v_evento.id_colaborador_beneficiario IS NOT NULL THEN PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_beneficiario,v_evento.periodo_imputacion); END IF;
  END IF;
  IF v_accion IN('REVISAR','APROBAR') AND ((v_contexto->>'id_usuario')::bigint=v_evento.id_usuario_registra OR v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable)) THEN
    RAISE EXCEPTION 'La incidencia requiere un revisor independiente del autor, reportante y responsable'; END IF;
  IF v_accion IN ('REVISAR', 'APROBAR') THEN
    IF v_alcance='SEDE' AND (v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable)
       OR v_evento.id_usuario_registra=(v_contexto->>'id_usuario')::bigint) THEN
      RAISE EXCEPTION 'Una incidencia propia o reportada por Jefatura requiere revision administrativa';
    END IF;
    IF v_alcance = 'PROPIO' THEN
      RAISE EXCEPTION 'La revision de incidencias requiere alcance de sede o global';
    END IF;

    IF v_alcance = 'SEDE'
       AND v_evento.id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance THEN
      RAISE EXCEPTION 'Solo la sede responsable puede resolver la incidencia';
    END IF;
  ELSE
    IF v_alcance = 'PROPIO'
       AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_beneficiario
       AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_responsable THEN
      RAISE EXCEPTION 'Solo puede acceder a incidencias donde participa';
    END IF;

    IF v_alcance = 'SEDE'
       AND v_evento.id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance
       AND v_evento.id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance THEN
      RAISE EXCEPTION 'La incidencia no pertenece a su sede autorizada';
    END IF;

    IF v_accion IN ('REGISTRAR', 'EDITAR')
       AND v_alcance = 'PROPIO'
       AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_beneficiario THEN
      RAISE EXCEPTION 'Solo el reportante puede modificar o enviar la incidencia';
    END IF;

    IF v_accion IN ('REGISTRAR', 'EDITAR')
       AND v_alcance = 'SEDE'
       AND v_evento.id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance THEN
      RAISE EXCEPTION 'Solo la sede reportante puede modificar o enviar la incidencia';
    END IF;
  END IF;

  RETURN v_contexto || jsonb_build_object(
    'id_evento', v_evento.id,
    'estado_evento', v_evento.estado_evento
  );
END;
$function$
;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_descuento_incidente(p_id_evento bigint)
 RETURNS numeric
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  ev public.tb_compensacion_evento%ROWTYPE;
  pt public.tb_compensacion_penalidad_tipo%ROWTYPE;
  dia date;
  mes date;
  perdio boolean;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'Incidencia inexistente'; END IF;
  pt:=public.f_private_compensacion_incidencia_penalidad_registrada(p_id_evento);
  IF pt.codigo IS NULL OR pt.codigo NOT IN ('ATC_UNIFORME','ATC_INDISCIPLINA') THEN
    RAISE EXCEPTION 'El calculo cronologico solo aplica a uniforme e indisciplina de ATC';
  END IF;
  dia:=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date;
  mes:=date_trunc('month',dia)::date;
  IF ev.periodo_imputacion IS DISTINCT FROM mes THEN
    RAISE EXCEPTION 'La incidencia debe imputarse al mes del hecho';
  END IF;
  IF ev.estado_evento NOT IN ('PENDIENTE','APROBADO','LIQUIDADO') THEN RETURN 0::numeric; END IF;

  -- Validar el cargo del responsable a la fecha del hecho, no el rol del actor
  -- administrativo que resuelve ni la sede actual del usuario de ATC.
  -- La ultima asignacion activa vigente debe corresponder a la penalidad registrada.
  IF NOT EXISTS (
    SELECT 1 FROM (
      SELECT a.id_cargo FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE a.id_colaborador=ev.id_colaborador_responsable
        AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
    ) vigente
    JOIN public.tb_compensacion_cargo ca ON ca.id=vigente.id_cargo
    WHERE ca.codigo='ATENCION_CLIENTE' AND ca.id=pt.id_cargo
  ) THEN RAISE EXCEPTION 'La incidencia requiere cargo ATENCION_CLIENTE vigente para el responsable'; END IF;

  -- Orden cronologico (fecha_evento,id), no orden de aprobacion. El candidato
  -- puede estar PENDIENTE; los antecedentes solo APROBADO/LIQUIDADO, excluyendo self.
  -- Uniforme: una sola multa por persona/dia, incluso entre versiones de PT.
  IF pt.codigo='ATC_UNIFORME' AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)='ATC_UNIFORME'
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date=dia
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
  ) THEN RETURN 0::numeric; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND ant.periodo_imputacion=mes
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date>=mes
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)
          IN ('ATC_UNIFORME','ATC_INDISCIPLINA')
  ) OR EXISTS (
    -- Una tardanza confirmada mayor a cinco minutos pierde puntualidad;
    -- solo dias previos del mismo mes habilitan multa para este candidato.
    SELECT 1 FROM public.tb_asistencia_jornada j
    LEFT JOIN public.tb_asistencia_carga c ON c.id=j.id_carga
    WHERE j.id_colaborador=ev.id_colaborador_responsable AND j.fecha>=mes AND j.fecha<=dia AND j.entrada_real<ev.fecha_evento
      AND (j.id_carga IS NULL OR c.estado_carga='CONFIRMADA')
      AND j.estado_dia NOT IN ('PENDIENTE','DATOS_INCONSISTENTES','SIN_MARCACION')
      AND j.entrada_real>j.entrada_programada+interval '5 minutes'
  ) INTO perdio;
  -- Importe de la PT registrada (snapshot), nunca una tarifa fija nueva.
  RETURN CASE WHEN perdio THEN pt.monto_referencia ELSE 0::numeric END;
END;
$function$
;
REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_descuento_incidente(bigint) FROM PUBLIC,anon,authenticated;;
CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_resolver(p_id bigint, p_decision character varying, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_id_actor bigint;
  v_id_colaborador_actor bigint;
  v_decision character varying := UPPER(TRIM(COALESCE(p_decision, '')));
  v_paso integer;
  v_snapshot jsonb;
  v_importe_descuento numeric;
  v_revision_admin boolean := false;
BEGIN
  IF v_decision NOT IN ('APROBADO', 'RECHAZADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO o RECHAZADO';
  END IF;

  v_contexto := public.f_private_compensacion_incidencia_validar_alcance(
    p_id,
    CASE WHEN v_decision = 'APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,
    true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;
  v_penalidad := public.f_private_compensacion_incidencia_penalidad_registrada(p_id);

  IF v_evento.estado_evento <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden resolver incidencias pendientes';
  END IF;

  IF v_id_actor = v_evento.id_usuario_registra
     OR v_id_colaborador_actor IN (
       v_evento.id_colaborador_beneficiario,
       v_evento.id_colaborador_responsable
     ) THEN
    RAISE EXCEPTION 'El reportante, el responsable o el registrador no pueden resolver la incidencia';
  END IF;

  IF coalesce(length(btrim(p_comentario)),0)<10 THEN RAISE EXCEPTION 'Explica el motivo de la decision (minimo diez caracteres)'; END IF;
  IF v_decision = 'RECHAZADO' AND NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el motivo del rechazo';
  END IF;

  IF v_decision = 'APROBADO'
     AND v_penalidad.requiere_respuesta
     AND NOT EXISTS (
       SELECT 1 FROM public.tb_compensacion_evento_revision
       WHERE id_evento = p_id
         AND etapa = 'DESCARGO'
         AND numero_paso > COALESCE((
           SELECT MAX(enviado.numero_paso)
           FROM public.tb_compensacion_evento_revision enviado
           WHERE enviado.id_evento = p_id
             AND enviado.decision = 'ENVIADO'
         ), 0)
     ) THEN
    RAISE EXCEPTION 'La penalidad requiere el descargo previo del responsable';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo = v_evento.periodo_imputacion
      AND pe.estado_periodo = 'CERRADO'
  ) THEN
    RAISE EXCEPTION 'El periodo de imputacion ya esta cerrado';
  END IF;

  IF v_decision='APROBADO' AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(v_evento.evidencia) x WHERE x->>'url' ~ '^https://[^[:space:]]+$') THEN RAISE EXCEPTION 'Adjunta evidencia HTTPS verificable antes de aprobar'; END IF;
  IF v_decision = 'APROBADO' THEN
    -- Orden fijo: tipo (evidencia compartida), despues persona/mes
    -- (uniforme/indisciplina entre tipos o versiones). Antes de leer confirmados.
    PERFORM pg_advisory_xact_lock(hashtextextended(
      'compensacion:incidencia:tipo:'||v_evento.id_penalidad_tipo::text,0));
    PERFORM pg_advisory_xact_lock(hashtextextended(
      'compensacion:incidencia:persona:'||v_evento.id_colaborador_responsable::text
      ||':'||v_evento.periodo_imputacion::text,0));
  END IF;

  IF v_decision = 'APROBADO' AND EXISTS (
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
      AND ev_otra.id_penalidad_tipo = v_evento.id_penalidad_tipo
      AND ev_otra.estado_evento IN ('APROBADO', 'LIQUIDADO')
  ) THEN
    RAISE EXCEPTION 'La evidencia ya tiene una penalidad aprobada del mismo tipo';
  END IF;

  IF v_decision = 'APROBADO' THEN
    v_importe_descuento := v_penalidad.monto_referencia;
    IF v_penalidad.codigo IN ('JEFE_UNIFORME','JEFE_INDISCIPLINA') THEN
      v_importe_descuento := public.f_private_compensacion_jefatura_descuento_incidente(p_id);
    ELSIF v_penalidad.codigo = 'JEFE_ERROR_CUADRO' THEN
      SELECT EXISTS (SELECT 1 FROM public.tb_usuario u WHERE u.id=v_id_actor
        AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))) INTO v_revision_admin;
      IF NOT v_revision_admin OR NULLIF(TRIM(p_comentario),'') IS NULL THEN
        RAISE EXCEPTION 'El error de cuadro requiere confirmacion administrativa explicita y comentario';
      END IF;
      -- Confirma el hecho; el importe mensual depende de todas las comisiones.
      v_importe_descuento := 0;
    END IF;
    v_snapshot := jsonb_build_object(
      'id_penalidad_tipo', v_penalidad.id,
      'codigo_penalidad', v_penalidad.codigo,
      'id_plan_version', v_penalidad.id_plan_version,
      'id_concepto_descuento', v_penalidad.id_concepto_descuento,
      'importe_descuento', v_importe_descuento,
      'id_colaborador_responsable', v_evento.id_colaborador_responsable,
      'id_concepto_bono_reportante', v_penalidad.id_concepto_bono_reportante,
      'importe_bono_reportante', CASE WHEN v_evento.datos->>'rol_reportante_registro'='5'
        THEN 0 ELSE COALESCE(v_penalidad.monto_bono_reportante, 0) END,
      'id_colaborador_reportante', v_evento.id_colaborador_beneficiario,
      'categoria', v_tipo.categoria,
      'configuracion_penalidad', v_penalidad.configuracion,
      'fecha_decision', now()
    );
    IF v_penalidad.codigo IN ('JEFE_UNIFORME','JEFE_INDISCIPLINA') THEN
      v_snapshot := v_snapshot || jsonb_build_object(
        'politica_descuento','JEFE_CRONOLOGICO_V1','pierde_bono_puntualidad',true,
        'orden_hechos','fecha_evento,id','recalcular_en_preliquidacion',true);
    ELSIF v_penalidad.codigo = 'JEFE_ERROR_CUADRO' THEN
      v_snapshot := v_snapshot || jsonb_build_object('revision_admin_confirmada',true,
        'id_usuario_revision_admin',v_id_actor,'calculo_mensual','JEFE_ERROR_CUADRO');
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(CIERRE_INCOMPLETO|RETRASO_VOUCHER|DESCUADRE|ERROR_PAGO_CRITICO)$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL OR jsonb_array_length(v_evento.evidencia)=0 THEN
        RAISE EXCEPTION 'El control de Pagos requiere evidencia y revision administrativa independiente'; END IF;
      IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia ref JOIN public.tb_operacion_proceso o ON o.id=ref.id_operacion
        JOIN public.tb_compensacion_colaborador responsable ON responsable.id=v_evento.id_colaborador_responsable
        WHERE ref.id_evento=p_id AND ref.tipo_referencia='OPERACION' AND coalesce(o.id_usuario_gestor,o.id_usuario)=responsable.id_usuario) THEN
        RAISE EXCEPTION 'Vincula la operacion del gestor responsable'; END IF;
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(CIERRE_INCOMPLETO|RETRASO_VOUCHER)$' AND NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento_referencia ref JOIN public.tb_operacion_proceso o ON o.id=ref.id_operacion
      CROSS JOIN LATERAL public.f_private_compensacion_pagos_fuentes(v_evento.id_colaborador_responsable,(o.fecha_pagado AT TIME ZONE 'America/Lima')::date) f
      WHERE ref.id_evento=p_id AND (f->>'id')::bigint=o.id AND f->>'pagada'='true' AND v_evento.fecha_evento>(f->>'limite')::timestamptz
        AND CASE WHEN v_penalidad.codigo ~ '_CIERRE_INCOMPLETO$' THEN f->>'cierre_estado' IN('POR_REVISAR','FUERA_DE_PLAZO')
          ELSE f->>'entrega_tardia'='true' OR (f->>'entrega_id' IS NULL AND now()>(f->>'limite')::timestamptz) END) THEN
      RAISE EXCEPTION 'No se acredita incumplimiento del plazo de 48 horas'; END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$' THEN
      v_importe_descuento:=public.f_private_compensacion_pagos_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'politica_descuento','PAGOS_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_ERROR_CUADRO$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL THEN
        RAISE EXCEPTION 'Cuadro de Pagos requiere revision administrativa motivada'; END IF;
      v_importe_descuento:=0;
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',0,'revision_admin_confirmada',true,'id_usuario_revision_admin',v_id_actor,'calculo_mensual','PAGOS_ERROR_CUADRO');
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_ERROR_PAGO_CRITICO$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL
        OR coalesce(v_evento.datos->>'monto_perdido','') !~ '^[0-9]+(\.[0-9]{1,2})?$'
        OR (v_evento.datos->>'monto_perdido')::numeric<=0 THEN
        RAISE EXCEPTION 'Error critico requiere perdida monetaria sustentada y revision administrativa'; END IF;
      IF coalesce((v_evento.datos->>'cuotas')::integer,1)<>1 THEN
        RAISE EXCEPTION 'El fraccionamiento requiere plan de ajustes mensual autorizado, no un descuento total automatico'; END IF;
      v_importe_descuento:=greatest(v_penalidad.monto_referencia,(v_evento.datos->>'monto_perdido')::numeric);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'monto_perdido',(v_evento.datos->>'monto_perdido')::numeric,'base_calculo','MONTO_PERDIDO','revision_admin_confirmada',true);
    END IF;
    IF v_penalidad.codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA') THEN
      PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
      v_importe_descuento:=public.f_private_compensacion_marketing_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'politica_descuento','MARKETING_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;
    IF v_penalidad.codigo IN('ATC_ERROR_DATOS','ATC_ABANDONO_CHAT') AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x
      WHERE x.datos->>'flujo'='MARKETING_CAPTURA_V1' AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_colaborador_responsable=v_evento.id_colaborador_responsable
        AND x.datos#>>'{revision_marketing,codigo_penalidad}'=v_penalidad.codigo
        AND (x.fecha_evento AT TIME ZONE 'America/Lima')::date=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date
        AND lower(btrim(x.datos#>>'{captura,conversacion}'))=lower(btrim(coalesce(v_evento.datos->>'conversacion',v_evento.datos->>'pancake_conversacion_id',v_evento.datos#>>'{captura,conversacion}',v_evento.datos#>>'{operacion,conversacion}')))) THEN
      PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
    END IF;
    IF v_penalidad.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA') THEN
      v_importe_descuento:=public.f_private_compensacion_atc_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'politica_descuento','ATC_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;
    IF v_penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA') THEN
      v_importe_descuento:=public.f_private_compensacion_facturacion_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,
        'politica_descuento','FACTURACION_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'APROBADO',
        base_calculo = 1,
        cantidad = 1,
        tarifa_aplicada = v_importe_descuento,
        importe_aprobado = v_importe_descuento,
        criterios_validacion_snapshot = v_snapshot,
        fecha_actualizacion = now()
    WHERE id = p_id;
  ELSE
    v_snapshot := jsonb_build_object(
      'estado_anterior', 'PENDIENTE',
      'motivo', TRIM(p_comentario),
      'fecha_decision', now()
    );

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'RECHAZADO', fecha_actualizacion = now()
    WHERE id = p_id;
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'DECISION_SEDE', v_decision,
    NULLIF(TRIM(p_comentario), ''), v_id_actor, v_snapshot
  );

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', v_decision,
    'importe_descuento', CASE
      WHEN v_decision = 'APROBADO' THEN v_importe_descuento ELSE NULL
    END,
    'importe_bono_reportante', CASE
      WHEN v_decision = 'APROBADO' THEN COALESCE((v_snapshot->>'importe_bono_reportante')::numeric,0)
      ELSE NULL
    END,
    'mensaje', CASE
      WHEN v_decision = 'APROBADO' THEN 'Incidencia aprobada con efectos congelados'
      ELSE 'Incidencia rechazada'
    END
  );
END;
$function$
;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_simular(p_id_periodo bigint, p_id_colaborador bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
WITH periodo AS (
  SELECT *
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo
), colaborador AS (
  SELECT *
  FROM public.tb_compensacion_colaborador
  WHERE id = p_id_colaborador
), tramos_base AS (
  SELECT
    a.id AS id_asignacion,
    a.id_cargo,
    a.id_sucursal,
    a.id_jornada,
    a.id_plan,
    pv.id AS id_plan_version,
    GREATEST(a.fecha_inicio, pv.fecha_inicio, hv.fecha_inicio, ip.fecha_inicio, pe.fecha_inicio, c.fecha_ingreso) AS fecha_inicio,
    LEAST(
      COALESCE(a.fecha_fin, pe.fecha_fin),
      COALESCE(pv.fecha_fin, pe.fecha_fin),
      COALESCE(hv.fecha_fin, pe.fecha_fin),
      ip.fecha_fin,
      pe.fecha_fin,
      COALESCE(c.fecha_cese, pe.fecha_fin)
    ) AS fecha_fin,
    ca.codigo AS cargo_codigo,
    ca.nombre AS cargo_nombre,
    s.nombre AS sucursal_nombre,
    j.codigo AS jornada_codigo,
    j.nombre AS jornada_nombre,
    j.dias_semana AS jornada_dias_semana,
    public.f_private_compensacion_calendario_asignacion(
      a.id, GREATEST(a.fecha_inicio, pv.fecha_inicio, hv.fecha_inicio, pe.fecha_inicio, c.fecha_ingreso)
    ) AS fechas_no_laborables,
    GREATEST(FLOOR(EXTRACT(EPOCH FROM (
      (DATE '2000-01-01' + CASE WHEN j.cruza_medianoche THEN 1 ELSE 0 END + j.hora_salida)
      - (DATE '2000-01-01' + j.hora_entrada)
    )) / 60)::integer - j.minutos_descanso, 0) AS minutos_ordinarios,
    pl.codigo AS plan_codigo,
    pl.nombre AS plan_nombre,
    pv.numero_version
  FROM periodo pe
  JOIN colaborador c ON true
  JOIN public.tb_compensacion_asignacion a
    ON a.id_colaborador = c.id
   AND a.fecha_inicio <= pe.fecha_fin
   AND (a.fecha_fin IS NULL OR a.fecha_fin >= pe.fecha_inicio)
  JOIN LATERAL public.f_private_compensacion_configuracion_tramos(a.id_plan) pv
    ON true
   AND pv.fecha_inicio <= pe.fecha_fin
   AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= pe.fecha_inicio)
  JOIN public.tb_compensacion_cargo ca ON ca.id = a.id_cargo
  JOIN public.tb_sucursal s ON s.id = a.id_sucursal
  JOIN LATERAL public.f_private_compensacion_jornada_tramos(a.id_jornada) hv
    ON hv.fecha_inicio <= pe.fecha_fin AND (hv.fecha_fin IS NULL OR hv.fecha_fin >= pe.fecha_inicio)
  CROSS JOIN LATERAL public.f_private_compensacion_jornada_fecha(a.id_jornada,
    GREATEST(a.fecha_inicio,pv.fecha_inicio,hv.fecha_inicio,pe.fecha_inicio,c.fecha_ingreso)) j
  JOIN public.tb_compensacion_plan pl ON pl.id = a.id_plan
  CROSS JOIN LATERAL public.f_private_compensacion_importes_tramos(p_id_colaborador,pe.fecha_inicio,pe.fecha_fin) ip
), tramos AS (
  SELECT
    tb.*,
    (tb.fecha_fin - tb.fecha_inicio + 1)::integer AS dias_calendario,
    public.f_private_compensacion_dias_programados(
      pe.fecha_inicio, pe.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
    ) AS dias_laborables_periodo,
    public.f_private_compensacion_dias_programados(
      tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
    ) AS dias_laborables_tramo,
    CASE WHEN tb.cargo_codigo = 'ASISTENTE_VIRTUAL_PAGOS' THEN
      public.f_private_compensacion_dias_programados(
        tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
      )::numeric
    ELSE (
      SELECT COUNT(*)::numeric
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = p_id_colaborador
        AND aj.id_asignacion = tb.id_asignacion
        AND aj.fecha BETWEEN tb.fecha_inicio AND tb.fecha_fin
        AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(tb.jornada_dias_semana)
        AND NOT (aj.fecha = ANY(tb.fechas_no_laborables))
        AND aj.estado_dia IN ('COMPLETO', 'JUSTIFICADO', 'VACACIONES', 'LICENCIA')
    ) END AS dias_pagables_laborables,
    CASE WHEN tb.cargo_codigo = 'ASISTENTE_VIRTUAL_PAGOS' THEN
      public.f_private_compensacion_dias_programados(
        tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
      )::numeric
    ELSE COALESCE((
      SELECT COUNT(*)::numeric
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = p_id_colaborador
        AND aj.id_asignacion = tb.id_asignacion
        AND aj.fecha BETWEEN tb.fecha_inicio AND tb.fecha_fin
        AND aj.estado_dia IN (
          'COMPLETO', 'JUSTIFICADO', 'VACACIONES', 'LICENCIA'
        )
    ), 0) END AS dias_pagables
  FROM tramos_base tb
  CROSS JOIN periodo pe
  WHERE tb.fecha_fin >= tb.fecha_inicio
), reglas_sueldo AS (
  SELECT
    t.*,
    r.id AS id_regla,
    r.id_concepto,
    r.tipo_calculo,
    r.monto,
    r.configuracion AS regla_configuracion,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza
  FROM tramos t
  LEFT JOIN LATERAL (
    SELECT regla.*
    FROM public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, t.fecha_inicio, p_id_colaborador) regla
    JOIN public.tb_compensacion_concepto concepto
      ON concepto.id = regla.id_concepto
    JOIN public.tb_estado es ON es.id = regla.id_estado
    WHERE concepto.categoria = 'SUELDO'
      AND (regla.id_cargo IS NULL OR regla.id_cargo = t.id_cargo)
      AND (regla.id_sucursal IS NULL OR regla.id_sucursal = t.id_sucursal)
      AND UPPER(es.nombre) = 'ACTIVO'
    ORDER BY
      ((regla.id_cargo IS NOT NULL)::integer +
       (regla.id_sucursal IS NOT NULL)::integer) DESC,
      regla.prioridad DESC,
      regla.id DESC
    LIMIT 1
  ) r ON true
  LEFT JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
), detalle_sueldo AS (
  SELECT jsonb_build_object(
    'id_asignacion', rs.id_asignacion,
    'id_plan_version', rs.id_plan_version,
    'fecha_inicio_tramo', rs.fecha_inicio,
    'fecha_fin_tramo', rs.fecha_fin,
    'id_concepto', rs.id_concepto,
    'id_regla', rs.id_regla,
    'tipo_origen', 'ASIGNACION',
    'clave_origen', 'SUELDO:' || rs.id_asignacion || ':' || rs.id_plan_version || ':' || rs.fecha_inicio,
    'id_evento', NULL,
    'id_jornada', NULL,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', rs.concepto_codigo,
    'concepto_nombre', rs.concepto_nombre,
    'categoria', rs.categoria,
    'naturaleza', rs.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', rs.tipo_calculo,
      'monto', rs.monto,
      'configuracion', rs.regla_configuracion,
      'id_plan_version', rs.id_plan_version
    ),
    'formula_snapshot', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN 'monto * dias_pagables'
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN 'monto / dias_laborables_periodo * dias_pagables_laborables'
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN 'monto / divisor_dias * dias_pagables'
      ELSE 'monto * dias_calendario_tramo / dias_calendario_periodo'
    END,
    'base_calculo', rs.monto,
    'cantidad', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.dias_pagables
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.dias_pagables_laborables
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.dias_pagables
      ELSE rs.dias_calendario
    END,
    'tarifa', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.monto
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.monto / NULLIF(rs.dias_laborables_periodo, 0)
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.monto / NULLIF(COALESCE(
          CASE
            WHEN rs.regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
              THEN (rs.regla_configuracion ->> 'divisor_dias')::numeric
            ELSE NULL
          END,
          EXTRACT(day FROM pe.fecha_fin)::numeric
        ), 0)
      ELSE rs.monto / EXTRACT(day FROM pe.fecha_fin)::numeric
    END,
    'importe', ROUND(CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.monto * rs.dias_pagables
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.monto / NULLIF(rs.dias_laborables_periodo, 0) * rs.dias_pagables_laborables
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.monto / NULLIF(COALESCE(
          CASE
            WHEN rs.regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
              THEN (rs.regla_configuracion ->> 'divisor_dias')::numeric
            ELSE NULL
          END,
          EXTRACT(day FROM pe.fecha_fin)::numeric
        ), 0) * rs.dias_pagables
      ELSE rs.monto * rs.dias_calendario / EXTRACT(day FROM pe.fecha_fin)::numeric
    END, 2),
    'datos_origen', jsonb_build_object(
      'dias_calendario', rs.dias_calendario,
      'dias_pagables', rs.dias_pagables,
      'dias_laborables_periodo', rs.dias_laborables_periodo,
      'dias_laborables_tramo', rs.dias_laborables_tramo,
      'dias_pagables_laborables', rs.dias_pagables_laborables,
      'requiere_huellero', rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS',
      'fechas_no_laborables', rs.fechas_no_laborables,
      'cargo', rs.cargo_nombre,
      'sucursal', rs.sucursal_nombre,
      'plan', rs.plan_nombre
    )
  ) AS linea
  FROM reglas_sueldo rs
  CROSS JOIN periodo pe
  WHERE rs.id_regla IS NOT NULL
    AND rs.tipo_calculo IN ('FIJO', 'POR_DIA')
    AND COALESCE(
      rs.regla_configuracion ->> 'metodo_prorrateo',
      'DIAS_CALENDARIO'
    ) IN ('DIAS_CALENDARIO', 'DIAS_PAGABLES', 'DIAS_LABORABLES')
), reglas_asistencia AS (
  SELECT DISTINCT ON (aj.id, co.id, fuente.codigo)
    t.id_asignacion,
    t.id_plan_version,
    t.fecha_inicio,
    t.fecha_fin,
    aj.id AS id_jornada_asistencia,
    aj.fecha,
    aj.minutos_tardanza,
    aj.minutos_extra,
    aj.estado_dia,
    fuente.codigo AS fuente_asistencia,
    rs.monto AS sueldo_mensual,
    rs.tipo_calculo AS sueldo_tipo_calculo,
    t.dias_laborables_periodo,
    CASE WHEN aj.horario_snapshot IS NOT NULL THEN
      GREATEST(COALESCE(FLOOR(EXTRACT(EPOCH FROM (aj.salida_programada-aj.entrada_programada))/60)::integer
        - (aj.horario_snapshot->>'minutos_descanso')::integer,t.minutos_ordinarios),0)
      ELSE t.minutos_ordinarios END AS minutos_ordinarios,
    r.id,
    r.id_concepto,
    r.id_cargo,
    r.id_sucursal,
    r.tipo_calculo,
    r.monto,
    r.porcentaje,
    r.valor_minimo,
    r.valor_maximo,
    r.tope_importe,
    r.prioridad,
    r.configuracion,
    r.id_estado,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza,
    fuente.cantidad AS cantidad_origen
  FROM tramos t
  JOIN reglas_sueldo rs ON rs.id_asignacion = t.id_asignacion
    AND rs.id_plan_version = t.id_plan_version AND rs.fecha_inicio = t.fecha_inicio
  JOIN public.tb_asistencia_jornada aj
    ON aj.id_asignacion = t.id_asignacion
   AND aj.id_colaborador = p_id_colaborador
   AND aj.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
  CROSS JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, aj.fecha, p_id_colaborador) r
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  CROSS JOIN LATERAL (
    SELECT 'MINUTOS_TARDANZA'::text codigo,
      public.f_private_asistencia_minutos_tardanza(aj.entrada_programada,aj.entrada_real,5)::numeric cantidad
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_TARDANZA'
    UNION ALL
    SELECT 'MINUTOS_SALIDA_ANTICIPADA',
      GREATEST(FLOOR(EXTRACT(EPOCH FROM (aj.salida_programada-aj.salida_real))/60),0)
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_TARDANZA'
      AND r.tipo_calculo='POR_MINUTO' AND aj.salida_programada IS NOT NULL AND aj.salida_real IS NOT NULL
    UNION ALL
    SELECT 'MINUTOS_EXTRA',CASE WHEN aj.estado_dia='COMPLETO' THEN aj.minutos_extra::numeric ELSE 0 END
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_EXTRA'
  ) fuente
  WHERE r.configuracion ->> 'fuente_asistencia' IN (
      'MINUTOS_TARDANZA', 'MINUTOS_EXTRA'
    )
    AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
    AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
    AND UPPER(es.nombre) = 'ACTIVO'
    AND t.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(t.jornada_dias_semana)
    AND NOT (aj.fecha = ANY(t.fechas_no_laborables))
  ORDER BY aj.id, co.id, fuente.codigo,
    ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC, r.id DESC
), detalle_asistencia AS (
  SELECT jsonb_build_object(
    'id_asignacion', ra.id_asignacion,
    'id_plan_version', ra.id_plan_version,
    'fecha_inicio_tramo', ra.fecha_inicio,
    'fecha_fin_tramo', ra.fecha_fin,
    'id_concepto', ra.id_concepto,
    'id_regla', ra.id,
    'tipo_origen', 'ASISTENCIA',
    'clave_origen', 'ASISTENCIA:' || ra.id_jornada_asistencia || ':' || ra.id_concepto ||
      CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA' THEN ':SALIDA_ANTICIPADA' ELSE '' END,
    'id_evento', NULL,
    'id_jornada', ra.id_jornada_asistencia,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', ra.concepto_codigo,
    'concepto_nombre', CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA'
      THEN 'Descuento por salida anticipada' ELSE ra.concepto_nombre END,
    'categoria', ra.categoria,
    'naturaleza', ra.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', ra.tipo_calculo,
      'monto', ra.monto,
      'configuracion', ra.configuracion
    ),
    'formula_snapshot', CASE WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
      THEN 'valor_minuto_ordinario * (minutos_primer_tramo * (1+recargo_primero/100) + minutos_siguientes * (1+recargo_siguiente/100))'
      ELSE 'monto * cantidad_asistencia' END,
    'base_calculo', ra.cantidad_origen,
    'cantidad', ra.cantidad_origen,
    'tarifa', CASE WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
      THEN ra.sueldo_mensual / NULLIF(ra.dias_laborables_periodo * ra.minutos_ordinarios, 0)
      ELSE ra.monto END,
    'importe', ROUND(CASE
      WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS' THEN
        public.f_private_compensacion_importe_extra(ra.cantidad_origen::integer,
          ra.sueldo_mensual / NULLIF(ra.dias_laborables_periodo * ra.minutos_ordinarios, 0), ra.configuracion)
      WHEN ra.tipo_calculo = 'FIJO' THEN ra.monto
      ELSE ra.monto * ra.cantidad_origen
    END, 2),
    'datos_origen', jsonb_build_object(
      'fecha', ra.fecha,
      'estado_dia', ra.estado_dia,
      'minutos_tardanza', ra.minutos_tardanza,
      'minutos_extra', ra.minutos_extra,
      'fuente_asistencia', ra.fuente_asistencia,
      'minutos_salida_anticipada', CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA' THEN ra.cantidad_origen ELSE 0 END,
      'sueldo_mensual', ra.sueldo_mensual,
      'dias_laborables_periodo', ra.dias_laborables_periodo,
      'minutos_ordinarios', ra.minutos_ordinarios
    )
  ) AS linea
  FROM reglas_asistencia ra
  WHERE ra.cantidad_origen > 0
    AND ra.tipo_calculo IN ('FIJO', 'POR_MINUTO', 'POR_UNIDAD')
    AND (ra.configuracion ->> 'metodo_extra' IS DISTINCT FROM 'RECARGO_TRAMOS'
      OR (ra.sueldo_tipo_calculo = 'FIJO' AND ra.sueldo_mensual > 0
        AND ra.dias_laborables_periodo > 0 AND ra.minutos_ordinarios > 0))
), operaciones_pagadas AS (
  SELECT
    op.*,
    COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
      AS fecha_atribucion,
    GREATEST(COALESCE(op.monto_deposito_cliente, 0), 0)::numeric
      AS base_operacion
  FROM periodo pe
  JOIN public.tb_operacion_proceso op
    ON UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
   AND (
     COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
     AT TIME ZONE pe.zona_horaria
   )::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
  WHERE NOT EXISTS (
    SELECT 1
    FROM public.tb_operacion_proceso_eliminada oe
    WHERE oe.id_operacion_proceso = op.id
  )
), fuentes_operacion AS (
  SELECT
    op.id AS id_operacion,
    op.fecha_atribucion,
    op.base_operacion,
    op.codigo_operacion_deposito_cliente,
    op.id_cliente,
    op.dni_cliente,
    op.nombre_cliente,
    op.tipo_servicio,
    'OPERACION_PAGADA_GESTOR'::text AS fuente_operacion
  FROM operaciones_pagadas op
  JOIN colaborador c
    ON COALESCE(op.id_usuario_gestor, op.id_usuario) = c.id_usuario

  UNION ALL

  SELECT
    primera.id AS id_operacion,
    primera.fecha_atribucion,
    GREATEST(COALESCE(primera.monto_deposito_cliente, 0), 0)::numeric,
    primera.codigo_operacion_deposito_cliente,
    primera.id_cliente,
    primera.dni_cliente,
    primera.nombre_cliente,
    primera.tipo_servicio,
    'CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'::text
  FROM periodo pe
  JOIN colaborador c ON c.id_usuario IS NOT NULL
  JOIN public.tb_cliente cli ON cli.id_usuario = c.id_usuario
  JOIN LATERAL (
    SELECT
      op.*,
      (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        AS fecha_atribucion
    FROM public.tb_operacion_proceso op
    WHERE op.id_cliente = cli.id
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_operacion_proceso_eliminada oe
        WHERE oe.id_operacion_proceso = op.id
      )
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        >= cli.fecha_registro
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        <= cli.fecha_registro + INTERVAL '7 days'
    ORDER BY
      (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz,
      op.id
    LIMIT 1
  ) primera ON true
  WHERE (
    primera.fecha_atribucion AT TIME ZONE pe.zona_horaria
  )::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
), reglas_operacion AS (
  SELECT DISTINCT ON (fo.id_operacion, r.id_concepto)
    t.id_asignacion,
    t.id_plan_version,
    t.fecha_inicio,
    t.fecha_fin,
    fo.*,
    r.id AS id_regla,
    r.id_concepto,
    r.tipo_calculo,
    r.monto,
    r.porcentaje,
    r.tope_importe,
    r.configuracion,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza
  FROM fuentes_operacion fo
  JOIN tramos t
    ON (fo.fecha_atribucion AT TIME ZONE (
      SELECT zona_horaria FROM periodo LIMIT 1
    ))::date BETWEEN t.fecha_inicio AND t.fecha_fin
  JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, t.fecha_inicio, p_id_colaborador) r
    ON r.configuracion ->> 'fuente_operacion' = fo.fuente_operacion
   AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
   AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  WHERE UPPER(BTRIM(es.nombre)) = 'ACTIVO'
    AND co.naturaleza = 'INGRESO'
    AND (co.codigo NOT IN('COMISION_REGISTRO_EFECTIVIZACION','COMISION_AUDITAR_NUEVOS') OR t.cargo_codigo NOT IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS') OR EXISTS(
      SELECT 1 FROM public.tb_cliente cn WHERE cn.id=fo.id_cliente
      AND fo.fecha_atribucion BETWEEN cn.fecha_registro AND cn.fecha_registro+interval '168 hours'
      AND fo.id_operacion=(SELECT first_op.id FROM public.tb_operacion_proceso first_op
        CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(first_op.id) st
        WHERE first_op.id_cliente=cn.id AND st->>'pagada'='true'
          AND (st->>'fecha_pago')::timestamptz BETWEEN cn.fecha_registro AND cn.fecha_registro+interval '168 hours'
        ORDER BY (st->>'fecha_pago')::timestamptz,first_op.id LIMIT 1)))
    AND co.categoria IN ('BONO', 'COMISION')
    AND r.tipo_calculo IN ('FIJO', 'POR_UNIDAD', 'PORCENTAJE')
    AND (r.valor_minimo IS NULL OR fo.base_operacion >= r.valor_minimo)
    AND (r.valor_maximo IS NULL OR fo.base_operacion <= r.valor_maximo)
  ORDER BY
    fo.id_operacion,
    r.id_concepto,
    ((r.id_cargo IS NOT NULL)::integer +
     (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC,
    r.id DESC
), detalle_operaciones AS (
  SELECT jsonb_build_object(
    'id_asignacion', ro.id_asignacion,
    'id_plan_version', ro.id_plan_version,
    'fecha_inicio_tramo', ro.fecha_inicio,
    'fecha_fin_tramo', ro.fecha_fin,
    'id_concepto', ro.id_concepto,
    'id_regla', ro.id_regla,
    'tipo_origen', 'OPERACION',
    'clave_origen', 'OPERACION:' || ro.id_operacion || ':REGLA:' || ro.id_regla,
    'id_evento', NULL,
    'id_jornada', NULL,
    'id_operacion', ro.id_operacion,
    'id_excepcion', NULL,
    'concepto_codigo', ro.concepto_codigo,
    'concepto_nombre', ro.concepto_nombre,
    'categoria', ro.categoria,
    'naturaleza', ro.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', ro.tipo_calculo,
      'monto', ro.monto,
      'porcentaje', ro.porcentaje,
      'tope_importe', ro.tope_importe,
      'configuracion', ro.configuracion
    ),
    'formula_snapshot', CASE ro.tipo_calculo
      WHEN 'PORCENTAJE' THEN 'monto_deposito_cliente * porcentaje / 100'
      ELSE 'monto fijo por operacion elegible'
    END,
    'base_calculo', ro.base_operacion,
    'cantidad', 1,
    'tarifa', CASE
      WHEN ro.tipo_calculo = 'PORCENTAJE' THEN ro.porcentaje
      ELSE ro.monto
    END,
    'importe', ROUND(LEAST(
      calculo.importe_calculado,
      COALESCE(ro.tope_importe, calculo.importe_calculado)
    ), 2),
    'datos_origen', jsonb_build_object(
      'fuente_operacion', ro.fuente_operacion,
      'fecha_atribucion', ro.fecha_atribucion,
      'codigo_operacion', ro.codigo_operacion_deposito_cliente,
      'id_cliente', ro.id_cliente,
      'dni_cliente', ro.dni_cliente,
      'nombre_cliente', ro.nombre_cliente,
      'tipo_servicio', ro.tipo_servicio,
      'monto_deposito_cliente', ro.base_operacion
    )
  ) AS linea
  FROM reglas_operacion ro
  CROSS JOIN LATERAL (
    SELECT CASE
      WHEN ro.tipo_calculo = 'PORCENTAJE'
        THEN ro.base_operacion * COALESCE(ro.porcentaje, 0) / 100
      ELSE COALESCE(ro.monto, 0)
    END AS importe_calculado
  ) calculo
  WHERE calculo.importe_calculado > 0
), detalle_eventos AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL,
    'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL,
    'fecha_fin_tramo', NULL,
    'id_concepto', co.id,
    'id_regla', ev.id_regla_aplicada,
    'tipo_origen', 'EVENTO',
    'clave_origen', 'EVENTO:' || ev.id,
    'id_evento', ev.id,
    'id_jornada', NULL,
    'id_operacion', CASE WHEN ev.datos->>'flujo'='MARKETING_CAPTURA_V1' OR EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion ma JOIN public.tb_compensacion_cargo mc ON mc.id=ma.id_cargo AND mc.codigo='DISENO_MARKETING'
      WHERE ma.id_colaborador=ev.id_colaborador_beneficiario AND (ev.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN ma.fecha_inicio AND coalesce(ma.fecha_fin,'infinity'::date))
      THEN (SELECT min(mr.id_operacion) FROM public.tb_compensacion_evento_referencia mr WHERE mr.id_evento=ev.id AND mr.id_operacion IS NOT NULL) END,
    'id_excepcion', NULL,
    'concepto_codigo', co.codigo,
    'concepto_nombre', co.nombre,
    'categoria', co.categoria,
    'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'importe aprobado del evento',
    'base_calculo', COALESCE(ev.base_calculo, 0),
    'cantidad', COALESCE(ev.cantidad, 1),
    'tarifa', COALESCE(ev.tarifa_aplicada, ev.importe_aprobado, 0),
    'importe', ev.importe_aprobado,
    'datos_origen', jsonb_build_object(
      'tipo_evento', te.codigo,
      'categoria_evento', te.categoria,
      'fecha_evento', ev.fecha_evento,
      'evidencia', ev.evidencia,
      'referencias_marketing',CASE WHEN ev.datos->>'flujo'='MARKETING_CAPTURA_V1' THEN ev.datos->'fuente_operacion' ELSE NULL END
    )
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_beneficiario = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co ON co.id = te.id_concepto
  WHERE te.categoria NOT IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND public.f_private_compensacion_marketing_evento_vigente(ev.id)
    AND (NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador cp JOIN public.tb_usuario up ON up.id=cp.id_usuario WHERE cp.id=p_id_colaborador AND up.id_rol=2)
      OR public.f_private_compensacion_pagos_evento_vigente(ev.id))
    AND ev.datos->>'flujo' IS DISTINCT FROM 'TIKTOK_CLIENTE_NUEVO_7_DIAS'
    AND co.codigo NOT IN ('BONO_PUNTUALIDAD','BONO_LIDERAZGO')
    -- Una incidencia posterior a la revision afecta el bono todavia no liquidado.
    -- Pendiente: retener para revisar; confirmado: no aplica. Sin alterar pagos historicos.
    AND (te.codigo<>'META_SEDE_SAFETYPAY' OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_asignacion a
      CROSS JOIN LATERAL public.f_private_compensacion_meta_sede_chats(a.id_sucursal,ev.periodo_imputacion) ch
      WHERE a.id=(ev.criterios_validacion_snapshot->>'id_asignacion')::bigint
        AND ((ch->>'pendientes')::bigint>0 OR (ch->>'confirmados')::bigint>0)))
), detalle_incidencia_descuento AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', (ev.criterios_validacion_snapshot ->> 'id_concepto_descuento')::bigint,
    'id_regla', NULL, 'tipo_origen', 'EVENTO',
    'clave_origen', 'INCIDENCIA_DESCUENTO:' || ev.id,
    'id_evento', ev.id, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', CASE WHEN efectivo.cronologico THEN 'Incidencia confirmada posterior a perdida de puntualidad; orden cronologico del hecho' ELSE 'descuento aprobado de incidencia' END,
    'base_calculo', 1, 'cantidad', 1,
    'tarifa', efectivo.importe, 'importe', efectivo.importe,
    'datos_origen', jsonb_build_object('id_penalidad_tipo', ev.id_penalidad_tipo,
      'importe_snapshot_original',ev.importe_aprobado,'evaluacion_cronologica',efectivo.cronologico)
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_responsable = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co
    ON co.id = (ev.criterios_validacion_snapshot ->> 'id_concepto_descuento')::bigint
  CROSS JOIN LATERAL (
    SELECT coalesce(ev.criterios_validacion_snapshot->>'codigo_penalidad',
      (SELECT pt.codigo FROM public.tb_compensacion_penalidad_tipo pt WHERE pt.id=ev.id_penalidad_tipo),'') AS codigo
  ) penalidad
  CROSS JOIN LATERAL (
    SELECT CASE WHEN penalidad.codigo IN('JEFE_UNIFORME','JEFE_INDISCIPLINA')
      THEN public.f_private_compensacion_jefatura_descuento_incidente(ev.id)
      WHEN penalidad.codigo ~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$' THEN public.f_private_compensacion_pagos_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA') THEN public.f_private_compensacion_marketing_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA') THEN public.f_private_compensacion_atc_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA')
      THEN public.f_private_compensacion_facturacion_descuento_incidente(ev.id)
      ELSE ev.importe_aprobado END AS importe,
      penalidad.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA','JEFE_UNIFORME','JEFE_INDISCIPLINA','FAC_UNIFORME','FAC_INDISCIPLINA','MKT_UNIFORME','MKT_INDISCIPLINA') AS cronologico
  ) efectivo
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND penalidad.codigo <> 'JEFE_ERROR_CUADRO' AND penalidad.codigo !~ '^PAG_[A-Z_]+_ERROR_CUADRO$'
), detalle_incidencia_bono AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', (ev.criterios_validacion_snapshot ->> 'id_concepto_bono_reportante')::bigint,
    'id_regla', NULL, 'tipo_origen', 'EVENTO',
    'clave_origen', 'INCIDENCIA_BONO:' || ev.id,
    'id_evento', ev.id, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'bono aprobado al reportante',
    'base_calculo', 1, 'cantidad', 1,
    'tarifa', (ev.criterios_validacion_snapshot ->> 'importe_bono_reportante')::numeric,
    'importe', (ev.criterios_validacion_snapshot ->> 'importe_bono_reportante')::numeric,
    'datos_origen', jsonb_build_object('id_penalidad_tipo', ev.id_penalidad_tipo)
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_beneficiario = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co
    ON co.id = (ev.criterios_validacion_snapshot ->> 'id_concepto_bono_reportante')::bigint
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND COALESCE(
      NULLIF(ev.criterios_validacion_snapshot ->> 'importe_bono_reportante', '')::numeric,
      0
    ) > 0
    AND ev.datos->>'rol_reportante_registro' IS DISTINCT FROM '5'
), detalle_ajustes AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', aj.id_concepto, 'id_regla', NULL,
    'tipo_origen', 'AJUSTE', 'clave_origen', 'AJUSTE:' || aj.id,
    'id_evento', NULL, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', aj.naturaleza,
    'regla_snapshot', '{}'::jsonb, 'formula_snapshot', 'ajuste aprobado',
    'base_calculo', aj.monto, 'cantidad', 1, 'tarifa', aj.monto, 'importe', aj.monto,
    'datos_origen', jsonb_build_object('motivo', aj.motivo, 'evidencia', aj.evidencia)
  ) AS linea
  FROM public.tb_compensacion_ajuste aj
  JOIN public.tb_compensacion_concepto co ON co.id = aj.id_concepto
  WHERE aj.id_periodo_destino = p_id_periodo
    AND aj.id_colaborador = p_id_colaborador
    AND aj.estado_ajuste = 'APROBADO'
), metas_auto AS (
  SELECT public.f_private_compensacion_meta_area_calcular(p_id_periodo,p_id_colaborador) AS datos
), puntualidad_auto AS (
  SELECT public.f_private_compensacion_puntualidad_mes(pe.periodo,p_id_colaborador) AS datos FROM periodo pe
), liderazgo_auto AS (
  SELECT public.f_private_compensacion_liderazgo_mes(pe.periodo,p_id_colaborador) AS datos FROM periodo pe
  ), detalles_base AS (
  SELECT linea FROM detalle_sueldo
  UNION ALL SELECT linea FROM detalle_asistencia
  UNION ALL SELECT linea FROM detalle_operaciones
  UNION ALL SELECT linea FROM detalle_eventos
  UNION ALL SELECT j FROM public.f_private_compensacion_marketing_descuentos(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_pagos_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_jefatura_registro_presencial(p_id_periodo,p_id_colaborador) j
    UNION ALL SELECT j FROM public.f_private_compensacion_facturacion_auditoria_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_tiktok_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT linea FROM detalle_incidencia_descuento
  UNION ALL SELECT linea FROM detalle_incidencia_bono
  UNION ALL SELECT linea FROM detalle_ajustes
  UNION ALL SELECT x FROM metas_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'detalles') x
  UNION ALL SELECT x || jsonb_build_object('id_asignacion',t.id_asignacion,'id_plan_version',t.id_plan_version,
    'fecha_inicio_tramo',t.fecha_inicio,'fecha_fin_tramo',t.fecha_fin)
    FROM liderazgo_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'detalles') x
    CROSS JOIN LATERAL (SELECT tx.* FROM tramos tx WHERE tx.id_asignacion=(x->>'id_asignacion')::bigint
      ORDER BY tx.fecha_fin DESC,tx.fecha_inicio DESC LIMIT 1) t
  UNION ALL SELECT jsonb_build_object(
    'id_asignacion',t.id_asignacion,'id_plan_version',t.id_plan_version,
    'fecha_inicio_tramo',t.fecha_inicio,'fecha_fin_tramo',t.fecha_fin,
    'id_concepto',(b.datos->>'id_concepto')::bigint,'id_regla',(b.datos->>'id_regla')::bigint,
    'tipo_origen','ASISTENCIA','clave_origen','PUNTUALIDAD:'||(b.datos->>'periodo')||':'||p_id_colaborador,
    'id_evento',NULL,'id_jornada',(b.datos->>'id_jornada')::bigint,'id_operacion',NULL,'id_excepcion',NULL,
    'concepto_codigo','BONO_PUNTUALIDAD','concepto_nombre','Bono puntualidad y disciplina',
    'categoria','BONO','naturaleza','INGRESO','regla_snapshot',b.datos->'regla_snapshot',
    'formula_snapshot','Bono mensual automático: sin tardanzas mayores a 5 minutos',
    'base_calculo',1,'cantidad',1,'tarifa',(b.datos->>'importe')::numeric,
    'importe',(b.datos->>'importe')::numeric,'datos_origen',b.datos)
    FROM puntualidad_auto b
    JOIN public.tb_asistencia_jornada j ON j.id=(b.datos->>'id_jornada')::bigint
    JOIN tramos t ON t.id_asignacion=(b.datos->>'id_asignacion')::bigint
      AND j.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
    WHERE b.datos->>'estado'='CONSERVA' AND (b.datos->>'importe')::numeric>0
  ), detalles AS (
    SELECT linea FROM detalles_base
    UNION ALL SELECT x FROM public.f_private_compensacion_pagos_cuadro(p_id_periodo,p_id_colaborador,
      coalesce((SELECT sum((linea->>'importe')::numeric) FROM detalles_base WHERE linea->>'categoria'='COMISION' AND linea->>'naturaleza'='INGRESO'),0)) x
    UNION ALL
    SELECT x FROM public.f_private_compensacion_jefatura_cuadro(p_id_periodo,p_id_colaborador,
      coalesce((SELECT sum((linea->>'importe')::numeric) FROM detalles_base
        WHERE linea->>'categoria'='COMISION' AND linea->>'naturaleza'='INGRESO'),0)) x
  ), bloqueos AS (
  SELECT jsonb_build_object('codigo','MARKETING_FUENTE_EN_REVISION','mensaje','Fuente de Marketing aprobada requiere revision o ajuste autorizado','id_evento',e.id) bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  WHERE (e.id_colaborador_beneficiario=p_id_colaborador OR e.id_colaborador_responsable=p_id_colaborador) AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_marketing_evento_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','PAGOS_FUENTE_EN_REVISION','mensaje','Una fuente aprobada de Pagos requiere nueva revision','id_evento',e.id) bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2
  WHERE c.id=p_id_colaborador AND e.estado_evento='APROBADO' AND e.id_penalidad_tipo IS NULL AND NOT public.f_private_compensacion_pagos_evento_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','FACTURACION_AUDITORIA_EN_REVISION','mensaje','Una fuente de auditoria aprobada requiere nueva revision antes de consolidar','id_evento',e.id) AS bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  WHERE e.id_colaborador_beneficiario=p_id_colaborador AND e.estado_evento='APROBADO' AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
    AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','FACTURACION_INNOVACION_EN_IMPLEMENTACION','mensaje','La propuesta requiere implementacion comprobada antes de consolidar','id_evento',e.id)
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo='PROPUESTA_INNOVACION'
  JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario
  JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=5
  WHERE c.id=p_id_colaborador AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_innovacion_comprobada(e.id)
  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'SIN_ASIGNACION',
    'mensaje', 'El colaborador no tiene tramos de asignacion con matriz publicada'
  ) AS bloqueo
  WHERE NOT EXISTS (SELECT 1 FROM tramos)

  UNION ALL
  SELECT jsonb_build_object('codigo', 'CALENDARIO_ANIO_PENDIENTE',
    'mensaje', 'El calendario de feriados de la regla no cubre el anio del periodo', 'id_regla', rs.id_regla)
  FROM reglas_sueldo rs CROSS JOIN periodo pe
  WHERE rs.regla_configuracion ? 'calendario_anio'
    AND rs.regla_configuracion ->> 'calendario_anio' IS DISTINCT FROM EXTRACT(year FROM pe.periodo)::integer::text

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'SIN_REGLA_SUELDO',
    'mensaje', 'Un tramo no tiene regla de sueldo FIJO o POR_DIA',
    'id_asignacion', id_asignacion,
    'id_plan_version', id_plan_version
  )
  FROM reglas_sueldo
  WHERE id_regla IS NULL
     OR tipo_calculo NOT IN ('FIJO', 'POR_DIA')
     OR COALESCE(
       regla_configuracion ->> 'metodo_prorrateo',
       'DIAS_CALENDARIO'
     ) NOT IN ('DIAS_CALENDARIO', 'DIAS_PAGABLES', 'DIAS_LABORABLES')
     OR (
       regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
       AND (tipo_calculo <> 'FIJO' OR dias_laborables_periodo <= 0)
     )
     OR (
       COALESCE(
         regla_configuracion ->> 'metodo_prorrateo',
         'DIAS_CALENDARIO'
       ) = 'DIAS_PAGABLES'
       AND regla_configuracion ? 'divisor_dias'
       AND (
         regla_configuracion ->> 'divisor_dias' !~ '^[0-9]+([.][0-9]+)?$'
         OR CASE
           WHEN regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
             THEN (regla_configuracion ->> 'divisor_dias')::numeric <= 0
           ELSE true
         END
       )
     )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_INCOMPLETA',
    'mensaje', 'Faltan jornadas consolidadas para un tramo con prorrateo por asistencia',
    'id_asignacion', rs.id_asignacion,
    'jornadas_esperadas', esperado.jornadas_esperadas,
    'jornadas_registradas', esperado.jornadas_registradas
  )
  FROM reglas_sueldo rs
  JOIN LATERAL (
    SELECT
      (
        SELECT COUNT(*)
        FROM generate_series(rs.fecha_inicio, rs.fecha_fin, INTERVAL '1 day') gs
        JOIN public.tb_compensacion_jornada jo ON jo.id = rs.id_jornada
        WHERE EXTRACT(isodow FROM gs)::smallint = ANY(jo.dias_semana)
          AND NOT (gs::date = ANY(rs.fechas_no_laborables))
      ) AS jornadas_esperadas,
      (
        SELECT COUNT(*)
        FROM public.tb_asistencia_jornada aj
        WHERE aj.id_asignacion = rs.id_asignacion
          AND aj.id_colaborador = p_id_colaborador
          AND aj.fecha BETWEEN rs.fecha_inicio AND rs.fecha_fin
          AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(rs.jornada_dias_semana)
          AND NOT (aj.fecha = ANY(rs.fechas_no_laborables))
      ) AS jornadas_registradas
  ) esperado ON true
  WHERE COALESCE(
      rs.regla_configuracion ->> 'metodo_prorrateo',
      'DIAS_CALENDARIO'
    ) IN ('DIAS_PAGABLES', 'DIAS_LABORABLES')
    AND rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND esperado.jornadas_registradas < esperado.jornadas_esperadas

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_MARCACION_INCOMPLETA',
    'mensaje', 'Una marcacion incompleta requiere resolucion antes de liquidar',
    'id_asignacion', rs.id_asignacion,
    'id_jornada', aj.id,
    'fecha', aj.fecha,
    'estado_dia', aj.estado_dia
  )
  FROM reglas_sueldo rs
  JOIN public.tb_asistencia_jornada aj ON aj.id_asignacion = rs.id_asignacion
    AND aj.id_colaborador = p_id_colaborador
    AND aj.fecha BETWEEN rs.fecha_inicio AND rs.fecha_fin
  WHERE rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND (rs.tipo_calculo = 'POR_DIA'
      OR COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO')
        IN ('DIAS_PAGABLES', 'DIAS_LABORABLES'))
    AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(rs.jornada_dias_semana)
    AND NOT (aj.fecha = ANY(rs.fechas_no_laborables))
    AND aj.estado_dia IN ('FALTA_ENTRADA', 'FALTA_SALIDA', 'PENDIENTE')

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'REGLA_ASISTENCIA_NO_SOPORTADA',
    'mensaje', 'Una regla automatica de asistencia usa un tipo de calculo no soportado',
    'id_regla', id,
    'tipo_calculo', tipo_calculo
  )
  FROM reglas_asistencia
  WHERE tipo_calculo NOT IN ('FIJO', 'POR_MINUTO', 'POR_UNIDAD')
     OR (configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
       AND (sueldo_tipo_calculo IS DISTINCT FROM 'FIJO' OR sueldo_mensual IS NULL
         OR sueldo_mensual <= 0 OR dias_laborables_periodo <= 0 OR minutos_ordinarios <= 0))

  UNION ALL
  SELECT jsonb_build_object('codigo', 'TRABAJO_NO_LABORABLE_PENDIENTE',
    'mensaje', 'Hay trabajo registrado fuera del calendario; requiere evaluar compensacion o descanso',
    'id_jornada', aj.id, 'fecha', aj.fecha)
  FROM tramos t JOIN public.tb_asistencia_jornada aj ON aj.id_asignacion = t.id_asignacion
    AND aj.id_colaborador = p_id_colaborador AND aj.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
  WHERE t.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS' AND aj.estado_dia = 'COMPLETO'
    AND (aj.fecha = ANY(t.fechas_no_laborables)
      OR EXTRACT(isodow FROM aj.fecha)::smallint <> ALL(t.jornada_dias_semana))

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_PENDIENTE',
    'mensaje', 'Existen solicitudes de asistencia pendientes'
  )
  WHERE EXISTS (
    SELECT 1
    FROM public.tb_asistencia_solicitud so
    JOIN public.tb_asistencia_jornada aj ON aj.id = so.id_jornada
    JOIN periodo pe ON true
    WHERE so.id_colaborador = p_id_colaborador
      AND so.estado_solicitud = 'PENDIENTE'
      AND aj.fecha BETWEEN pe.fecha_inicio AND pe.fecha_fin
  )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'EVENTO_PENDIENTE',
    'mensaje', 'Existen eventos monetarios pendientes de decision'
  )
  WHERE EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    JOIN periodo pe ON true
    WHERE ev.periodo_imputacion = pe.periodo
      AND te.codigo <> 'BONO_PUNTUALIDAD'
      -- El evento de captura TikTok sigue pendiente: la conversion se calcula
      -- desde operaciones finales y la cuota de jefatura tiene revision propia.
      AND NOT (te.codigo='TIKTOK_LIVE' AND ev.fuente='CLIENTE'
        AND ev.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS')
      AND ev.estado_evento IN ('BORRADOR', 'PENDIENTE')
      AND p_id_colaborador IN (
        ev.id_colaborador_beneficiario,
        ev.id_colaborador_responsable
      )
      AND (
        te.id_concepto IS NOT NULL
        OR te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
      )
  )

  UNION ALL
  SELECT jsonb_build_object('codigo','META_SEDE_CHATS_EN_REVISION',
    'mensaje','El bono de meta de sede requiere revisar reportes de chats; un pendiente no lo anula')
  WHERE EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento AND te.codigo='META_SEDE_SAFETYPAY'
    JOIN periodo pe ON pe.periodo=ev.periodo_imputacion
    JOIN public.tb_compensacion_asignacion a ON a.id=(ev.criterios_validacion_snapshot->>'id_asignacion')::bigint
    CROSS JOIN LATERAL public.f_private_compensacion_meta_sede_chats(a.id_sucursal,ev.periodo_imputacion) ch
    WHERE ev.id_colaborador_beneficiario=p_id_colaborador AND ev.estado_evento='APROBADO'
      AND (ch->>'pendientes')::bigint>0)

  UNION ALL
  SELECT jsonb_build_object('codigo','CUOTA_TIKTOK_PENDIENTE',
    'mensaje','Hay conversiones TikTok de Jefatura pagadas cuya cuota de sede aun no tiene revision administrativa')
  WHERE EXISTS (
    SELECT 1 FROM public.f_private_compensacion_tiktok_clientes(p_id_colaborador) j
    JOIN periodo pe ON ((j->>'fecha_efectiva')::timestamptz AT TIME ZONE pe.zona_horaria)::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
    WHERE j->'requiere_cuota'='true'::jsonb AND j->>'estado_operacion'='Pagado'
      AND j#>'{revision_cuota,cuota_cumplida}' IS NULL
  )
  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'EXCEPCION_NO_IMPLEMENTADA',
    'mensaje', 'Existe una excepcion aprobada que requiere definir modo ADICION o REEMPLAZO',
    'id_excepcion', ex.id
  )
  FROM public.tb_compensacion_excepcion ex
  JOIN periodo pe ON true
  WHERE ex.id_colaborador = p_id_colaborador
    AND ex.estado_aprobacion = 'APROBADA'
    AND ex.fecha_inicio <= pe.fecha_fin
    AND (ex.fecha_fin IS NULL OR ex.fecha_fin >= pe.fecha_inicio)
  UNION ALL
  SELECT x FROM metas_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'bloqueos') x
  UNION ALL
  SELECT x FROM liderazgo_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'bloqueos') x
), totales AS (
  SELECT
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'SUELDO' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_sueldo,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'BONO' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_bonos,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'COMISION' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_comisiones,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'naturaleza' = 'DESCUENTO'
    ), 0) AS total_descuentos
  FROM detalles
)
SELECT jsonb_build_object(
  'periodo', (SELECT to_jsonb(pe) FROM periodo pe),
  'colaborador', (SELECT jsonb_build_object(
    'id', c.id,
    'tipo_documento', c.tipo_documento,
    'numero_documento', c.numero_documento,
    'nombre_completo', c.nombre_completo
  ) FROM colaborador c),
  'tramos', COALESCE((SELECT jsonb_agg(jsonb_build_object(
    'id_asignacion', t.id_asignacion,
    'id_plan_version', t.id_plan_version,
    'fecha_inicio', t.fecha_inicio,
    'fecha_fin', t.fecha_fin,
    'dias_calendario', t.dias_calendario,
    'dias_pagables', t.dias_pagables,
    'dias_laborables_periodo', t.dias_laborables_periodo,
    'dias_laborables_tramo', t.dias_laborables_tramo,
    'dias_pagables_laborables', t.dias_pagables_laborables,
    'asignacion_snapshot', jsonb_build_object(
      'id_cargo', t.id_cargo, 'cargo_codigo', t.cargo_codigo, 'cargo_nombre', t.cargo_nombre,
      'id_sucursal', t.id_sucursal, 'sucursal_nombre', t.sucursal_nombre,
      'id_jornada', t.id_jornada, 'jornada_codigo', t.jornada_codigo,
      'jornada_nombre', t.jornada_nombre, 'id_plan', t.id_plan,
      'plan_codigo', t.plan_codigo, 'plan_nombre', t.plan_nombre,
      'numero_version', t.numero_version
    )
  ) ORDER BY t.fecha_inicio, t.id_asignacion) FROM tramos t), '[]'::jsonb),
  'detalles', COALESCE((SELECT jsonb_agg(linea ORDER BY linea ->> 'clave_origen') FROM detalles), '[]'::jsonb),
  'bloqueos', COALESCE((SELECT jsonb_agg(bloqueo) FROM bloqueos), '[]'::jsonb),
  'puede_calcular', NOT EXISTS (SELECT 1 FROM bloqueos),
  'total_sueldo', ROUND(t.total_sueldo, 2),
  'total_bonos', ROUND(t.total_bonos, 2),
  'total_comisiones', ROUND(t.total_comisiones, 2),
  'total_descuentos', ROUND(t.total_descuentos, 2),
  'total_pagar', ROUND(
    t.total_sueldo + t.total_bonos + t.total_comisiones - t.total_descuentos,
    2
  )
)
FROM totales t;
$function$
;
CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_descargo(p_id bigint, p_comentario text, p_evidencia jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_id_actor bigint;
  v_id_colaborador_actor bigint;
  v_paso integer;
BEGIN
  IF NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'El comentario del descargo es obligatorio';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia del descargo debe ser un arreglo JSON';
  END IF;

  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol IN(2,4,5,6) AND NOT coalesce(flag_super_admin,false)) THEN
    v_contexto:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
    IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=6) THEN
      PERFORM public.f_private_compensacion_marketing_perfil((v_contexto->>'id_colaborador')::bigint);
    ELSIF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=2) THEN PERFORM public.f_private_compensacion_pagos_perfil((v_contexto->>'id_colaborador')::bigint); END IF;
  ELSE v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR'); END IF;
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;

  SELECT * INTO v_evento
  FROM public.tb_compensacion_evento
  WHERE id = p_id
  FOR UPDATE;

  IF v_evento.id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_tipo t
    WHERE t.id = v_evento.id_tipo_evento
      AND t.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
  ) THEN
    RAISE EXCEPTION 'La incidencia no existe';
  END IF;

  PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
  IF v_evento.estado_evento <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se puede responder una incidencia pendiente';
  END IF;

  IF v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_responsable THEN
    RAISE EXCEPTION 'Solo el colaborador responsable puede presentar su descargo';
  END IF;

  v_penalidad := public.f_private_compensacion_incidencia_penalidad_registrada(p_id);

  IF NOT v_penalidad.requiere_respuesta THEN
    RAISE EXCEPTION 'Este tipo de penalidad no requiere descargo';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_revision
    WHERE id_evento = p_id
      AND etapa = 'DESCARGO'
      AND numero_paso > COALESCE((
        SELECT MAX(enviado.numero_paso)
        FROM public.tb_compensacion_evento_revision enviado
        WHERE enviado.id_evento = p_id
          AND enviado.decision = 'ENVIADO'
      ), 0)
  ) THEN
    RAISE EXCEPTION 'La incidencia ya tiene un descargo para el envio vigente';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'DESCARGO', 'OBSERVADO', TRIM(p_comentario),
    v_id_actor, jsonb_build_object(
      'tipo', 'DESCARGO_RESPONSABLE',
      'evidencia', p_evidencia,
      'id_colaborador_responsable', v_evento.id_colaborador_responsable
    )
  );

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'PENDIENTE',
    'mensaje', 'Descargo registrado para revision de la sede'
  );
END;
$function$
;
CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_enviar(p_id bigint, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_id_actor bigint;
  v_paso integer;
BEGIN
  v_contexto := public.f_private_compensacion_incidencia_validar_alcance(
    p_id, 'REGISTRAR', true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;

  IF v_evento.estado_evento='PENDIENTE' AND v_evento.id_usuario_registra=v_id_actor THEN RETURN jsonb_build_object('id',p_id,'estado_evento','PENDIENTE'); END IF;
  IF v_evento.estado_evento <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se pueden enviar incidencias en borrador';
  END IF;

  IF jsonb_array_length(v_evento.evidencia) = 0 THEN
    RAISE EXCEPTION 'La incidencia requiere evidencia antes de enviarse';
  END IF;

  IF v_tipo.requiere_cliente AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_referencia
    WHERE id_evento = p_id AND id_cliente IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'La incidencia requiere una referencia de cliente';
  END IF;

  IF v_tipo.requiere_operacion AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_referencia
    WHERE id_evento = p_id AND id_operacion IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'La incidencia requiere una referencia de operacion';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'REPORTE', 'ENVIADO', NULLIF(TRIM(p_comentario), ''),
    v_id_actor, jsonb_build_object(
      'id_sucursal_origen', v_evento.id_sucursal_origen,
      'id_sucursal_responsable', v_evento.id_sucursal_responsable
    )
  );

  UPDATE public.tb_compensacion_evento
  SET estado_evento = 'PENDIENTE', fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'PENDIENTE',
    'mensaje', 'Incidencia enviada a la sede responsable'
  );
END;
$function$
;
CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia(p_id_tipo_evento bigint, p_id_penalidad_tipo bigint, p_id_colaborador_responsable bigint, p_fecha_evento timestamp with time zone, p_motivo text, p_id_colaborador_reportante bigint DEFAULT NULL::bigint, p_titulo character varying DEFAULT NULL::character varying, p_evidencia jsonb DEFAULT '[]'::jsonb, p_referencias jsonb DEFAULT '[]'::jsonb, p_clave_origen character varying DEFAULT NULL::character varying, p_fuente character varying DEFAULT 'MANUAL'::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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
  v_solicitud jsonb; v_previo public.tb_compensacion_evento%ROWTYPE;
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

  PERFORM public.f_private_compensacion_pagos_periodo_editable(p_id_colaborador_responsable,date_trunc('month',v_fecha)::date);
  IF nullif(btrim(p_clave_origen),'') IS NOT NULL THEN
    v_solicitud:=jsonb_build_object('tipo',p_id_tipo_evento,'penalidad',p_id_penalidad_tipo,'responsable',p_id_colaborador_responsable,'reportante',v_id_reportante,'fecha',p_fecha_evento,'motivo',p_motivo,'titulo',p_titulo,'evidencia',p_evidencia,'referencias',p_referencias);
    PERFORM pg_advisory_xact_lock(hashtextextended('incidencia:captura:'||v_id_actor||':'||p_clave_origen,0));
    SELECT * INTO v_previo FROM public.tb_compensacion_evento WHERE fuente=p_fuente AND clave_origen=p_clave_origen FOR UPDATE;
    IF v_previo.id IS NOT NULL THEN
      IF v_previo.id_usuario_registra IS DISTINCT FROM v_id_actor OR v_previo.datos->'solicitud_admin_b4' IS DISTINCT FROM v_solicitud THEN RAISE EXCEPTION 'La clave ya pertenece a otra captura'; END IF;
      RETURN jsonb_build_object('id',v_previo.id,'estado_evento',v_previo.estado_evento);
    END IF;
  END IF;
  FOR v_ref IN SELECT value FROM jsonb_array_elements(p_referencias) WHERE value->>'tipo_referencia'='OPERACION' ORDER BY (value->>'id_operacion')::bigint LOOP
    PERFORM pg_advisory_xact_lock(hashtextextended('incidencia:hecho:'||v_penalidad.codigo||':'||p_id_colaborador_responsable||':'||(v_ref->>'id_operacion'),0));
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_referencia r ON r.id_evento=e.id
      LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=e.id_penalidad_tipo
      WHERE r.id_operacion=(v_ref->>'id_operacion')::bigint AND e.id_colaborador_responsable=p_id_colaborador_responsable
        AND coalesce(e.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo)=v_penalidad.codigo AND e.estado_evento IN('BORRADOR','PENDIENTE','APROBADO','LIQUIDADO')) THEN RAISE EXCEPTION 'Ya existe un expediente de este concepto, responsable y operacion'; END IF;
  END LOOP;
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

  IF v_solicitud IS NOT NULL THEN UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('solicitud_admin_b4',v_solicitud) WHERE id=v_id; END IF;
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
$function$
;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_bloquear(p_id bigint)
 RETURNS tb_compensacion_evento
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE ev public.tb_compensacion_evento%ROWTYPE; mes date;
BEGIN
  SELECT periodo_imputacion INTO mes FROM public.tb_compensacion_evento WHERE id=p_id;
  PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=mes ORDER BY id FOR UPDATE;
  SELECT e.* INTO ev FROM public.tb_compensacion_evento e
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
  WHERE e.id=p_id AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
    AND t.categoria='AUDITORIA_PAGO' AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA') FOR UPDATE OF e;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'Reporte inexistente'; END IF;
  IF ev.periodo_imputacion IS DISTINCT FROM mes THEN RAISE EXCEPTION 'El periodo cambio; vuelve a intentar'; END IF;
  PERFORM public.f_private_compensacion_pagos_periodo_editable(ev.id_colaborador_beneficiario,mes);
  IF ev.estado_evento<>'PENDIENTE' THEN RAISE EXCEPTION 'Solo se modifican reportes pendientes'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=mes AND estado_periodo='CERRADO') THEN
    RAISE EXCEPTION 'El periodo esta cerrado';
  END IF;
  RETURN ev;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.f_post_compensacion_facturacion_auditoria_resolver(p_id bigint, p_decision character varying, p_comentario text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  regla public.tb_compensacion_regla%ROWTYPE; op jsonb; idop bigint; importe numeric; paso integer;
BEGIN
  ctx:=public.f_private_compensacion_facturacion_auditoria_contexto(CASE WHEN p_decision='APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END);
  IF NOT (ctx->>'es_admin')::boolean THEN RAISE EXCEPTION 'Solo administracion revisa estos reportes'; END IF;
  IF p_decision IS NULL OR p_decision NOT IN('APROBADO','RECHAZADO') OR coalesce(length(btrim(p_comentario)),0)<10 THEN
    RAISE EXCEPTION 'Decision y justificacion son obligatorias';
  END IF;
  ev:=public.f_private_compensacion_facturacion_auditoria_bloquear(p_id);
  IF ev.id_usuario_registra=(ctx->>'id_usuario')::bigint OR ev.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint OR ev.id_colaborador_responsable=(ctx->>'id_colaborador')::bigint THEN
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
$function$
;
CREATE OR REPLACE FUNCTION public.f_get_compensacion_pagos_control(p_mes date, p_colaborador bigint DEFAULT NULL::bigint, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20, p_inc_pagina integer DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; col bigint; mes date; resultado jsonb; admin boolean;
BEGIN
 ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 IF coalesce((ctx->>'es_super_admin')::boolean,false) THEN PERFORM public.f_private_compensacion_contexto('AUDITORIA','CONSULTAR'); END IF;admin:=coalesce((ctx->>'es_super_admin')::boolean,false);
 col:=coalesce(p_colaborador,(ctx->>'id_colaborador')::bigint);mes:=date_trunc('month',p_mes)::date;
 IF NOT admin THEN
  IF col IS DISTINCT FROM (ctx->>'id_colaborador')::bigint THEN RAISE EXCEPTION 'Consulta exclusiva de tus controles'; END IF;
  PERFORM public.f_private_compensacion_pagos_perfil(col);
 END IF;
 IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_inc_pagina IS NULL OR p_inc_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Periodo o paginacion invalida'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2 WHERE c.id=col) THEN
  IF NOT admin OR p_colaborador IS NOT NULL THEN RAISE EXCEPTION 'Selecciona un colaborador de Pagos'; END IF;
  col:=NULL;
 END IF;
 WITH fuentes AS MATERIALIZED(SELECT d FROM public.f_private_compensacion_pagos_fuentes(col,mes) d),
 pagina AS(SELECT d FROM fuentes ORDER BY (d->>'fecha')::timestamptz DESC,(d->>'id')::bigint DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('id_colaborador',col,'es_admin',admin,'mes',mes,'plazo_horas',48,
 'total',(SELECT count(*) FROM fuentes),'total_paginas',(SELECT greatest(1,ceil(count(*)::numeric/p_tamano)) FROM fuentes),
 'items',coalesce((SELECT jsonb_agg(d) FROM pagina),'[]'),
 'resumen',public.f_private_compensacion_pagos_cuadre_fuente(col,mes),
 'incidencias_paginas',(SELECT greatest(1,ceil(count(*)::numeric/p_tamano)) FROM public.tb_compensacion_evento ex WHERE ex.id_colaborador_responsable=col AND ex.id_penalidad_tipo IS NOT NULL AND ex.periodo_imputacion=mes AND ex.estado_evento NOT IN('BORRADOR','ANULADO')),
 'colaboradores',coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre_completo) ORDER BY c.nombre_completo)
  FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2
  WHERE (admin OR c.id=col) AND EXISTS(SELECT 1 FROM public.tb_estado e WHERE e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO')),'[]'),
 'incidencias',coalesce((SELECT jsonb_agg(jsonb_build_object('id',e.id,'concepto',pt.nombre,'fecha',e.fecha_evento,'estado',e.estado_evento,
  'motivo',e.descripcion,'importe',CASE WHEN e.estado_evento IN('APROBADO','LIQUIDADO') THEN e.importe_aprobado END,
  'puede_descargo',NOT admin AND e.estado_evento='PENDIENTE' AND pt.requiere_respuesta AND NOT EXISTS(
   SELECT 1 FROM public.tb_compensacion_evento_revision r WHERE r.id_evento=e.id AND r.etapa='DESCARGO'
    AND r.numero_paso>coalesce((SELECT max(numero_paso) FROM public.tb_compensacion_evento_revision re WHERE re.id_evento=e.id AND re.decision='ENVIADO'),0))) ORDER BY e.fecha_evento DESC,e.id DESC)
  FROM (SELECT ex.* FROM public.tb_compensacion_evento ex WHERE ex.id_colaborador_responsable=col AND ex.id_penalidad_tipo IS NOT NULL AND ex.periodo_imputacion=mes AND ex.estado_evento NOT IN('BORRADOR','ANULADO') ORDER BY ex.fecha_evento DESC,ex.id DESC LIMIT p_tamano OFFSET (p_inc_pagina::bigint-1)*p_tamano) e JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=e.id_penalidad_tipo
  WHERE e.id_colaborador_responsable=col AND e.periodo_imputacion=mes AND e.estado_evento NOT IN('BORRADOR','ANULADO')),'[]'),
 'cuadre',coalesce((SELECT jsonb_build_object('estado',CASE WHEN e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_pagos_evento_vigente(e.id) AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo pe ON pe.id=l.id_periodo WHERE l.id_colaborador=col AND pe.periodo=mes AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')) THEN 'EN_REVISION' ELSE e.estado_evento END,
 'importe',CASE WHEN e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_pagos_evento_vigente(e.id) AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo pe ON pe.id=l.id_periodo WHERE l.id_colaborador=col AND pe.periodo=mes AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')) THEN NULL ELSE e.importe_aprobado END,'motivo',e.descripcion)
  FROM public.tb_compensacion_evento e WHERE e.clave_origen='PAGOS_CUADRE:'||col||':'||mes ORDER BY e.id DESC LIMIT 1),'{}')) INTO resultado;
 RETURN resultado;
END; $function$
;
CREATE OR REPLACE FUNCTION public.f_post_compensacion_pagos_cuadre(p_mes date, p_colaborador bigint, p_accion text, p_evidencia text, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; mes date; actor bigint; col bigint; ev public.tb_compensacion_evento%ROWTYPE; usuario bigint; sede bigint; tipo bigint; v_fuente jsonb; tarifa jsonb; clave text;
BEGIN
 ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 IF coalesce((ctx->>'es_super_admin')::boolean,false) THEN PERFORM public.f_private_compensacion_contexto('AUDITORIA','CONSULTAR'); END IF;actor:=(ctx->>'id_usuario')::bigint;
 mes:=date_trunc('month',p_mes)::date;col:=p_colaborador;
 IF p_accion IS NULL OR p_accion NOT IN('SOLICITAR','APROBAR','RECHAZAR') OR mes IS NULL OR mes>date_trunc('month',now() AT TIME ZONE 'America/Lima')::date
  OR coalesce(length(btrim(p_motivo)),0) NOT BETWEEN 10 AND 2000 OR p_evidencia IS NULL OR length(p_evidencia)>2000 OR p_evidencia !~ '^https://[^[:space:]]+$' THEN
   RAISE EXCEPTION 'Accion, periodo, motivo y evidencia HTTPS obligatorios'; END IF;
 IF p_accion='SOLICITAR' THEN
  IF col IS DISTINCT FROM (ctx->>'id_colaborador')::bigint THEN RAISE EXCEPTION 'Solicita solamente tu cuadre'; END IF;
  PERFORM public.f_private_compensacion_pagos_perfil(col);
 ELSE
  IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN RAISE EXCEPTION 'La conciliacion requiere Administracion'; END IF;
 END IF;
 SELECT c.id_usuario INTO usuario FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2 WHERE c.id=col;
 IF usuario IS NULL OR (p_accion<>'SOLICITAR' AND usuario=actor) THEN RAISE EXCEPTION 'Colaborador de Pagos o revisor independiente requerido'; END IF;
 PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=mes ORDER BY pe.id FOR UPDATE;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=mes AND estado_periodo IN('APROBADO','CERRADO')) THEN RAISE EXCEPTION 'Periodo consolidado; requiere ajuste autorizado'; END IF;
 clave:='PAGOS_CUADRE:'||col||':'||mes;
 PERFORM public.f_private_compensacion_pagos_periodo_editable(col,mes);
 PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
 SELECT * INTO ev FROM public.tb_compensacion_evento WHERE clave_origen=clave FOR UPDATE;
 IF p_accion='SOLICITAR' THEN
  IF ev.id IS NOT NULL THEN RETURN jsonb_build_object('id',ev.id,'estado',ev.estado_evento); END IF;
  SELECT id INTO STRICT tipo FROM public.tb_compensacion_evento_tipo WHERE codigo='CUADRE_PERFECTO';
  tarifa:=public.f_private_compensacion_evento_tarifa_registro(tipo,col,(least((mes+interval '1 month - 1 day')::date,(now() AT TIME ZONE 'America/Lima')::date)::timestamp+interval '12 hours') AT TIME ZONE 'America/Lima');
  SELECT id_sucursal INTO sede FROM public.tb_compensacion_asignacion WHERE id=(tarifa->>'id_asignacion_registro')::bigint;
  INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,estado_evento,id_usuario_registra,criterios_validacion_snapshot)
  VALUES(tipo,col,sede,now(),mes,'MANUAL',clave,'Cuadre Perfecto',btrim(p_motivo),jsonb_build_object('flujo','PAGOS_CUADRE_V1'),jsonb_build_array(jsonb_build_object('url',p_evidencia)),'PENDIENTE',actor,tarifa) RETURNING * INTO ev;
  RETURN jsonb_build_object('id',ev.id,'estado',ev.estado_evento);
 END IF;
 IF ev.id IS NULL OR ev.estado_evento<>'PENDIENTE' THEN RAISE EXCEPTION 'No hay solicitud pendiente para resolver'; END IF;
 IF p_accion='APROBAR' THEN
  v_fuente:=public.f_private_compensacion_pagos_cuadre_fuente(col,mes);
  IF v_fuente->>'mes_cerrado'<>'true' OR v_fuente->>'sin_descuadre'<>'true' OR (v_fuente->>'operaciones')::bigint=0
    OR v_fuente->>'operaciones'<>v_fuente->>'pagadas' OR v_fuente->>'operaciones'<>v_fuente->>'cerradas' OR v_fuente->>'operaciones'<>v_fuente->>'vouchers_validados' THEN
    RAISE EXCEPTION 'Requiere mes completo, operaciones pagadas/cerradas, vouchers validados y ausencia de descuadre pendiente o confirmado'; END IF;
  UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('revision_bancaria',v_fuente||jsonb_build_object('id_usuario',actor,'fecha',clock_timestamp())),
   evidencia=evidencia||jsonb_build_array(jsonb_build_object('url',p_evidencia,'tipo','CONCILIACION_BANCARIA')) WHERE id=ev.id;
 END IF;
 RETURN public.f_post_tb_compensacion_evento_resolver(ev.id,CASE WHEN p_accion='APROBAR' THEN 'APROBADO' ELSE 'RECHAZADO' END,btrim(p_motivo),0,1);
END; $function$
;
CREATE OR REPLACE FUNCTION public.f_post_compensacion_pagos_voucher_revisar(p_id bigint, p_estado text, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; r public.tb_compensacion_pagos_entrega%ROWTYPE; op jsonb;
BEGIN
 ctx:=public.f_private_compensacion_contexto('AUDITORIA','APROBAR');
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) OR p_estado IS NULL OR p_estado NOT IN('VALIDADO','OBSERVADO') OR coalesce(length(btrim(p_motivo)),0)<10 THEN RAISE EXCEPTION 'Requiere revision administrativa motivada'; END IF;
 SELECT * INTO r FROM public.tb_compensacion_pagos_entrega WHERE id=p_id;
 PERFORM public.f_private_compensacion_pagos_periodo_editable(r.id_colaborador,((r.operacion_snapshot->>'fecha_pago')::timestamptz AT TIME ZONE 'America/Lima')::date);
 PERFORM 1 FROM public.tb_operacion_proceso WHERE id=r.id_operacion FOR UPDATE;
 SELECT * INTO r FROM public.tb_compensacion_pagos_entrega WHERE id=p_id FOR UPDATE;
 IF r.id IS NULL OR r.id_usuario=(ctx->>'id_usuario')::bigint THEN RAISE EXCEPTION 'Entrega inexistente o revisor implicado'; END IF;
 op:=public.f_private_compensacion_pagos_operacion(r.id_operacion,r.id_usuario);
 IF p_estado='VALIDADO' AND (op IS NULL OR NOT coalesce((op->>'pagada')::boolean,false) OR op->>'dni' IS DISTINCT FROM r.operacion_snapshot->>'dni'
  OR op->>'monto' IS DISTINCT FROM r.operacion_snapshot->>'monto') THEN RAISE EXCEPTION 'La operacion cambio o fue revertida'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=date_trunc('month',(r.operacion_snapshot->>'fecha_pago')::timestamptz AT TIME ZONE 'America/Lima')::date AND estado_periodo IN('APROBADO','CERRADO')) THEN RAISE EXCEPTION 'Periodo consolidado'; END IF;
 IF r.estado=p_estado AND r.id_usuario_revisa=(ctx->>'id_usuario')::bigint AND r.motivo_revision=btrim(p_motivo) THEN RETURN jsonb_build_object('id',r.id,'estado',r.estado); END IF;
 UPDATE public.tb_compensacion_pagos_entrega SET historial=historial||jsonb_build_array(to_jsonb(r)-'historial'),estado=p_estado,id_usuario_revisa=(ctx->>'id_usuario')::bigint,fecha_revision=clock_timestamp(),motivo_revision=btrim(p_motivo) WHERE id=r.id;
 RETURN jsonb_build_object('id',r.id,'estado',p_estado);
END; $function$
;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_incidencia_revision_admin(p_id bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; e public.tb_compensacion_evento%ROWTYPE; pt public.tb_compensacion_penalidad_tipo%ROWTYPE;
propio boolean; protegido boolean; especializado boolean; descargo boolean; disponible boolean; importe numeric; efecto text; motivo text:=''; fuentes jsonb; huella text; historial text; evidencia_valida boolean;
BEGIN
 ctx:=public.f_private_compensacion_contexto('INCIDENCIAS','CONSULTAR');
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN RAISE EXCEPTION 'Revision exclusiva de Administracion'; END IF;
 PERFORM public.f_private_compensacion_incidencia_validar_alcance(p_id,'CONSULTAR',false);
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 pt:=public.f_private_compensacion_incidencia_penalidad_registrada(p_id);
 propio:=e.id_usuario_registra=(ctx->>'id_usuario')::bigint OR (ctx->>'id_colaborador')::bigint IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable);
 propio:=coalesce(propio,false);
 protegido:=e.estado_evento='LIQUIDADO' OR EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=e.periodo_imputacion AND estado_periodo IN('APROBADO','CERRADO'))
 OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_liquidacion_detalle d ON d.id_liquidacion=l.id
 WHERE (d.id_evento=e.id OR l.id_colaborador IN(e.id_colaborador_responsable,e.id_colaborador_beneficiario) AND l.id_periodo IN(SELECT id FROM public.tb_compensacion_periodo WHERE periodo=e.periodo_imputacion)) AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'));
 especializado:=e.datos->>'flujo'='FACTURACION_AUDITORIA_V1';especializado:=coalesce(especializado,false);
 SELECT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_revision r WHERE r.id_evento=p_id AND r.etapa='DESCARGO' AND r.numero_paso>coalesce((SELECT max(numero_paso) FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id AND decision='ENVIADO'),0)) INTO descargo;
 evidencia_valida:=EXISTS(SELECT 1 FROM jsonb_array_elements(e.evidencia) x WHERE x->>'url' ~ '^https://[^[:space:]]+$');
 disponible:=NOT propio AND NOT protegido AND NOT especializado AND e.estado_evento='PENDIENTE';
 IF propio THEN motivo:='Requiere otro revisor: participas como autor, reportante o responsable';
 ELSIF protegido THEN motivo:='Periodo o sueldo consolidado; corresponde un ajuste auditado';
 ELSIF especializado THEN motivo:='Este reporte se revisa desde Auditoria de Pagos';
 ELSIF e.estado_evento<>'PENDIENTE' THEN motivo:='El expediente no esta pendiente de decision';
 ELSIF pt.requiere_respuesta AND NOT descargo THEN motivo:='Falta el descargo del responsable para aprobar';
 ELSIF NOT evidencia_valida THEN motivo:='Adjunta evidencia HTTPS verificable antes de aprobar'; END IF;
 importe:=pt.monto_referencia;
 BEGIN
 IF pt.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA') THEN importe:=public.f_private_compensacion_atc_descuento_incidente(p_id);
 ELSIF pt.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA') THEN importe:=public.f_private_compensacion_facturacion_descuento_incidente(p_id);
 ELSIF pt.codigo IN('JEFE_UNIFORME','JEFE_INDISCIPLINA') THEN importe:=public.f_private_compensacion_jefatura_descuento_incidente(p_id);
 ELSIF pt.codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA') THEN importe:=public.f_private_compensacion_marketing_descuento_incidente(p_id);
 ELSIF pt.codigo ~ '^PAG_.*_(UNIFORME|INDISCIPLINA)$' THEN importe:=public.f_private_compensacion_pagos_descuento_incidente(p_id);
 END IF;
 EXCEPTION WHEN raise_exception THEN importe:=NULL;motivo:=SQLERRM;disponible:=false; END;
 IF pt.codigo ~ '^PAG_.*_ERROR_PAGO_CRITICO$' THEN
   IF coalesce(e.datos->>'monto_perdido','') ~ '^[0-9]+(\.[0-9]{1,2})?$' AND (e.datos->>'monto_perdido')::numeric>0 THEN
     importe:=greatest(pt.monto_referencia,(e.datos->>'monto_perdido')::numeric);
   ELSE importe:=NULL;motivo:='Falta la perdida monetaria sustentada'; END IF;
 END IF;
 IF e.estado_evento IN('APROBADO','LIQUIDADO') THEN importe:=e.importe_aprobado; END IF;
 efecto:=CASE WHEN pt.codigo ~ '(UNIFORME|INDISCIPLINA)$' THEN CASE WHEN importe=0 THEN 'Afecta el bono de puntualidad; sin descuento adicional para este hecho' ELSE 'Descuento por hecho posterior a la perdida del bono; sujeto a confirmacion' END
 WHEN pt.codigo ~ 'ERROR_CUADRO$' THEN 'El importe se determina en el calculo mensual; confirmar el hecho no paga ni descuenta por si solo'
 ELSE 'Confirmar el hecho habilita su consecuencia; el pago se gestiona en Sueldos' END;
 SELECT coalesce(jsonb_agg(jsonb_build_object('tipo',r.tipo_referencia,'codigo',coalesce(o.codigo_operacion_deposito_cliente,r.identificador_externo,'Sin codigo'),'estado',coalesce(o.nombre_estado,'Referencia del expediente'),'monto',o.monto_deposito_cliente) ORDER BY r.id),'[]'),
 md5(coalesce(string_agg(to_jsonb(r)::text||coalesce(to_jsonb(o)::text,'')||coalesce(public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id)::text,''),'|' ORDER BY r.id),''))
 INTO fuentes,huella FROM public.tb_compensacion_evento_referencia r LEFT JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion WHERE r.id_evento=p_id;
 SELECT coalesce(string_agg(to_jsonb(r)::text,'|' ORDER BY numero_paso),'') INTO historial FROM public.tb_compensacion_evento_revision r WHERE id_evento=p_id;
 RETURN jsonb_build_object('id',p_id,'estado',e.estado_evento,'version',md5(to_jsonb(e)::text||huella||historial||coalesce(importe::text,'')),'motivo',motivo,'bloqueado',NOT disponible,
 'puede_revisar',disponible,'puede_observar',disponible,'puede_aprobar',disponible AND evidencia_valida AND (NOT pt.requiere_respuesta OR descargo),'descuento_estimado',importe,'efecto',efecto,'requiere_descargo',pt.requiere_respuesta,'descargo_presentado',descargo,'fuentes',fuentes);
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_incidencia_revision_admin(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_incidencia_revision_admin(p_id bigint)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
 SELECT public.f_private_compensacion_incidencia_revision_admin(p_id);
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_incidencia_revision_admin(bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_incidencia_revision_admin(bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_incidencia_revision_admin(p_id bigint,p_version text,p_decision text,p_comentario text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; mes date;
BEGIN
 ctx:=public.f_private_compensacion_incidencia_revision_admin(p_id);
 SELECT periodo_imputacion INTO mes FROM public.tb_compensacion_evento WHERE id=p_id;
 PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=mes ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
 PERFORM r.id FROM public.tb_compensacion_evento_referencia r WHERE r.id_evento=p_id ORDER BY r.id FOR SHARE;
 PERFORM o.id FROM public.tb_operacion_proceso o WHERE coalesce(o.id_operacion_padre,o.id) IN(SELECT coalesce(s.id_operacion_padre,s.id) FROM public.tb_compensacion_evento_referencia r JOIN public.tb_operacion_proceso s ON s.id=r.id_operacion WHERE r.id_evento=p_id) ORDER BY o.id FOR SHARE;
 ctx:=public.f_private_compensacion_incidencia_revision_admin(p_id);
 IF p_version IS NULL OR p_version IS DISTINCT FROM ctx->>'version' THEN RAISE EXCEPTION 'El expediente, descargo o fuente cambio; actualiza antes de decidir'; END IF;
 IF coalesce(length(btrim(p_comentario)),0)<10 THEN RAISE EXCEPTION 'Explica el motivo de la decision (minimo diez caracteres)'; END IF;
 IF p_decision NOT IN('APROBADO','RECHAZADO','OBSERVADO') OR p_decision IS NULL THEN RAISE EXCEPTION 'Decision invalida'; END IF;
 IF NOT (ctx->>'puede_revisar')::boolean OR (p_decision='APROBADO' AND NOT(ctx->>'puede_aprobar')::boolean) THEN RAISE EXCEPTION '%',ctx->>'motivo'; END IF;
 IF p_decision='OBSERVADO' THEN RETURN public.f_post_tb_compensacion_incidencia_observar(p_id,p_comentario); END IF;
 RETURN public.f_post_tb_compensacion_incidencia_resolver(p_id,p_decision::varchar,p_comentario);
END; $$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_incidencia_revision_admin(bigint,text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_incidencia_revision_admin(bigint,text,text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_auditoria_revision(p_id bigint,p_version timestamptz,p_decision varchar,p_comentario text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE e public.tb_compensacion_evento%ROWTYPE;
BEGIN
 PERFORM public.f_private_compensacion_facturacion_auditoria_contexto('APROBAR');
 e:=public.f_private_compensacion_facturacion_auditoria_bloquear(p_id);
 IF p_version IS NULL OR e.fecha_actualizacion IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'El reporte cambio; actualiza antes de decidir'; END IF;
 RETURN public.f_post_compensacion_facturacion_auditoria_resolver(p_id,p_decision,p_comentario);
END; $$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_auditoria_revision(bigint,timestamptz,varchar,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_auditoria_revision(bigint,timestamptz,varchar,text) TO authenticated;

NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE p.proname IN('f_private_compensacion_contexto','f_private_compensacion_administracion_revision','f_private_compensacion_incidencia_validar_alcance','f_private_compensacion_atc_descuento_incidente','f_post_tb_compensacion_incidencia_resolver','f_private_compensacion_liquidacion_simular','f_post_tb_compensacion_incidencia_descargo','f_post_tb_compensacion_incidencia_enviar','f_post_tb_compensacion_incidencia','f_private_compensacion_facturacion_auditoria_bloquear','f_post_compensacion_facturacion_auditoria_resolver','f_get_compensacion_pagos_control','f_post_compensacion_pagos_cuadre','f_post_compensacion_pagos_voucher_revisar','f_private_compensacion_incidencia_revision_admin','f_get_compensacion_incidencia_revision_admin','f_post_compensacion_incidencia_revision_admin','f_post_compensacion_auditoria_revision') ORDER BY n.nspname,p.proname;
