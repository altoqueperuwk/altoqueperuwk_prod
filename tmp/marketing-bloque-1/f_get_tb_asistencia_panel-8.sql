CREATE OR REPLACE FUNCTION public.f_get_tb_asistencia_panel(p_fecha_desde date, p_fecha_hasta date, p_id_colaborador bigint DEFAULT NULL::bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_estado_dia character varying DEFAULT NULL::character varying, p_busqueda character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_base jsonb;
  v_items jsonb;
  v_cabecera jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('ASISTENCIA','CONSULTAR');
  -- La consulta actual conserva rango, filtros, KPI, paginacion y alcance.
  v_base := public.f_get_tb_asistencia_jornada(p_fecha_desde,p_fecha_hasta,
    p_id_colaborador,p_id_sucursal,p_estado_dia,p_busqueda,p_pagina,p_tamano_pagina);

  SELECT COALESCE(jsonb_agg(x.item ||
    public.f_private_asistencia_estados_visualizacion(
      aj.entrada_programada,aj.salida_programada,aj.entrada_real,aj.salida_real,
      aj.minutos_tardanza,aj.estado_dia,ca.codigo='ASISTENTE_VIRTUAL_PAGOS') ||
    jsonb_build_object('horario',jsonb_build_object(
      'id_jornada',j.id,'nombre',j.nombre,'modalidad',j.modalidad,
      'minutos_tolerancia',5,'minutos_descanso',j.minutos_descanso,
      'dias_semana',j.dias_semana,'cruza_medianoche',j.cruza_medianoche,
      'requiere_marcacion',ca.codigo<>'ASISTENTE_VIRTUAL_PAGOS',
      'origen_parametros',CASE WHEN aj.horario_snapshot IS NOT NULL THEN 'HORARIO_REGISTRADO' ELSE 'HORARIO_POR_FECHA_COMPATIBLE' END)) ORDER BY x.orden),'[]'::jsonb)
  INTO v_items
  FROM jsonb_array_elements(v_base -> 'items') WITH ORDINALITY x(item,orden)
  JOIN public.tb_asistencia_jornada aj ON aj.id=(x.item ->> 'id')::bigint
  JOIN public.tb_compensacion_asignacion a ON a.id=aj.id_asignacion
  CROSS JOIN LATERAL public.f_private_compensacion_horario_asignacion(aj.id_asignacion,aj.fecha) j
  JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo;

  WITH visibles AS (
    SELECT aj.*,a.id_jornada,a.id_sucursal,ca.codigo AS cargo_codigo
    FROM public.tb_asistencia_jornada aj
    JOIN public.tb_compensacion_colaborador c ON c.id=aj.id_colaborador
    JOIN public.tb_compensacion_asignacion a ON a.id=aj.id_asignacion
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
    WHERE public.f_private_compensacion_equipo_visible(v_contexto,aj.id_colaborador,aj.fecha)
      AND aj.fecha BETWEEN p_fecha_desde AND p_fecha_hasta
      AND (p_id_colaborador IS NULL OR aj.id_colaborador=p_id_colaborador)
      AND (p_id_sucursal IS NULL OR a.id_sucursal=p_id_sucursal)
      AND (p_estado_dia IS NULL OR aj.estado_dia=UPPER(TRIM(p_estado_dia)))
      AND (p_busqueda IS NULL OR c.nombre_completo ILIKE '%'||TRIM(p_busqueda)||'%'
        OR c.numero_documento ILIKE '%'||TRIM(p_busqueda)||'%')
      AND (v_contexto ->> 'alcance'='GLOBAL'
        OR (v_contexto ->> 'alcance'='SEDE' AND a.id_sucursal=(v_contexto ->> 'id_sucursal_alcance')::bigint)
        OR (v_contexto ->> 'alcance'='PROPIO' AND aj.id_colaborador=(v_contexto ->> 'id_colaborador')::bigint))
  ), horarios AS (
    SELECT DISTINCT j.id,j.nombre,j.modalidad,j.hora_entrada,j.hora_salida,
      5 AS minutos_tolerancia,j.minutos_descanso,j.dias_semana,j.cruza_medianoche
    FROM visibles v CROSS JOIN LATERAL public.f_private_compensacion_horario_asignacion(v.id_asignacion,v.fecha) j
    WHERE v.cargo_codigo<>'ASISTENTE_VIRTUAL_PAGOS'
  ), archivo AS (
    SELECT ca.id,ca.nombre_archivo,ca.formato,ca.nombre_hoja,ca.fecha_desde,ca.fecha_hasta,
      ca.zona_horaria,ca.fecha_confirmacion,ca.estado_carga
    FROM public.tb_asistencia_carga ca
    WHERE ca.estado_carga='CONFIRMADA'
      AND v_contexto ->> 'alcance'<>'PROPIO'
      AND EXISTS(SELECT 1 FROM visibles v WHERE v.id_carga=ca.id)
    ORDER BY ca.fecha_confirmacion DESC,ca.id DESC LIMIT 1
  )
  SELECT jsonb_build_object(
    'fecha_desde',p_fecha_desde,'fecha_hasta',p_fecha_hasta,
    'alcance',v_contexto ->> 'alcance',
    'archivo', (SELECT to_jsonb(ar) || jsonb_build_object(
      'jornadas_visibles_vinculadas',(SELECT count(*) FROM visibles v WHERE v.id_carga=ar.id)) FROM archivo ar),
    'estado_archivo',CASE WHEN v_contexto ->> 'alcance'='PROPIO' THEN 'RESTRINGIDO_POR_ALCANCE'
      WHEN EXISTS(SELECT 1 FROM archivo) THEN 'CARGA_CONFIRMADA_VINCULADA' ELSE 'SIN_CARGA_VINCULADA' END,
    'multiples_archivos',CASE WHEN v_contexto ->> 'alcance'='PROPIO' THEN NULL ELSE
      (SELECT count(DISTINCT v.id_carga)>1 FROM visibles v
        JOIN public.tb_asistencia_carga ca ON ca.id=v.id_carga AND ca.estado_carga='CONFIRMADA') END,
    'horarios',COALESCE((SELECT jsonb_agg(to_jsonb(h) ORDER BY h.id) FROM horarios h),'[]'::jsonb),
    'horario_unico',(SELECT to_jsonb(h) FROM horarios h WHERE (SELECT count(*) FROM horarios)=1),
    'horarios_mixtos',(SELECT count(*)>1 FROM horarios),
    'origen_parametros_horario','HORARIOS_REGISTRADOS_Y_VIGENCIAS',
    'origen_estado_entrada','MINUTOS_TARDANZA_CONSOLIDADOS',
    'origen_estado_salida','SALIDA_REAL_VS_PROGRAMADA',
    'ultima_actualizacion_jornadas',(SELECT max(v.fecha_actualizacion) FROM visibles v),
    'sin_jornadas_visibles',NOT EXISTS(SELECT 1 FROM visibles)) INTO v_cabecera;

  RETURN v_base || jsonb_build_object('version_contrato','B2_02',
    'cabecera',v_cabecera,'items',v_items);
END;
$function$
