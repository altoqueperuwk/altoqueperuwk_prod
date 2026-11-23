-- ============================================================================
-- COMPENSACIONES - MOTOR DE PRELIQUIDACION
-- ============================================================================
-- Objetivo:
--   Simular y persistir preliquidaciones versionadas y explicables. Consume
--   asignaciones, reglas publicadas, asistencia, eventos aprobados, incidencias
--   y ajustes, sin crear movimientos en caja.
--
-- Dependencias:
--   17.compensaciones_personal_configuracion.sql
--   18.compensaciones_asistencia_evidencias.sql
--   19.compensaciones_liquidaciones_cierres_reportes.sql
--   20.compensaciones_seguridad_personal_funciones.sql
--   22.compensaciones_matriz_funciones.sql
--   23.compensaciones_metas_excepciones_penalidades_funciones.sql
--   24.compensaciones_periodos_funciones.sql
--   25.compensaciones_asistencia_importacion_funciones.sql (puntualidad automática)
--   27.compensaciones_evidencias_funciones.sql
--   28.compensaciones_referidos_funciones.sql
--   29.compensaciones_incidencias_funciones.sql
-- ============================================================================

-- ============================================================================
-- 1. ALCANCE DE LIQUIDACIONES
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_validar_alcance(
  p_id_colaborador bigint,
  p_accion character varying,
  p_fecha_referencia date
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_colaborador WHERE id = p_id_colaborador
  ) THEN
    RAISE EXCEPTION 'El colaborador no existe';
  END IF;

  v_contexto := public.f_private_compensacion_contexto('LIQUIDACIONES', p_accion);
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  IF v_alcance = 'PROPIO'
     AND p_id_colaborador IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Solo puede consultar su propia liquidacion';
  END IF;

  IF v_alcance = 'SEDE' AND NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_asignacion a
    WHERE a.id_colaborador = p_id_colaborador
      AND a.id_sucursal = v_id_sucursal_alcance
      AND a.fecha_inicio <= (
        date_trunc('month', p_fecha_referencia)::date + INTERVAL '1 month - 1 day'
      )::date
      AND (
        a.fecha_fin IS NULL
        OR a.fecha_fin >= date_trunc('month', p_fecha_referencia)::date
      )
  ) THEN
    RAISE EXCEPTION 'El colaborador no pertenece a su sede autorizada';
  END IF;

  RETURN v_contexto;
END;
$$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_liquidacion_validar_alcance(
  bigint, character varying, date
) FROM PUBLIC, anon, authenticated;

-- ============================================================================
-- 2. SIMULADOR PRIVADO (FUENTE UNICA DEL CALCULO)
-- ============================================================================

-- Calendario programado, sin dependencia de zona horaria de la sesion.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_dias_laborables(
  p_fecha_inicio date,
  p_fecha_fin date,
  p_dias_semana smallint[]
)
RETURNS integer
LANGUAGE sql
IMMUTABLE
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
  SELECT COUNT(*)::integer
  FROM generate_series(p_fecha_inicio::timestamp, p_fecha_fin::timestamp, INTERVAL '1 day') dia
  WHERE EXTRACT(isodow FROM dia)::smallint = ANY(p_dias_semana);
$$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_dias_laborables(
  date, date, smallint[]
) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_dias_programados(
  p_inicio date, p_fin date, p_dias smallint[], p_excluidos date[]
)
RETURNS integer LANGUAGE sql IMMUTABLE SECURITY DEFINER
SET search_path = pg_catalog
AS $$
  SELECT COUNT(*)::integer
  FROM generate_series(p_inicio::timestamp, p_fin::timestamp, INTERVAL '1 day') d
  WHERE EXTRACT(isodow FROM d)::smallint = ANY(p_dias)
    AND NOT (d::date = ANY(COALESCE(p_excluidos, ARRAY[]::date[])));
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_dias_programados(date,date,smallint[],date[])
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_importe_extra(
  p_minutos integer, p_valor_minuto numeric, p_configuracion jsonb
)
RETURNS numeric LANGUAGE plpgsql IMMUTABLE SECURITY DEFINER
SET search_path = pg_catalog
AS $$
DECLARE v_limite integer; v_primero numeric; v_siguiente numeric;
BEGIN
  PERFORM public.f_private_compensacion_validar_configuracion_asistencia(p_configuracion);
  IF p_minutos IS NULL OR p_minutos <= 0 THEN RETURN 0; END IF;
  IF p_valor_minuto IS NULL OR p_valor_minuto <= 0 THEN
    RAISE EXCEPTION 'Las horas extra requieren valor minuto ordinario positivo';
  END IF;
  v_limite := COALESCE((p_configuracion ->> 'limite_primer_tramo')::integer, 120);
  v_primero := 1 + COALESCE((p_configuracion ->> 'recargo_primero')::numeric, 25) / 100;
  v_siguiente := 1 + COALESCE((p_configuracion ->> 'recargo_siguiente')::numeric, 35) / 100;
  RETURN ROUND(p_valor_minuto * (
    LEAST(p_minutos, v_limite) * v_primero + GREATEST(p_minutos - v_limite, 0) * v_siguiente
  ), 2);
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_importe_extra(integer,numeric,jsonb)
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_meta_repartir_bolsa(
  p_bolsa numeric,p_poblacion integer,p_posicion integer
)
RETURNS numeric LANGUAGE plpgsql IMMUTABLE SECURITY DEFINER SET search_path=pg_catalog
AS $$
DECLARE centavos bigint; base bigint; sobrantes bigint;
BEGIN
  IF p_bolsa IS NULL OR p_bolsa<0 OR p_poblacion IS NULL OR p_poblacion<1
     OR p_posicion IS NULL OR p_posicion<1 OR p_posicion>p_poblacion THEN
    RAISE EXCEPTION 'Bolsa o posición de reparto inválida';
  END IF;
  centavos:=round(p_bolsa*100)::bigint;
  base:=centavos/p_poblacion;
  sobrantes:=mod(centavos,p_poblacion);
  RETURN (base+CASE WHEN p_posicion<=sobrantes THEN 1 ELSE 0 END)::numeric/100;
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_meta_repartir_bolsa(numeric,integer,integer)
  FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_meta_area_calcular(p_id_periodo bigint,p_id_colaborador bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public
AS $$
DECLARE pe public.tb_compensacion_periodo%ROWTYPE; a public.tb_compensacion_asignacion%ROWTYPE;
  r public.tb_compensacion_regla%ROWTYPE; m jsonb; v_poblacion jsonb; v_n integer; v_rango integer;
  v_pendiente boolean; v_importe numeric; v_dias integer; v_umbral numeric;
BEGIN
  SELECT * INTO pe FROM public.tb_compensacion_periodo WHERE id=p_id_periodo;
  SELECT ax.* INTO a FROM public.tb_compensacion_asignacion ax
  JOIN public.tb_estado e ON e.id=ax.id_estado AND upper(e.nombre)='ACTIVO'
  WHERE ax.id_colaborador=p_id_colaborador AND ax.fecha_inicio<=pe.fecha_fin
    AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=pe.fecha_fin)
  ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1;
  IF a.id IS NULL OR a.modalidad<>'PRESENCIAL'
    OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_cargo WHERE id=a.id_cargo AND codigo='ATENCION_CLIENTE') THEN
    RETURN jsonb_build_object('detalles','[]'::jsonb,'bloqueos','[]'::jsonb);
  END IF;
  SELECT rx.* INTO r FROM public.f_private_compensacion_reglas_fecha(a.id_plan,pe.fecha_fin) rx
  JOIN public.tb_compensacion_concepto co ON co.id=rx.id_concepto AND co.codigo='BONO_META_AREA'
  JOIN public.tb_estado ec ON ec.id=co.id_estado AND upper(ec.nombre)='ACTIVO'
  JOIN public.tb_estado e ON e.id=rx.id_estado AND upper(e.nombre)='ACTIVO'
  WHERE (rx.id_cargo IS NULL OR rx.id_cargo=a.id_cargo) AND (rx.id_sucursal IS NULL OR rx.id_sucursal=a.id_sucursal)
  ORDER BY ((rx.id_cargo IS NOT NULL)::int+(rx.id_sucursal IS NOT NULL)::int) DESC,rx.prioridad DESC,rx.id DESC LIMIT 1;
  IF r.id IS NULL THEN RETURN jsonb_build_object('detalles','[]'::jsonb,'bloqueos','[]'::jsonb); END IF;
  IF r.tipo_calculo<>'FIJO' OR r.monto IS NULL OR r.monto<0 THEN RAISE EXCEPTION 'La bolsa de meta requiere un importe fijo no negativo'; END IF;
  IF r.tope_importe IS NOT NULL THEN r.monto:=LEAST(r.monto,r.tope_importe); END IF;
  v_umbral:=COALESCE((r.configuracion->>'umbral_porcentaje')::numeric,80);
  IF v_umbral<=0 OR v_umbral>100 THEN RAISE EXCEPTION 'El umbral de meta debe estar entre 0 y 100'; END IF;
  m:=public.f_private_compensacion_meta_evaluar(a.id_plan,a.id_sucursal,pe.periodo);
  IF (m->>'valor_meta')::numeric IS NULL OR (m->>'valor_meta')::numeric<=0 THEN
    RETURN jsonb_build_object('detalles','[]'::jsonb,'bloqueos',jsonb_build_array(jsonb_build_object(
      'codigo','META_SEDE_PENDIENTE','mensaje','Falta una meta SafetyPay positiva para la sede','id_sucursal',a.id_sucursal)),'meta',m);
  END IF;
  IF (m->>'porcentaje')::numeric<v_umbral OR r.monto=0 THEN
    RETURN jsonb_build_object('detalles','[]'::jsonb,'bloqueos','[]'::jsonb,'meta',m);
  END IF;
  WITH finales AS (
    SELECT DISTINCT ON(ax.id_colaborador) ax.*,c.fecha_ingreso,c.fecha_cese
    FROM public.tb_compensacion_asignacion ax
    JOIN public.tb_compensacion_colaborador c ON c.id=ax.id_colaborador
    JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(ec.nombre)='ACTIVO'
    JOIN public.tb_estado ea ON ea.id=ax.id_estado AND upper(ea.nombre)='ACTIVO'
    WHERE ax.fecha_inicio<=pe.fecha_fin AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=pe.fecha_fin)
      AND c.fecha_ingreso<=pe.fecha_fin AND (c.fecha_cese IS NULL OR c.fecha_cese>=pe.fecha_fin)
    ORDER BY ax.id_colaborador,ax.fecha_inicio DESC,ax.id DESC
  ), candidatos AS (
    SELECT f.* FROM finales f JOIN public.tb_compensacion_cargo ca ON ca.id=f.id_cargo
    WHERE f.id_plan=a.id_plan AND f.id_sucursal=a.id_sucursal AND f.modalidad='PRESENCIAL' AND ca.codigo='ATENCION_CLIENTE'
      AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev
        LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
        WHERE ev.id_colaborador_responsable=f.id_colaborador AND ev.periodo_imputacion=pe.periodo
          AND ev.estado_evento IN('APROBADO','LIQUIDADO')
          AND COALESCE(ev.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo)='ATC_FRAUDE_DIGITAL')
  ), dias AS (
    SELECT f.id_colaborador,count(*) FILTER(WHERE aj.estado_dia IN('COMPLETO','JUSTIFICADO','VACACIONES','LICENCIA'))::int AS pagables,
      bool_or(aj.id IS NULL OR aj.estado_dia IN('PENDIENTE','FALTA_ENTRADA','FALTA_SALIDA')) AS pendiente
    FROM candidatos f
    CROSS JOIN LATERAL generate_series(GREATEST(pe.fecha_inicio,f.fecha_ingreso)::timestamp,pe.fecha_fin::timestamp,interval '1 day') d
    JOIN LATERAL (
      SELECT ax.* FROM public.tb_compensacion_asignacion ax
      JOIN public.tb_estado e ON e.id=ax.id_estado AND upper(e.nombre)='ACTIVO'
      WHERE ax.id_colaborador=f.id_colaborador AND ax.fecha_inicio<=d::date AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=d::date)
      ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1
    ) ax ON ax.id_plan=a.id_plan AND ax.id_sucursal=a.id_sucursal
    CROSS JOIN LATERAL public.f_private_compensacion_horario_asignacion(ax.id,d::date) j
    LEFT JOIN public.tb_asistencia_jornada aj ON aj.id_colaborador=f.id_colaborador AND aj.fecha=d::date AND aj.id_asignacion=ax.id
    WHERE extract(isodow FROM d)::smallint=ANY(j.dias_semana)
      AND NOT(d::date=ANY(public.f_private_compensacion_calendario_asignacion(ax.id,d::date)))
    GROUP BY f.id_colaborador
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object('id_colaborador',id_colaborador,'dias_pagables',pagables,'pendiente',pendiente) ORDER BY id_colaborador),'[]'::jsonb),COALESCE(bool_or(pendiente),false)
  INTO v_poblacion,v_pendiente FROM dias;
  IF v_pendiente THEN RETURN jsonb_build_object('detalles','[]'::jsonb,'meta',m,'poblacion',v_poblacion,
    'bloqueos',jsonb_build_array(jsonb_build_object('codigo','META_POBLACION_PENDIENTE','mensaje','Completa la asistencia de la sede antes de repartir el bono'))); END IF;
  SELECT COALESCE(jsonb_agg(x ORDER BY (x->>'id_colaborador')::bigint),'[]'::jsonb) INTO v_poblacion
  FROM jsonb_array_elements(v_poblacion) x WHERE (x->>'dias_pagables')::int>=15;
  v_n:=jsonb_array_length(v_poblacion);
  SELECT pos::int,(x->>'dias_pagables')::int INTO v_rango,v_dias FROM jsonb_array_elements(v_poblacion) WITH ORDINALITY q(x,pos)
  WHERE (x->>'id_colaborador')::bigint=p_id_colaborador;
  IF v_rango IS NULL THEN RETURN jsonb_build_object('detalles','[]'::jsonb,'bloqueos','[]'::jsonb,'meta',m,'poblacion',v_poblacion); END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
    WHERE ev.id_colaborador_beneficiario=p_id_colaborador AND ev.periodo_imputacion=pe.periodo
      AND ev.estado_evento IN('APROBADO','LIQUIDADO') AND te.id_concepto=r.id_concepto) THEN
    RETURN jsonb_build_object('detalles','[]'::jsonb,'meta',m,'bloqueos',jsonb_build_array(jsonb_build_object(
      'codigo','META_BONO_MANUAL_DUPLICADO','mensaje','Revisa el bono de meta manual antes del reparto automatico')));
  END IF;
  -- Centavos sobrantes por orden de id: suma exacta de la bolsa, sin inflarla.
  v_importe:=public.f_private_compensacion_meta_repartir_bolsa(r.monto,v_n,v_rango);
  RETURN jsonb_build_object('bloqueos','[]'::jsonb,'meta',m,'poblacion',v_poblacion,'detalles',jsonb_build_array(jsonb_build_object(
    'id_asignacion',NULL,'id_plan_version',r.id_plan_version,'fecha_inicio_tramo',NULL,'fecha_fin_tramo',NULL,
    'id_concepto',r.id_concepto,'id_regla',r.id,'tipo_origen','ASIGNACION',
    'clave_origen','META_AREA:'||a.id_plan||':'||a.id_sucursal||':'||pe.periodo||':'||p_id_colaborador,
    'id_evento',NULL,'id_jornada',NULL,'id_operacion',NULL,'id_excepcion',NULL,
    'concepto_codigo','BONO_META_AREA','concepto_nombre','Bono compartido de sede','categoria','BONO','naturaleza','INGRESO',
    'regla_snapshot',to_jsonb(r),'formula_snapshot','bolsa / asesores elegibles; resto de centavos por id',
    'base_calculo',(m->>'acumulado')::numeric,'cantidad',1,'tarifa',v_importe,'importe',v_importe,
    'datos_origen',jsonb_build_object('meta',m,'poblacion',v_poblacion,'bolsa',r.monto,'umbral',v_umbral,'dias_pagables',v_dias))));
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_meta_area_calcular(bigint,bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_simular(
  p_id_periodo bigint,
  p_id_colaborador bigint
)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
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
    GREATEST(a.fecha_inicio, pv.fecha_inicio, hv.fecha_inicio, ip.fecha_inicio, pe.fecha_inicio, c.fecha_ingreso) AS fecha_inicio,
    LEAST(
      COALESCE(a.fecha_fin, pe.fecha_fin),
      COALESCE(pv.fecha_fin, pe.fecha_fin),
      COALESCE(hv.fecha_fin, pe.fecha_fin),
      ip.fecha_fin,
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
  CROSS JOIN LATERAL public.f_private_compensacion_importes_tramos(p_id_colaborador,pe.fecha_inicio,pe.fecha_fin) ip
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
    FROM public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, t.fecha_inicio, p_id_colaborador) regla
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
  SELECT DISTINCT ON (aj.id, co.id, fuente.codigo)
    t.id_asignacion,
    t.id_plan_version,
    t.fecha_inicio,
    t.fecha_fin,
    aj.id AS id_jornada_asistencia,
    aj.fecha,
    aj.minutos_tardanza,
    aj.minutos_extra,
    aj.estado_dia,
    fuente.codigo AS fuente_asistencia,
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
    fuente.cantidad AS cantidad_origen
  FROM tramos t
  JOIN reglas_sueldo rs ON rs.id_asignacion = t.id_asignacion
    AND rs.id_plan_version = t.id_plan_version AND rs.fecha_inicio = t.fecha_inicio
  JOIN public.tb_asistencia_jornada aj
    ON aj.id_asignacion = t.id_asignacion
   AND aj.id_colaborador = p_id_colaborador
   AND aj.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
  CROSS JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, aj.fecha, p_id_colaborador) r
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  CROSS JOIN LATERAL (
    SELECT 'MINUTOS_TARDANZA'::text codigo,
      public.f_private_asistencia_minutos_tardanza(aj.entrada_programada,aj.entrada_real,5)::numeric cantidad
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_TARDANZA'
    UNION ALL
    SELECT 'MINUTOS_SALIDA_ANTICIPADA',
      GREATEST(FLOOR(EXTRACT(EPOCH FROM (aj.salida_programada-aj.salida_real))/60),0)
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_TARDANZA'
      AND r.tipo_calculo='POR_MINUTO' AND aj.salida_programada IS NOT NULL AND aj.salida_real IS NOT NULL
    UNION ALL
    SELECT 'MINUTOS_EXTRA',CASE WHEN aj.estado_dia='COMPLETO' THEN aj.minutos_extra::numeric ELSE 0 END
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_EXTRA'
  ) fuente
  WHERE r.configuracion ->> 'fuente_asistencia' IN (
      'MINUTOS_TARDANZA', 'MINUTOS_EXTRA'
    )
    AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
    AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
    AND UPPER(es.nombre) = 'ACTIVO'
    AND t.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(t.jornada_dias_semana)
    AND NOT (aj.fecha = ANY(t.fechas_no_laborables))
  ORDER BY aj.id, co.id, fuente.codigo,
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
    'clave_origen', 'ASISTENCIA:' || ra.id_jornada_asistencia || ':' || ra.id_concepto ||
      CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA' THEN ':SALIDA_ANTICIPADA' ELSE '' END,
    'id_evento', NULL,
    'id_jornada', ra.id_jornada_asistencia,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', ra.concepto_codigo,
    'concepto_nombre', CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA'
      THEN 'Descuento por salida anticipada' ELSE ra.concepto_nombre END,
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
      'fuente_asistencia', ra.fuente_asistencia,
      'minutos_salida_anticipada', CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA' THEN ra.cantidad_origen ELSE 0 END,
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
      (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        AS fecha_atribucion
    FROM public.tb_operacion_proceso op
    WHERE op.id_cliente = cli.id
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_operacion_proceso_eliminada oe
        WHERE oe.id_operacion_proceso = op.id
      )
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        >= cli.fecha_registro
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        <= cli.fecha_registro + INTERVAL '7 days'
    ORDER BY
      (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz,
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
    AND ev.datos->>'flujo' IS DISTINCT FROM 'TIKTOK_CLIENTE_NUEVO_7_DIAS'
    AND co.codigo NOT IN ('BONO_PUNTUALIDAD','BONO_LIDERAZGO')
    -- Una incidencia posterior a la revision afecta el bono todavia no liquidado.
    -- Pendiente: retener para revisar; confirmado: no aplica. Sin alterar pagos historicos.
    AND (te.codigo<>'META_SEDE_SAFETYPAY' OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_asignacion a
      CROSS JOIN LATERAL public.f_private_compensacion_meta_sede_chats(a.id_sucursal,ev.periodo_imputacion) ch
      WHERE a.id=(ev.criterios_validacion_snapshot->>'id_asignacion')::bigint
        AND ((ch->>'pendientes')::bigint>0 OR (ch->>'confirmados')::bigint>0)))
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
    'formula_snapshot', CASE WHEN efectivo.cronologico THEN 'Incidencia confirmada posterior a perdida de puntualidad; orden cronologico del hecho' ELSE 'descuento aprobado de incidencia' END,
    'base_calculo', 1, 'cantidad', 1,
    'tarifa', efectivo.importe, 'importe', efectivo.importe,
    'datos_origen', jsonb_build_object('id_penalidad_tipo', ev.id_penalidad_tipo,
      'importe_snapshot_original',ev.importe_aprobado,'evaluacion_cronologica',efectivo.cronologico)
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_responsable = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co
    ON co.id = (ev.criterios_validacion_snapshot ->> 'id_concepto_descuento')::bigint
  CROSS JOIN LATERAL (
    SELECT coalesce(ev.criterios_validacion_snapshot->>'codigo_penalidad',
      (SELECT pt.codigo FROM public.tb_compensacion_penalidad_tipo pt WHERE pt.id=ev.id_penalidad_tipo),'') AS codigo
  ) penalidad
  CROSS JOIN LATERAL (
    SELECT CASE WHEN penalidad.codigo IN('JEFE_UNIFORME','JEFE_INDISCIPLINA')
      THEN public.f_private_compensacion_jefatura_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA')
      THEN public.f_private_compensacion_facturacion_descuento_incidente(ev.id)
      ELSE ev.importe_aprobado END AS importe,
      penalidad.codigo IN('JEFE_UNIFORME','JEFE_INDISCIPLINA','FAC_UNIFORME','FAC_INDISCIPLINA') AS cronologico
  ) efectivo
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND penalidad.codigo <> 'JEFE_ERROR_CUADRO'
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
    AND ev.datos->>'rol_reportante_registro' IS DISTINCT FROM '5'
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
), metas_auto AS (
  SELECT public.f_private_compensacion_meta_area_calcular(p_id_periodo,p_id_colaborador) AS datos
), puntualidad_auto AS (
  SELECT public.f_private_compensacion_puntualidad_mes(pe.periodo,p_id_colaborador) AS datos FROM periodo pe
), liderazgo_auto AS (
  SELECT public.f_private_compensacion_liderazgo_mes(pe.periodo,p_id_colaborador) AS datos FROM periodo pe
  ), detalles_base AS (
  SELECT linea FROM detalle_sueldo
  UNION ALL SELECT linea FROM detalle_asistencia
  UNION ALL SELECT linea FROM detalle_operaciones
  UNION ALL SELECT linea FROM detalle_eventos
  UNION ALL SELECT j FROM public.f_private_compensacion_jefatura_registro_presencial(p_id_periodo,p_id_colaborador) j
    UNION ALL SELECT j FROM public.f_private_compensacion_facturacion_auditoria_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_tiktok_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT linea FROM detalle_incidencia_descuento
  UNION ALL SELECT linea FROM detalle_incidencia_bono
  UNION ALL SELECT linea FROM detalle_ajustes
  UNION ALL SELECT x FROM metas_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'detalles') x
  UNION ALL SELECT x || jsonb_build_object('id_asignacion',t.id_asignacion,'id_plan_version',t.id_plan_version,
    'fecha_inicio_tramo',t.fecha_inicio,'fecha_fin_tramo',t.fecha_fin)
    FROM liderazgo_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'detalles') x
    CROSS JOIN LATERAL (SELECT tx.* FROM tramos tx WHERE tx.id_asignacion=(x->>'id_asignacion')::bigint
      ORDER BY tx.fecha_fin DESC,tx.fecha_inicio DESC LIMIT 1) t
  UNION ALL SELECT jsonb_build_object(
    'id_asignacion',t.id_asignacion,'id_plan_version',t.id_plan_version,
    'fecha_inicio_tramo',t.fecha_inicio,'fecha_fin_tramo',t.fecha_fin,
    'id_concepto',(b.datos->>'id_concepto')::bigint,'id_regla',(b.datos->>'id_regla')::bigint,
    'tipo_origen','ASISTENCIA','clave_origen','PUNTUALIDAD:'||(b.datos->>'periodo')||':'||p_id_colaborador,
    'id_evento',NULL,'id_jornada',(b.datos->>'id_jornada')::bigint,'id_operacion',NULL,'id_excepcion',NULL,
    'concepto_codigo','BONO_PUNTUALIDAD','concepto_nombre','Bono puntualidad y disciplina',
    'categoria','BONO','naturaleza','INGRESO','regla_snapshot',b.datos->'regla_snapshot',
    'formula_snapshot','Bono mensual automático: sin tardanzas mayores a 5 minutos',
    'base_calculo',1,'cantidad',1,'tarifa',(b.datos->>'importe')::numeric,
    'importe',(b.datos->>'importe')::numeric,'datos_origen',b.datos)
    FROM puntualidad_auto b
    JOIN public.tb_asistencia_jornada j ON j.id=(b.datos->>'id_jornada')::bigint
    JOIN tramos t ON t.id_asignacion=(b.datos->>'id_asignacion')::bigint
      AND j.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
    WHERE b.datos->>'estado'='CONSERVA' AND (b.datos->>'importe')::numeric>0
  ), detalles AS (
    SELECT linea FROM detalles_base
    UNION ALL
    SELECT x FROM public.f_private_compensacion_jefatura_cuadro(p_id_periodo,p_id_colaborador,
      coalesce((SELECT sum((linea->>'importe')::numeric) FROM detalles_base
        WHERE linea->>'categoria'='COMISION' AND linea->>'naturaleza'='INGRESO'),0)) x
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
      AND te.codigo <> 'BONO_PUNTUALIDAD'
      -- El evento de captura TikTok sigue pendiente: la conversion se calcula
      -- desde operaciones finales y la cuota de jefatura tiene revision propia.
      AND NOT (te.codigo='TIKTOK_LIVE' AND ev.fuente='CLIENTE'
        AND ev.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS')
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
  SELECT jsonb_build_object('codigo','META_SEDE_CHATS_EN_REVISION',
    'mensaje','El bono de meta de sede requiere revisar reportes de chats; un pendiente no lo anula')
  WHERE EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento AND te.codigo='META_SEDE_SAFETYPAY'
    JOIN periodo pe ON pe.periodo=ev.periodo_imputacion
    JOIN public.tb_compensacion_asignacion a ON a.id=(ev.criterios_validacion_snapshot->>'id_asignacion')::bigint
    CROSS JOIN LATERAL public.f_private_compensacion_meta_sede_chats(a.id_sucursal,ev.periodo_imputacion) ch
    WHERE ev.id_colaborador_beneficiario=p_id_colaborador AND ev.estado_evento='APROBADO'
      AND (ch->>'pendientes')::bigint>0)

  UNION ALL
  SELECT jsonb_build_object('codigo','CUOTA_TIKTOK_PENDIENTE',
    'mensaje','Hay conversiones TikTok de Jefatura pagadas cuya cuota de sede aun no tiene revision administrativa')
  WHERE EXISTS (
    SELECT 1 FROM public.f_private_compensacion_tiktok_clientes(p_id_colaborador) j
    JOIN periodo pe ON ((j->>'fecha_efectiva')::timestamptz AT TIME ZONE pe.zona_horaria)::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
    WHERE j->'requiere_cuota'='true'::jsonb AND j->>'estado_operacion'='Pagado'
      AND j#>'{revision_cuota,cuota_cumplida}' IS NULL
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
  UNION ALL
  SELECT x FROM metas_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'bloqueos') x
  UNION ALL
  SELECT x FROM liderazgo_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'bloqueos') x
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
$$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_liquidacion_simular(
  bigint, bigint
) FROM PUBLIC, anon, authenticated;

-- ============================================================================
-- 3. SIMULACION PUBLICA
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_liquidacion_simular(
  p_id_periodo bigint,
  p_id_colaborador bigint
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
BEGIN
  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo;

  IF v_periodo.id IS NULL THEN
    RAISE EXCEPTION 'El periodo no existe';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    p_id_colaborador, 'CONSULTAR', v_periodo.fecha_fin
  );

  RETURN public.f_private_compensacion_liquidacion_simular(
    p_id_periodo, p_id_colaborador
  );
END;
$$;

-- ============================================================================
-- 4. CALCULO PERSISTIDO Y VERSIONADO
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_liquidacion_calcular(
  p_id_periodo bigint,
  p_id_colaborador bigint,
  p_observacion text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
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
$$;

-- ============================================================================
-- 5. CALCULO POR LOTE
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_liquidacion_calcular_lote(
  p_id_periodo bigint,
  p_ids_colaborador bigint[] DEFAULT NULL,
  p_detener_si_error boolean DEFAULT true,
  p_observacion text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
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
$$;

-- ============================================================================
-- 6. CONSULTA DE PRELIQUIDACIONES
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_liquidacion(
  p_id bigint DEFAULT NULL,
  p_id_periodo bigint DEFAULT NULL,
  p_id_colaborador bigint DEFAULT NULL,
  p_estado_liquidacion character varying DEFAULT NULL,
  p_busqueda character varying DEFAULT NULL,
  p_pagina integer DEFAULT 1,
  p_tamano_pagina integer DEFAULT 50
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_tamano integer := LEAST(GREATEST(COALESCE(p_tamano_pagina, 50), 1), 200);
  v_total bigint;
  v_items jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('LIQUIDACIONES', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  WITH base AS (
    SELECT
      l.*,
      pe.periodo,
      pe.nombre AS periodo_nombre,
      c.nombre_completo AS colaborador_nombre,
      c.numero_documento AS colaborador_documento,
      COALESCE((
        SELECT jsonb_agg(to_jsonb(t) ORDER BY t.fecha_inicio, t.id)
        FROM public.tb_compensacion_liquidacion_tramo t
        WHERE t.id_liquidacion = l.id
      ), '[]'::jsonb) AS tramos,
      COALESCE((
        SELECT jsonb_agg(to_jsonb(d) ORDER BY d.categoria_snapshot, d.id)
        FROM public.tb_compensacion_liquidacion_detalle d
        WHERE d.id_liquidacion = l.id
      ), '[]'::jsonb) AS detalles
    FROM public.tb_compensacion_liquidacion l
    JOIN public.tb_compensacion_periodo pe ON pe.id = l.id_periodo
    JOIN public.tb_compensacion_colaborador c ON c.id = l.id_colaborador
    WHERE (p_id IS NULL OR l.id = p_id)
      AND (p_id_periodo IS NULL OR l.id_periodo = p_id_periodo)
      AND (p_id_colaborador IS NULL OR l.id_colaborador = p_id_colaborador)
      AND (
        p_estado_liquidacion IS NULL
        OR l.estado_liquidacion = UPPER(TRIM(p_estado_liquidacion))
      )
      AND (
        p_busqueda IS NULL
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (v_alcance = 'PROPIO' AND l.id_colaborador = v_id_colaborador_actor)
        OR (v_alcance = 'SEDE' AND EXISTS (
          SELECT 1
          FROM public.tb_compensacion_liquidacion_tramo lt
          WHERE lt.id_liquidacion = l.id
            AND (lt.asignacion_snapshot ->> 'id_sucursal')::bigint = v_id_sucursal_alcance
        ))
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), pagina AS (
    SELECT * FROM base
    ORDER BY periodo DESC, numero_calculo DESC, id DESC
    LIMIT v_tamano OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT conteo.total,
         COALESCE(
           jsonb_agg(to_jsonb(pagina) ORDER BY pagina.periodo DESC, pagina.id DESC)
             FILTER (WHERE pagina.id IS NOT NULL),
           '[]'::jsonb
         )
  INTO v_total, v_items
  FROM conteo
  LEFT JOIN pagina ON true
  GROUP BY conteo.total;

  RETURN jsonb_build_object(
    'items', COALESCE(v_items, '[]'::jsonb),
    'total', COALESCE(v_total, 0),
    'pagina', v_pagina,
    'tamano_pagina', v_tamano,
    'total_paginas', CASE
      WHEN COALESCE(v_total, 0) = 0 THEN 0
      ELSE CEIL(v_total::numeric / v_tamano)::integer
    END
  );
END;
$$;

-- ============================================================================
-- PERMISOS DE EJECUCION
-- ============================================================================

DO $permissions$
DECLARE
  v_function regprocedure;
BEGIN
  FOR v_function IN
    SELECT p.oid::regprocedure
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = ANY (ARRAY[
        'f_get_tb_compensacion_liquidacion_simular',
        'f_post_tb_compensacion_liquidacion_calcular',
        'f_post_tb_compensacion_liquidacion_calcular_lote',
        'f_get_tb_compensacion_liquidacion'
      ])
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon', v_function);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_function);
  END LOOP;
END;
$permissions$;

-- ============================================================================
-- DROP DE FIRMAS AFECTADAS PARA DESPLIEGUE CONTROLADO
-- ============================================================================

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN (
  'f_private_compensacion_liquidacion_simular',
  'f_private_compensacion_meta_area_calcular',
  'f_private_compensacion_meta_repartir_bolsa'
)
ORDER BY n.nspname, p.proname;

-- Liderazgo automatico: funcion modificada por esta entrega.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_liquidacion_simular')
ORDER BY n.nspname,p.proname;

-- Inventario de firmas afectadas por Jefatura; no ejecuta DROP.
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_private_compensacion_liquidacion_simular') ORDER BY n.nspname,p.proname;

-- Firmas afectadas por Facturacion; consulta informativa, no ejecuta DROP.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_liquidacion_simular')
ORDER BY n.nspname,p.proname;

-- Firmas afectadas por Facturacion; consulta informativa, no ejecuta DROP.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_liquidacion_simular')
ORDER BY n.nspname,p.proname;
