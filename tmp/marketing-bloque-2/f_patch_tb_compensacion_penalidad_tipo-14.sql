CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_penalidad_tipo(p_id bigint, p_codigo character varying DEFAULT NULL::character varying, p_nombre character varying DEFAULT NULL::character varying, p_descripcion text DEFAULT NULL::text, p_id_cargo bigint DEFAULT NULL::bigint, p_limpiar_cargo boolean DEFAULT false, p_id_concepto_descuento bigint DEFAULT NULL::bigint, p_id_concepto_bono_reportante bigint DEFAULT NULL::bigint, p_limpiar_bono_reportante boolean DEFAULT false, p_monto_referencia numeric DEFAULT NULL::numeric, p_monto_bono_reportante numeric DEFAULT NULL::numeric, p_requiere_respuesta boolean DEFAULT NULL::boolean, p_configuracion jsonb DEFAULT NULL::jsonb, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_actual public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_id_concepto_bono bigint;
  v_monto_bono numeric;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT t.* INTO v_actual
  FROM public.tb_compensacion_penalidad_tipo t
  JOIN public.tb_compensacion_plan_version pv ON pv.id = t.id_plan_version
  WHERE t.id = p_id
    AND pv.estado_version = 'BORRADOR'
  FOR UPDATE OF t;

  IF v_actual.id IS NULL THEN
    RAISE EXCEPTION 'La penalidad no existe o su version ya no es editable';
  END IF;

  IF p_codigo IS NOT NULL AND NULLIF(TRIM(p_codigo), '') IS NULL THEN
    RAISE EXCEPTION 'El codigo no puede estar vacio';
  END IF;

  IF p_nombre IS NOT NULL AND NULLIF(TRIM(p_nombre), '') IS NULL THEN
    RAISE EXCEPTION 'El nombre no puede estar vacio';
  END IF;

  IF p_id_cargo IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.tb_compensacion_cargo WHERE id = p_id_cargo) THEN
    RAISE EXCEPTION 'El cargo seleccionado no existe';
  END IF;

  IF p_id_concepto_descuento IS NOT NULL AND NOT EXISTS (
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

  IF p_monto_referencia IS NOT NULL AND p_monto_referencia < 0 THEN
    RAISE EXCEPTION 'El monto de referencia debe ser mayor o igual a cero';
  END IF;

  IF p_monto_bono_reportante IS NOT NULL AND p_monto_bono_reportante < 0 THEN
    RAISE EXCEPTION 'El bono del reportante no puede ser negativo';
  END IF;

  v_id_concepto_bono := CASE
    WHEN COALESCE(p_limpiar_bono_reportante, false) THEN NULL
    ELSE COALESCE(
      p_id_concepto_bono_reportante,
      v_actual.id_concepto_bono_reportante
    )
  END;
  v_monto_bono := CASE
    WHEN COALESCE(p_limpiar_bono_reportante, false) THEN NULL
    ELSE COALESCE(p_monto_bono_reportante, v_actual.monto_bono_reportante)
  END;

  IF (v_monto_bono IS NULL) <> (v_id_concepto_bono IS NULL) THEN
    RAISE EXCEPTION 'El concepto y el monto del bono del reportante deben informarse juntos';
  END IF;

  UPDATE public.tb_compensacion_penalidad_tipo
  SET codigo = CASE
        WHEN p_codigo IS NULL THEN codigo
        ELSE UPPER(TRIM(p_codigo))
      END,
      nombre = CASE WHEN p_nombre IS NULL THEN nombre ELSE TRIM(p_nombre) END,
      descripcion = CASE
        WHEN p_descripcion IS NULL THEN descripcion
        ELSE NULLIF(TRIM(p_descripcion), '')
      END,
      id_cargo = CASE
        WHEN COALESCE(p_limpiar_cargo, false) THEN NULL
        ELSE COALESCE(p_id_cargo, id_cargo)
      END,
      id_concepto_descuento = COALESCE(
        p_id_concepto_descuento,
        id_concepto_descuento
      ),
      id_concepto_bono_reportante = v_id_concepto_bono,
      monto_referencia = COALESCE(p_monto_referencia, monto_referencia),
      monto_bono_reportante = v_monto_bono,
      requiere_respuesta = COALESCE(p_requiere_respuesta, requiere_respuesta),
      configuracion = COALESCE(p_configuracion, configuracion),
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT to_jsonb(t)
    FROM public.tb_compensacion_penalidad_tipo t
    WHERE t.id = p_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe una penalidad con ese codigo en la version';
END;
$function$
