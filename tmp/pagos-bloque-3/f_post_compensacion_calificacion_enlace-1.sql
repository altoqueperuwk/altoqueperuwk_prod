CREATE OR REPLACE FUNCTION public.f_post_compensacion_calificacion_enlace(p_id_colaborador bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE ctx jsonb; token text;
BEGIN
  ctx := public.f_private_compensacion_contexto('CALIFICACIONES','REGISTRAR');
  -- Bloqueo por persona: dos generaciones concurrentes no dejan dos enlaces activos.
  PERFORM 1 FROM public.tb_compensacion_colaborador WHERE id=p_id_colaborador FOR UPDATE;
  IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(public.f_get_compensacion_calificacion_asesores()) a
    WHERE (a->>'id')::bigint=p_id_colaborador) THEN
    RAISE EXCEPTION 'Colaborador no disponible en su alcance';
  END IF;
  -- No distribuir un QR que promete registrar sin configuración de compensación.
  PERFORM public.f_private_compensacion_evento_tarifa_registro(
    (SELECT id FROM public.tb_compensacion_evento_tipo WHERE codigo='CALIFICACION_PRESENCIAL'),p_id_colaborador,now());
  token := replace(gen_random_uuid()::text || gen_random_uuid()::text,'-','');
  UPDATE public.tb_compensacion_calificacion_enlace SET fecha_revocacion=now()
    WHERE id_colaborador=p_id_colaborador AND fecha_revocacion IS NULL;
  INSERT INTO public.tb_compensacion_calificacion_enlace(id_colaborador,token_hash,token_value,id_usuario_genera)
    VALUES(p_id_colaborador,sha256(convert_to(token,'UTF8')),token,(ctx->>'id_usuario')::bigint);
  RETURN jsonb_build_object('token',token);
END;
$function$
