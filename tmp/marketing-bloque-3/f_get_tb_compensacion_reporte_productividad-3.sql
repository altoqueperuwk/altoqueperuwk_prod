CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_reporte_productividad(p_id_periodo bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_sucursal bigint;
  v_id_colaborador bigint;
  v_id_cierre bigint;
  v_periodo date;
  v_fecha_inicio date;
  v_fecha_fin date;
  v_zona_horaria text;
  v_items jsonb;
  v_resumen jsonb;
  v_resumen_sedes jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_reporte_contexto(
    p_id_periodo, 'CONSULTAR', p_id_sucursal, p_id_colaborador
  );
  v_id_sucursal := NULLIF(v_contexto ->> 'id_sucursal_efectiva', '')::bigint;
  v_id_colaborador := NULLIF(v_contexto ->> 'id_colaborador_efectivo', '')::bigint;
  v_id_cierre := NULLIF(v_contexto ->> 'id_cierre_vigente', '')::bigint;
  v_periodo := (v_contexto ->> 'periodo')::date;
  v_fecha_inicio := (v_contexto ->> 'fecha_inicio')::date;
  v_fecha_fin := (v_contexto ->> 'fecha_fin')::date;
  v_zona_horaria := v_contexto ->> 'zona_horaria';

  WITH base AS (
    SELECT
      b.*,
      co.id_usuario
    FROM public.f_private_compensacion_reporte_liquidaciones(p_id_periodo) b
    JOIN public.tb_compensacion_colaborador co ON co.id = b.id_colaborador
    WHERE (v_id_sucursal IS NULL OR b.id_sucursal = v_id_sucursal)
      AND (v_id_colaborador IS NULL OR b.id_colaborador = v_id_colaborador)
  ), metricas AS (
    SELECT
      b.id_colaborador,
      b.colaborador_nombre,
      b.colaborador_documento,
      b.id_sucursal,
      b.sucursal_nombre,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'clientes_registrados')::integer, 0)
        ELSE COALESCE(cli.clientes_registrados, 0)
      END AS clientes_registrados,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'clientes_convertidos_7_dias')::integer, 0)
        ELSE COALESCE(cli.clientes_convertidos_7_dias, 0)
      END AS clientes_convertidos_7_dias,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'clientes_solo_registro')::integer, 0)
        ELSE COALESCE(cli.clientes_registrados, 0)
             - COALESCE(cli.clientes_convertidos_7_dias, 0)
      END AS clientes_solo_registro,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'porcentaje_conversion_7_dias')::numeric, 0)
        WHEN COALESCE(cli.clientes_registrados, 0) = 0 THEN 0
        ELSE ROUND(
          cli.clientes_convertidos_7_dias::numeric
          / cli.clientes_registrados * 100,
          2
        )
      END AS porcentaje_conversion_7_dias,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'operaciones_pagadas_atribuidas')::integer, 0)
        ELSE COALESCE(op.operaciones_pagadas_atribuidas, 0)
      END AS operaciones_pagadas_atribuidas,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'calificaciones_aprobadas')::integer, 0)
        ELSE COALESCE(cal.calificaciones_aprobadas, 0)
      END AS calificaciones_aprobadas
    FROM base b
    LEFT JOIN LATERAL (
      SELECT p.value AS item
      FROM public.tb_compensacion_cierre c
      CROSS JOIN LATERAL jsonb_array_elements(
        c.snapshot_resumen -> 'productividad' -> 'items'
      ) p(value)
      WHERE c.id = v_id_cierre
        AND (p.value ->> 'id_colaborador')::bigint = b.id_colaborador
      LIMIT 1
    ) s ON v_id_cierre IS NOT NULL
    LEFT JOIN LATERAL (
      SELECT
        COUNT(*)::integer AS clientes_registrados,
        COUNT(*) FILTER (WHERE EXISTS (
          SELECT 1
          FROM public.tb_operacion_proceso opp
          WHERE opp.id_cliente = cliente.id AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(opp.id)->>'pagada')::boolean
            AND UPPER(BTRIM(COALESCE(opp.nombre_estado, ''))) = 'PAGADO'
            AND NOT EXISTS (
              SELECT 1 FROM public.tb_operacion_proceso_eliminada oe
              WHERE oe.id_operacion_proceso = opp.id
            )
            AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(opp.id)->>'fecha_pago')::timestamptz >= cliente.fecha_registro
            AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(opp.id)->>'fecha_pago')::timestamptz <= cliente.fecha_registro + INTERVAL '7 days'
        ))::integer AS clientes_convertidos_7_dias
      FROM public.tb_cliente cliente
      WHERE cliente.id_usuario = b.id_usuario
        AND (cliente.fecha_registro AT TIME ZONE v_zona_horaria)::date
          BETWEEN v_fecha_inicio AND v_fecha_fin
    ) cli ON v_id_cierre IS NULL
    LEFT JOIN LATERAL (
      SELECT COUNT(*)::integer AS operaciones_pagadas_atribuidas
      FROM public.tb_operacion_proceso opp
      WHERE COALESCE(opp.id_usuario_gestor, opp.id_usuario) = b.id_usuario
        AND UPPER(BTRIM(COALESCE(opp.nombre_estado, ''))) = 'PAGADO'
        AND NOT EXISTS (
          SELECT 1 FROM public.tb_operacion_proceso_eliminada oe
          WHERE oe.id_operacion_proceso = opp.id
        )
        AND (
          COALESCE(opp.fecha_pagado, opp.fecha_deposito_cliente, opp.fecha_registro)
          AT TIME ZONE v_zona_horaria
        )::date BETWEEN v_fecha_inicio AND v_fecha_fin
    ) op ON v_id_cierre IS NULL
    LEFT JOIN LATERAL (
      SELECT COUNT(*)::integer AS calificaciones_aprobadas
      FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
      WHERE ev.id_colaborador_beneficiario = b.id_colaborador
        AND ev.periodo_imputacion = v_periodo
        AND ev.estado_evento IN ('APROBADO', 'LIQUIDADO')
        AND te.categoria = 'CALIFICACION'
    ) cal ON v_id_cierre IS NULL
  ), sedes AS (
    SELECT
      id_sucursal,
      COALESCE(sucursal_nombre, 'Sin sede') AS sucursal_nombre,
      COUNT(*) AS total_colaboradores,
      SUM(clientes_registrados) AS clientes_registrados,
      SUM(clientes_convertidos_7_dias) AS clientes_convertidos_7_dias,
      SUM(clientes_solo_registro) AS clientes_solo_registro,
      SUM(operaciones_pagadas_atribuidas) AS operaciones_pagadas_atribuidas,
      SUM(calificaciones_aprobadas) AS calificaciones_aprobadas
    FROM metricas
    GROUP BY id_sucursal, sucursal_nombre
  )
  SELECT
    COALESCE((SELECT jsonb_agg(to_jsonb(m) ORDER BY colaborador_nombre) FROM metricas m), '[]'::jsonb),
    (SELECT jsonb_build_object(
      'total_colaboradores', COUNT(*),
      'clientes_registrados', COALESCE(SUM(clientes_registrados), 0),
      'clientes_convertidos_7_dias', COALESCE(SUM(clientes_convertidos_7_dias), 0),
      'clientes_solo_registro', COALESCE(SUM(clientes_solo_registro), 0),
      'porcentaje_conversion_7_dias', CASE
        WHEN COALESCE(SUM(clientes_registrados), 0) = 0 THEN 0
        ELSE ROUND(
          SUM(clientes_convertidos_7_dias)::numeric
          / SUM(clientes_registrados) * 100,
          2
        )
      END,
      'operaciones_pagadas_atribuidas', COALESCE(SUM(operaciones_pagadas_atribuidas), 0),
      'calificaciones_aprobadas', COALESCE(SUM(calificaciones_aprobadas), 0)
    ) FROM metricas),
    COALESCE((SELECT jsonb_agg(to_jsonb(s) ORDER BY sucursal_nombre) FROM sedes s), '[]'::jsonb)
  INTO v_items, v_resumen, v_resumen_sedes;

  RETURN jsonb_build_object(
    'periodo', v_contexto -> 'periodo',
    'fuente', v_contexto -> 'fuente_reporte',
    'definiciones', jsonb_build_object(
      'clientes_registrados', 'Clientes creados por el usuario durante el periodo',
      'clientes_convertidos_7_dias', 'Clientes con al menos una operacion pagada dentro de siete dias desde su registro',
      'operaciones_pagadas_atribuidas', 'Operaciones pagadas en el periodo atribuidas al gestor',
      'calificaciones_aprobadas', 'Calificaciones aprobadas o liquidadas imputadas al periodo'
    ),
    'resumen', v_resumen,
    'resumen_sedes', v_resumen_sedes,
    'items', v_items
  );
END;
$function$
