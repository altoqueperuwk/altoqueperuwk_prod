CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_plan(p_id bigint, p_codigo character varying DEFAULT NULL::character varying, p_nombre character varying DEFAULT NULL::character varying, p_descripcion text DEFAULT NULL::text, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF NOT EXISTS (SELECT 1 FROM public.tb_compensacion_plan WHERE id = p_id) THEN
    RAISE EXCEPTION 'El plan no existe';
  END IF;

  UPDATE public.tb_compensacion_plan
  SET codigo = CASE
        WHEN p_codigo IS NULL THEN codigo
        ELSE UPPER(TRIM(p_codigo))
      END,
      nombre = CASE
        WHEN p_nombre IS NULL THEN nombre
        ELSE TRIM(p_nombre)
      END,
      descripcion = CASE
        WHEN p_descripcion IS NULL THEN descripcion
        ELSE NULLIF(TRIM(p_descripcion), '')
      END,
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT to_jsonb(p)
    FROM public.tb_compensacion_plan p
    WHERE p.id = p_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe un plan con ese codigo';
END;
$function$
