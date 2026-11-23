CREATE OR REPLACE FUNCTION public.f_private_compensacion_reporte_contexto(p_id_periodo bigint, p_accion character varying, p_id_sucursal bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_alcance character varying;
  v_id_sucursal_alcance bigint;
  v_id_colaborador_actor bigint;
  v_id_sucursal_efectiva bigint := p_id_sucursal;
  v_id_colaborador_efectivo bigint := p_id_colaborador;
  v_id_cierre bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'REPORTES', UPPER(TRIM(COALESCE(p_accion, 'CONSULTAR')))
  );
  v_alcance := v_contexto ->> 'alcance';
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo;

  IF v_periodo.id IS NULL THEN
    RAISE EXCEPTION 'El periodo no existe';
  END IF;

  IF v_alcance = 'SEDE' THEN
    IF p_id_sucursal IS NOT NULL
       AND p_id_sucursal IS DISTINCT FROM v_id_sucursal_alcance THEN
      RAISE EXCEPTION 'No puede consultar reportes de otra sede';
    END IF;
    v_id_sucursal_efectiva := v_id_sucursal_alcance;
  ELSIF v_alcance = 'PROPIO' THEN
    IF v_id_colaborador_actor IS NULL THEN
      RAISE EXCEPTION 'El usuario no tiene colaborador vinculado';
    END IF;
    IF p_id_colaborador IS NOT NULL
       AND p_id_colaborador IS DISTINCT FROM v_id_colaborador_actor THEN
      RAISE EXCEPTION 'Solo puede consultar sus propios reportes';
    END IF;
    v_id_colaborador_efectivo := v_id_colaborador_actor;
  END IF;

  IF v_id_sucursal_efectiva IS NOT NULL
     AND NOT EXISTS (
       SELECT 1 FROM public.tb_sucursal WHERE id = v_id_sucursal_efectiva
     ) THEN
    RAISE EXCEPTION 'La sede seleccionada no existe';
  END IF;

  IF v_id_colaborador_efectivo IS NOT NULL
     AND NOT EXISTS (
       SELECT 1 FROM public.tb_compensacion_colaborador
       WHERE id = v_id_colaborador_efectivo
     ) THEN
    RAISE EXCEPTION 'El colaborador seleccionado no existe';
  END IF;

  SELECT c.id INTO v_id_cierre
  FROM public.tb_compensacion_cierre c
  WHERE c.id_periodo = p_id_periodo
    AND c.estado_cierre = 'VIGENTE';

  RETURN v_contexto || jsonb_build_object(
    'id_periodo', v_periodo.id,
    'periodo', v_periodo.periodo,
    'fecha_inicio', v_periodo.fecha_inicio,
    'fecha_fin', v_periodo.fecha_fin,
    'zona_horaria', v_periodo.zona_horaria,
    'estado_periodo', v_periodo.estado_periodo,
    'id_sucursal_efectiva', v_id_sucursal_efectiva,
    'id_colaborador_efectivo', v_id_colaborador_efectivo,
    'id_cierre_vigente', v_id_cierre,
    'fuente_reporte', CASE WHEN v_id_cierre IS NULL THEN 'VIGENTE' ELSE 'CIERRE' END
  );
END;
$function$
