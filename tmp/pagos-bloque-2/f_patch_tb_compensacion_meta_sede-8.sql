CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_meta_sede(p_id bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_codigo_indicador character varying DEFAULT NULL::character varying, p_periodo date DEFAULT NULL::date, p_valor_meta numeric DEFAULT NULL::numeric, p_unidad character varying DEFAULT NULL::character varying, p_configuracion jsonb DEFAULT NULL::jsonb, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_actual public.tb_compensacion_meta_sede%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT m.* INTO v_actual
  FROM public.tb_compensacion_meta_sede m
  JOIN public.tb_compensacion_plan_version pv ON pv.id = m.id_plan_version
  WHERE m.id = p_id
    AND pv.estado_version = 'BORRADOR'
  FOR UPDATE OF m;

  IF v_actual.id IS NULL THEN
    RAISE EXCEPTION 'La meta no existe o su version ya no es editable';
  END IF;

  IF p_id_sucursal IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.tb_sucursal WHERE id = p_id_sucursal) THEN
    RAISE EXCEPTION 'La sucursal seleccionada no existe';
  END IF;

  IF p_codigo_indicador IS NOT NULL
     AND NULLIF(TRIM(p_codigo_indicador), '') IS NULL THEN
    RAISE EXCEPTION 'El codigo del indicador no puede estar vacio';
  END IF;

  IF p_periodo IS NOT NULL
     AND p_periodo <> date_trunc('month', p_periodo)::date THEN
    RAISE EXCEPTION 'El periodo debe ser el primer dia del mes';
  END IF;

  IF p_valor_meta IS NOT NULL AND p_valor_meta < 0 THEN
    RAISE EXCEPTION 'El valor de la meta debe ser mayor o igual a cero';
  END IF;

  -- Protege tanto el mes original como el destino si se mueve la meta.
  PERFORM 1 FROM public.tb_compensacion_periodo
  WHERE periodo IN (v_actual.periodo,COALESCE(p_periodo,v_actual.periodo))
  ORDER BY periodo FOR UPDATE;
  IF EXISTS (SELECT 1 FROM public.tb_compensacion_periodo
    WHERE periodo IN (v_actual.periodo,COALESCE(p_periodo,v_actual.periodo))
      AND estado_periodo IN ('APROBADO','CERRADO')) THEN
    RAISE EXCEPTION 'No se pueden cambiar metas de un mes aprobado o cerrado';
  END IF;

  UPDATE public.tb_compensacion_meta_sede
  SET id_sucursal = COALESCE(p_id_sucursal, id_sucursal),
      codigo_indicador = CASE
        WHEN p_codigo_indicador IS NULL THEN codigo_indicador
        ELSE UPPER(TRIM(p_codigo_indicador))
      END,
      periodo = COALESCE(p_periodo, periodo),
      valor_meta = COALESCE(p_valor_meta, valor_meta),
      unidad = CASE
        WHEN p_unidad IS NULL THEN unidad
        ELSE UPPER(TRIM(p_unidad))
      END,
      configuracion = COALESCE(p_configuracion, configuracion),
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT to_jsonb(m)
    FROM public.tb_compensacion_meta_sede m
    WHERE m.id = p_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe esa meta para la version, sede, indicador y periodo';
END;
$function$
