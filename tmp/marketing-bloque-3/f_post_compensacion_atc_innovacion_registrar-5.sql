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
    OR NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol IN(2,3,4,5,6) AND auth_user_id=auth.uid()) THEN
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
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=6) AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='DISENO_MARKETING'
    JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO' WHERE a.id_colaborador=colaborador AND p_fecha BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN
    RAISE EXCEPTION 'Requiere cargo de Marketing para la fecha'; END IF;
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
$function$
