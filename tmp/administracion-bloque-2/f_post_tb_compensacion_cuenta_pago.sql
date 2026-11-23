CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_cuenta_pago(p_id_colaborador bigint, p_id_banco bigint, p_tipo_cuenta character varying, p_numero_cuenta character varying, p_titular character varying, p_fecha_inicio date, p_numero_cci character varying DEFAULT NULL::character varying, p_moneda character varying DEFAULT 'PEN'::character varying, p_es_principal boolean DEFAULT false, p_id_estado bigint DEFAULT NULL::bigint)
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
  v_contexto := public.f_private_compensacion_validar_colaborador(
    p_id_colaborador,
    'EDITAR',
    CURRENT_DATE
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_contexto ->> 'alcance' = 'PROPIO' THEN
    RAISE EXCEPTION 'La cuenta de pago debe ser registrada por un usuario autorizado';
  END IF;

  IF NULLIF(TRIM(p_numero_cuenta), '') IS NULL
     OR NULLIF(TRIM(p_tipo_cuenta), '') IS NULL
     OR NULLIF(TRIM(p_titular), '') IS NULL
     OR p_fecha_inicio IS NULL THEN
    RAISE EXCEPTION 'Numero de cuenta, titular y fecha de inicio son obligatorios';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.tb_banco WHERE id = p_id_banco) THEN
    RAISE EXCEPTION 'El banco seleccionado no existe';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (
      SELECT e.id
      FROM public.tb_estado e
      WHERE UPPER(e.nombre) = 'ACTIVO'
      ORDER BY e.id
      LIMIT 1
    )
  )
  INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar la cuenta';
  END IF;

  IF COALESCE(p_es_principal, false) THEN
    UPDATE public.tb_compensacion_cuenta_pago
    SET fecha_fin = CASE
          WHEN fecha_inicio < p_fecha_inicio THEN p_fecha_inicio - 1
          ELSE fecha_fin
        END,
        es_principal = CASE
          WHEN fecha_inicio < p_fecha_inicio THEN true
          ELSE false
        END,
        id_usuario = v_id_actor,
        fecha_actualizacion = now()
    WHERE id_colaborador = p_id_colaborador
      AND es_principal
      AND fecha_fin IS NULL;
  END IF;

  INSERT INTO public.tb_compensacion_cuenta_pago (
    id_colaborador,
    id_banco,
    tipo_cuenta,
    moneda,
    numero_cuenta,
    numero_cci,
    titular,
    es_principal,
    fecha_inicio,
    id_estado,
    id_usuario
  ) VALUES (
    p_id_colaborador,
    p_id_banco,
    UPPER(TRIM(p_tipo_cuenta)),
    UPPER(TRIM(COALESCE(p_moneda, 'PEN'))),
    TRIM(p_numero_cuenta),
    NULLIF(TRIM(p_numero_cci), ''),
    TRIM(p_titular),
    COALESCE(p_es_principal, false),
    p_fecha_inicio,
    v_id_estado,
    v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN jsonb_build_object(
    'id', v_id,
    'id_colaborador', p_id_colaborador,
    'es_principal', COALESCE(p_es_principal, false),
    'mensaje', 'Cuenta de pago registrada correctamente'
  );
END;
$function$
