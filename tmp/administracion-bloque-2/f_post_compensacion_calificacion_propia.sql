CREATE OR REPLACE FUNCTION public.f_post_compensacion_calificacion_propia(p_regenerar boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE ctx jsonb; enlace public.tb_compensacion_calificacion_enlace%ROWTYPE; token text;
BEGIN
  ctx:=public.f_private_compensacion_calificacion_propia();
  IF ctx IS NULL THEN RAISE EXCEPTION 'Solo asesores activos de Atención al Cliente pueden acceder a su enlace'; END IF;
  PERFORM 1 FROM public.tb_compensacion_colaborador WHERE id=(ctx->>'id_colaborador')::bigint FOR UPDATE;
  ctx:=public.f_private_compensacion_calificacion_propia();
  IF ctx IS NULL THEN RAISE EXCEPTION 'Asesor no disponible'; END IF;
  SELECT * INTO enlace FROM public.tb_compensacion_calificacion_enlace
    WHERE id_colaborador=(ctx->>'id_colaborador')::bigint AND fecha_revocacion IS NULL;
  IF coalesce(p_regenerar,false) OR enlace.id IS NULL OR enlace.fecha_expiracion<=now() OR enlace.token_value IS NULL THEN
    token:=replace(gen_random_uuid()::text||gen_random_uuid()::text,'-','');
    UPDATE public.tb_compensacion_calificacion_enlace SET fecha_revocacion=now()
      WHERE id_colaborador=(ctx->>'id_colaborador')::bigint AND fecha_revocacion IS NULL;
    INSERT INTO public.tb_compensacion_calificacion_enlace(id_colaborador,token_hash,token_value,id_usuario_genera)
      VALUES((ctx->>'id_colaborador')::bigint,sha256(convert_to(token,'UTF8')),token,(ctx->>'id_usuario')::bigint)
      RETURNING * INTO enlace;
  END IF;
  RETURN (ctx-'id_colaborador'-'id_usuario')||jsonb_build_object('token',enlace.token_value,'expira',enlace.fecha_expiracion);
END;
$function$
