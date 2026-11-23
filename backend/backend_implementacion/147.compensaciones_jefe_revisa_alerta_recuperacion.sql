-- 147. Jefe de Tienda revisa Alerta Temprana y Recuperacion de clientes (decision D-1, 19/11/2026).
--  * f_private_compensacion_jefatura_ruta_permitida: agrega alerta_temprana y recuperacion_cliente (SQL 113 no las incluia).
--  * f_private_compensacion_marketing_revisor: Jefatura revisa ALERTA_TEMPRANA (asesor del equipo historico de su sede, como antes)
--    y RECUPERACION_CLIENTE (caso de Marketing cuya sede de origen es la sede del Jefe, con jefatura vigente a la fecha del hecho).
--    Revisor independiente y Administracion sin cambios. Video Viral sigue siendo solo de Administracion.
--  * f_private_compensacion_evento_validar_alcance: el desvio a marketing_revisor tambien cubre RECUPERACION_CLIENTE.
-- No cambia importes, tarifas ni escritura de captura; no asigna menus (el Jefe ya tiene los permisos en tb_permiso_usuario).
BEGIN;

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
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/tiktok_live',
    '/compensaciones/otros-bonos/alerta_temprana','/compensaciones/otros-bonos/recuperacion_cliente'
  ]::text[]),false);
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_revisor(p_id bigint,p_accion text DEFAULT 'CONSULTAR')
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE e public.tb_compensacion_evento%ROWTYPE; ctx jsonb; actor bigint; col bigint; rol bigint; sede bigint; dia date; tipo text;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 IF e.id IS NULL OR e.datos->>'flujo' IS DISTINCT FROM 'MARKETING_CAPTURA_V1' THEN RAISE EXCEPTION 'Caso de Marketing inexistente'; END IF;
 SELECT id,id_rol INTO actor,rol FROM public.tb_usuario WHERE auth_user_id=auth.uid();
 tipo:=(SELECT codigo FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento);
 ctx:=public.f_private_compensacion_contexto('BONO:'||tipo,'CONSULTAR');
 col:=nullif(ctx->>'id_colaborador','')::bigint;
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN
  IF rol<>3 OR tipo NOT IN('ALERTA_TEMPRANA','RECUPERACION_CLIENTE') OR e.estado_evento='BORRADOR' THEN RAISE EXCEPTION 'Revision exclusiva de Administracion o Jefatura de la sede'; END IF;
  dia:=(e.fecha_evento AT TIME ZONE 'America/Lima')::date;sede:=(ctx->>'id_sucursal_alcance')::bigint;
  IF tipo='ALERTA_TEMPRANA' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO'
     JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4
     WHERE a.id_colaborador=e.id_colaborador_responsable AND a.id_sucursal=sede AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN
   RAISE EXCEPTION 'La alerta no pertenece al equipo historico de su sede'; END IF;
  IF tipo='RECUPERACION_CLIENTE' AND e.id_sucursal_origen IS DISTINCT FROM sede THEN RAISE EXCEPTION 'La recuperacion no pertenece a su sede'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
     JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO'
     WHERE a.id_colaborador=col AND a.id_sucursal=sede AND ca.codigo LIKE 'JEFE%' AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date))
   THEN RAISE EXCEPTION 'El caso no pertenece al equipo historico de su sede'; END IF;
 END IF;
 IF p_accion<>'CONSULTAR' AND (e.id_usuario_registra=actor OR col IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable)
    OR EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador WHERE id IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable) AND id_usuario=actor)) THEN RAISE EXCEPTION 'El hecho requiere un revisor independiente'; END IF;
 RETURN ctx||jsonb_build_object('id_evento',p_id,'estado_evento',e.estado_evento);
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_revisor(bigint,text) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_evento_validar_alcance(p_id_evento bigint, p_accion character varying, p_bloquear boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_periodo_bloqueado date;
  v_revision_admin jsonb;
BEGIN
  IF coalesce(p_bloquear,false) AND upper(p_accion) IN('APROBAR','REVISAR') AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento WHERE id=p_id_evento AND datos->>'flujo'='MARKETING_CAPTURA_V1')
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_periodo p ON p.periodo=e.periodo_imputacion WHERE e.id=p_id_evento) THEN
    RAISE EXCEPTION 'Abre el periodo en Sueldos antes de revisar'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
    WHERE ev.id=p_id_evento AND t.codigo IN('ALERTA_TEMPRANA','RECUPERACION_CLIENTE') AND ev.datos->>'flujo'='MARKETING_CAPTURA_V1')
    AND upper(p_accion) IN('APROBAR','REVISAR','CONSULTAR')
    AND EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=3 AND NOT coalesce(flag_super_admin,false)) THEN
    v_contexto:=public.f_private_compensacion_marketing_revisor(p_id_evento,upper(p_accion));
    IF p_bloquear THEN
      SELECT periodo_imputacion INTO v_periodo_bloqueado FROM public.tb_compensacion_evento WHERE id=p_id_evento;
      PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=v_periodo_bloqueado ORDER BY pe.id FOR UPDATE;
      PERFORM id FROM public.tb_compensacion_evento WHERE id=p_id_evento FOR UPDATE;
    END IF;
    RETURN v_contexto;
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
    WHERE ev.id=p_id_evento AND t.categoria='LLAMADA') THEN
    v_contexto:=public.f_private_compensacion_llamada_contexto(p_accion);
  ELSE
    v_contexto := public.f_private_compensacion_evento_contexto(
      (SELECT id_tipo_evento FROM public.tb_compensacion_evento WHERE id=p_id_evento), p_accion);
  END IF;
  IF COALESCE(p_bloquear, false) THEN
    -- Mismo orden que Cierres: periodo antes del evento, evitando inversion de locks.
    SELECT periodo_imputacion INTO v_periodo_bloqueado
    FROM public.tb_compensacion_evento WHERE id=p_id_evento;
    PERFORM pe.id FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo=v_periodo_bloqueado ORDER BY pe.id FOR UPDATE;
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento
    FOR UPDATE;
    IF v_evento.periodo_imputacion IS DISTINCT FROM v_periodo_bloqueado THEN
      RAISE EXCEPTION 'El periodo del evento cambio durante la revision. Intente nuevamente';
    END IF;
  ELSE
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento;
  END IF;

  IF v_evento.id IS NULL THEN
    RAISE EXCEPTION 'El evento de compensacion no existe';
  END IF;

  IF coalesce((v_contexto->>'es_super_admin')::boolean,false) THEN
    v_revision_admin:=public.f_private_compensacion_administracion_revision(p_id_evento);
    IF upper(p_accion)<>'CONSULTAR' AND NOT(v_revision_admin->>'permiso_decision')::boolean THEN RAISE EXCEPTION 'La consulta conjunta no permite decidir sin permiso de la opcion'; END IF;
    IF upper(p_accion)<>'CONSULTAR' AND (v_revision_admin->>'protegido')::boolean THEN RAISE EXCEPTION 'Periodo o sueldo consolidado; corresponde un ajuste auditado'; END IF;
    IF upper(p_accion) IN('APROBAR','REVISAR') AND ((v_revision_admin->>'propio')::boolean OR (v_revision_admin->>'automatico')::boolean) THEN RAISE EXCEPTION '%',v_revision_admin->>'motivo'; END IF;
  END IF;
  IF upper(btrim(p_accion)) IN ('REGISTRAR','APROBAR') AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_tipo t WHERE t.id=v_evento.id_tipo_evento AND t.codigo='BONO_PUNTUALIDAD'
  ) THEN
    RAISE EXCEPTION 'El bono de puntualidad se calcula automaticamente desde Asistencia';
  END IF;

  IF EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo
    WHERE id=v_evento.id_tipo_evento AND codigo='PROPUESTA_INNOVACION') THEN
    PERFORM public.f_private_compensacion_innovacion_actor(v_evento, v_contexto, p_accion);
  END IF;

  -- Jefatura revisa la primera operacion del equipo; adicionales y reversas son administrativos.
  -- Se aplica tambien a RPC genericas para impedir saltarse la pantalla especializada.
  IF upper(btrim(p_accion)) IN ('APROBAR','REVISAR')
     AND NOT COALESCE((v_contexto->>'es_super_admin')::boolean,false)
     AND v_evento.datos ? 'id_referido'
     AND EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo t
       WHERE t.id=v_evento.id_tipo_evento AND t.categoria='REFERIDO') THEN
    RAISE EXCEPTION 'Las operaciones adicionales del referido requieren Administracion';
  END IF;

  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(
    v_contexto ->> 'id_colaborador',
    ''
  )::bigint;
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,coalesce(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable),(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date) THEN
    IF NOT coalesce(v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable),false) THEN
      RAISE EXCEPTION 'El registro no pertenece a su equipo vigente';
    END IF;
  END IF;
  IF v_alcance='SEDE' AND upper(btrim(p_accion)) IN('REGISTRAR','EDITAR')
    AND v_evento.id_usuario_registra IS DISTINCT FROM (v_contexto->>'id_usuario')::bigint
    AND v_evento.id_colaborador_beneficiario IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Solo puede modificar registros propios; la supervision no concede edicion del equipo';
  END IF;
  IF v_alcance='SEDE' AND upper(btrim(p_accion)) IN('APROBAR','REVISAR') THEN
    IF v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable) OR v_evento.id_usuario_registra=(v_contexto->>'id_usuario')::bigint THEN
      RAISE EXCEPTION 'Jefatura no puede resolver ingresos propios ni registros que ella misma creo';
    END IF;
    IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador JOIN public.tb_usuario u ON u.id=c.id_usuario
      WHERE a.id_colaborador=v_evento.id_colaborador_beneficiario AND a.id_sucursal=v_id_sucursal_alcance
        AND u.id_rol=4 AND a.fecha_inicio<=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date)) THEN
      RAISE EXCEPTION 'Jefatura solo puede resolver registros del personal ATC de su sede';
    END IF;
  END IF;

  IF v_alcance = 'PROPIO'
     AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_beneficiario
     AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_responsable THEN
    RAISE EXCEPTION 'Solo puede acceder a sus propios eventos';
  END IF;

  IF v_alcance = 'SEDE'
     AND v_evento.id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance
     AND v_evento.id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance
     AND NOT EXISTS (
       SELECT 1
       FROM public.tb_compensacion_asignacion a
       WHERE a.id_colaborador IN (
           v_evento.id_colaborador_beneficiario,
           v_evento.id_colaborador_responsable
         )
         AND a.id_sucursal = v_id_sucursal_alcance
         AND a.fecha_inicio <= v_evento.fecha_evento::date
         AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_evento.fecha_evento::date)
     ) THEN
    RAISE EXCEPTION 'El evento no pertenece a su sede autorizada';
  END IF;

  RETURN v_contexto || jsonb_build_object(
    'id_evento', v_evento.id,
    'estado_evento', v_evento.estado_evento
  );
END;
$function$;

NOTIFY pgrst, 'reload schema';
COMMIT;
