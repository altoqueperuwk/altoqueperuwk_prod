CREATE OR REPLACE FUNCTION public.f_patch_tb_cliente(p_id bigint, p_tipo_documento bigint DEFAULT NULL::bigint, p_numero_documento character varying DEFAULT NULL::character varying, p_nombre character varying DEFAULT NULL::character varying, p_celular bigint DEFAULT NULL::bigint, p_id_comunidad bigint DEFAULT NULL::bigint, p_id_estado bigint DEFAULT NULL::bigint, p_id_usuario bigint DEFAULT NULL::bigint, p_flag_limpiar_celular boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  UPDATE public.tb_cliente
  SET tipo_documento = COALESCE(p_tipo_documento, tipo_documento),
      numero_documento = COALESCE(p_numero_documento, numero_documento),
      nombre = COALESCE(p_nombre, nombre),
      celular = CASE WHEN p_flag_limpiar_celular THEN NULL ELSE COALESCE(p_celular, celular) END,
      id_comunidad = COALESCE(p_id_comunidad, id_comunidad),
      id_estado = COALESCE(p_id_estado, id_estado),
      -- El creador acredita registros nuevos; el operador no debe sustituirlo.
      id_usuario = COALESCE(id_usuario, p_id_usuario)
  WHERE id = p_id;

  RETURN (
    SELECT x
    FROM public.f_get_tb_cliente(p_id := p_id) AS x
    LIMIT 1
  );
END;
$function$
