CREATE OR REPLACE FUNCTION public.f_private_compensacion_cierre_prevalidar(p_id_periodo bigint, p_exigir_pago_total boolean DEFAULT true, p_accion character varying DEFAULT 'CONSULTAR'::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_bloqueos jsonb := '[]'::jsonb;
  v_advertencias jsonb := '[]'::jsonb;
  v_cantidad bigint;
  v_totales jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CIERRES',
    UPPER(TRIM(COALESCE(p_accion, 'CONSULTAR')))
  );

  IF (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'La prevalidacion del cierre requiere alcance GLOBAL';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo;

  IF v_periodo.id IS NULL THEN
    RAISE EXCEPTION 'El periodo no existe';
  END IF;

  IF v_periodo.estado_periodo NOT IN ('EN_REVISION', 'APROBADO', 'REABIERTO') THEN
    v_bloqueos := v_bloqueos || jsonb_build_array(jsonb_build_object(
      'codigo', 'ESTADO_PERIODO_INVALIDO',
      'mensaje', 'El periodo debe estar EN_REVISION, APROBADO o REABIERTO',
      'estado_actual', v_periodo.estado_periodo
    ));
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_cierre c
    WHERE c.id_periodo = p_id_periodo AND c.estado_cierre = 'VIGENTE'
  ) THEN
    v_bloqueos := v_bloqueos || jsonb_build_array(jsonb_build_object(
      'codigo', 'CIERRE_VIGENTE',
      'mensaje', 'El periodo ya tiene un cierre vigente'
    ));
  END IF;

  SELECT COUNT(*) INTO v_cantidad
  FROM public.tb_compensacion_liquidacion l
  WHERE l.id_periodo = p_id_periodo
    AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA');

  IF v_cantidad = 0 THEN
    v_bloqueos := v_bloqueos || jsonb_build_array(jsonb_build_object(
      'codigo', 'SIN_LIQUIDACIONES',
      'mensaje', 'El periodo no tiene liquidaciones vigentes'
    ));
  END IF;

  SELECT COUNT(*) INTO v_cantidad
  FROM (
    SELECT DISTINCT a.id_colaborador
    FROM public.tb_compensacion_asignacion a
    WHERE a.fecha_inicio <= v_periodo.fecha_fin
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_periodo.fecha_inicio)
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_compensacion_liquidacion l
        WHERE l.id_periodo = p_id_periodo
          AND l.id_colaborador = a.id_colaborador
          AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA')
      )
  ) faltantes;

  IF v_cantidad > 0 THEN
    v_bloqueos := v_bloqueos || jsonb_build_array(jsonb_build_object(
      'codigo', 'COLABORADORES_SIN_LIQUIDACION',
      'mensaje', 'Existen colaboradores asignados sin liquidacion vigente',
      'cantidad', v_cantidad
    ));
  END IF;

  SELECT COUNT(*) INTO v_cantidad
  FROM public.tb_compensacion_liquidacion l
  WHERE l.id_periodo = p_id_periodo
    AND l.estado_liquidacion NOT IN (
      'APROBADA', 'PAGO_PARCIAL', 'PAGADA', 'REEMPLAZADA', 'ANULADA'
    );

  IF v_cantidad > 0 THEN
    v_bloqueos := v_bloqueos || jsonb_build_array(jsonb_build_object(
      'codigo', 'LIQUIDACIONES_SIN_APROBAR',
      'mensaje', 'Existen liquidaciones vigentes pendientes de aprobacion',
      'cantidad', v_cantidad
    ));
  END IF;

  SELECT COUNT(*) INTO v_cantidad
  FROM public.tb_asistencia_solicitud s
  JOIN public.tb_asistencia_jornada j ON j.id = s.id_jornada
  WHERE j.fecha BETWEEN v_periodo.fecha_inicio AND v_periodo.fecha_fin
    AND s.estado_solicitud = 'PENDIENTE';

  IF v_cantidad > 0 THEN
    v_bloqueos := v_bloqueos || jsonb_build_array(jsonb_build_object(
      'codigo', 'ASISTENCIA_PENDIENTE',
      'mensaje', 'Existen solicitudes de asistencia pendientes',
      'cantidad', v_cantidad
    ));
  END IF;

  SELECT COUNT(*) INTO v_cantidad
  FROM public.tb_compensacion_evento ev
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  WHERE ev.periodo_imputacion = v_periodo.periodo
    AND ev.estado_evento IN ('BORRADOR', 'PENDIENTE')
    AND (
      te.id_concepto IS NOT NULL
      OR te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    );

  IF v_cantidad > 0 THEN
    v_bloqueos := v_bloqueos || jsonb_build_array(jsonb_build_object(
      'codigo', 'EVENTOS_PENDIENTES',
      'mensaje', 'Existen eventos monetarios pendientes de decision',
      'cantidad', v_cantidad
    ));
  END IF;

  SELECT COUNT(*) INTO v_cantidad
  FROM public.tb_compensacion_evento ev
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  WHERE ev.periodo_imputacion = v_periodo.periodo
    AND ev.estado_evento = 'APROBADO'
    AND (
      (
        te.categoria NOT IN ('PENALIDAD', 'AUDITORIA_PAGO')
        AND NOT EXISTS (
          SELECT 1
          FROM public.tb_compensacion_liquidacion l
          JOIN public.tb_compensacion_liquidacion_detalle d
            ON d.id_liquidacion = l.id
          WHERE l.id_periodo = p_id_periodo
            AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL', 'PAGADA')
            AND d.id_evento = ev.id
        )
      )
      OR (
        te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
        AND COALESCE(ev.importe_aprobado, 0) > 0
        AND NOT EXISTS (
          SELECT 1
          FROM public.tb_compensacion_liquidacion l
          JOIN public.tb_compensacion_liquidacion_detalle d
            ON d.id_liquidacion = l.id
          WHERE l.id_periodo = p_id_periodo
            AND l.id_colaborador = ev.id_colaborador_responsable
            AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL', 'PAGADA')
            AND d.id_evento = ev.id
            AND d.naturaleza_snapshot = 'DESCUENTO'
        )
      )
      OR (
        te.categoria = 'AUDITORIA_PAGO'
        AND COALESCE(NULLIF(
          ev.criterios_validacion_snapshot ->> 'importe_bono_reportante',
          ''
        )::numeric, 0) > 0
        AND NOT EXISTS (
          SELECT 1
          FROM public.tb_compensacion_liquidacion l
          JOIN public.tb_compensacion_liquidacion_detalle d
            ON d.id_liquidacion = l.id
          WHERE l.id_periodo = p_id_periodo
            AND l.id_colaborador = ev.id_colaborador_beneficiario
            AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL', 'PAGADA')
            AND d.id_evento = ev.id
            AND d.naturaleza_snapshot = 'INGRESO'
        )
      )
    );

  IF v_cantidad > 0 THEN
    v_bloqueos := v_bloqueos || jsonb_build_array(jsonb_build_object(
      'codigo', 'EVENTOS_APROBADOS_NO_LIQUIDADOS',
      'mensaje', 'Existen eventos aprobados que no forman parte de una liquidacion aprobada',
      'cantidad', v_cantidad
    ));
  END IF;

  SELECT COUNT(*) INTO v_cantidad
  FROM public.tb_compensacion_ajuste a
  WHERE a.id_periodo_destino = p_id_periodo
    AND a.estado_ajuste = 'PENDIENTE';

  IF v_cantidad > 0 THEN
    v_bloqueos := v_bloqueos || jsonb_build_array(jsonb_build_object(
      'codigo', 'AJUSTES_PENDIENTES',
      'mensaje', 'Existen ajustes pendientes de decision',
      'cantidad', v_cantidad
    ));
  END IF;

  SELECT COUNT(*) INTO v_cantidad
  FROM public.tb_compensacion_ajuste a
  WHERE a.id_periodo_destino = p_id_periodo
    AND a.estado_ajuste = 'APROBADO'
    AND NOT EXISTS (
      SELECT 1
      FROM public.tb_compensacion_liquidacion l
      JOIN public.tb_compensacion_liquidacion_detalle d
        ON d.id_liquidacion = l.id
      WHERE l.id_periodo = p_id_periodo
        AND l.id_colaborador = a.id_colaborador
        AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL', 'PAGADA')
        AND d.tipo_origen = 'AJUSTE'
        AND d.clave_origen = 'AJUSTE:' || a.id
    );

  IF v_cantidad > 0 THEN
    v_bloqueos := v_bloqueos || jsonb_build_array(jsonb_build_object(
      'codigo', 'AJUSTES_APROBADOS_NO_APLICADOS',
      'mensaje', 'Existen ajustes aprobados que no forman parte de una liquidacion aprobada',
      'cantidad', v_cantidad
    ));
  END IF;

  SELECT COUNT(*) INTO v_cantidad
  FROM public.tb_compensacion_liquidacion l
  WHERE l.id_periodo = p_id_periodo
    AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL')
    AND l.total_pagado < l.total_pagar;

  IF v_cantidad > 0 THEN
    IF COALESCE(p_exigir_pago_total, true) THEN
      v_bloqueos := v_bloqueos || jsonb_build_array(jsonb_build_object(
        'codigo', 'PAGOS_PENDIENTES',
        'mensaje', 'La politica seleccionada exige pagar todas las liquidaciones',
        'cantidad', v_cantidad
      ));
    ELSE
      v_advertencias := v_advertencias || jsonb_build_array(jsonb_build_object(
        'codigo', 'CUENTAS_POR_PAGAR',
        'mensaje', 'El cierre conservara saldos pendientes como cuentas por pagar',
        'cantidad', v_cantidad
      ));
    END IF;
  END IF;

  SELECT jsonb_build_object(
    'total_colaboradores', COUNT(*),
    'total_sueldo', COALESCE(SUM(l.total_sueldo), 0),
    'total_bonos', COALESCE(SUM(l.total_bonos), 0),
    'total_comisiones', COALESCE(SUM(l.total_comisiones), 0),
    'total_descuentos', COALESCE(SUM(l.total_descuentos), 0),
    'total_pagar', COALESCE(SUM(l.total_pagar), 0),
    'total_pagado', COALESCE(SUM(l.total_pagado), 0),
    'total_pendiente', COALESCE(SUM(l.total_pagar - l.total_pagado), 0)
  ) INTO v_totales
  FROM public.tb_compensacion_liquidacion l
  WHERE l.id_periodo = p_id_periodo
    AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL', 'PAGADA');

  RETURN jsonb_build_object(
    'id_periodo', v_periodo.id,
    'periodo', v_periodo.periodo,
    'estado_periodo', v_periodo.estado_periodo,
    'politica_pago', CASE
      WHEN COALESCE(p_exigir_pago_total, true) THEN 'EXIGIR_PAGO_TOTAL'
      ELSE 'PERMITIR_CUENTAS_POR_PAGAR'
    END,
    'puede_cerrar', jsonb_array_length(v_bloqueos) = 0,
    'bloqueos', v_bloqueos,
    'advertencias', v_advertencias,
    'totales', v_totales
  );
END;
$function$
