CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_ajuste(p_id_periodo_destino bigint, p_id_colaborador bigint, p_id_concepto bigint, p_naturaleza character varying, p_monto numeric, p_motivo text, p_id_detalle_origen bigint DEFAULT NULL::bigint, p_evidencia jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_naturaleza character varying(20) := UPPER(TRIM(COALESCE(p_naturaleza, '')));
  v_monto numeric(14, 2) := ROUND(COALESCE(p_monto, 0), 2);
  v_motivo text := NULLIF(TRIM(p_motivo), '');
  v_id_ajuste bigint;
BEGIN
  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo_destino
  FOR UPDATE;

  IF v_periodo.id IS NULL THEN
    RAISE EXCEPTION 'El periodo destino no existe';
  END IF;

  IF v_periodo.estado_periodo NOT IN (
    'ABIERTO', 'EN_CALCULO', 'EN_REVISION', 'OBSERVADO', 'REABIERTO'
  ) THEN
    RAISE EXCEPTION 'El periodo destino no admite ajustes';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    p_id_colaborador, 'REGISTRAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_naturaleza NOT IN ('INGRESO', 'DESCUENTO') THEN
    RAISE EXCEPTION 'La naturaleza debe ser INGRESO o DESCUENTO';
  END IF;

  IF v_monto <= 0 THEN
    RAISE EXCEPTION 'El monto del ajuste debe ser mayor que cero';
  END IF;

  IF v_motivo IS NULL THEN
    RAISE EXCEPTION 'El motivo del ajuste es obligatorio';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_concepto WHERE id = p_id_concepto
  ) THEN
    RAISE EXCEPTION 'El concepto no existe';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) NOT IN ('array', 'object') THEN
    RAISE EXCEPTION 'La evidencia debe ser un arreglo u objeto JSON';
  END IF;

  IF p_id_detalle_origen IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_liquidacion_detalle d
    JOIN public.tb_compensacion_liquidacion l ON l.id = d.id_liquidacion
    JOIN public.tb_compensacion_cierre_liquidacion cl ON cl.id_liquidacion = l.id
    JOIN public.tb_compensacion_cierre ci ON ci.id = cl.id_cierre
    JOIN public.tb_compensacion_periodo po ON po.id = ci.id_periodo
    WHERE d.id = p_id_detalle_origen
      AND l.id_colaborador = p_id_colaborador
      AND d.id_concepto = p_id_concepto
      AND ci.estado_cierre = 'VIGENTE'
      AND po.periodo < v_periodo.periodo
  ) THEN
    RAISE EXCEPTION 'El detalle origen no pertenece a un cierre vigente anterior';
  END IF;

  IF p_id_detalle_origen IS NOT NULL THEN
    PERFORM pg_advisory_xact_lock(hashtextextended(
      'compensacion_ajuste:' || p_id_detalle_origen || ':' || v_naturaleza,
      0
    ));

    IF EXISTS (
      SELECT 1
      FROM public.tb_compensacion_ajuste a
      WHERE a.id_detalle_origen = p_id_detalle_origen
        AND a.naturaleza = v_naturaleza
        AND a.estado_ajuste IN ('PENDIENTE', 'APROBADO', 'APLICADO')
    ) THEN
      RAISE EXCEPTION 'El detalle origen ya tiene un ajuste vigente de la misma naturaleza';
    END IF;
  END IF;

  INSERT INTO public.tb_compensacion_ajuste (
    id_periodo_destino, id_colaborador, id_concepto, id_detalle_origen,
    naturaleza, monto, motivo, evidencia, estado_ajuste,
    id_usuario_solicita
  ) VALUES (
    p_id_periodo_destino, p_id_colaborador, p_id_concepto,
    p_id_detalle_origen, v_naturaleza, v_monto, v_motivo,
    p_evidencia, 'PENDIENTE', v_id_actor
  ) RETURNING id INTO v_id_ajuste;

  RETURN jsonb_build_object(
    'id', v_id_ajuste,
    'estado_ajuste', 'PENDIENTE',
    'monto', v_monto,
    'mensaje', 'Ajuste registrado para revision'
  );
END;
$function$
