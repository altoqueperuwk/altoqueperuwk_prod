CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_cierre(p_id_periodo bigint, p_exigir_pago_total boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_cierre_vigente public.tb_compensacion_cierre%ROWTYPE;
  v_prevalidacion jsonb;
  v_totales jsonb;
  v_lineas_resumen jsonb;
  v_asistencia_resumen jsonb;
  v_productividad_resumen jsonb;
  v_snapshot jsonb;
  v_hash text;
  v_numero_version integer;
  v_id_cierre_anterior bigint;
  v_id_cierre bigint;
BEGIN
  v_contexto := public.f_private_compensacion_validar_periodo(
    p_id_periodo,
    'CIERRES',
    'CERRAR',
    NULL,
    true,
    true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo;

  SELECT * INTO v_cierre_vigente
  FROM public.tb_compensacion_cierre
  WHERE id_periodo = p_id_periodo
    AND estado_cierre = 'VIGENTE'
  FOR UPDATE;

  IF v_cierre_vigente.id IS NOT NULL THEN
    RETURN jsonb_build_object(
      'id_cierre', v_cierre_vigente.id,
      'numero_version', v_cierre_vigente.numero_version,
      'hash_integridad', v_cierre_vigente.hash_integridad,
      'creado', false,
      'mensaje', 'El periodo ya se encontraba cerrado'
    );
  END IF;

  PERFORM 1
  FROM public.tb_compensacion_liquidacion l
  WHERE l.id_periodo = p_id_periodo
    AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA')
  FOR UPDATE;

  PERFORM 1
  FROM public.tb_compensacion_evento ev
  WHERE ev.periodo_imputacion = v_periodo.periodo
  FOR UPDATE;

  PERFORM 1
  FROM public.tb_compensacion_ajuste a
  WHERE a.id_periodo_destino = p_id_periodo
  FOR UPDATE;

  PERFORM 1
  FROM public.tb_asistencia_solicitud s
  JOIN public.tb_asistencia_jornada j ON j.id = s.id_jornada
  WHERE j.fecha BETWEEN v_periodo.fecha_inicio AND v_periodo.fecha_fin
  FOR UPDATE OF s;

  v_prevalidacion := public.f_private_compensacion_cierre_prevalidar(
    p_id_periodo, p_exigir_pago_total, 'CERRAR'
  );

  IF NOT COALESCE((v_prevalidacion ->> 'puede_cerrar')::boolean, false) THEN
    RAISE EXCEPTION 'El periodo no puede cerrarse: %', v_prevalidacion -> 'bloqueos';
  END IF;

  v_totales := v_prevalidacion -> 'totales';

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id_liquidacion', l.id,
    'id_colaborador', l.id_colaborador,
    'numero_calculo', l.numero_calculo,
    'hash', md5(public.f_private_compensacion_liquidacion_snapshot(l.id)::text)
  ) ORDER BY l.id_colaborador, l.id), '[]'::jsonb)
  INTO v_lineas_resumen
  FROM public.tb_compensacion_liquidacion l
  WHERE l.id_periodo = p_id_periodo
    AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL', 'PAGADA');

  SELECT COALESCE(jsonb_agg(to_jsonb(x) ORDER BY x.colaborador_nombre, x.id_colaborador), '[]'::jsonb)
  INTO v_asistencia_resumen
  FROM (
    SELECT
      l.id_colaborador,
      co.nombre_completo AS colaborador_nombre,
      COUNT(j.id) FILTER (
        WHERE j.estado_dia NOT IN ('DESCANSO', 'VACACIONES', 'LICENCIA', 'PENDIENTE')
      )::integer AS dias_pagables,
      COUNT(j.id) FILTER (WHERE j.estado_dia = 'COMPLETO')::integer AS dias_completos,
      COUNT(j.id) FILTER (WHERE j.minutos_tardanza > 0)::integer AS dias_con_tardanza,
      COALESCE(SUM(j.minutos_tardanza), 0)::integer AS minutos_tardanza,
      COUNT(j.id) FILTER (WHERE j.minutos_extra > 0)::integer AS dias_con_horas_extra,
      COALESCE(SUM(j.minutos_extra), 0)::integer AS minutos_extra,
      COUNT(j.id) FILTER (
        WHERE j.estado_dia IN ('FALTA_ENTRADA', 'FALTA_SALIDA', 'AUSENTE')
      )::integer AS dias_incompletos
    FROM public.tb_compensacion_liquidacion l
    JOIN public.tb_compensacion_colaborador co ON co.id = l.id_colaborador
    LEFT JOIN public.tb_asistencia_jornada j
      ON j.id_colaborador = l.id_colaborador
     AND j.fecha BETWEEN v_periodo.fecha_inicio AND v_periodo.fecha_fin
    WHERE l.id_periodo = p_id_periodo
      AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL', 'PAGADA')
    GROUP BY l.id_colaborador, co.nombre_completo
  ) x;

  WITH colaboradores AS (
    SELECT DISTINCT
      l.id_colaborador,
      co.id_usuario,
      co.nombre_completo AS colaborador_nombre
    FROM public.tb_compensacion_liquidacion l
    JOIN public.tb_compensacion_colaborador co ON co.id = l.id_colaborador
    WHERE l.id_periodo = p_id_periodo
      AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL', 'PAGADA')
  ), metricas AS (
    SELECT
      c.id_colaborador,
      c.colaborador_nombre,
      sede.id_sucursal,
      sede.sucursal_nombre,
      COALESCE(clientes.clientes_registrados, 0)::integer AS clientes_registrados,
      COALESCE(clientes.clientes_convertidos_7_dias, 0)::integer
        AS clientes_convertidos_7_dias,
      (COALESCE(clientes.clientes_registrados, 0)
        - COALESCE(clientes.clientes_convertidos_7_dias, 0))::integer
        AS clientes_solo_registro,
      CASE
        WHEN COALESCE(clientes.clientes_registrados, 0) = 0 THEN 0
        ELSE ROUND(
          clientes.clientes_convertidos_7_dias::numeric
          / clientes.clientes_registrados * 100,
          2
        )
      END AS porcentaje_conversion_7_dias,
      COALESCE(operaciones.operaciones_pagadas_atribuidas, 0)::integer
        AS operaciones_pagadas_atribuidas,
      COALESCE(calificaciones.calificaciones_aprobadas, 0)::integer
        AS calificaciones_aprobadas
    FROM colaboradores c
    LEFT JOIN LATERAL (
      SELECT
        a.id_sucursal,
        s.nombre AS sucursal_nombre
      FROM public.tb_compensacion_asignacion a
      JOIN public.tb_sucursal s ON s.id = a.id_sucursal
      WHERE a.id_colaborador = c.id_colaborador
        AND a.fecha_inicio <= v_periodo.fecha_fin
        AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_periodo.fecha_inicio)
      ORDER BY LEAST(COALESCE(a.fecha_fin, v_periodo.fecha_fin), v_periodo.fecha_fin) DESC,
               a.fecha_inicio DESC,
               a.id DESC
      LIMIT 1
    ) sede ON true
    LEFT JOIN LATERAL (
      SELECT
        COUNT(*)::integer AS clientes_registrados,
        COUNT(*) FILTER (WHERE EXISTS (
          SELECT 1
          FROM public.tb_operacion_proceso op
          WHERE op.id_cliente = cli.id AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
            AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
            AND NOT EXISTS (
              SELECT 1 FROM public.tb_operacion_proceso_eliminada oe
              WHERE oe.id_operacion_proceso = op.id
            )
            AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
              >= cli.fecha_registro
            AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
              <= cli.fecha_registro + INTERVAL '7 days'
        ))::integer AS clientes_convertidos_7_dias
      FROM public.tb_cliente cli
      WHERE cli.id_usuario = c.id_usuario
        AND (cli.fecha_registro AT TIME ZONE v_periodo.zona_horaria)::date
          BETWEEN v_periodo.fecha_inicio AND v_periodo.fecha_fin
    ) clientes ON true
    LEFT JOIN LATERAL (
      SELECT COUNT(*)::integer AS operaciones_pagadas_atribuidas
      FROM public.tb_operacion_proceso op
      WHERE COALESCE(op.id_usuario_gestor, op.id_usuario) = c.id_usuario
        AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
        AND NOT EXISTS (
          SELECT 1 FROM public.tb_operacion_proceso_eliminada oe
          WHERE oe.id_operacion_proceso = op.id
        )
        AND (
          COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
          AT TIME ZONE v_periodo.zona_horaria
        )::date BETWEEN v_periodo.fecha_inicio AND v_periodo.fecha_fin
    ) operaciones ON true
    LEFT JOIN LATERAL (
      SELECT COUNT(*)::integer AS calificaciones_aprobadas
      FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
      WHERE ev.id_colaborador_beneficiario = c.id_colaborador
        AND ev.periodo_imputacion = v_periodo.periodo
        AND ev.estado_evento IN ('APROBADO', 'LIQUIDADO')
        AND te.categoria = 'CALIFICACION'
    ) calificaciones ON true
  )
  SELECT jsonb_build_object(
    'definiciones', jsonb_build_object(
      'clientes_registrados', 'Clientes creados por el usuario durante el periodo',
      'clientes_convertidos_7_dias', 'Clientes con al menos una operacion pagada antes de siete dias desde su registro',
      'operaciones_pagadas_atribuidas', 'Operaciones pagadas en el periodo cuyo gestor corresponde al colaborador',
      'calificaciones_aprobadas', 'Eventos de calificacion aprobados e imputados al periodo'
    ),
    'items', COALESCE(jsonb_agg(to_jsonb(metricas) ORDER BY colaborador_nombre, id_colaborador), '[]'::jsonb)
  )
  INTO v_productividad_resumen
  FROM metricas;

  SELECT COALESCE(MAX(c.numero_version), 0) + 1,
         (ARRAY_AGG(c.id ORDER BY c.numero_version DESC))[1]
  INTO v_numero_version, v_id_cierre_anterior
  FROM public.tb_compensacion_cierre c
  WHERE c.id_periodo = p_id_periodo;

  v_snapshot := jsonb_build_object(
    'id_periodo', v_periodo.id,
    'periodo', v_periodo.periodo,
    'nombre', v_periodo.nombre,
    'fecha_inicio', v_periodo.fecha_inicio,
    'fecha_fin', v_periodo.fecha_fin,
    'zona_horaria', v_periodo.zona_horaria,
    'numero_version', v_numero_version,
    'id_cierre_anterior', v_id_cierre_anterior,
    'politica_pago', v_prevalidacion -> 'politica_pago',
    'totales', v_totales,
    'advertencias', v_prevalidacion -> 'advertencias',
    'liquidaciones', v_lineas_resumen,
    'asistencia', v_asistencia_resumen,
    'productividad', v_productividad_resumen
  );
  v_hash := md5(v_snapshot::text);

  INSERT INTO public.tb_compensacion_cierre (
    id_periodo, numero_version, estado_cierre, total_colaboradores,
    total_sueldo, total_bonos, total_comisiones, total_descuentos,
    total_pagar, total_pagado, total_pendiente, snapshot_resumen,
    hash_integridad, id_cierre_anterior, id_usuario_cierra
  ) VALUES (
    p_id_periodo, v_numero_version, 'VIGENTE',
    (v_totales ->> 'total_colaboradores')::integer,
    (v_totales ->> 'total_sueldo')::numeric,
    (v_totales ->> 'total_bonos')::numeric,
    (v_totales ->> 'total_comisiones')::numeric,
    (v_totales ->> 'total_descuentos')::numeric,
    (v_totales ->> 'total_pagar')::numeric,
    (v_totales ->> 'total_pagado')::numeric,
    (v_totales ->> 'total_pendiente')::numeric,
    v_snapshot, v_hash, v_id_cierre_anterior, v_id_actor
  ) RETURNING id INTO v_id_cierre;

  INSERT INTO public.tb_compensacion_cierre_liquidacion (
    id_cierre, id_liquidacion, id_colaborador, colaborador_snapshot,
    total_sueldo, total_bonos, total_comisiones, total_descuentos,
    total_pagar, total_pagado, detalle_snapshot, hash_integridad
  )
  SELECT
    v_id_cierre, l.id, l.id_colaborador, l.colaborador_snapshot,
    l.total_sueldo, l.total_bonos, l.total_comisiones, l.total_descuentos,
    l.total_pagar, l.total_pagado,
    public.f_private_compensacion_liquidacion_snapshot(l.id),
    md5(public.f_private_compensacion_liquidacion_snapshot(l.id)::text)
  FROM public.tb_compensacion_liquidacion l
  WHERE l.id_periodo = p_id_periodo
    AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL', 'PAGADA')
  ORDER BY l.id_colaborador, l.id;

  INSERT INTO public.tb_compensacion_aprobacion (
    alcance, id_cierre, numero_paso, etapa, decision, comentario,
    id_usuario_aprueba, datos_decision
  ) VALUES (
    'CIERRE', v_id_cierre, 1, 'CIERRE_MENSUAL', 'APROBADO', NULL,
    v_id_actor, jsonb_build_object(
      'politica_pago', v_prevalidacion -> 'politica_pago',
      'hash_integridad', v_hash,
      'totales', v_totales
    )
  );

  UPDATE public.tb_compensacion_evento ev
  SET estado_evento = 'LIQUIDADO',
      fecha_actualizacion = now()
  WHERE ev.periodo_imputacion = v_periodo.periodo
    AND ev.estado_evento = 'APROBADO'
    AND EXISTS (
      SELECT 1
      FROM public.tb_compensacion_cierre_liquidacion cl
      JOIN public.tb_compensacion_liquidacion_detalle d
        ON d.id_liquidacion = cl.id_liquidacion
      WHERE cl.id_cierre = v_id_cierre
        AND d.id_evento = ev.id
    );

  UPDATE public.tb_compensacion_ajuste a
  SET estado_ajuste = 'APLICADO',
      fecha_actualizacion = now()
  WHERE a.id_periodo_destino = p_id_periodo
    AND a.estado_ajuste = 'APROBADO'
    AND EXISTS (
      SELECT 1
      FROM public.tb_compensacion_cierre_liquidacion cl
      JOIN public.tb_compensacion_liquidacion_detalle d
        ON d.id_liquidacion = cl.id_liquidacion
      WHERE cl.id_cierre = v_id_cierre
        AND d.tipo_origen = 'AJUSTE'
        AND d.clave_origen = 'AJUSTE:' || a.id
    );

  UPDATE public.tb_compensacion_periodo
  SET estado_periodo = 'CERRADO',
      fecha_aprobacion = COALESCE(fecha_aprobacion, now()),
      fecha_cierre = now(),
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id_periodo;

  RETURN jsonb_build_object(
    'id_cierre', v_id_cierre,
    'numero_version', v_numero_version,
    'hash_integridad', v_hash,
    'totales', v_totales,
    'creado', true,
    'mensaje', 'Periodo cerrado con snapshot inmutable'
  );
END;
$function$
