CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_concepto(p_codigo character varying, p_nombre character varying, p_categoria character varying, p_naturaleza character varying, p_unidad character varying DEFAULT 'MONTO'::character varying, p_requiere_evidencia boolean DEFAULT false, p_requiere_aprobacion boolean DEFAULT false, p_permite_excepcion boolean DEFAULT true, p_orden integer DEFAULT 0, p_id_estado bigint DEFAULT NULL::bigint)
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

  SELECT COALESCE(
    p_id_estado,
    (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' ORDER BY id LIMIT 1)
  ) INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar el concepto';
  END IF;

  INSERT INTO public.tb_compensacion_concepto (
    codigo,
    nombre,
    categoria,
    naturaleza,
    unidad,
    requiere_evidencia,
    requiere_aprobacion,
    permite_excepcion,
    orden,
    id_estado,
    id_usuario
  ) VALUES (
    UPPER(TRIM(p_codigo)),
    TRIM(p_nombre),
    UPPER(TRIM(p_categoria)),
    UPPER(TRIM(p_naturaleza)),
    UPPER(TRIM(COALESCE(p_unidad, 'MONTO'))),
    COALESCE(p_requiere_evidencia, false),
    COALESCE(p_requiere_aprobacion, false),
    COALESCE(p_permite_excepcion, true),
    COALESCE(p_orden, 0),
    v_id_estado,
    v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (
    SELECT to_jsonb(c)
    FROM public.tb_compensacion_concepto c
    WHERE c.id = v_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe un concepto con ese codigo';
END;
$function$
