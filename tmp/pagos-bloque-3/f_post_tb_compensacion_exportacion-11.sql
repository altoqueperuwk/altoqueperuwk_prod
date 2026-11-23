CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_exportacion(p_id_periodo bigint, p_tipo_reporte character varying, p_formato character varying, p_nombre_archivo character varying, p_filtros jsonb DEFAULT '{}'::jsonb, p_hash_archivo character varying DEFAULT NULL::character varying, p_total_registros integer DEFAULT 0, p_total_reportado numeric DEFAULT NULL::numeric, p_estado_exportacion character varying DEFAULT 'GENERADA'::character varying, p_mensaje_error text DEFAULT NULL::text, p_clave_idempotencia character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_usuario bigint;
  v_id_cierre bigint;
  v_tipo character varying := UPPER(TRIM(COALESCE(p_tipo_reporte, '')));
  v_formato character varying := UPPER(TRIM(COALESCE(p_formato, '')));
  v_estado character varying := UPPER(TRIM(COALESCE(p_estado_exportacion, 'GENERADA')));
  v_filtros jsonb := COALESCE(p_filtros, '{}'::jsonb);
  v_existente public.tb_compensacion_exportacion%ROWTYPE;
  v_nuevo public.tb_compensacion_exportacion%ROWTYPE;
BEGIN
  IF jsonb_typeof(v_filtros) <> 'object' THEN
    RAISE EXCEPTION 'Los filtros de exportacion deben ser un objeto JSON';
  END IF;

  v_contexto := public.f_private_compensacion_reporte_contexto(
    p_id_periodo,
    'REGISTRAR',
    NULLIF(v_filtros ->> 'id_sucursal', '')::bigint,
    NULLIF(v_filtros ->> 'id_colaborador', '')::bigint
  );
  v_id_usuario := (v_contexto ->> 'id_usuario')::bigint;
  v_id_cierre := NULLIF(v_contexto ->> 'id_cierre_vigente', '')::bigint;

  IF v_tipo NOT IN (
    'GENERAL_FINANCIERO', 'DETALLE_COLABORADOR', 'RESUMEN_SEDE',
    'PRODUCTIVIDAD', 'PAGOS', 'ASISTENCIA', 'OTRO'
  ) THEN
    RAISE EXCEPTION 'El tipo de reporte no es valido';
  END IF;
  IF v_formato NOT IN ('PDF', 'XLSX', 'CSV') THEN
    RAISE EXCEPTION 'El formato de exportacion no es valido';
  END IF;
  IF v_estado NOT IN ('GENERADA', 'ERROR') THEN
    RAISE EXCEPTION 'El estado inicial debe ser GENERADA o ERROR';
  END IF;
  IF BTRIM(COALESCE(p_nombre_archivo, '')) = '' THEN
    RAISE EXCEPTION 'El nombre del archivo es obligatorio';
  END IF;
  IF COALESCE(p_total_registros, -1) < 0
     OR (p_total_reportado IS NOT NULL AND p_total_reportado < 0) THEN
    RAISE EXCEPTION 'Los totales de la exportacion no pueden ser negativos';
  END IF;
  IF v_estado = 'GENERADA' AND BTRIM(COALESCE(p_hash_archivo, '')) = '' THEN
    RAISE EXCEPTION 'Una exportacion generada requiere hash del archivo';
  END IF;
  IF v_estado = 'ERROR' AND BTRIM(COALESCE(p_mensaje_error, '')) = '' THEN
    RAISE EXCEPTION 'Una exportacion con error requiere el mensaje correspondiente';
  END IF;

  IF BTRIM(COALESCE(p_clave_idempotencia, '')) <> '' THEN
    PERFORM pg_advisory_xact_lock(hashtextextended(
      FORMAT(
        'compensacion-exportacion:%s:%s:%s:%s:%s',
        v_id_usuario, p_id_periodo, v_tipo, v_formato,
        BTRIM(p_clave_idempotencia)
      ),
      0
    ));

    SELECT * INTO v_existente
    FROM public.tb_compensacion_exportacion e
    WHERE e.id_usuario = v_id_usuario
      AND e.id_periodo = p_id_periodo
      AND e.tipo_reporte = v_tipo
      AND e.formato = v_formato
      AND e.clave_idempotencia = BTRIM(p_clave_idempotencia)
    ORDER BY e.id DESC
    LIMIT 1;

    IF v_existente.id IS NOT NULL THEN
      RETURN to_jsonb(v_existente) || jsonb_build_object('creado', false);
    END IF;
  END IF;

  v_filtros := v_filtros || jsonb_build_object(
    'id_sucursal', NULLIF(v_contexto ->> 'id_sucursal_efectiva', '')::bigint,
    'id_colaborador', NULLIF(v_contexto ->> 'id_colaborador_efectivo', '')::bigint,
    'alcance', v_contexto ->> 'alcance',
    'fuente', v_contexto ->> 'fuente_reporte'
  );
  IF BTRIM(COALESCE(p_clave_idempotencia, '')) <> '' THEN
    v_filtros := v_filtros || jsonb_build_object(
      'clave_idempotencia', BTRIM(p_clave_idempotencia)
    );
  END IF;

  INSERT INTO public.tb_compensacion_exportacion (
    id_periodo, id_cierre, tipo_reporte, formato, filtros, nombre_archivo,
    hash_archivo, total_registros, total_reportado, estado_exportacion,
    mensaje_error, clave_idempotencia, id_usuario
  ) VALUES (
    p_id_periodo, v_id_cierre, v_tipo, v_formato, v_filtros,
    BTRIM(p_nombre_archivo), NULLIF(BTRIM(p_hash_archivo), ''),
    p_total_registros, p_total_reportado, v_estado,
    NULLIF(BTRIM(p_mensaje_error), ''),
    NULLIF(BTRIM(p_clave_idempotencia), ''), v_id_usuario
  )
  RETURNING * INTO v_nuevo;

  RETURN to_jsonb(v_nuevo) || jsonb_build_object('creado', true);
END;
$function$
