CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_cuenta_pago(p_id bigint, p_id_banco bigint DEFAULT NULL::bigint, p_tipo_cuenta character varying DEFAULT NULL::character varying, p_numero_cuenta character varying DEFAULT NULL::character varying, p_numero_cci character varying DEFAULT NULL::character varying, p_titular character varying DEFAULT NULL::character varying, p_moneda character varying DEFAULT NULL::character varying, p_es_principal boolean DEFAULT NULL::boolean, p_fecha_inicio date DEFAULT NULL::date, p_fecha_fin date DEFAULT NULL::date, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_actual public.tb_compensacion_cuenta_pago%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_fecha_inicio_final date;
BEGIN
  SELECT *
  INTO v_actual
  FROM public.tb_compensacion_cuenta_pago
  WHERE id = p_id
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RAISE EXCEPTION 'La cuenta de pago no existe';
  END IF;

  v_contexto := public.f_private_compensacion_validar_colaborador(
    v_actual.id_colaborador,
    'EDITAR',
    CURRENT_DATE
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_contexto ->> 'alcance' = 'PROPIO' THEN
    RAISE EXCEPTION 'La cuenta de pago debe ser actualizada por un usuario autorizado';
  END IF;

  v_fecha_inicio_final := COALESCE(p_fecha_inicio, v_actual.fecha_inicio);

  IF p_fecha_fin IS NOT NULL AND p_fecha_fin < v_fecha_inicio_final THEN
    RAISE EXCEPTION 'La fecha fin no puede ser anterior a la fecha de inicio';
  END IF;

  IF p_id_banco IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.tb_banco WHERE id = p_id_banco) THEN
    RAISE EXCEPTION 'El banco seleccionado no existe';
  END IF;

  IF COALESCE(p_es_principal, false) AND p_fecha_fin IS NULL THEN
    UPDATE public.tb_compensacion_cuenta_pago
    SET fecha_fin = CASE
          WHEN fecha_inicio < v_fecha_inicio_final
            THEN v_fecha_inicio_final - 1
          ELSE fecha_fin
        END,
        es_principal = CASE
          WHEN fecha_inicio < v_fecha_inicio_final THEN true
          ELSE false
        END,
        id_usuario = v_id_actor,
        fecha_actualizacion = now()
    WHERE id_colaborador = v_actual.id_colaborador
      AND id <> p_id
      AND es_principal
      AND fecha_fin IS NULL;
  END IF;

  UPDATE public.tb_compensacion_cuenta_pago
  SET id_banco = COALESCE(p_id_banco, id_banco),
      tipo_cuenta = CASE
        WHEN p_tipo_cuenta IS NULL THEN tipo_cuenta
        ELSE UPPER(TRIM(p_tipo_cuenta))
      END,
      moneda = CASE
        WHEN p_moneda IS NULL THEN moneda
        ELSE UPPER(TRIM(p_moneda))
      END,
      numero_cuenta = CASE
        WHEN p_numero_cuenta IS NULL THEN numero_cuenta
        ELSE TRIM(p_numero_cuenta)
      END,
      numero_cci = CASE
        WHEN p_numero_cci IS NULL THEN numero_cci
        ELSE NULLIF(TRIM(p_numero_cci), '')
      END,
      titular = CASE
        WHEN p_titular IS NULL THEN titular
        ELSE TRIM(p_titular)
      END,
      es_principal = CASE
        WHEN p_fecha_fin IS NOT NULL THEN false
        ELSE COALESCE(p_es_principal, es_principal)
      END,
      fecha_inicio = v_fecha_inicio_final,
      fecha_fin = COALESCE(p_fecha_fin, fecha_fin),
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN jsonb_build_object(
    'id', p_id,
    'id_colaborador', v_actual.id_colaborador,
    'mensaje', 'Cuenta de pago actualizada correctamente'
  );
END;
$function$
