CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_liquidacion_calcular(p_id_periodo bigint, p_id_colaborador bigint, p_observacion text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_colaborador public.tb_compensacion_colaborador%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_simulacion jsonb;
  v_actual public.tb_compensacion_liquidacion%ROWTYPE;
  v_numero integer;
  v_id_liquidacion bigint;
  v_id_tramo bigint;
  v_tramo jsonb;
  v_linea jsonb;
  v_total_pagar numeric(14, 2);
BEGIN
  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo
  FOR UPDATE;

  IF v_periodo.id IS NULL THEN
    RAISE EXCEPTION 'El periodo no existe';
  END IF;

  IF v_periodo.estado_periodo NOT IN ('ABIERTO', 'REABIERTO', 'OBSERVADO', 'EN_CALCULO') THEN
    RAISE EXCEPTION 'El periodo no admite calculos en su estado actual';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    p_id_colaborador, 'REGISTRAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_colaborador
  FROM public.tb_compensacion_colaborador
  WHERE id = p_id_colaborador
  FOR UPDATE;

  SELECT * INTO v_actual
  FROM public.tb_compensacion_liquidacion
  WHERE id_periodo = p_id_periodo
    AND id_colaborador = p_id_colaborador
    AND estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA')
  FOR UPDATE;

  IF v_actual.id IS NOT NULL
     AND v_actual.estado_liquidacion NOT IN ('BORRADOR', 'CALCULADA', 'OBSERVADA') THEN
    RAISE EXCEPTION 'La liquidacion vigente ya fue aprobada o tiene pagos';
  END IF;

  v_simulacion := public.f_private_compensacion_liquidacion_simular(
    p_id_periodo, p_id_colaborador
  );

  IF NOT COALESCE((v_simulacion ->> 'puede_calcular')::boolean, false) THEN
    RAISE EXCEPTION 'La preliquidacion tiene bloqueos: %', v_simulacion -> 'bloqueos';
  END IF;

  v_total_pagar := (v_simulacion ->> 'total_pagar')::numeric;
  IF v_total_pagar < 0 THEN
    RAISE EXCEPTION 'Los descuentos superan los ingresos de la preliquidacion';
  END IF;

  IF v_actual.id IS NOT NULL THEN
    UPDATE public.tb_compensacion_liquidacion
    SET estado_liquidacion = 'REEMPLAZADA',
        id_usuario_actualiza = v_id_actor,
        fecha_actualizacion = now()
    WHERE id = v_actual.id;
  END IF;

  SELECT COALESCE(MAX(numero_calculo), 0) + 1 INTO v_numero
  FROM public.tb_compensacion_liquidacion
  WHERE id_periodo = p_id_periodo
    AND id_colaborador = p_id_colaborador;

  INSERT INTO public.tb_compensacion_liquidacion (
    id_periodo, id_colaborador, numero_calculo, estado_liquidacion,
    colaborador_snapshot, total_sueldo, total_bonos, total_comisiones,
    total_descuentos, total_pagar, total_pagado, observacion,
    fecha_calculo, id_usuario_calcula, id_usuario_actualiza
  ) VALUES (
    p_id_periodo, p_id_colaborador, v_numero, 'CALCULADA',
    v_simulacion -> 'colaborador',
    (v_simulacion ->> 'total_sueldo')::numeric,
    (v_simulacion ->> 'total_bonos')::numeric,
    (v_simulacion ->> 'total_comisiones')::numeric,
    (v_simulacion ->> 'total_descuentos')::numeric,
    v_total_pagar, 0, NULLIF(TRIM(p_observacion), ''),
    now(), v_id_actor, v_id_actor
  ) RETURNING id INTO v_id_liquidacion;

  FOR v_tramo IN SELECT value FROM jsonb_array_elements(v_simulacion -> 'tramos')
  LOOP
    INSERT INTO public.tb_compensacion_liquidacion_tramo (
      id_liquidacion, id_asignacion, id_plan_version,
      fecha_inicio, fecha_fin, dias_calendario, dias_pagables,
      asignacion_snapshot, total_sueldo, total_bonos,
      total_comisiones, total_descuentos, total_pagar
    ) VALUES (
      v_id_liquidacion,
      (v_tramo ->> 'id_asignacion')::bigint,
      (v_tramo ->> 'id_plan_version')::bigint,
      (v_tramo ->> 'fecha_inicio')::date,
      (v_tramo ->> 'fecha_fin')::date,
      (v_tramo ->> 'dias_calendario')::integer,
      (v_tramo ->> 'dias_pagables')::numeric,
      v_tramo -> 'asignacion_snapshot', 0, 0, 0, 0, 0
    ) RETURNING id INTO v_id_tramo;
  END LOOP;

  FOR v_linea IN SELECT value FROM jsonb_array_elements(v_simulacion -> 'detalles')
  LOOP
    v_id_tramo := NULL;
    IF NULLIF(v_linea ->> 'id_asignacion', '') IS NOT NULL THEN
      SELECT id INTO v_id_tramo
      FROM public.tb_compensacion_liquidacion_tramo
      WHERE id_liquidacion = v_id_liquidacion
        AND id_asignacion = (v_linea ->> 'id_asignacion')::bigint
        AND id_plan_version = (v_linea ->> 'id_plan_version')::bigint
        AND fecha_inicio = (v_linea ->> 'fecha_inicio_tramo')::date
        AND fecha_fin = (v_linea ->> 'fecha_fin_tramo')::date;

      IF v_id_tramo IS NULL THEN
        RAISE EXCEPTION
          'No se encontro el tramo correspondiente a la linea %',
          v_linea ->> 'clave_origen';
      END IF;
    END IF;

    INSERT INTO public.tb_compensacion_liquidacion_detalle (
      id_liquidacion, id_tramo, id_concepto, id_regla,
      tipo_origen, clave_origen, id_evento, id_jornada,
      id_operacion, id_excepcion, concepto_codigo_snapshot,
      concepto_nombre_snapshot, categoria_snapshot, naturaleza_snapshot,
      regla_snapshot, formula_snapshot, base_calculo, cantidad,
      tarifa, importe, datos_origen_snapshot
    ) VALUES (
      v_id_liquidacion, v_id_tramo,
      (v_linea ->> 'id_concepto')::bigint,
      NULLIF(v_linea ->> 'id_regla', '')::bigint,
      v_linea ->> 'tipo_origen', v_linea ->> 'clave_origen',
      NULLIF(v_linea ->> 'id_evento', '')::bigint,
      NULLIF(v_linea ->> 'id_jornada', '')::bigint,
      NULLIF(v_linea ->> 'id_operacion', '')::bigint,
      NULLIF(v_linea ->> 'id_excepcion', '')::bigint,
      v_linea ->> 'concepto_codigo', v_linea ->> 'concepto_nombre',
      v_linea ->> 'categoria', v_linea ->> 'naturaleza',
      COALESCE(v_linea -> 'regla_snapshot', '{}'::jsonb),
      v_linea ->> 'formula_snapshot',
      COALESCE((v_linea ->> 'base_calculo')::numeric, 0),
      COALESCE((v_linea ->> 'cantidad')::numeric, 1),
      COALESCE((v_linea ->> 'tarifa')::numeric, 0),
      (v_linea ->> 'importe')::numeric,
      COALESCE(v_linea -> 'datos_origen', '{}'::jsonb)
    );
  END LOOP;

  UPDATE public.tb_compensacion_liquidacion_tramo t
  SET total_sueldo = x.total_sueldo,
      total_bonos = x.total_bonos,
      total_comisiones = x.total_comisiones,
      total_descuentos = x.total_descuentos,
      total_pagar = x.total_sueldo + x.total_bonos + x.total_comisiones - x.total_descuentos
  FROM (
    SELECT
      d.id_tramo,
      COALESCE(SUM(d.importe) FILTER (
        WHERE d.categoria_snapshot = 'SUELDO' AND d.naturaleza_snapshot = 'INGRESO'
      ), 0) AS total_sueldo,
      COALESCE(SUM(d.importe) FILTER (
        WHERE d.categoria_snapshot = 'BONO' AND d.naturaleza_snapshot = 'INGRESO'
      ), 0) AS total_bonos,
      COALESCE(SUM(d.importe) FILTER (
        WHERE d.categoria_snapshot = 'COMISION' AND d.naturaleza_snapshot = 'INGRESO'
      ), 0) AS total_comisiones,
      COALESCE(SUM(d.importe) FILTER (
        WHERE d.naturaleza_snapshot = 'DESCUENTO'
      ), 0) AS total_descuentos
    FROM public.tb_compensacion_liquidacion_detalle d
    WHERE d.id_liquidacion = v_id_liquidacion
      AND d.id_tramo IS NOT NULL
    GROUP BY d.id_tramo
  ) x
  WHERE t.id = x.id_tramo;

  RETURN jsonb_build_object(
    'id', v_id_liquidacion,
    'numero_calculo', v_numero,
    'estado_liquidacion', 'CALCULADA',
    'total_sueldo', v_simulacion -> 'total_sueldo',
    'total_bonos', v_simulacion -> 'total_bonos',
    'total_comisiones', v_simulacion -> 'total_comisiones',
    'total_descuentos', v_simulacion -> 'total_descuentos',
    'total_pagar', v_simulacion -> 'total_pagar',
    'mensaje', 'Preliquidacion calculada y versionada'
  );
END;
$function$
