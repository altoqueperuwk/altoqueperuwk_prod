CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_cierre_validar_integridad(p_id_cierre bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_cierre public.tb_compensacion_cierre%ROWTYPE;
  v_lineas_invalidas bigint;
  v_hash_resumen text;
  v_lineas_resumen_actual jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('CIERRES', 'CONSULTAR');

  IF (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'La validacion de integridad requiere alcance GLOBAL';
  END IF;

  SELECT * INTO v_cierre
  FROM public.tb_compensacion_cierre
  WHERE id = p_id_cierre;

  IF v_cierre.id IS NULL THEN
    RAISE EXCEPTION 'El cierre no existe';
  END IF;

  v_hash_resumen := md5(v_cierre.snapshot_resumen::text);

  SELECT COUNT(*) INTO v_lineas_invalidas
  FROM public.tb_compensacion_cierre_liquidacion cl
  WHERE cl.id_cierre = p_id_cierre
    AND cl.hash_integridad IS DISTINCT FROM md5(cl.detalle_snapshot::text);

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id_liquidacion', cl.id_liquidacion,
    'id_colaborador', cl.id_colaborador,
    'numero_calculo', l.numero_calculo,
    'hash', cl.hash_integridad
  ) ORDER BY cl.id_colaborador, cl.id_liquidacion), '[]'::jsonb)
  INTO v_lineas_resumen_actual
  FROM public.tb_compensacion_cierre_liquidacion cl
  JOIN public.tb_compensacion_liquidacion l ON l.id = cl.id_liquidacion
  WHERE cl.id_cierre = p_id_cierre;

  RETURN jsonb_build_object(
    'id_cierre', v_cierre.id,
    'hash_almacenado', v_cierre.hash_integridad,
    'hash_recalculado', v_hash_resumen,
    'resumen_integro', v_cierre.hash_integridad = v_hash_resumen,
    'lineas_invalidas', v_lineas_invalidas,
    'indice_lineas_integro',
      v_cierre.snapshot_resumen -> 'liquidaciones' = v_lineas_resumen_actual,
    'integro', v_cierre.hash_integridad = v_hash_resumen
      AND v_lineas_invalidas = 0
      AND v_cierre.snapshot_resumen -> 'liquidaciones' = v_lineas_resumen_actual
  );
END;
$function$
