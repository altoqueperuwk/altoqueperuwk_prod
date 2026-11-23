CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_meta_sede(p_id_plan_version bigint, p_id_sucursal bigint, p_codigo_indicador character varying, p_periodo date, p_valor_meta numeric, p_unidad character varying DEFAULT 'MONTO'::character varying, p_configuracion jsonb DEFAULT '{}'::jsonb, p_id_estado bigint DEFAULT NULL::bigint)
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

  IF p_periodo IS NULL OR p_periodo <> date_trunc('month', p_periodo)::date THEN
    RAISE EXCEPTION 'El periodo debe ser el primer dia del mes';
  END IF;

  IF NULLIF(TRIM(p_codigo_indicador), '') IS NULL THEN
    RAISE EXCEPTION 'El codigo del indicador es obligatorio';
  END IF;

  IF p_valor_meta IS NULL OR p_valor_meta < 0 THEN
    RAISE EXCEPTION 'El valor de la meta debe ser mayor o igual a cero';
  END IF;

  PERFORM 1 FROM public.tb_compensacion_periodo
  WHERE periodo = p_periodo FOR UPDATE;
  IF EXISTS (SELECT 1 FROM public.tb_compensacion_periodo
    WHERE periodo = p_periodo AND estado_periodo IN ('APROBADO','CERRADO')) THEN
    RAISE EXCEPTION 'No se pueden cambiar metas de un mes aprobado o cerrado';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_plan_version
    WHERE id = p_id_plan_version
      AND estado_version = 'BORRADOR'
  ) THEN
    RAISE EXCEPTION 'Las metas solo se pueden agregar a versiones en borrador';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.tb_sucursal WHERE id = p_id_sucursal) THEN
    RAISE EXCEPTION 'La sucursal seleccionada no existe';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' ORDER BY id LIMIT 1)
  ) INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar la meta';
  END IF;

  INSERT INTO public.tb_compensacion_meta_sede (
    id_plan_version,
    id_sucursal,
    codigo_indicador,
    periodo,
    valor_meta,
    unidad,
    configuracion,
    id_estado,
    id_usuario
  ) VALUES (
    p_id_plan_version,
    p_id_sucursal,
    UPPER(TRIM(p_codigo_indicador)),
    p_periodo,
    p_valor_meta,
    UPPER(TRIM(COALESCE(p_unidad, 'MONTO'))),
    COALESCE(p_configuracion, '{}'::jsonb),
    v_id_estado,
    v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (
    SELECT to_jsonb(m)
    FROM public.tb_compensacion_meta_sede m
    WHERE m.id = v_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe esa meta para la version, sede, indicador y periodo';
END;
$function$
