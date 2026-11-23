BEGIN;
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
      'minutos_tolerancia',j.minutos_tolerancia,'minutos_descanso',j.minutos_descanso,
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
    WHERE aj.fecha BETWEEN p_fecha_desde AND p_fecha_hasta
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
      j.minutos_tolerancia,j.minutos_descanso,j.dias_semana,j.cruza_medianoche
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

CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_jornada(p_id bigint, p_codigo character varying DEFAULT NULL::character varying, p_nombre character varying DEFAULT NULL::character varying, p_modalidad character varying DEFAULT NULL::character varying, p_hora_entrada time without time zone DEFAULT NULL::time without time zone, p_hora_salida time without time zone DEFAULT NULL::time without time zone, p_minutos_tolerancia integer DEFAULT NULL::integer, p_minutos_descanso integer DEFAULT NULL::integer, p_dias_semana smallint[] DEFAULT NULL::smallint[], p_cruza_medianoche boolean DEFAULT NULL::boolean, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_antes public.tb_compensacion_jornada%ROWTYPE;
  v_despues public.tb_compensacion_jornada%ROWTYPE;
  v_desde date := (statement_timestamp() AT TIME ZONE 'America/Lima')::date + 1;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_antes FROM public.tb_compensacion_jornada WHERE id = p_id FOR UPDATE;
  IF v_antes.id IS NULL THEN
    RAISE EXCEPTION 'La jornada no existe';
  END IF;

  UPDATE public.tb_compensacion_jornada
  SET codigo = CASE WHEN p_codigo IS NULL THEN codigo ELSE UPPER(TRIM(p_codigo)) END,
      nombre = CASE WHEN p_nombre IS NULL THEN nombre ELSE TRIM(p_nombre) END,
      modalidad = CASE WHEN p_modalidad IS NULL THEN modalidad ELSE UPPER(TRIM(p_modalidad)) END,
      hora_entrada = COALESCE(p_hora_entrada, hora_entrada),
      hora_salida = COALESCE(p_hora_salida, hora_salida),
      minutos_tolerancia = COALESCE(p_minutos_tolerancia, minutos_tolerancia),
      minutos_descanso = COALESCE(p_minutos_descanso, minutos_descanso),
      dias_semana = COALESCE(p_dias_semana, dias_semana),
      cruza_medianoche = COALESCE(p_cruza_medianoche, cruza_medianoche),
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id RETURNING * INTO v_despues;

  IF (to_jsonb(v_antes) - ARRAY['id_usuario','fecha_actualizacion','fecha_registro'])
     IS DISTINCT FROM (to_jsonb(v_despues) - ARRAY['id_usuario','fecha_actualizacion','fecha_registro']) THEN
    IF EXISTS (SELECT 1 FROM public.tb_compensacion_periodo pe
      WHERE v_desde BETWEEN pe.fecha_inicio AND pe.fecha_fin
        AND pe.estado_periodo IN ('APROBADO','CERRADO')) THEN
      RAISE EXCEPTION 'El periodo de aplicacion del horario ya esta aprobado o cerrado';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.tb_compensacion_jornada_vigencia WHERE id_jornada = p_id) THEN
      INSERT INTO public.tb_compensacion_jornada_vigencia(id_jornada,fecha_desde,horario_snapshot,id_usuario)
      VALUES (p_id,'-infinity'::date,to_jsonb(v_antes),v_id_actor);
    END IF;
    INSERT INTO public.tb_compensacion_jornada_vigencia(id_jornada,fecha_desde,horario_snapshot,id_usuario)
    VALUES (p_id,v_desde,to_jsonb(v_despues),v_id_actor);
  END IF;

  RETURN (
    SELECT to_jsonb(j)
    FROM public.tb_compensacion_jornada j
    WHERE j.id = p_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe una jornada con ese codigo';
END;
$function$

CREATE OR REPLACE FUNCTION public.f_post_compensacion_configuracion_guardar(p_id_plan_version bigint, p_cambios jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_contexto jsonb; v_plan bigint; v_resultado jsonb; v_reglas jsonb;
  v_penalidades jsonb;
  v_desde date := (statement_timestamp() AT TIME ZONE 'America/Lima')::date + 1;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('CONFIGURACION', 'CONFIGURAR');
  SELECT p.id INTO v_plan FROM public.tb_compensacion_plan p
  JOIN public.tb_compensacion_plan_version pv ON pv.id_plan = p.id
  WHERE pv.id = p_id_plan_version AND p.codigo = 'PLAN_COMPENSACIONES_GENERAL'
  FOR UPDATE OF p;
  IF v_plan IS NULL THEN RAISE EXCEPTION 'Configuracion no disponible'; END IF;
  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_periodo pe
    WHERE v_desde BETWEEN pe.fecha_inicio AND pe.fecha_fin
      AND pe.estado_periodo IN ('APROBADO', 'CERRADO')
  ) THEN RAISE EXCEPTION 'El periodo de aplicacion ya esta aprobado o cerrado'; END IF;
  v_resultado := public.f_post_compensacion_parametros_guardar(p_id_plan_version, p_cambios);
  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.id), '[]'::jsonb) INTO v_reglas
  FROM public.tb_compensacion_regla r WHERE r.id_plan_version = p_id_plan_version;
  SELECT COALESCE(jsonb_agg(to_jsonb(pt) ORDER BY pt.id), '[]'::jsonb) INTO v_penalidades
  FROM public.tb_compensacion_penalidad_tipo pt WHERE pt.id_plan_version = p_id_plan_version;
  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_regla r JOIN public.tb_estado e ON e.id = r.id_estado
    WHERE r.id_plan_version = p_id_plan_version AND UPPER(e.nombre) = 'ACTIVO'
  ) THEN RAISE EXCEPTION 'Agrega tarifas antes de guardar la configuracion'; END IF;
  SELECT ce.id INTO v_id FROM public.tb_compensacion_configuracion_efectiva ce
  WHERE ce.id_plan = v_plan AND ce.fecha_desde = v_desde AND ce.reglas_snapshot = v_reglas
    AND ce.penalidades_snapshot = v_penalidades
  ORDER BY ce.id DESC LIMIT 1;
  IF v_id IS NULL OR EXISTS (
    SELECT 1 FROM public.tb_compensacion_configuracion_efectiva ce
    WHERE ce.id_plan = v_plan AND ce.fecha_desde = v_desde AND ce.id > v_id
  ) THEN
    INSERT INTO public.tb_compensacion_configuracion_efectiva
      (id_plan, id_plan_version_origen, fecha_desde, reglas_snapshot, penalidades_snapshot, id_usuario)
    VALUES (v_plan, p_id_plan_version, v_desde, v_reglas, v_penalidades, (v_contexto->>'id_usuario')::bigint)
    RETURNING id INTO v_id;
  END IF;
  RETURN v_resultado || jsonb_build_object('tarifas_desde', v_desde, 'id_guardado', v_id,
    'horarios_desde', CASE WHEN EXISTS (
      SELECT 1 FROM jsonb_array_elements(p_cambios) x
      WHERE x->>'tipo' IN ('ENTRADA','SALIDA','TOLERANCIA','REFRIGERIO')
    ) THEN v_desde ELSE NULL END);
END;
$function$

CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_solicitud_resolver(p_id bigint, p_decision character varying, p_motivo_resolucion text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_solicitud public.tb_asistencia_solicitud%ROWTYPE;
  v_jornada public.tb_asistencia_jornada%ROWTYPE;
  v_horario public.tb_compensacion_jornada%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_decision character varying := UPPER(TRIM(p_decision));
  v_entrada_real timestamp with time zone;
  v_salida_real timestamp with time zone;
  v_estado_dia character varying;
  v_observacion text;
  v_minutos_tardanza integer;
  v_minutos_trabajados integer;
  v_cambio_horario boolean;
BEGIN
  SELECT * INTO v_solicitud
  FROM public.tb_asistencia_solicitud
  WHERE id = p_id
  FOR UPDATE;

  IF v_solicitud.id IS NULL THEN
    RAISE EXCEPTION 'La solicitud de asistencia no existe';
  END IF;

  IF v_solicitud.estado_solicitud <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'La solicitud ya fue resuelta o anulada';
  END IF;

  IF v_decision IS NULL OR v_decision NOT IN ('APROBADA', 'RECHAZADA') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADA o RECHAZADA';
  END IF;

  IF NULLIF(TRIM(p_motivo_resolucion), '') IS NULL THEN
    RAISE EXCEPTION 'El motivo de resolucion es obligatorio';
  END IF;

  SELECT * INTO v_jornada
  FROM public.tb_asistencia_jornada
  WHERE id = v_solicitud.id_jornada
  FOR UPDATE;

  IF v_jornada.id IS NULL THEN
    RAISE EXCEPTION 'La jornada asociada ya no existe';
  END IF;

  v_contexto := public.f_private_asistencia_validar_colaborador(
    v_solicitud.id_colaborador,
    'APROBAR',
    v_jornada.fecha
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_solicitud.id_usuario_solicita = v_id_actor THEN
    RAISE EXCEPTION 'El solicitante no puede resolver su propia correccion';
  END IF;

  IF v_decision = 'APROBADA' AND EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.estado_periodo = 'CERRADO'
      AND v_jornada.fecha BETWEEN pe.fecha_inicio AND pe.fecha_fin
  ) THEN
    RAISE EXCEPTION 'No se puede aprobar una correccion sobre un periodo cerrado';
  END IF;

  IF v_decision = 'APROBADA'
     AND COALESCE((v_solicitud.valores_actuales ->> 'version')::integer, 0)
         <> v_jornada.version THEN
    RAISE EXCEPTION
      'La jornada cambio despues de crear la solicitud; anule y registre una nueva correccion';
  END IF;

  IF v_decision = 'APROBADA' THEN
    v_horario := public.f_private_compensacion_horario_asignacion(v_jornada.id_asignacion,v_jornada.fecha);

    IF v_horario.id IS NULL THEN
      RAISE EXCEPTION 'No se encontro el horario de la jornada';
    END IF;

    v_cambio_horario := v_solicitud.valores_solicitados ? 'entrada_real'
      OR v_solicitud.valores_solicitados ? 'salida_real';

    IF v_solicitud.valores_solicitados ? 'entrada_real' THEN
      IF v_solicitud.valores_solicitados ->> 'entrada_real' IS NULL THEN
        v_entrada_real := NULL;
      ELSE
        IF (v_solicitud.valores_solicitados ->> 'entrada_real')
           !~ '(Z|[+-][0-9]{2}:[0-9]{2})$' THEN
          RAISE EXCEPTION 'La entrada solicitada debe incluir zona horaria';
        END IF;
        BEGIN
          v_entrada_real := (
            v_solicitud.valores_solicitados ->> 'entrada_real'
          )::timestamp with time zone;
        EXCEPTION WHEN OTHERS THEN
          RAISE EXCEPTION 'La entrada solicitada no tiene un formato valido';
        END;
      END IF;
    ELSE
      v_entrada_real := v_jornada.entrada_real;
    END IF;

    IF v_solicitud.valores_solicitados ? 'salida_real' THEN
      IF v_solicitud.valores_solicitados ->> 'salida_real' IS NULL THEN
        v_salida_real := NULL;
      ELSE
        IF (v_solicitud.valores_solicitados ->> 'salida_real')
           !~ '(Z|[+-][0-9]{2}:[0-9]{2})$' THEN
          RAISE EXCEPTION 'La salida solicitada debe incluir zona horaria';
        END IF;
        BEGIN
          v_salida_real := (
            v_solicitud.valores_solicitados ->> 'salida_real'
          )::timestamp with time zone;
        EXCEPTION WHEN OTHERS THEN
          RAISE EXCEPTION 'La salida solicitada no tiene un formato valido';
        END;
      END IF;
    ELSE
      v_salida_real := v_jornada.salida_real;
    END IF;

    IF v_entrada_real IS NOT NULL
       AND v_salida_real IS NOT NULL
       AND v_salida_real < v_entrada_real THEN
      RAISE EXCEPTION 'La salida corregida no puede ser anterior a la entrada';
    END IF;

    IF v_solicitud.valores_solicitados ? 'estado_dia' THEN
      v_estado_dia := UPPER(NULLIF(TRIM(
        v_solicitud.valores_solicitados ->> 'estado_dia'
      ), ''));

      IF v_estado_dia IS NULL OR v_estado_dia NOT IN (
        'COMPLETO', 'FALTA_ENTRADA', 'FALTA_SALIDA', 'AUSENTE',
        'DESCANSO', 'VACACIONES', 'LICENCIA', 'JUSTIFICADO', 'PENDIENTE'
      ) THEN
        RAISE EXCEPTION 'El estado solicitado para la jornada no es valido';
      END IF;
    ELSIF v_cambio_horario THEN
      v_estado_dia := CASE
        WHEN v_entrada_real IS NOT NULL AND v_salida_real IS NOT NULL THEN 'COMPLETO'
        WHEN v_entrada_real IS NOT NULL THEN 'FALTA_SALIDA'
        WHEN v_salida_real IS NOT NULL THEN 'FALTA_ENTRADA'
        ELSE 'AUSENTE'
      END;
    ELSE
      v_estado_dia := v_jornada.estado_dia;
    END IF;

    IF v_estado_dia = 'COMPLETO'
       AND (v_entrada_real IS NULL OR v_salida_real IS NULL) THEN
      RAISE EXCEPTION 'Una jornada COMPLETO requiere entrada y salida';
    END IF;

    IF v_estado_dia = 'FALTA_ENTRADA'
       AND (v_entrada_real IS NOT NULL OR v_salida_real IS NULL) THEN
      RAISE EXCEPTION 'FALTA_ENTRADA requiere salida y ausencia de entrada';
    END IF;

    IF v_estado_dia = 'FALTA_SALIDA'
       AND (v_entrada_real IS NULL OR v_salida_real IS NOT NULL) THEN
      RAISE EXCEPTION 'FALTA_SALIDA requiere entrada y ausencia de salida';
    END IF;

    IF v_estado_dia IN ('AUSENTE', 'DESCANSO', 'VACACIONES', 'LICENCIA')
       AND (v_entrada_real IS NOT NULL OR v_salida_real IS NOT NULL) THEN
      RAISE EXCEPTION 'El estado % no admite marcaciones de entrada o salida', v_estado_dia;
    END IF;

    IF v_solicitud.valores_solicitados ? 'observacion' THEN
      v_observacion := NULLIF(TRIM(
        v_solicitud.valores_solicitados ->> 'observacion'
      ), '');
    ELSE
      v_observacion := v_jornada.observacion;
    END IF;

    v_minutos_tardanza := public.f_private_asistencia_minutos_tardanza(
      v_jornada.entrada_programada, v_entrada_real, v_horario.minutos_tolerancia
    );

    v_minutos_trabajados := CASE
      WHEN v_entrada_real IS NULL OR v_salida_real IS NULL THEN 0
      ELSE GREATEST(
        FLOOR(EXTRACT(EPOCH FROM (v_salida_real - v_entrada_real)) / 60)::integer
          - v_horario.minutos_descanso,
        0
      )
    END;

    UPDATE public.tb_asistencia_jornada
    SET entrada_real = v_entrada_real,
        horario_snapshot = COALESCE(horario_snapshot,to_jsonb(v_horario)),
        salida_real = v_salida_real,
        minutos_tardanza = v_minutos_tardanza,
        minutos_extra = public.f_private_asistencia_minutos_extra(
          v_jornada.salida_programada, v_entrada_real, v_salida_real, v_estado_dia
        ),
        minutos_trabajados = v_minutos_trabajados,
        estado_dia = v_estado_dia,
        fuente = 'CORRECCION',
        version = version + 1,
        observacion = v_observacion,
        id_usuario = v_id_actor,
        fecha_actualizacion = now()
    WHERE id = v_jornada.id;
  END IF;

  UPDATE public.tb_asistencia_solicitud
  SET estado_solicitud = v_decision,
      id_usuario_resuelve = v_id_actor,
      fecha_resolucion = now(),
      motivo_resolucion = TRIM(p_motivo_resolucion),
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT jsonb_build_object(
      'id', so.id,
      'id_jornada', so.id_jornada,
      'estado_solicitud', so.estado_solicitud,
      'id_usuario_resuelve', so.id_usuario_resuelve,
      'fecha_resolucion', so.fecha_resolucion,
      'jornada_version', aj.version,
      'jornada_fuente', aj.fuente,
      'mensaje', CASE
        WHEN v_decision = 'APROBADA' THEN 'Correccion aprobada y aplicada'
        ELSE 'Correccion rechazada'
      END
    )
    FROM public.tb_asistencia_solicitud so
    JOIN public.tb_asistencia_jornada aj ON aj.id = so.id_jornada
    WHERE so.id = p_id
  );
END;
$function$

CREATE OR REPLACE FUNCTION public.f_private_asistencia_consolidar_carga(p_id_carga bigint, p_id_usuario bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_carga public.tb_asistencia_carga%ROWTYPE;
  v_registro record;
  v_entrada_programada timestamp with time zone;
  v_salida_programada timestamp with time zone;
  v_entrada_real timestamp with time zone;
  v_salida_real timestamp with time zone;
  v_entrada_tipo timestamp with time zone;
  v_salida_tipo timestamp with time zone;
  v_primera_desconocida timestamp with time zone;
  v_ultima_desconocida timestamp with time zone;
  v_cantidad_desconocidas integer;
  v_total_marcaciones integer;
  v_minutos_tardanza integer;
  v_minutos_extra integer;
  v_minutos_trabajados integer;
  v_estado_dia character varying;
  v_observacion text;
  v_insertadas integer := 0;
  v_actualizadas integer := 0;
  v_omitidas integer := 0;
  v_afectadas integer;
BEGIN
  SELECT * INTO v_carga
  FROM public.tb_asistencia_carga
  WHERE id = p_id_carga
  FOR UPDATE;

  IF v_carga.id IS NULL THEN
    RAISE EXCEPTION 'La carga de asistencia no existe';
  END IF;

  IF v_carga.estado_carga <> 'CONFIRMADA' THEN
    RAISE EXCEPTION 'Solo una carga confirmada puede consolidar jornadas';
  END IF;

  IF v_carga.fecha_desde IS NULL OR v_carga.fecha_hasta IS NULL THEN
    RAISE EXCEPTION 'La carga no tiene un rango de fechas valido';
  END IF;

  FOR v_registro IN
    SELECT
      a.id AS id_asignacion,
      a.id_colaborador,
      j.hora_entrada,
      j.hora_salida,
      j.minutos_tolerancia,
      j.minutos_descanso,
      j.cruza_medianoche,
      to_jsonb(j) AS horario_snapshot,
      public.f_private_compensacion_calendario_asignacion(a.id, d.fecha) AS fechas_no_laborables,
      d.fecha
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo cargo ON cargo.id = a.id_cargo
    JOIN public.tb_estado ea ON ea.id = a.id_estado
    CROSS JOIN LATERAL (
      SELECT gs::date AS fecha
      FROM generate_series(
        GREATEST(a.fecha_inicio, v_carga.fecha_desde)::timestamp,
        LEAST(COALESCE(a.fecha_fin, v_carga.fecha_hasta), v_carga.fecha_hasta)::timestamp,
        INTERVAL '1 day'
      ) gs
    ) d
    CROSS JOIN LATERAL public.f_private_compensacion_horario_asignacion(a.id,d.fecha) j
    WHERE UPPER(ea.nombre) = 'ACTIVO'
      -- Confirmacion del cliente: el perfil virtual no marca en el huellero.
      AND cargo.codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
      AND a.fecha_inicio <= v_carga.fecha_hasta
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_carga.fecha_desde)
      AND EXTRACT(ISODOW FROM d.fecha)::smallint = ANY(j.dias_semana)
    ORDER BY d.fecha, a.id_colaborador
  LOOP
    v_entrada_programada := (
      v_registro.fecha + v_registro.hora_entrada
    ) AT TIME ZONE v_carga.zona_horaria;
    v_salida_programada := (
      v_registro.fecha
      + CASE WHEN v_registro.cruza_medianoche THEN 1 ELSE 0 END
      + v_registro.hora_salida
    ) AT TIME ZONE v_carga.zona_horaria;

    SELECT
      MIN(m.fecha_hora_marcacion) FILTER (
        WHERE m.tipo_marcacion = 'ENTRADA'
      ),
      MAX(m.fecha_hora_marcacion) FILTER (
        WHERE m.tipo_marcacion = 'SALIDA'
      ),
      MIN(m.fecha_hora_marcacion) FILTER (
        WHERE m.tipo_marcacion = 'DESCONOCIDA'
      ),
      MAX(m.fecha_hora_marcacion) FILTER (
        WHERE m.tipo_marcacion = 'DESCONOCIDA'
      ),
      COUNT(*) FILTER (
        WHERE m.tipo_marcacion = 'DESCONOCIDA'
      )::integer,
      COUNT(*)::integer
    INTO
      v_entrada_tipo,
      v_salida_tipo,
      v_primera_desconocida,
      v_ultima_desconocida,
      v_cantidad_desconocidas,
      v_total_marcaciones
    FROM public.tb_asistencia_marcacion m
    JOIN public.tb_asistencia_carga ca ON ca.id = m.id_carga
    WHERE m.id_colaborador = v_registro.id_colaborador
      AND m.estado_validacion = 'VALIDA'
      AND ca.estado_carga = 'CONFIRMADA'
      AND (
        (
          NOT v_registro.cruza_medianoche
          AND (m.fecha_hora_marcacion AT TIME ZONE v_carga.zona_horaria)::date
              = v_registro.fecha
        )
        OR (
          v_registro.cruza_medianoche
          AND m.fecha_hora_marcacion >= v_entrada_programada - INTERVAL '6 hours'
          AND m.fecha_hora_marcacion <= v_salida_programada + INTERVAL '6 hours'
        )
      );

    v_entrada_real := COALESCE(
      v_entrada_tipo,
      CASE
        WHEN v_cantidad_desconocidas >= 2 THEN v_primera_desconocida
        ELSE NULL
      END
    );
    v_salida_real := COALESCE(
      v_salida_tipo,
      CASE
        WHEN v_cantidad_desconocidas >= 2 THEN v_ultima_desconocida
        ELSE NULL
      END
    );
    v_estado_dia := NULL;
    v_observacion := NULL;

    IF v_entrada_real IS NOT NULL
       AND v_salida_real IS NOT NULL
       AND v_salida_real < v_entrada_real THEN
      v_salida_real := NULL;
      v_estado_dia := 'PENDIENTE';
      v_observacion := 'La salida identificada es anterior a la entrada';
    END IF;

    IF v_estado_dia = 'PENDIENTE' THEN
      NULL;
    ELSIF v_total_marcaciones = 0 AND v_registro.fecha = ANY(v_registro.fechas_no_laborables) THEN
      v_estado_dia := 'DESCANSO';
      v_observacion := 'Fecha no laborable del calendario de la matriz publicada';
    ELSIF v_total_marcaciones = 0 THEN
      v_estado_dia := 'AUSENTE';
      v_observacion := 'Sin marcaciones validas para la jornada programada';
    ELSIF v_entrada_real IS NOT NULL AND v_salida_real IS NOT NULL THEN
      v_estado_dia := 'COMPLETO';
      v_observacion := NULL;
    ELSIF v_entrada_real IS NOT NULL THEN
      v_estado_dia := 'FALTA_SALIDA';
      v_observacion := 'Solo se identifico la marcacion de entrada';
    ELSIF v_salida_real IS NOT NULL THEN
      v_estado_dia := 'FALTA_ENTRADA';
      v_observacion := 'Solo se identifico la marcacion de salida';
    ELSE
      v_estado_dia := 'PENDIENTE';
      v_observacion := 'Marcacion sin tipo que requiere conciliacion manual';
    END IF;

    v_minutos_tardanza := public.f_private_asistencia_minutos_tardanza(
      v_entrada_programada, v_entrada_real, v_registro.minutos_tolerancia
    );
    v_minutos_extra := public.f_private_asistencia_minutos_extra(
      v_salida_programada, v_entrada_real, v_salida_real, v_estado_dia
    );

    v_minutos_trabajados := CASE
      WHEN v_entrada_real IS NULL OR v_salida_real IS NULL THEN 0
      ELSE GREATEST(
        FLOOR(EXTRACT(EPOCH FROM (v_salida_real - v_entrada_real)) / 60)::integer
          - v_registro.minutos_descanso,
        0
      )
    END;

    IF EXISTS (
      SELECT 1
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = v_registro.id_colaborador
        AND aj.fecha = v_registro.fecha
        AND aj.fuente NOT IN ('HUELLERO', 'MIGRACION')
    ) THEN
      v_omitidas := v_omitidas + 1;
      CONTINUE;
    END IF;

    INSERT INTO public.tb_asistencia_jornada (
      id_colaborador,
      id_asignacion,
      id_carga,
      fecha,
      entrada_programada,
      salida_programada,
      entrada_real,
      salida_real,
      minutos_tardanza,
      minutos_extra,
      minutos_trabajados,
      estado_dia,
      fuente,
      version,
      observacion,
      id_usuario,
      horario_snapshot
    ) VALUES (
      v_registro.id_colaborador,
      v_registro.id_asignacion,
      p_id_carga,
      v_registro.fecha,
      v_entrada_programada,
      v_salida_programada,
      v_entrada_real,
      v_salida_real,
      v_minutos_tardanza,
      v_minutos_extra,
      v_minutos_trabajados,
      v_estado_dia,
      'HUELLERO',
      1,
      v_observacion,
      p_id_usuario,
      v_registro.horario_snapshot
    )
    ON CONFLICT (id_colaborador, fecha) DO UPDATE
    SET id_asignacion = EXCLUDED.id_asignacion,
        id_carga = EXCLUDED.id_carga,
        entrada_programada = EXCLUDED.entrada_programada,
        salida_programada = EXCLUDED.salida_programada,
        entrada_real = EXCLUDED.entrada_real,
        salida_real = EXCLUDED.salida_real,
        minutos_tardanza = EXCLUDED.minutos_tardanza,
        minutos_extra = EXCLUDED.minutos_extra,
        minutos_trabajados = EXCLUDED.minutos_trabajados,
        estado_dia = EXCLUDED.estado_dia,
        fuente = EXCLUDED.fuente,
        version = public.tb_asistencia_jornada.version + 1,
        observacion = EXCLUDED.observacion,
        id_usuario = EXCLUDED.id_usuario,
        horario_snapshot = EXCLUDED.horario_snapshot,
        fecha_actualizacion = now()
    WHERE public.tb_asistencia_jornada.fuente IN ('HUELLERO', 'MIGRACION');

    GET DIAGNOSTICS v_afectadas = ROW_COUNT;
    IF v_afectadas = 0 THEN
      v_omitidas := v_omitidas + 1;
    ELSIF EXISTS (
      SELECT 1
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = v_registro.id_colaborador
        AND aj.fecha = v_registro.fecha
        AND aj.version > 1
    ) THEN
      v_actualizadas := v_actualizadas + 1;
    ELSE
      v_insertadas := v_insertadas + 1;
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'jornadas_insertadas', v_insertadas,
    'jornadas_actualizadas', v_actualizadas,
    'jornadas_omitidas', v_omitidas,
    'minutos_extra_calculados', true,
    'observacion', 'Minutos posteriores a la salida; valorizacion sujeta a regla publicada y aprobacion de liquidacion'
  );
END;
$function$

CREATE OR REPLACE FUNCTION public.f_private_compensacion_horario_asignacion(p_id_asignacion bigint, p_fecha date)
 RETURNS tb_compensacion_jornada
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_jornada public.tb_asistencia_jornada%ROWTYPE;
  v_horario public.tb_compensacion_jornada%ROWTYPE; v_id_jornada bigint; v_zona text;
BEGIN
  SELECT id_jornada INTO v_id_jornada FROM public.tb_compensacion_asignacion WHERE id = p_id_asignacion;
  SELECT * INTO v_jornada FROM public.tb_asistencia_jornada
  WHERE id_asignacion = p_id_asignacion AND fecha = p_fecha;
  IF v_jornada.horario_snapshot IS NOT NULL THEN
    SELECT * INTO v_horario FROM jsonb_populate_record(NULL::public.tb_compensacion_jornada, v_jornada.horario_snapshot);
    RETURN v_horario;
  END IF;
  v_horario := public.f_private_compensacion_jornada_fecha(v_id_jornada,p_fecha);
  -- Compatibilidad: horas ya programadas prevalecen sobre el catalogo.
  SELECT zona_horaria INTO v_zona FROM public.tb_asistencia_carga WHERE id = v_jornada.id_carga;
  v_zona := COALESCE(v_zona,'America/Lima');
  IF v_jornada.entrada_programada IS NOT NULL THEN
    v_horario.hora_entrada := (v_jornada.entrada_programada AT TIME ZONE v_zona)::time;
  END IF;
  IF v_jornada.salida_programada IS NOT NULL THEN
    v_horario.hora_salida := (v_jornada.salida_programada AT TIME ZONE v_zona)::time;
  END IF;
  IF v_jornada.entrada_programada IS NOT NULL AND v_jornada.salida_programada IS NOT NULL THEN
    v_horario.cruza_medianoche := (v_jornada.salida_programada AT TIME ZONE v_zona)::date
      > (v_jornada.entrada_programada AT TIME ZONE v_zona)::date;
  END IF;
  RETURN v_horario;
END;
$function$

CREATE OR REPLACE FUNCTION public.f_private_compensacion_jornada_fecha(p_id_jornada bigint, p_fecha date)
 RETURNS tb_compensacion_jornada
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_snapshot jsonb; v_horario public.tb_compensacion_jornada%ROWTYPE;
BEGIN
  SELECT hv.horario_snapshot INTO v_snapshot FROM public.tb_compensacion_jornada_vigencia hv
  WHERE hv.id_jornada = p_id_jornada AND hv.fecha_desde <= p_fecha
  ORDER BY hv.fecha_desde DESC, hv.id DESC LIMIT 1;
  IF v_snapshot IS NOT NULL THEN
    SELECT * INTO v_horario FROM jsonb_populate_record(NULL::public.tb_compensacion_jornada, v_snapshot);
  ELSE
    SELECT * INTO v_horario FROM public.tb_compensacion_jornada WHERE id = p_id_jornada;
  END IF;
  RETURN v_horario;
END;
$function$

CREATE OR REPLACE FUNCTION public.f_private_compensacion_jornada_tramos(p_id_jornada bigint)
 RETURNS TABLE(fecha_inicio date, fecha_fin date)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH fechas AS (
    SELECT DISTINCT fecha_desde FROM public.tb_compensacion_jornada_vigencia WHERE id_jornada = p_id_jornada
  )
  SELECT fecha_desde, lead(fecha_desde) OVER(ORDER BY fecha_desde) - 1 FROM fechas
  UNION ALL
  SELECT '-infinity'::date,NULL::date WHERE NOT EXISTS(SELECT 1 FROM fechas);
$function$

CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_simular(p_id_periodo bigint, p_id_colaborador bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
WITH periodo AS (
  SELECT *
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo
), colaborador AS (
  SELECT *
  FROM public.tb_compensacion_colaborador
  WHERE id = p_id_colaborador
), tramos_base AS (
  SELECT
    a.id AS id_asignacion,
    a.id_cargo,
    a.id_sucursal,
    a.id_jornada,
    a.id_plan,
    pv.id AS id_plan_version,
    GREATEST(a.fecha_inicio, pv.fecha_inicio, hv.fecha_inicio, pe.fecha_inicio, c.fecha_ingreso) AS fecha_inicio,
    LEAST(
      COALESCE(a.fecha_fin, pe.fecha_fin),
      COALESCE(pv.fecha_fin, pe.fecha_fin),
      COALESCE(hv.fecha_fin, pe.fecha_fin),
      pe.fecha_fin,
      COALESCE(c.fecha_cese, pe.fecha_fin)
    ) AS fecha_fin,
    ca.codigo AS cargo_codigo,
    ca.nombre AS cargo_nombre,
    s.nombre AS sucursal_nombre,
    j.codigo AS jornada_codigo,
    j.nombre AS jornada_nombre,
    j.dias_semana AS jornada_dias_semana,
    public.f_private_compensacion_calendario_asignacion(
      a.id, GREATEST(a.fecha_inicio, pv.fecha_inicio, hv.fecha_inicio, pe.fecha_inicio, c.fecha_ingreso)
    ) AS fechas_no_laborables,
    GREATEST(FLOOR(EXTRACT(EPOCH FROM (
      (DATE '2000-01-01' + CASE WHEN j.cruza_medianoche THEN 1 ELSE 0 END + j.hora_salida)
      - (DATE '2000-01-01' + j.hora_entrada)
    )) / 60)::integer - j.minutos_descanso, 0) AS minutos_ordinarios,
    pl.codigo AS plan_codigo,
    pl.nombre AS plan_nombre,
    pv.numero_version
  FROM periodo pe
  JOIN colaborador c ON true
  JOIN public.tb_compensacion_asignacion a
    ON a.id_colaborador = c.id
   AND a.fecha_inicio <= pe.fecha_fin
   AND (a.fecha_fin IS NULL OR a.fecha_fin >= pe.fecha_inicio)
  JOIN LATERAL public.f_private_compensacion_configuracion_tramos(a.id_plan) pv
    ON true
   AND pv.fecha_inicio <= pe.fecha_fin
   AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= pe.fecha_inicio)
  JOIN public.tb_compensacion_cargo ca ON ca.id = a.id_cargo
  JOIN public.tb_sucursal s ON s.id = a.id_sucursal
  JOIN LATERAL public.f_private_compensacion_jornada_tramos(a.id_jornada) hv
    ON hv.fecha_inicio <= pe.fecha_fin AND (hv.fecha_fin IS NULL OR hv.fecha_fin >= pe.fecha_inicio)
  CROSS JOIN LATERAL public.f_private_compensacion_jornada_fecha(a.id_jornada,
    GREATEST(a.fecha_inicio,pv.fecha_inicio,hv.fecha_inicio,pe.fecha_inicio,c.fecha_ingreso)) j
  JOIN public.tb_compensacion_plan pl ON pl.id = a.id_plan
), tramos AS (
  SELECT
    tb.*,
    (tb.fecha_fin - tb.fecha_inicio + 1)::integer AS dias_calendario,
    public.f_private_compensacion_dias_programados(
      pe.fecha_inicio, pe.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
    ) AS dias_laborables_periodo,
    public.f_private_compensacion_dias_programados(
      tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
    ) AS dias_laborables_tramo,
    CASE WHEN tb.cargo_codigo = 'ASISTENTE_VIRTUAL_PAGOS' THEN
      public.f_private_compensacion_dias_programados(
        tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
      )::numeric
    ELSE (
      SELECT COUNT(*)::numeric
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = p_id_colaborador
        AND aj.id_asignacion = tb.id_asignacion
        AND aj.fecha BETWEEN tb.fecha_inicio AND tb.fecha_fin
        AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(tb.jornada_dias_semana)
        AND NOT (aj.fecha = ANY(tb.fechas_no_laborables))
        AND aj.estado_dia IN ('COMPLETO', 'JUSTIFICADO', 'VACACIONES', 'LICENCIA')
    ) END AS dias_pagables_laborables,
    CASE WHEN tb.cargo_codigo = 'ASISTENTE_VIRTUAL_PAGOS' THEN
      public.f_private_compensacion_dias_programados(
        tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
      )::numeric
    ELSE COALESCE((
      SELECT COUNT(*)::numeric
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = p_id_colaborador
        AND aj.id_asignacion = tb.id_asignacion
        AND aj.fecha BETWEEN tb.fecha_inicio AND tb.fecha_fin
        AND aj.estado_dia IN (
          'COMPLETO', 'JUSTIFICADO', 'VACACIONES', 'LICENCIA'
        )
    ), 0) END AS dias_pagables
  FROM tramos_base tb
  CROSS JOIN periodo pe
  WHERE tb.fecha_fin >= tb.fecha_inicio
), reglas_sueldo AS (
  SELECT
    t.*,
    r.id AS id_regla,
    r.id_concepto,
    r.tipo_calculo,
    r.monto,
    r.configuracion AS regla_configuracion,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza
  FROM tramos t
  LEFT JOIN LATERAL (
    SELECT regla.*
    FROM public.f_private_compensacion_reglas_fecha(t.id_plan, t.fecha_inicio) regla
    JOIN public.tb_compensacion_concepto concepto
      ON concepto.id = regla.id_concepto
    JOIN public.tb_estado es ON es.id = regla.id_estado
    WHERE concepto.categoria = 'SUELDO'
      AND (regla.id_cargo IS NULL OR regla.id_cargo = t.id_cargo)
      AND (regla.id_sucursal IS NULL OR regla.id_sucursal = t.id_sucursal)
      AND UPPER(es.nombre) = 'ACTIVO'
    ORDER BY
      ((regla.id_cargo IS NOT NULL)::integer +
       (regla.id_sucursal IS NOT NULL)::integer) DESC,
      regla.prioridad DESC,
      regla.id DESC
    LIMIT 1
  ) r ON true
  LEFT JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
), detalle_sueldo AS (
  SELECT jsonb_build_object(
    'id_asignacion', rs.id_asignacion,
    'id_plan_version', rs.id_plan_version,
    'fecha_inicio_tramo', rs.fecha_inicio,
    'fecha_fin_tramo', rs.fecha_fin,
    'id_concepto', rs.id_concepto,
    'id_regla', rs.id_regla,
    'tipo_origen', 'ASIGNACION',
    'clave_origen', 'SUELDO:' || rs.id_asignacion || ':' || rs.id_plan_version || ':' || rs.fecha_inicio,
    'id_evento', NULL,
    'id_jornada', NULL,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', rs.concepto_codigo,
    'concepto_nombre', rs.concepto_nombre,
    'categoria', rs.categoria,
    'naturaleza', rs.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', rs.tipo_calculo,
      'monto', rs.monto,
      'configuracion', rs.regla_configuracion,
      'id_plan_version', rs.id_plan_version
    ),
    'formula_snapshot', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN 'monto * dias_pagables'
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN 'monto / dias_laborables_periodo * dias_pagables_laborables'
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN 'monto / divisor_dias * dias_pagables'
      ELSE 'monto * dias_calendario_tramo / dias_calendario_periodo'
    END,
    'base_calculo', rs.monto,
    'cantidad', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.dias_pagables
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.dias_pagables_laborables
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.dias_pagables
      ELSE rs.dias_calendario
    END,
    'tarifa', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.monto
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.monto / NULLIF(rs.dias_laborables_periodo, 0)
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.monto / NULLIF(COALESCE(
          CASE
            WHEN rs.regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
              THEN (rs.regla_configuracion ->> 'divisor_dias')::numeric
            ELSE NULL
          END,
          EXTRACT(day FROM pe.fecha_fin)::numeric
        ), 0)
      ELSE rs.monto / EXTRACT(day FROM pe.fecha_fin)::numeric
    END,
    'importe', ROUND(CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.monto * rs.dias_pagables
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.monto / NULLIF(rs.dias_laborables_periodo, 0) * rs.dias_pagables_laborables
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.monto / NULLIF(COALESCE(
          CASE
            WHEN rs.regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
              THEN (rs.regla_configuracion ->> 'divisor_dias')::numeric
            ELSE NULL
          END,
          EXTRACT(day FROM pe.fecha_fin)::numeric
        ), 0) * rs.dias_pagables
      ELSE rs.monto * rs.dias_calendario / EXTRACT(day FROM pe.fecha_fin)::numeric
    END, 2),
    'datos_origen', jsonb_build_object(
      'dias_calendario', rs.dias_calendario,
      'dias_pagables', rs.dias_pagables,
      'dias_laborables_periodo', rs.dias_laborables_periodo,
      'dias_laborables_tramo', rs.dias_laborables_tramo,
      'dias_pagables_laborables', rs.dias_pagables_laborables,
      'requiere_huellero', rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS',
      'fechas_no_laborables', rs.fechas_no_laborables,
      'cargo', rs.cargo_nombre,
      'sucursal', rs.sucursal_nombre,
      'plan', rs.plan_nombre
    )
  ) AS linea
  FROM reglas_sueldo rs
  CROSS JOIN periodo pe
  WHERE rs.id_regla IS NOT NULL
    AND rs.tipo_calculo IN ('FIJO', 'POR_DIA')
    AND COALESCE(
      rs.regla_configuracion ->> 'metodo_prorrateo',
      'DIAS_CALENDARIO'
    ) IN ('DIAS_CALENDARIO', 'DIAS_PAGABLES', 'DIAS_LABORABLES')
), reglas_asistencia AS (
  SELECT DISTINCT ON (aj.id, co.id)
    t.id_asignacion,
    t.id_plan_version,
    t.fecha_inicio,
    t.fecha_fin,
    aj.id AS id_jornada_asistencia,
    aj.fecha,
    aj.minutos_tardanza,
    aj.minutos_extra,
    aj.estado_dia,
    rs.monto AS sueldo_mensual,
    rs.tipo_calculo AS sueldo_tipo_calculo,
    t.dias_laborables_periodo,
    CASE WHEN aj.horario_snapshot IS NOT NULL THEN
      GREATEST(COALESCE(FLOOR(EXTRACT(EPOCH FROM (aj.salida_programada-aj.entrada_programada))/60)::integer
        - (aj.horario_snapshot->>'minutos_descanso')::integer,t.minutos_ordinarios),0)
      ELSE t.minutos_ordinarios END AS minutos_ordinarios,
    r.id,
    r.id_concepto,
    r.id_cargo,
    r.id_sucursal,
    r.tipo_calculo,
    r.monto,
    r.porcentaje,
    r.valor_minimo,
    r.valor_maximo,
    r.tope_importe,
    r.prioridad,
    r.configuracion,
    r.id_estado,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza,
    CASE r.configuracion ->> 'fuente_asistencia'
      WHEN 'MINUTOS_TARDANZA' THEN aj.minutos_tardanza::numeric
      WHEN 'MINUTOS_EXTRA' THEN CASE WHEN aj.estado_dia = 'COMPLETO' THEN aj.minutos_extra::numeric ELSE 0 END
      ELSE 0::numeric
    END AS cantidad_origen
  FROM tramos t
  JOIN reglas_sueldo rs ON rs.id_asignacion = t.id_asignacion
    AND rs.id_plan_version = t.id_plan_version AND rs.fecha_inicio = t.fecha_inicio
  JOIN public.tb_asistencia_jornada aj
    ON aj.id_asignacion = t.id_asignacion
   AND aj.id_colaborador = p_id_colaborador
   AND aj.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
  CROSS JOIN LATERAL public.f_private_compensacion_reglas_fecha(t.id_plan, aj.fecha) r
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  WHERE r.configuracion ->> 'fuente_asistencia' IN (
      'MINUTOS_TARDANZA', 'MINUTOS_EXTRA'
    )
    AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
    AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
    AND UPPER(es.nombre) = 'ACTIVO'
    AND t.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(t.jornada_dias_semana)
    AND NOT (aj.fecha = ANY(t.fechas_no_laborables))
  ORDER BY aj.id, co.id,
    ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC, r.id DESC
), detalle_asistencia AS (
  SELECT jsonb_build_object(
    'id_asignacion', ra.id_asignacion,
    'id_plan_version', ra.id_plan_version,
    'fecha_inicio_tramo', ra.fecha_inicio,
    'fecha_fin_tramo', ra.fecha_fin,
    'id_concepto', ra.id_concepto,
    'id_regla', ra.id,
    'tipo_origen', 'ASISTENCIA',
    'clave_origen', 'ASISTENCIA:' || ra.id_jornada_asistencia || ':' || ra.id_concepto,
    'id_evento', NULL,
    'id_jornada', ra.id_jornada_asistencia,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', ra.concepto_codigo,
    'concepto_nombre', ra.concepto_nombre,
    'categoria', ra.categoria,
    'naturaleza', ra.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', ra.tipo_calculo,
      'monto', ra.monto,
      'configuracion', ra.configuracion
    ),
    'formula_snapshot', CASE WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
      THEN 'valor_minuto_ordinario * (minutos_primer_tramo * (1+recargo_primero/100) + minutos_siguientes * (1+recargo_siguiente/100))'
      ELSE 'monto * cantidad_asistencia' END,
    'base_calculo', ra.cantidad_origen,
    'cantidad', ra.cantidad_origen,
    'tarifa', CASE WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
      THEN ra.sueldo_mensual / NULLIF(ra.dias_laborables_periodo * ra.minutos_ordinarios, 0)
      ELSE ra.monto END,
    'importe', ROUND(CASE
      WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS' THEN
        public.f_private_compensacion_importe_extra(ra.cantidad_origen::integer,
          ra.sueldo_mensual / NULLIF(ra.dias_laborables_periodo * ra.minutos_ordinarios, 0), ra.configuracion)
      WHEN ra.tipo_calculo = 'FIJO' THEN ra.monto
      ELSE ra.monto * ra.cantidad_origen
    END, 2),
    'datos_origen', jsonb_build_object(
      'fecha', ra.fecha,
      'estado_dia', ra.estado_dia,
      'minutos_tardanza', ra.minutos_tardanza,
      'minutos_extra', ra.minutos_extra,
      'sueldo_mensual', ra.sueldo_mensual,
      'dias_laborables_periodo', ra.dias_laborables_periodo,
      'minutos_ordinarios', ra.minutos_ordinarios
    )
  ) AS linea
  FROM reglas_asistencia ra
  WHERE ra.cantidad_origen > 0
    AND ra.tipo_calculo IN ('FIJO', 'POR_MINUTO', 'POR_UNIDAD')
    AND (ra.configuracion ->> 'metodo_extra' IS DISTINCT FROM 'RECARGO_TRAMOS'
      OR (ra.sueldo_tipo_calculo = 'FIJO' AND ra.sueldo_mensual > 0
        AND ra.dias_laborables_periodo > 0 AND ra.minutos_ordinarios > 0))
), operaciones_pagadas AS (
  SELECT
    op.*,
    COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
      AS fecha_atribucion,
    GREATEST(COALESCE(op.monto_deposito_cliente, 0), 0)::numeric
      AS base_operacion
  FROM periodo pe
  JOIN public.tb_operacion_proceso op
    ON UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
   AND (
     COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
     AT TIME ZONE pe.zona_horaria
   )::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
  WHERE NOT EXISTS (
    SELECT 1
    FROM public.tb_operacion_proceso_eliminada oe
    WHERE oe.id_operacion_proceso = op.id
  )
), fuentes_operacion AS (
  SELECT
    op.id AS id_operacion,
    op.fecha_atribucion,
    op.base_operacion,
    op.codigo_operacion_deposito_cliente,
    op.id_cliente,
    op.dni_cliente,
    op.nombre_cliente,
    op.tipo_servicio,
    'OPERACION_PAGADA_GESTOR'::text AS fuente_operacion
  FROM operaciones_pagadas op
  JOIN colaborador c
    ON COALESCE(op.id_usuario_gestor, op.id_usuario) = c.id_usuario

  UNION ALL

  SELECT
    primera.id AS id_operacion,
    primera.fecha_atribucion,
    GREATEST(COALESCE(primera.monto_deposito_cliente, 0), 0)::numeric,
    primera.codigo_operacion_deposito_cliente,
    primera.id_cliente,
    primera.dni_cliente,
    primera.nombre_cliente,
    primera.tipo_servicio,
    'CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'::text
  FROM periodo pe
  JOIN colaborador c ON c.id_usuario IS NOT NULL
  JOIN public.tb_cliente cli ON cli.id_usuario = c.id_usuario
  JOIN LATERAL (
    SELECT
      op.*,
      COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
        AS fecha_atribucion
    FROM public.tb_operacion_proceso op
    WHERE op.id_cliente = cli.id
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_operacion_proceso_eliminada oe
        WHERE oe.id_operacion_proceso = op.id
      )
      AND COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
        >= cli.fecha_registro
      AND COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
        <= cli.fecha_registro + INTERVAL '7 days'
    ORDER BY
      COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro),
      op.id
    LIMIT 1
  ) primera ON true
  WHERE (
    primera.fecha_atribucion AT TIME ZONE pe.zona_horaria
  )::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
), reglas_operacion AS (
  SELECT DISTINCT ON (fo.id_operacion, r.id_concepto)
    t.id_asignacion,
    t.id_plan_version,
    t.fecha_inicio,
    t.fecha_fin,
    fo.*,
    r.id AS id_regla,
    r.id_concepto,
    r.tipo_calculo,
    r.monto,
    r.porcentaje,
    r.tope_importe,
    r.configuracion,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza
  FROM fuentes_operacion fo
  JOIN tramos t
    ON (fo.fecha_atribucion AT TIME ZONE (
      SELECT zona_horaria FROM periodo LIMIT 1
    ))::date BETWEEN t.fecha_inicio AND t.fecha_fin
  JOIN LATERAL public.f_private_compensacion_reglas_fecha(t.id_plan, t.fecha_inicio) r
    ON r.configuracion ->> 'fuente_operacion' = fo.fuente_operacion
   AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
   AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  WHERE UPPER(BTRIM(es.nombre)) = 'ACTIVO'
    AND co.naturaleza = 'INGRESO'
    AND co.categoria IN ('BONO', 'COMISION')
    AND r.tipo_calculo IN ('FIJO', 'POR_UNIDAD', 'PORCENTAJE')
    AND (r.valor_minimo IS NULL OR fo.base_operacion >= r.valor_minimo)
    AND (r.valor_maximo IS NULL OR fo.base_operacion <= r.valor_maximo)
  ORDER BY
    fo.id_operacion,
    r.id_concepto,
    ((r.id_cargo IS NOT NULL)::integer +
     (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC,
    r.id DESC
), detalle_operaciones AS (
  SELECT jsonb_build_object(
    'id_asignacion', ro.id_asignacion,
    'id_plan_version', ro.id_plan_version,
    'fecha_inicio_tramo', ro.fecha_inicio,
    'fecha_fin_tramo', ro.fecha_fin,
    'id_concepto', ro.id_concepto,
    'id_regla', ro.id_regla,
    'tipo_origen', 'OPERACION',
    'clave_origen', 'OPERACION:' || ro.id_operacion || ':REGLA:' || ro.id_regla,
    'id_evento', NULL,
    'id_jornada', NULL,
    'id_operacion', ro.id_operacion,
    'id_excepcion', NULL,
    'concepto_codigo', ro.concepto_codigo,
    'concepto_nombre', ro.concepto_nombre,
    'categoria', ro.categoria,
    'naturaleza', ro.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', ro.tipo_calculo,
      'monto', ro.monto,
      'porcentaje', ro.porcentaje,
      'tope_importe', ro.tope_importe,
      'configuracion', ro.configuracion
    ),
    'formula_snapshot', CASE ro.tipo_calculo
      WHEN 'PORCENTAJE' THEN 'monto_deposito_cliente * porcentaje / 100'
      ELSE 'monto fijo por operacion elegible'
    END,
    'base_calculo', ro.base_operacion,
    'cantidad', 1,
    'tarifa', CASE
      WHEN ro.tipo_calculo = 'PORCENTAJE' THEN ro.porcentaje
      ELSE ro.monto
    END,
    'importe', ROUND(LEAST(
      calculo.importe_calculado,
      COALESCE(ro.tope_importe, calculo.importe_calculado)
    ), 2),
    'datos_origen', jsonb_build_object(
      'fuente_operacion', ro.fuente_operacion,
      'fecha_atribucion', ro.fecha_atribucion,
      'codigo_operacion', ro.codigo_operacion_deposito_cliente,
      'id_cliente', ro.id_cliente,
      'dni_cliente', ro.dni_cliente,
      'nombre_cliente', ro.nombre_cliente,
      'tipo_servicio', ro.tipo_servicio,
      'monto_deposito_cliente', ro.base_operacion
    )
  ) AS linea
  FROM reglas_operacion ro
  CROSS JOIN LATERAL (
    SELECT CASE
      WHEN ro.tipo_calculo = 'PORCENTAJE'
        THEN ro.base_operacion * COALESCE(ro.porcentaje, 0) / 100
      ELSE COALESCE(ro.monto, 0)
    END AS importe_calculado
  ) calculo
  WHERE calculo.importe_calculado > 0
), detalle_eventos AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL,
    'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL,
    'fecha_fin_tramo', NULL,
    'id_concepto', co.id,
    'id_regla', ev.id_regla_aplicada,
    'tipo_origen', 'EVENTO',
    'clave_origen', 'EVENTO:' || ev.id,
    'id_evento', ev.id,
    'id_jornada', NULL,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', co.codigo,
    'concepto_nombre', co.nombre,
    'categoria', co.categoria,
    'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'importe aprobado del evento',
    'base_calculo', COALESCE(ev.base_calculo, 0),
    'cantidad', COALESCE(ev.cantidad, 1),
    'tarifa', COALESCE(ev.tarifa_aplicada, ev.importe_aprobado, 0),
    'importe', ev.importe_aprobado,
    'datos_origen', jsonb_build_object(
      'tipo_evento', te.codigo,
      'categoria_evento', te.categoria,
      'fecha_evento', ev.fecha_evento,
      'evidencia', ev.evidencia
    )
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_beneficiario = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co ON co.id = te.id_concepto
  WHERE te.categoria NOT IN ('PENALIDAD', 'AUDITORIA_PAGO')
), detalle_incidencia_descuento AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', (ev.criterios_validacion_snapshot ->> 'id_concepto_descuento')::bigint,
    'id_regla', NULL, 'tipo_origen', 'EVENTO',
    'clave_origen', 'INCIDENCIA_DESCUENTO:' || ev.id,
    'id_evento', ev.id, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'descuento aprobado de incidencia',
    'base_calculo', 1, 'cantidad', 1,
    'tarifa', ev.importe_aprobado, 'importe', ev.importe_aprobado,
    'datos_origen', jsonb_build_object('id_penalidad_tipo', ev.id_penalidad_tipo)
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_responsable = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co
    ON co.id = (ev.criterios_validacion_snapshot ->> 'id_concepto_descuento')::bigint
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
), detalle_incidencia_bono AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', (ev.criterios_validacion_snapshot ->> 'id_concepto_bono_reportante')::bigint,
    'id_regla', NULL, 'tipo_origen', 'EVENTO',
    'clave_origen', 'INCIDENCIA_BONO:' || ev.id,
    'id_evento', ev.id, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'bono aprobado al reportante',
    'base_calculo', 1, 'cantidad', 1,
    'tarifa', (ev.criterios_validacion_snapshot ->> 'importe_bono_reportante')::numeric,
    'importe', (ev.criterios_validacion_snapshot ->> 'importe_bono_reportante')::numeric,
    'datos_origen', jsonb_build_object('id_penalidad_tipo', ev.id_penalidad_tipo)
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_beneficiario = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co
    ON co.id = (ev.criterios_validacion_snapshot ->> 'id_concepto_bono_reportante')::bigint
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND COALESCE(
      NULLIF(ev.criterios_validacion_snapshot ->> 'importe_bono_reportante', '')::numeric,
      0
    ) > 0
), detalle_ajustes AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', aj.id_concepto, 'id_regla', NULL,
    'tipo_origen', 'AJUSTE', 'clave_origen', 'AJUSTE:' || aj.id,
    'id_evento', NULL, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', aj.naturaleza,
    'regla_snapshot', '{}'::jsonb, 'formula_snapshot', 'ajuste aprobado',
    'base_calculo', aj.monto, 'cantidad', 1, 'tarifa', aj.monto, 'importe', aj.monto,
    'datos_origen', jsonb_build_object('motivo', aj.motivo, 'evidencia', aj.evidencia)
  ) AS linea
  FROM public.tb_compensacion_ajuste aj
  JOIN public.tb_compensacion_concepto co ON co.id = aj.id_concepto
  WHERE aj.id_periodo_destino = p_id_periodo
    AND aj.id_colaborador = p_id_colaborador
    AND aj.estado_ajuste = 'APROBADO'
), detalles AS (
  SELECT linea FROM detalle_sueldo
  UNION ALL SELECT linea FROM detalle_asistencia
  UNION ALL SELECT linea FROM detalle_operaciones
  UNION ALL SELECT linea FROM detalle_eventos
  UNION ALL SELECT linea FROM detalle_incidencia_descuento
  UNION ALL SELECT linea FROM detalle_incidencia_bono
  UNION ALL SELECT linea FROM detalle_ajustes
), bloqueos AS (
  SELECT jsonb_build_object(
    'codigo', 'SIN_ASIGNACION',
    'mensaje', 'El colaborador no tiene tramos de asignacion con matriz publicada'
  ) AS bloqueo
  WHERE NOT EXISTS (SELECT 1 FROM tramos)

  UNION ALL
  SELECT jsonb_build_object('codigo', 'CALENDARIO_ANIO_PENDIENTE',
    'mensaje', 'El calendario de feriados de la regla no cubre el anio del periodo', 'id_regla', rs.id_regla)
  FROM reglas_sueldo rs CROSS JOIN periodo pe
  WHERE rs.regla_configuracion ? 'calendario_anio'
    AND rs.regla_configuracion ->> 'calendario_anio' IS DISTINCT FROM EXTRACT(year FROM pe.periodo)::integer::text

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'SIN_REGLA_SUELDO',
    'mensaje', 'Un tramo no tiene regla de sueldo FIJO o POR_DIA',
    'id_asignacion', id_asignacion,
    'id_plan_version', id_plan_version
  )
  FROM reglas_sueldo
  WHERE id_regla IS NULL
     OR tipo_calculo NOT IN ('FIJO', 'POR_DIA')
     OR COALESCE(
       regla_configuracion ->> 'metodo_prorrateo',
       'DIAS_CALENDARIO'
     ) NOT IN ('DIAS_CALENDARIO', 'DIAS_PAGABLES', 'DIAS_LABORABLES')
     OR (
       regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
       AND (tipo_calculo <> 'FIJO' OR dias_laborables_periodo <= 0)
     )
     OR (
       COALESCE(
         regla_configuracion ->> 'metodo_prorrateo',
         'DIAS_CALENDARIO'
       ) = 'DIAS_PAGABLES'
       AND regla_configuracion ? 'divisor_dias'
       AND (
         regla_configuracion ->> 'divisor_dias' !~ '^[0-9]+([.][0-9]+)?$'
         OR CASE
           WHEN regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
             THEN (regla_configuracion ->> 'divisor_dias')::numeric <= 0
           ELSE true
         END
       )
     )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_INCOMPLETA',
    'mensaje', 'Faltan jornadas consolidadas para un tramo con prorrateo por asistencia',
    'id_asignacion', rs.id_asignacion,
    'jornadas_esperadas', esperado.jornadas_esperadas,
    'jornadas_registradas', esperado.jornadas_registradas
  )
  FROM reglas_sueldo rs
  JOIN LATERAL (
    SELECT
      (
        SELECT COUNT(*)
        FROM generate_series(rs.fecha_inicio, rs.fecha_fin, INTERVAL '1 day') gs
        JOIN public.tb_compensacion_jornada jo ON jo.id = rs.id_jornada
        WHERE EXTRACT(isodow FROM gs)::smallint = ANY(jo.dias_semana)
          AND NOT (gs::date = ANY(rs.fechas_no_laborables))
      ) AS jornadas_esperadas,
      (
        SELECT COUNT(*)
        FROM public.tb_asistencia_jornada aj
        WHERE aj.id_asignacion = rs.id_asignacion
          AND aj.id_colaborador = p_id_colaborador
          AND aj.fecha BETWEEN rs.fecha_inicio AND rs.fecha_fin
          AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(rs.jornada_dias_semana)
          AND NOT (aj.fecha = ANY(rs.fechas_no_laborables))
      ) AS jornadas_registradas
  ) esperado ON true
  WHERE COALESCE(
      rs.regla_configuracion ->> 'metodo_prorrateo',
      'DIAS_CALENDARIO'
    ) IN ('DIAS_PAGABLES', 'DIAS_LABORABLES')
    AND rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND esperado.jornadas_registradas < esperado.jornadas_esperadas

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_MARCACION_INCOMPLETA',
    'mensaje', 'Una marcacion incompleta requiere resolucion antes de liquidar',
    'id_asignacion', rs.id_asignacion,
    'id_jornada', aj.id,
    'fecha', aj.fecha,
    'estado_dia', aj.estado_dia
  )
  FROM reglas_sueldo rs
  JOIN public.tb_asistencia_jornada aj ON aj.id_asignacion = rs.id_asignacion
    AND aj.id_colaborador = p_id_colaborador
    AND aj.fecha BETWEEN rs.fecha_inicio AND rs.fecha_fin
  WHERE rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND (rs.tipo_calculo = 'POR_DIA'
      OR COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO')
        IN ('DIAS_PAGABLES', 'DIAS_LABORABLES'))
    AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(rs.jornada_dias_semana)
    AND NOT (aj.fecha = ANY(rs.fechas_no_laborables))
    AND aj.estado_dia IN ('FALTA_ENTRADA', 'FALTA_SALIDA', 'PENDIENTE')

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'REGLA_ASISTENCIA_NO_SOPORTADA',
    'mensaje', 'Una regla automatica de asistencia usa un tipo de calculo no soportado',
    'id_regla', id,
    'tipo_calculo', tipo_calculo
  )
  FROM reglas_asistencia
  WHERE tipo_calculo NOT IN ('FIJO', 'POR_MINUTO', 'POR_UNIDAD')
     OR (configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
       AND (sueldo_tipo_calculo IS DISTINCT FROM 'FIJO' OR sueldo_mensual IS NULL
         OR sueldo_mensual <= 0 OR dias_laborables_periodo <= 0 OR minutos_ordinarios <= 0))

  UNION ALL
  SELECT jsonb_build_object('codigo', 'TRABAJO_NO_LABORABLE_PENDIENTE',
    'mensaje', 'Hay trabajo registrado fuera del calendario; requiere evaluar compensacion o descanso',
    'id_jornada', aj.id, 'fecha', aj.fecha)
  FROM tramos t JOIN public.tb_asistencia_jornada aj ON aj.id_asignacion = t.id_asignacion
    AND aj.id_colaborador = p_id_colaborador AND aj.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
  WHERE t.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS' AND aj.estado_dia = 'COMPLETO'
    AND (aj.fecha = ANY(t.fechas_no_laborables)
      OR EXTRACT(isodow FROM aj.fecha)::smallint <> ALL(t.jornada_dias_semana))

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_PENDIENTE',
    'mensaje', 'Existen solicitudes de asistencia pendientes'
  )
  WHERE EXISTS (
    SELECT 1
    FROM public.tb_asistencia_solicitud so
    JOIN public.tb_asistencia_jornada aj ON aj.id = so.id_jornada
    JOIN periodo pe ON true
    WHERE so.id_colaborador = p_id_colaborador
      AND so.estado_solicitud = 'PENDIENTE'
      AND aj.fecha BETWEEN pe.fecha_inicio AND pe.fecha_fin
  )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'EVENTO_PENDIENTE',
    'mensaje', 'Existen eventos monetarios pendientes de decision'
  )
  WHERE EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    JOIN periodo pe ON true
    WHERE ev.periodo_imputacion = pe.periodo
      AND ev.estado_evento IN ('BORRADOR', 'PENDIENTE')
      AND p_id_colaborador IN (
        ev.id_colaborador_beneficiario,
        ev.id_colaborador_responsable
      )
      AND (
        te.id_concepto IS NOT NULL
        OR te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
      )
  )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'EXCEPCION_NO_IMPLEMENTADA',
    'mensaje', 'Existe una excepcion aprobada que requiere definir modo ADICION o REEMPLAZO',
    'id_excepcion', ex.id
  )
  FROM public.tb_compensacion_excepcion ex
  JOIN periodo pe ON true
  WHERE ex.id_colaborador = p_id_colaborador
    AND ex.estado_aprobacion = 'APROBADA'
    AND ex.fecha_inicio <= pe.fecha_fin
    AND (ex.fecha_fin IS NULL OR ex.fecha_fin >= pe.fecha_inicio)
), totales AS (
  SELECT
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'SUELDO' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_sueldo,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'BONO' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_bonos,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'COMISION' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_comisiones,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'naturaleza' = 'DESCUENTO'
    ), 0) AS total_descuentos
  FROM detalles
)
SELECT jsonb_build_object(
  'periodo', (SELECT to_jsonb(pe) FROM periodo pe),
  'colaborador', (SELECT jsonb_build_object(
    'id', c.id,
    'tipo_documento', c.tipo_documento,
    'numero_documento', c.numero_documento,
    'nombre_completo', c.nombre_completo
  ) FROM colaborador c),
  'tramos', COALESCE((SELECT jsonb_agg(jsonb_build_object(
    'id_asignacion', t.id_asignacion,
    'id_plan_version', t.id_plan_version,
    'fecha_inicio', t.fecha_inicio,
    'fecha_fin', t.fecha_fin,
    'dias_calendario', t.dias_calendario,
    'dias_pagables', t.dias_pagables,
    'dias_laborables_periodo', t.dias_laborables_periodo,
    'dias_laborables_tramo', t.dias_laborables_tramo,
    'dias_pagables_laborables', t.dias_pagables_laborables,
    'asignacion_snapshot', jsonb_build_object(
      'id_cargo', t.id_cargo, 'cargo_codigo', t.cargo_codigo, 'cargo_nombre', t.cargo_nombre,
      'id_sucursal', t.id_sucursal, 'sucursal_nombre', t.sucursal_nombre,
      'id_jornada', t.id_jornada, 'jornada_codigo', t.jornada_codigo,
      'jornada_nombre', t.jornada_nombre, 'id_plan', t.id_plan,
      'plan_codigo', t.plan_codigo, 'plan_nombre', t.plan_nombre,
      'numero_version', t.numero_version
    )
  ) ORDER BY t.fecha_inicio, t.id_asignacion) FROM tramos t), '[]'::jsonb),
  'detalles', COALESCE((SELECT jsonb_agg(linea ORDER BY linea ->> 'clave_origen') FROM detalles), '[]'::jsonb),
  'bloqueos', COALESCE((SELECT jsonb_agg(bloqueo) FROM bloqueos), '[]'::jsonb),
  'puede_calcular', NOT EXISTS (SELECT 1 FROM bloqueos),
  'total_sueldo', ROUND(t.total_sueldo, 2),
  'total_bonos', ROUND(t.total_bonos, 2),
  'total_comisiones', ROUND(t.total_comisiones, 2),
  'total_descuentos', ROUND(t.total_descuentos, 2),
  'total_pagar', ROUND(
    t.total_sueldo + t.total_bonos + t.total_comisiones - t.total_descuentos,
    2
  )
)
FROM totales t;
$function$


COMMIT;