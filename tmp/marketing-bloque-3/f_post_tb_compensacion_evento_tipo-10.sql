CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_tipo(p_codigo character varying, p_nombre character varying, p_categoria character varying, p_id_concepto bigint DEFAULT NULL::bigint, p_requiere_beneficiario boolean DEFAULT true, p_requiere_responsable boolean DEFAULT false, p_requiere_cliente boolean DEFAULT false, p_requiere_operacion boolean DEFAULT false, p_configuracion jsonb DEFAULT '{}'::jsonb, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_id_estado bigint;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF NULLIF(TRIM(p_codigo), '') IS NULL OR NULLIF(TRIM(p_nombre), '') IS NULL THEN
    RAISE EXCEPTION 'Codigo y nombre son obligatorios';
  END IF;

  IF p_configuracion IS NULL OR jsonb_typeof(p_configuracion) <> 'object' THEN
    RAISE EXCEPTION 'La configuracion debe ser un objeto JSON';
  END IF;

  IF p_id_concepto IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_concepto WHERE id = p_id_concepto
  ) THEN
    RAISE EXCEPTION 'El concepto seleccionado no existe';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' ORDER BY id LIMIT 1)
  ) INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar el tipo de evento';
  END IF;

  INSERT INTO public.tb_compensacion_evento_tipo (
    codigo, nombre, categoria, id_concepto,
    requiere_beneficiario, requiere_responsable,
    requiere_cliente, requiere_operacion,
    configuracion, id_estado, id_usuario
  ) VALUES (
    UPPER(TRIM(p_codigo)), TRIM(p_nombre), UPPER(TRIM(p_categoria)), p_id_concepto,
    COALESCE(p_requiere_beneficiario, true),
    COALESCE(p_requiere_responsable, false),
    COALESCE(p_requiere_cliente, false),
    COALESCE(p_requiere_operacion, false),
    p_configuracion, v_id_estado, v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (SELECT to_jsonb(t) FROM public.tb_compensacion_evento_tipo t WHERE t.id = v_id);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe un tipo de evento con ese codigo';
END;
$function$
