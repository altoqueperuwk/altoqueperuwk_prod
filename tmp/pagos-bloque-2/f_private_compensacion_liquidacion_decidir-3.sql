CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_decidir(p_id_liquidacion bigint, p_decision character varying, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_decision character varying(20) := UPPER(TRIM(COALESCE(p_decision, '')));
  v_comentario text := NULLIF(TRIM(p_comentario), '');
  v_estado_liquidacion character varying(20);
  v_estado_periodo character varying(20);
  v_id_aprobacion bigint;
  v_simulacion jsonb;
  v_firma_persistida jsonb;
  v_firma_simulada jsonb;
BEGIN
  IF v_decision NOT IN ('APROBADO', 'RECHAZADO', 'OBSERVADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO, RECHAZADO u OBSERVADO';
  END IF;

  IF v_decision <> 'APROBADO' AND v_comentario IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el motivo de la decision';
  END IF;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion;

  IF v_liquidacion.id IS NULL THEN
    RAISE EXCEPTION 'La liquidacion no existe';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_liquidacion.id_periodo
  FOR UPDATE;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion
  FOR UPDATE;

  IF v_periodo.estado_periodo NOT IN (
    'ABIERTO', 'EN_CALCULO', 'EN_REVISION', 'OBSERVADO', 'REABIERTO'
  ) THEN
    RAISE EXCEPTION 'El periodo no admite decisiones sobre liquidaciones';
  END IF;

  IF v_liquidacion.estado_liquidacion <> 'CALCULADA' THEN
    RAISE EXCEPTION 'Solo una liquidacion calculada puede ser revisada';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_liquidacion.id_colaborador,
    CASE WHEN v_decision = 'APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,
    v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_liquidacion.id_usuario_calcula = v_id_actor THEN
    RAISE EXCEPTION 'Quien calculo la liquidacion no puede decidirla';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_aprobacion a
    WHERE a.id_liquidacion = p_id_liquidacion
  ) THEN
    RAISE EXCEPTION 'La liquidacion ya tiene una decision registrada';
  END IF;

  IF v_decision = 'APROBADO' THEN
    v_simulacion := public.f_private_compensacion_liquidacion_simular(
      v_liquidacion.id_periodo,
      v_liquidacion.id_colaborador
    );

    IF NOT COALESCE((v_simulacion ->> 'puede_calcular')::boolean, false) THEN
      RAISE EXCEPTION
        'La liquidacion no puede aprobarse porque existen bloqueos actuales: %',
        v_simulacion -> 'bloqueos';
    END IF;

    SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'clave_origen', d.clave_origen,
      'id_concepto', d.id_concepto,
      'id_regla', d.id_regla,
      'tipo_origen', d.tipo_origen,
      'categoria', d.categoria_snapshot,
      'naturaleza', d.naturaleza_snapshot,
      'base_calculo', d.base_calculo,
      'cantidad', d.cantidad,
      'tarifa', d.tarifa,
      'importe', d.importe
    ) ORDER BY d.clave_origen), '[]'::jsonb)
    INTO v_firma_persistida
    FROM public.tb_compensacion_liquidacion_detalle d
    WHERE d.id_liquidacion = v_liquidacion.id;

    SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'clave_origen', x.linea ->> 'clave_origen',
      'id_concepto', (x.linea ->> 'id_concepto')::bigint,
      'id_regla', NULLIF(x.linea ->> 'id_regla', '')::bigint,
      'tipo_origen', x.linea ->> 'tipo_origen',
      'categoria', x.linea ->> 'categoria',
      'naturaleza', x.linea ->> 'naturaleza',
      -- Comparar con la misma precisión que persiste liquidacion_detalle.
      -- Una tarifa prorrateada (1200 / 28) no debe invalidar un cálculo intacto.
      'base_calculo', COALESCE((x.linea ->> 'base_calculo')::numeric, 0)::numeric(16, 4),
      'cantidad', COALESCE((x.linea ->> 'cantidad')::numeric, 1)::numeric(16, 4),
      'tarifa', COALESCE((x.linea ->> 'tarifa')::numeric, 0)::numeric(16, 6),
      'importe', (x.linea ->> 'importe')::numeric(14, 2)
    ) ORDER BY x.linea ->> 'clave_origen'), '[]'::jsonb)
    INTO v_firma_simulada
    FROM jsonb_array_elements(v_simulacion -> 'detalles') AS x(linea);

    IF v_firma_persistida IS DISTINCT FROM v_firma_simulada THEN
      RAISE EXCEPTION
        'El calculo quedo desactualizado; debe recalcularse antes de aprobar';
    END IF;
  END IF;

  v_estado_liquidacion := CASE v_decision
    WHEN 'APROBADO' THEN 'APROBADA'
    WHEN 'OBSERVADO' THEN 'OBSERVADA'
    WHEN 'RECHAZADO' THEN 'ANULADA'
  END;
  v_estado_periodo := CASE
    WHEN v_decision = 'APROBADO' THEN 'EN_REVISION'
    ELSE 'OBSERVADO'
  END;

  INSERT INTO public.tb_compensacion_aprobacion (
    alcance, id_liquidacion, numero_paso, etapa, decision, comentario,
    id_usuario_aprueba, datos_decision
  ) VALUES (
    'LIQUIDACION', p_id_liquidacion, 1, 'REVISION_LIQUIDACION',
    v_decision, v_comentario, v_id_actor,
    jsonb_build_object(
      'numero_calculo', v_liquidacion.numero_calculo,
      'total_sueldo', v_liquidacion.total_sueldo,
      'total_bonos', v_liquidacion.total_bonos,
      'total_comisiones', v_liquidacion.total_comisiones,
      'total_descuentos', v_liquidacion.total_descuentos,
      'total_pagar', v_liquidacion.total_pagar,
      'estado_anterior', v_liquidacion.estado_liquidacion
    )
  ) RETURNING id INTO v_id_aprobacion;

  UPDATE public.tb_compensacion_liquidacion
  SET estado_liquidacion = v_estado_liquidacion,
      observacion = COALESCE(v_comentario, observacion),
      fecha_aprobacion = CASE
        WHEN v_decision = 'APROBADO' THEN now()
        ELSE fecha_aprobacion
      END,
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id_liquidacion;

  UPDATE public.tb_compensacion_periodo
  SET estado_periodo = v_estado_periodo,
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = v_periodo.id;

  RETURN jsonb_build_object(
    'id_liquidacion', p_id_liquidacion,
    'id_aprobacion', v_id_aprobacion,
    'decision', v_decision,
    'estado_liquidacion', v_estado_liquidacion,
    'estado_periodo', v_estado_periodo,
    'mensaje', CASE v_decision
      WHEN 'APROBADO' THEN 'Liquidacion aprobada y congelada para pago'
      WHEN 'OBSERVADO' THEN 'Liquidacion observada para recalculo'
      ELSE 'Liquidacion rechazada y anulada'
    END
  );
END;
$function$
