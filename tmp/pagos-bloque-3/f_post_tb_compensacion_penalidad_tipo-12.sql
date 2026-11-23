CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_penalidad_tipo(p_id_plan_version bigint, p_codigo character varying, p_nombre character varying, p_id_concepto_descuento bigint, p_monto_referencia numeric, p_descripcion text DEFAULT NULL::text, p_id_cargo bigint DEFAULT NULL::bigint, p_id_concepto_bono_reportante bigint DEFAULT NULL::bigint, p_monto_bono_reportante numeric DEFAULT NULL::numeric, p_requiere_respuesta boolean DEFAULT true, p_configuracion jsonb DEFAULT '{}'::jsonb, p_id_estado bigint DEFAULT NULL::bigint)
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

  IF p_monto_referencia IS NULL OR p_monto_referencia < 0 THEN
    RAISE EXCEPTION 'El monto de referencia debe ser mayor o igual a cero';
  END IF;

  IF p_monto_bono_reportante IS NOT NULL AND p_monto_bono_reportante < 0 THEN
    RAISE EXCEPTION 'El bono del reportante no puede ser negativo';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_plan_version
    WHERE id = p_id_plan_version
      AND estado_version = 'BORRADOR'
  ) THEN
    RAISE EXCEPTION 'Las penalidades solo se pueden agregar a versiones en borrador';
  END IF;

  IF p_id_cargo IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.tb_compensacion_cargo WHERE id = p_id_cargo) THEN
    RAISE EXCEPTION 'El cargo seleccionado no existe';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_concepto
    WHERE id = p_id_concepto_descuento
      AND naturaleza = 'DESCUENTO'
  ) THEN
    RAISE EXCEPTION 'El concepto de penalidad debe tener naturaleza DESCUENTO';
  END IF;

  IF p_id_concepto_bono_reportante IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_concepto
    WHERE id = p_id_concepto_bono_reportante
      AND naturaleza = 'INGRESO'
  ) THEN
    RAISE EXCEPTION 'El concepto de bono del reportante debe tener naturaleza INGRESO';
  END IF;

  IF (p_monto_bono_reportante IS NULL)
     <> (p_id_concepto_bono_reportante IS NULL) THEN
    RAISE EXCEPTION 'El concepto y el monto del bono del reportante deben informarse juntos';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' ORDER BY id LIMIT 1)
  ) INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar la penalidad';
  END IF;

  INSERT INTO public.tb_compensacion_penalidad_tipo (
    id_plan_version,
    codigo,
    nombre,
    descripcion,
    id_cargo,
    id_concepto_descuento,
    id_concepto_bono_reportante,
    monto_referencia,
    monto_bono_reportante,
    requiere_respuesta,
    configuracion,
    id_estado,
    id_usuario
  ) VALUES (
    p_id_plan_version,
    UPPER(TRIM(p_codigo)),
    TRIM(p_nombre),
    NULLIF(TRIM(p_descripcion), ''),
    p_id_cargo,
    p_id_concepto_descuento,
    p_id_concepto_bono_reportante,
    p_monto_referencia,
    p_monto_bono_reportante,
    COALESCE(p_requiere_respuesta, true),
    COALESCE(p_configuracion, '{}'::jsonb),
    v_id_estado,
    v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (
    SELECT to_jsonb(t)
    FROM public.tb_compensacion_penalidad_tipo t
    WHERE t.id = v_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe una penalidad con ese codigo en la version';
END;
$function$
