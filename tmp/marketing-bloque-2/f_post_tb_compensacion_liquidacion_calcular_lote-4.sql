CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_liquidacion_calcular_lote(p_id_periodo bigint, p_ids_colaborador bigint[] DEFAULT NULL::bigint[], p_detener_si_error boolean DEFAULT true, p_observacion text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_alcance character varying;
  v_id_sucursal_alcance bigint;
  v_id_colaborador bigint;
  v_resultado jsonb;
  v_resultados jsonb := '[]'::jsonb;
  v_errores jsonb := '[]'::jsonb;
  v_procesados integer := 0;
BEGIN
  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo;

  IF v_periodo.id IS NULL THEN
    RAISE EXCEPTION 'El periodo no existe';
  END IF;

  v_contexto := public.f_private_compensacion_contexto(
    'LIQUIDACIONES', 'REGISTRAR'
  );
  v_alcance := v_contexto ->> 'alcance';
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  IF v_alcance = 'PROPIO' THEN
    RAISE EXCEPTION 'El calculo por lote requiere alcance de sede o global';
  END IF;

  IF p_ids_colaborador IS NOT NULL AND EXISTS (
    SELECT 1
    FROM unnest(p_ids_colaborador) ids(id)
    GROUP BY ids.id
    HAVING COUNT(*) > 1
  ) THEN
    RAISE EXCEPTION 'La lista de colaboradores contiene IDs repetidos';
  END IF;

  FOR v_id_colaborador IN
    SELECT DISTINCT a.id_colaborador
    FROM public.tb_compensacion_asignacion a
    WHERE a.fecha_inicio <= v_periodo.fecha_fin
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_periodo.fecha_inicio)
      AND (
        p_ids_colaborador IS NULL
        OR a.id_colaborador = ANY(p_ids_colaborador)
      )
      AND (
        v_alcance = 'GLOBAL'
        OR a.id_sucursal = v_id_sucursal_alcance
      )
    ORDER BY a.id_colaborador
  LOOP
    BEGIN
      v_resultado := public.f_post_tb_compensacion_liquidacion_calcular(
        p_id_periodo,
        v_id_colaborador,
        p_observacion
      );
      v_resultados := v_resultados || jsonb_build_array(v_resultado);
      v_procesados := v_procesados + 1;
    EXCEPTION
      WHEN OTHERS THEN
        IF COALESCE(p_detener_si_error, true) THEN
          RAISE;
        END IF;

        v_errores := v_errores || jsonb_build_array(jsonb_build_object(
          'id_colaborador', v_id_colaborador,
          'error', SQLERRM,
          'sqlstate', SQLSTATE
        ));
    END;
  END LOOP;

  IF p_ids_colaborador IS NOT NULL AND EXISTS (
    SELECT 1
    FROM unnest(p_ids_colaborador) solicitado(id)
    WHERE NOT EXISTS (
      SELECT 1
      FROM public.tb_compensacion_asignacion a
      WHERE a.id_colaborador = solicitado.id
        AND a.fecha_inicio <= v_periodo.fecha_fin
        AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_periodo.fecha_inicio)
        AND (
          v_alcance = 'GLOBAL'
          OR a.id_sucursal = v_id_sucursal_alcance
        )
    )
  ) THEN
    RAISE EXCEPTION 'La lista contiene colaboradores sin asignacion o fuera del alcance autorizado';
  END IF;

  RETURN jsonb_build_object(
    'id_periodo', p_id_periodo,
    'procesados', v_procesados,
    'errores', jsonb_array_length(v_errores),
    'resultados', v_resultados,
    'detalle_errores', v_errores,
    'modo_atomico', COALESCE(p_detener_si_error, true)
  );
END;
$function$
