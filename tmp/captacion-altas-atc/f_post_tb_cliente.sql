CREATE OR REPLACE FUNCTION public.f_post_tb_cliente(p_tipo_documento bigint, p_numero_documento character varying, p_nombre character varying DEFAULT NULL::character varying, p_celular bigint DEFAULT NULL::bigint, p_id_comunidad bigint DEFAULT NULL::bigint, p_id_estado bigint DEFAULT NULL::bigint, p_id_usuario bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  v_id bigint;
BEGIN
  INSERT INTO public.tb_cliente (tipo_documento, numero_documento, nombre, celular, id_comunidad, id_estado, id_usuario)
  VALUES (p_tipo_documento, p_numero_documento, p_nombre, p_celular, p_id_comunidad, p_id_estado, p_id_usuario)
  RETURNING id INTO v_id;

  RETURN (
    SELECT x
    FROM public.f_get_tb_cliente(p_id := v_id) AS x
    LIMIT 1
  );
END;
$function$
