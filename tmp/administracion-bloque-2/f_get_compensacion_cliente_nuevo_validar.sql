CREATE OR REPLACE FUNCTION public.f_get_compensacion_cliente_nuevo_validar(p_documento text, p_tipo_documento bigint DEFAULT 1, p_id_excluir bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
BEGIN
  PERFORM public.f_private_compensacion_cliente_nuevo_usuario();
  IF p_id_excluir IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.tb_cliente WHERE id=p_id_excluir AND id_usuario=public.f_private_compensacion_cliente_nuevo_usuario()) THEN RAISE EXCEPTION 'Cliente no disponible'; END IF;
  IF p_tipo_documento NOT IN(1,2) OR p_tipo_documento IS NULL OR p_documento IS NULL
    OR (p_tipo_documento=1 AND p_documento !~ '^[0-9]{8}$') OR (p_tipo_documento=2 AND p_documento !~ '^[0-9]{9}$') THEN
    RAISE EXCEPTION 'Documento invalido'; END IF;
  RETURN jsonb_build_object('existe',
    EXISTS(SELECT 1 FROM public.tb_cliente WHERE tipo_documento=p_tipo_documento AND numero_documento=p_documento AND (p_id_excluir IS NULL OR id<>p_id_excluir))
    OR EXISTS(SELECT 1 FROM public.tb_cliente_his WHERE tipo_documento=p_tipo_documento AND numero_documento=p_documento AND (p_id_excluir IS NULL OR id<>p_id_excluir))
    -- Operaciones anteriores sin cliente maestro tambien prueban historia.
    -- El contrato DNI8/CE9 permite determinar el tipo de este snapshot legacy.
    OR EXISTS(SELECT 1 FROM public.tb_operacion_proceso o
      WHERE regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g')=p_documento
        AND (p_id_excluir IS NULL OR o.id_cliente IS DISTINCT FROM p_id_excluir)));
END;
$function$
