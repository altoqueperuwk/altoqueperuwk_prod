CREATE OR REPLACE FUNCTION public.f_post_compensacion_atc_sustento(p_id bigint, p_evidencia text, p_codigo_operacion text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE;
  categoria text; op bigint; total integer; prueba jsonb;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'CONSULTAR',true);
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
  SELECT t.categoria INTO categoria FROM public.tb_compensacion_evento_tipo t WHERE t.id=ev.id_tipo_evento;
  IF categoria NOT IN('LLAMADA','TARJETA_TERCERO') OR categoria IS NULL THEN
    RAISE EXCEPTION 'Este registro no admite sustento de contacto o tarjeta'; END IF;
  IF ev.id_usuario_registra IS DISTINCT FROM (ctx->>'id_usuario')::bigint THEN
    RAISE EXCEPTION 'Solo el autor puede completar el sustento'; END IF;
  IF ev.estado_evento NOT IN('BORRADOR','PENDIENTE') THEN
    RAISE EXCEPTION 'Solo puedes completar registros pendientes o en borrador'; END IF;
  PERFORM 1 FROM public.tb_compensacion_periodo
    WHERE periodo=ev.periodo_imputacion AND estado_periodo='ABIERTO' FOR SHARE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'El periodo no esta abierto'; END IF;
  IF p_evidencia IS NULL OR btrim(p_evidencia) !~ '^https://[^[:space:]]+$'
    OR length(btrim(p_evidencia))>2000 THEN
    RAISE EXCEPTION 'Ingresa un enlace HTTPS de evidencia (hasta 2000 caracteres)'; END IF;
  IF nullif(btrim(p_codigo_operacion),'') IS NOT NULL THEN
    IF length(btrim(p_codigo_operacion))>100 THEN RAISE EXCEPTION 'Codigo demasiado largo'; END IF;
    -- DNI y codigo exactos, sin exigir pago ni exponer catalogos generales.
    SELECT count(*),min(o.id) INTO total,op FROM public.tb_operacion_proceso o
    WHERE o.id_operacion_padre IS NULL
      AND btrim(o.codigo_operacion_deposito_cliente)=btrim(p_codigo_operacion)
      AND btrim(o.dni_cliente)=ev.datos->>'cliente_documento'
      AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id);
    IF total<>1 THEN RAISE EXCEPTION 'Operacion inexistente o ambigua para este DNI; verifica el codigo'; END IF;
  END IF;
  prueba:=jsonb_build_object('tipo','SUSTENTO_ATC','url',btrim(p_evidencia),
    'codigo_operacion',nullif(btrim(p_codigo_operacion),''),'id_usuario',(ctx->>'id_usuario')::bigint);
  IF EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e WHERE e->>'tipo'='SUSTENTO_ATC') THEN
    IF EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e
      WHERE e->>'tipo'='SUSTENTO_ATC' AND e IS DISTINCT FROM prueba) THEN
      RAISE EXCEPTION 'El registro ya tiene otro sustento; requiere revision'; END IF;
    RETURN jsonb_build_object('id',ev.id,'estado_evento',ev.estado_evento);
  END IF;
  IF op IS NOT NULL THEN
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
      WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION' AND r.id_operacion IS DISTINCT FROM op) THEN
      RAISE EXCEPTION 'Ya existe otra operacion vinculada'; END IF;
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,datos_snapshot,id_usuario)
      SELECT ev.id,'OPERACION',op,jsonb_build_object('codigo',btrim(p_codigo_operacion)),(ctx->>'id_usuario')::bigint
      WHERE NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
        WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION' AND r.id_operacion=op);
  END IF;
  UPDATE public.tb_compensacion_evento SET evidencia=evidencia||jsonb_build_array(prueba),
    fecha_actualizacion=clock_timestamp() WHERE id=ev.id;
  RETURN jsonb_build_object('id',ev.id,'estado_evento',ev.estado_evento);
END;
$function$
