CREATE OR REPLACE FUNCTION public.f_patch_compensacion_atencion_liberar(p_id bigint, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; r bigint; a public.tb_compensacion_atencion%ROWTYPE;
BEGIN
  ctx:=public.f_private_compensacion_atencion_contexto();
  IF NOT (ctx->>'es_admin')::boolean THEN RAISE EXCEPTION 'Solo el administrador puede liberar una operacion'; END IF;
  IF length(btrim(coalesce(p_motivo,'')))<5 OR length(p_motivo)>1000 THEN RAISE EXCEPTION 'Indica un motivo de 5 a 1000 caracteres'; END IF;
  SELECT id_operacion_raiz INTO r FROM public.tb_compensacion_atencion WHERE id=p_id;
  PERFORM 1 FROM public.tb_operacion_proceso WHERE id=r FOR UPDATE;
  SELECT * INTO a FROM public.tb_compensacion_atencion WHERE id=p_id FOR UPDATE;
  IF a.id IS NULL OR a.estado<>'VIGENTE' THEN RAISE EXCEPTION 'La atencion ya no esta vigente'; END IF;
  UPDATE public.tb_compensacion_atencion SET estado='LIBERADA',id_usuario_libera=(ctx->>'id_usuario')::bigint,
    fecha_liberacion=now(),motivo_liberacion=btrim(p_motivo) WHERE id=p_id RETURNING * INTO a;
  RETURN to_jsonb(a);
END;
$function$
