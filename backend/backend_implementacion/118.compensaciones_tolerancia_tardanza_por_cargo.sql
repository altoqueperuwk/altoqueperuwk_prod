-- SQL118. Tolerancia de tardanza por cargo (decision 14, plan 01 Paquete E).
-- Requiere el ALTER TABLE de SQL17 (debajo de tb_compensacion_cargo): columna nullable minutos_tolerancia en
-- tb_compensacion_cargo y tb_compensacion_cargo_his, restriccion 0..1440 y valor inicial 5 para los cargos existentes.
-- Valor efectivo: tolerancia del cargo; si es NULL, la de la jornada; si no hay ninguna, 5 (mismo comportamiento previo).
-- Antes el 5 estaba fijo en seis funciones y el campo Tolerancia de Jornadas no tenia efecto.
-- No es retroactivo: las jornadas ya consolidadas conservan sus minutos_tardanza; aplica a nuevas consolidaciones,
-- correcciones, simulaciones y descuentos que se recalculan en la preliquidacion.
-- Base: definiciones instaladas en desarrollo (pg_get_functiondef) con las modificaciones SQL118.
-- Orden: helper, funcion de minutos, funciones que la usan, configuracion.

CREATE OR REPLACE FUNCTION public.f_private_compensacion_tolerancia_asignacion(p_id_asignacion bigint)
RETURNS integer
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
  SELECT coalesce((
    SELECT coalesce(ca.minutos_tolerancia, j.minutos_tolerancia)
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo ca ON ca.id = a.id_cargo
    LEFT JOIN public.tb_compensacion_jornada j ON j.id = a.id_jornada
    WHERE a.id = p_id_asignacion
  ), 5);
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_tolerancia_asignacion(bigint) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_asistencia_minutos_tardanza(p_entrada_programada timestamp with time zone, p_entrada_real timestamp with time zone, p_minutos_tolerancia integer)
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
  SELECT CASE
    WHEN p_entrada_programada IS NULL OR p_entrada_real IS NULL THEN 0
    WHEN p_entrada_real <= p_entrada_programada
      + make_interval(mins => coalesce(p_minutos_tolerancia, 5)) THEN 0
    ELSE GREATEST(
      FLOOR(EXTRACT(EPOCH FROM (p_entrada_real - p_entrada_programada)) / 60)::integer,
      0
    )
  END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_asistencia_minutos_tardanza(timestamp with time zone, timestamp with time zone, integer) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_descuento_incidente(p_id_evento bigint)
 RETURNS numeric
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  ev public.tb_compensacion_evento%ROWTYPE;
  pt public.tb_compensacion_penalidad_tipo%ROWTYPE;
  dia date;
  mes date;
  perdio boolean;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'Incidencia inexistente'; END IF;
  pt:=public.f_private_compensacion_incidencia_penalidad_registrada(p_id_evento);
  IF pt.codigo IS NULL OR pt.codigo NOT IN ('ATC_UNIFORME','ATC_INDISCIPLINA') THEN
    RAISE EXCEPTION 'El calculo cronologico solo aplica a uniforme e indisciplina de ATC';
  END IF;
  dia:=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date;
  mes:=date_trunc('month',dia)::date;
  IF ev.periodo_imputacion IS DISTINCT FROM mes THEN
    RAISE EXCEPTION 'La incidencia debe imputarse al mes del hecho';
  END IF;
  IF ev.estado_evento NOT IN ('PENDIENTE','APROBADO','LIQUIDADO') THEN RETURN 0::numeric; END IF;

  -- Validar el cargo del responsable a la fecha del hecho, no el rol del actor
  -- administrativo que resuelve ni la sede actual del usuario de ATC.
  -- La ultima asignacion activa vigente debe corresponder a la penalidad registrada.
  IF NOT EXISTS (
    SELECT 1 FROM (
      SELECT a.id_cargo FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE a.id_colaborador=ev.id_colaborador_responsable
        AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
    ) vigente
    JOIN public.tb_compensacion_cargo ca ON ca.id=vigente.id_cargo
    WHERE ca.codigo='ATENCION_CLIENTE' AND ca.id=pt.id_cargo
  ) THEN RAISE EXCEPTION 'La incidencia requiere cargo ATENCION_CLIENTE vigente para el responsable'; END IF;

  -- Orden cronologico (fecha_evento,id), no orden de aprobacion. El candidato
  -- puede estar PENDIENTE; los antecedentes solo APROBADO/LIQUIDADO, excluyendo self.
  -- Uniforme: una sola multa por persona/dia, incluso entre versiones de PT.
  IF pt.codigo='ATC_UNIFORME' AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)='ATC_UNIFORME'
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date=dia
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
  ) THEN RETURN 0::numeric; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND ant.periodo_imputacion=mes
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date>=mes
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)
          IN ('ATC_UNIFORME','ATC_INDISCIPLINA')
  ) OR EXISTS (
    -- Una tardanza confirmada mayor a cinco minutos pierde puntualidad;
    -- solo dias previos del mismo mes habilitan multa para este candidato.
    SELECT 1 FROM public.tb_asistencia_jornada j
    LEFT JOIN public.tb_asistencia_carga c ON c.id=j.id_carga
    WHERE j.id_colaborador=ev.id_colaborador_responsable AND j.fecha>=mes AND j.fecha<=dia AND j.entrada_real<ev.fecha_evento
      AND (j.id_carga IS NULL OR c.estado_carga='CONFIRMADA')
      AND j.estado_dia NOT IN ('PENDIENTE','DATOS_INCONSISTENTES','SIN_MARCACION')
      AND j.entrada_real>j.entrada_programada+make_interval(mins => public.f_private_compensacion_tolerancia_asignacion(j.id_asignacion))
  ) INTO perdio;
  -- Importe de la PT registrada (snapshot), nunca una tarifa fija nueva.
  RETURN CASE WHEN perdio THEN pt.monto_referencia ELSE 0::numeric END;
END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_descuento_incidente(bigint) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_descuento_incidente(p_id_evento bigint)
 RETURNS numeric
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  ev public.tb_compensacion_evento%ROWTYPE;
  pt public.tb_compensacion_penalidad_tipo%ROWTYPE;
  dia date;
  mes date;
  perdio boolean;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'Incidencia inexistente'; END IF;
  pt:=public.f_private_compensacion_incidencia_penalidad_registrada(p_id_evento);
  IF pt.codigo IS NULL OR pt.codigo NOT IN ('FAC_UNIFORME','FAC_INDISCIPLINA') THEN
    RAISE EXCEPTION 'El calculo cronologico solo aplica a uniforme e indisciplina de Facturacion';
  END IF;
  dia:=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date;
  mes:=date_trunc('month',dia)::date;
  IF ev.periodo_imputacion IS DISTINCT FROM mes THEN
    RAISE EXCEPTION 'La incidencia debe imputarse al mes del hecho';
  END IF;
  IF ev.estado_evento NOT IN ('PENDIENTE','APROBADO','LIQUIDADO') THEN RETURN 0::numeric; END IF;

  -- Validar el cargo del responsable a la fecha del hecho, no el rol del actor
  -- administrativo que resuelve ni la sede actual del usuario de Facturacion.
  -- La ultima asignacion activa vigente debe corresponder a la penalidad registrada.
  IF NOT EXISTS (
    SELECT 1 FROM (
      SELECT a.id_cargo FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE a.id_colaborador=ev.id_colaborador_responsable
        AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
    ) vigente
    JOIN public.tb_compensacion_cargo ca ON ca.id=vigente.id_cargo
    WHERE ca.codigo='FACTURACION' AND ca.id=pt.id_cargo
  ) THEN RAISE EXCEPTION 'La incidencia requiere cargo FACTURACION vigente para el responsable'; END IF;

  -- Orden cronologico (fecha_evento,id), no orden de aprobacion. El candidato
  -- puede estar PENDIENTE; los antecedentes solo APROBADO/LIQUIDADO, excluyendo self.
  -- Uniforme: una sola multa por persona/dia, incluso entre versiones de PT.
  IF pt.codigo='FAC_UNIFORME' AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)='FAC_UNIFORME'
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date=dia
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
  ) THEN RETURN 0::numeric; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND ant.periodo_imputacion=mes
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date>=mes
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)
          IN ('FAC_UNIFORME','FAC_INDISCIPLINA')
  ) OR EXISTS (
    -- Una tardanza confirmada mayor a cinco minutos pierde puntualidad;
    -- solo dias previos del mismo mes habilitan multa para este candidato.
    SELECT 1 FROM public.tb_asistencia_jornada j
    LEFT JOIN public.tb_asistencia_carga c ON c.id=j.id_carga
    WHERE j.id_colaborador=ev.id_colaborador_responsable AND j.fecha>=mes AND j.fecha<=dia AND j.entrada_real<ev.fecha_evento
      AND (j.id_carga IS NULL OR c.estado_carga='CONFIRMADA')
      AND j.estado_dia NOT IN ('PENDIENTE','DATOS_INCONSISTENTES','SIN_MARCACION')
      AND j.entrada_real>j.entrada_programada+make_interval(mins => public.f_private_compensacion_tolerancia_asignacion(j.id_asignacion))
  ) INTO perdio;
  -- Importe de la PT registrada (snapshot), nunca una tarifa fija nueva.
  RETURN CASE WHEN perdio THEN pt.monto_referencia ELSE 0::numeric END;
END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_facturacion_descuento_incidente(bigint) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_jefatura_descuento_incidente(p_id_evento bigint)
 RETURNS numeric
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  ev public.tb_compensacion_evento%ROWTYPE;
  pt public.tb_compensacion_penalidad_tipo%ROWTYPE;
  dia date;
  mes date;
  perdio boolean;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'Incidencia inexistente'; END IF;
  pt:=public.f_private_compensacion_incidencia_penalidad_registrada(p_id_evento);
  IF pt.codigo NOT IN ('JEFE_UNIFORME','JEFE_INDISCIPLINA') THEN
    RAISE EXCEPTION 'El calculo cronologico solo aplica a uniforme e indisciplina de Jefatura';
  END IF;
  dia:=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date;
  mes:=date_trunc('month',dia)::date;
  IF ev.periodo_imputacion IS DISTINCT FROM mes THEN
    RAISE EXCEPTION 'La incidencia debe imputarse al mes del hecho';
  END IF;
  IF ev.estado_evento NOT IN ('PENDIENTE','APROBADO','LIQUIDADO') THEN RETURN 0::numeric; END IF;

  -- Una sola ocurrencia de uniforme por persona y dia, aun entre versiones
  -- de penalidad. La primera cronologica es la representativa del dia.
  IF pt.codigo='JEFE_UNIFORME' AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)='JEFE_UNIFORME'
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date=dia
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
  ) THEN RETURN 0::numeric; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND ant.periodo_imputacion=mes
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date>=mes
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)
          IN ('JEFE_UNIFORME','JEFE_INDISCIPLINA')
  ) OR EXISTS (
    -- Jornadas consolidadas de una carga confirmada o correccion manual.
    -- Solo fechas anteriores: una tardanza posterior no cobra hechos previos.
    SELECT 1 FROM public.tb_asistencia_jornada j
    LEFT JOIN public.tb_asistencia_carga c ON c.id=j.id_carga
    WHERE j.id_colaborador=ev.id_colaborador_responsable AND j.fecha>=mes AND j.fecha<dia
      AND (j.id_carga IS NULL OR c.estado_carga='CONFIRMADA')
      AND j.estado_dia NOT IN ('PENDIENTE','DATOS_INCONSISTENTES','SIN_MARCACION')
      AND j.entrada_real>j.entrada_programada+make_interval(mins => public.f_private_compensacion_tolerancia_asignacion(j.id_asignacion))
  ) INTO perdio;
  -- 20/dia y 15/hecho proceden de la penalidad registrada, no de constantes.
  RETURN CASE WHEN perdio THEN pt.monto_referencia ELSE 0::numeric END;
END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_jefatura_descuento_incidente(bigint) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_descuento_incidente(p_id_evento bigint)
 RETURNS numeric
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  ev public.tb_compensacion_evento%ROWTYPE;
  pt public.tb_compensacion_penalidad_tipo%ROWTYPE;
  dia date;
  mes date;
  perdio boolean;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'Incidencia inexistente'; END IF;
  pt:=public.f_private_compensacion_incidencia_penalidad_registrada(p_id_evento);
  IF pt.codigo IS NULL OR pt.codigo NOT IN ('MKT_UNIFORME','MKT_INDISCIPLINA') THEN
    RAISE EXCEPTION 'El calculo cronologico solo aplica a uniforme e indisciplina de Marketing';
  END IF;
  dia:=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date;
  mes:=date_trunc('month',dia)::date;
  IF ev.periodo_imputacion IS DISTINCT FROM mes THEN
    RAISE EXCEPTION 'La incidencia debe imputarse al mes del hecho';
  END IF;
  IF ev.estado_evento NOT IN ('PENDIENTE','APROBADO','LIQUIDADO') THEN RETURN 0::numeric; END IF;

  -- Validar el cargo del responsable a la fecha del hecho, no el rol del actor
  -- administrativo que resuelve ni la sede actual del usuario de Marketing.
  -- La ultima asignacion activa vigente debe corresponder a la penalidad registrada.
  IF NOT EXISTS (
    SELECT 1 FROM (
      SELECT a.id_cargo FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE a.id_colaborador=ev.id_colaborador_responsable
        AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
    ) vigente
    JOIN public.tb_compensacion_cargo ca ON ca.id=vigente.id_cargo
    WHERE ca.codigo='DISENO_MARKETING' AND ca.id=pt.id_cargo
  ) THEN RAISE EXCEPTION 'La incidencia requiere cargo DISENO_MARKETING vigente para el responsable'; END IF;

  -- Orden cronologico (fecha_evento,id), no orden de aprobacion. El candidato
  -- puede estar PENDIENTE; los antecedentes solo APROBADO/LIQUIDADO, excluyendo self.
  -- Uniforme: una sola multa por persona/dia, incluso entre versiones de PT.
  IF pt.codigo='MKT_UNIFORME' AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)='MKT_UNIFORME'
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date=dia
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
  ) THEN RETURN 0::numeric; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND ant.periodo_imputacion=mes
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date>=mes
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)
          IN ('MKT_UNIFORME','MKT_INDISCIPLINA')
  ) OR EXISTS (
    -- Una tardanza confirmada mayor a cinco minutos pierde puntualidad;
    -- solo dias previos del mismo mes habilitan multa para este candidato.
    SELECT 1 FROM public.tb_asistencia_jornada j
    LEFT JOIN public.tb_asistencia_carga c ON c.id=j.id_carga
    WHERE j.id_colaborador=ev.id_colaborador_responsable AND j.fecha>=mes AND j.fecha<=dia AND j.entrada_real<ev.fecha_evento
      AND (j.id_carga IS NULL OR c.estado_carga='CONFIRMADA')
      AND j.estado_dia NOT IN ('PENDIENTE','DATOS_INCONSISTENTES','SIN_MARCACION')
      AND j.entrada_real>j.entrada_programada+make_interval(mins => public.f_private_compensacion_tolerancia_asignacion(j.id_asignacion))
  ) INTO perdio;
  -- Importe de la PT registrada (snapshot), nunca una tarifa fija nueva.
  RETURN CASE WHEN perdio THEN pt.monto_referencia ELSE 0::numeric END;
END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_descuento_incidente(bigint) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_descuento_incidente(p_id_evento bigint)
 RETURNS numeric
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  ev public.tb_compensacion_evento%ROWTYPE;
  pt public.tb_compensacion_penalidad_tipo%ROWTYPE;
  dia date;
  mes date;
  perdio boolean;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'Incidencia inexistente'; END IF;
  pt:=public.f_private_compensacion_incidencia_penalidad_registrada(p_id_evento);
  IF pt.codigo IS NULL OR pt.codigo !~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$' THEN
    RAISE EXCEPTION 'El calculo cronologico solo aplica a uniforme e indisciplina de Pagos';
  END IF;
  dia:=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date;
  mes:=date_trunc('month',dia)::date;
  IF ev.periodo_imputacion IS DISTINCT FROM mes THEN
    RAISE EXCEPTION 'La incidencia debe imputarse al mes del hecho';
  END IF;
  IF ev.estado_evento NOT IN ('PENDIENTE','APROBADO','LIQUIDADO') THEN RETURN 0::numeric; END IF;

  -- Validar el cargo del responsable a la fecha del hecho, no el rol del actor
  -- administrativo que resuelve ni la sede actual del usuario de Pagos.
  -- La ultima asignacion activa vigente debe corresponder a la penalidad registrada.
  IF NOT EXISTS (
    SELECT 1 FROM (
      SELECT a.id_cargo FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE a.id_colaborador=ev.id_colaborador_responsable
        AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
    ) vigente
    JOIN public.tb_compensacion_cargo ca ON ca.id=vigente.id_cargo
    WHERE ca.codigo IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS') AND ca.id=pt.id_cargo
  ) THEN RAISE EXCEPTION 'La incidencia requiere cargo Pagos vigente para el responsable'; END IF;

  -- Orden cronologico (fecha_evento,id), no orden de aprobacion. El candidato
  -- puede estar PENDIENTE; los antecedentes solo APROBADO/LIQUIDADO, excluyendo self.
  -- Uniforme: una sola multa por persona/dia, incluso entre versiones de PT.
  IF pt.codigo ~ '_UNIFORME$' AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo) ~ '^PAG_[A-Z_]+_UNIFORME$'
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date=dia
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
  ) THEN RETURN 0::numeric; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND ant.periodo_imputacion=mes
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date>=mes
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)
          ~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$'
  ) OR EXISTS (
    -- Una tardanza confirmada mayor a cinco minutos pierde puntualidad;
    -- solo dias previos del mismo mes habilitan multa para este candidato.
    SELECT 1 FROM public.tb_asistencia_jornada j
    LEFT JOIN public.tb_asistencia_carga c ON c.id=j.id_carga
    WHERE j.id_colaborador=ev.id_colaborador_responsable AND j.fecha>=mes AND j.fecha<=dia AND j.entrada_real<ev.fecha_evento
      AND (j.id_carga IS NULL OR c.estado_carga='CONFIRMADA')
      AND j.estado_dia NOT IN ('PENDIENTE','DATOS_INCONSISTENTES','SIN_MARCACION')
      AND j.entrada_real>j.entrada_programada+make_interval(mins => public.f_private_compensacion_tolerancia_asignacion(j.id_asignacion))
  ) INTO perdio;
  -- Importe de la PT registrada (snapshot), nunca una tarifa fija nueva.
  RETURN CASE WHEN perdio THEN pt.monto_referencia ELSE 0::numeric END;
END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_pagos_descuento_incidente(bigint) FROM PUBLIC, anon, authenticated;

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
      v_entrada_programada, v_entrada_real, public.f_private_compensacion_tolerancia_asignacion(v_registro.id_asignacion)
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
$function$;
REVOKE ALL ON FUNCTION public.f_private_asistencia_consolidar_carga(bigint, bigint) FROM PUBLIC, anon, authenticated;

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

  IF v_solicitud.id_usuario_solicita = v_id_actor OR v_solicitud.id_colaborador = nullif(v_contexto->>'id_colaborador','')::bigint THEN
    RAISE EXCEPTION 'El solicitante no puede resolver su propia correccion';
  END IF;

  IF NOT COALESCE((v_contexto ->> 'es_super_admin')::boolean,false) AND NOT (
      v_contexto->>'alcance'='SEDE' AND v_solicitud.id_colaborador IS DISTINCT FROM (v_contexto->>'id_colaborador')::bigint
      AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario
        WHERE c.id=v_solicitud.id_colaborador AND u.id_rol NOT IN (1,3))) THEN
    RAISE EXCEPTION 'Solo administracion o Jefatura para su equipo vigente puede resolver correcciones';
  END IF;

  IF v_decision = 'APROBADA' AND EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.estado_periodo IN('APROBADO','CERRADO')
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
    IF EXISTS (SELECT 1 FROM jsonb_each(v_solicitud.valores_solicitados) x
      WHERE x.key IN ('ingreso_justificado','salida_justificada','dia_justificado')
        AND jsonb_typeof(x.value) <> 'boolean') THEN
      RAISE EXCEPTION 'Las justificaciones deben ser valores booleanos';
    END IF;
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
      v_jornada.entrada_programada, v_entrada_real, public.f_private_compensacion_tolerancia_asignacion(v_jornada.id_asignacion)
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
        ingreso_justificado = COALESCE((v_solicitud.valores_solicitados ->> 'ingreso_justificado')::boolean, v_jornada.ingreso_justificado),
        salida_justificada = COALESCE((v_solicitud.valores_solicitados ->> 'salida_justificada')::boolean, v_jornada.salida_justificada),
        dia_justificado = COALESCE((v_solicitud.valores_solicitados ->> 'dia_justificado')::boolean, v_jornada.dia_justificado),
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
$function$;
REVOKE ALL ON FUNCTION public.f_post_tb_asistencia_solicitud_resolver(bigint, character varying, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_post_tb_asistencia_solicitud_resolver(bigint, character varying, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_liderazgo_seguimiento(p_mes date, p_id_jefe bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE mes date:=date_trunc('month',p_mes)::date;
  corte date:=least((mes+interval '1 month - 1 day')::date,(now() AT TIME ZONE 'America/Lima')::date);
  jefe public.tb_compensacion_asignacion%ROWTYPE; persona record; tarifa record; asignacion public.tb_compensacion_asignacion%ROWTYPE;
  puntualidad numeric; jornadas integer; evaluables integer; incompletas integer; incidentes_pendientes integer;
  causas jsonb; tardanzas jsonb; incidencias jsonb; miembros jsonb:='[]'; estado text; motivo text;
  n integer:=0; elegibles integer:=0; perdidos integer:=0; pendientes integer:=0; importe numeric;
BEGIN
  IF p_mes IS NULL OR p_id_jefe IS NULL THEN RAISE EXCEPTION 'Mes y jefe obligatorios'; END IF;
  SELECT a.* INTO jefe FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE a.id_colaborador=p_id_jefe AND a.fecha_inicio<=corte AND (a.fecha_fin IS NULL OR a.fecha_fin>=mes)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  IF jefe.id IS NULL THEN RETURN jsonb_build_object('estado','SIN_JEFE','mes_fuente',mes,'miembros',miembros,'bloqueos','[]'::jsonb,'provisional',true); END IF;
  SELECT r.* INTO tarifa FROM public.f_private_compensacion_reglas_fecha(jefe.id_plan,corte) r
    JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto AND co.codigo='BONO_LIDERAZGO'
    JOIN public.tb_estado e ON e.id=r.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE (r.id_cargo IS NULL OR r.id_cargo=jefe.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=jefe.id_sucursal)
    ORDER BY ((r.id_cargo IS NOT NULL)::int+(r.id_sucursal IS NOT NULL)::int) DESC,r.prioridad DESC,r.id DESC LIMIT 1;
  FOR persona IN SELECT * FROM public.f_private_compensacion_liderazgo_equipo_seguimiento(mes,p_id_jefe,corte)
    ORDER BY nombre_completo,id
  LOOP
    n:=n+1;
    SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE a.id=persona.id_asignacion
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
    puntualidad:=NULL;
    IF asignacion.id IS NOT NULL THEN
    SELECT least(r.monto,coalesce(r.tope_importe,r.monto)) INTO puntualidad
      FROM public.f_private_compensacion_reglas_colaborador_fecha(asignacion.id_plan,corte,persona.id) r
      JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto AND co.codigo='BONO_PUNTUALIDAD'
      JOIN public.tb_estado e ON e.id=r.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE r.tipo_calculo='FIJO' AND (r.id_cargo IS NULL OR r.id_cargo=asignacion.id_cargo)
        AND (r.id_sucursal IS NULL OR r.id_sucursal=asignacion.id_sucursal)
      ORDER BY ((r.id_cargo IS NOT NULL)::int+(r.id_sucursal IS NOT NULL)::int) DESC,r.prioridad DESC,r.id DESC LIMIT 1;
    END IF;
    SELECT count(*)::int,count(*) FILTER(WHERE j.entrada_programada IS NOT NULL AND j.entrada_real IS NOT NULL)::int,
      count(*) FILTER(WHERE j.estado_dia IN('PENDIENTE','FALTA_ENTRADA','FALTA_SALIDA')
        OR (j.estado_dia='COMPLETO' AND (j.entrada_real IS NULL OR j.salida_real IS NULL)))::int,
      coalesce(jsonb_agg(jsonb_build_object('tipo','TARDANZA','fecha',j.fecha,
        'detalle','Tardanza mayor a la tolerancia del cargo',
        'minutos',public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,public.f_private_compensacion_tolerancia_asignacion(j.id_asignacion))) ORDER BY j.fecha)
        FILTER(WHERE public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,public.f_private_compensacion_tolerancia_asignacion(j.id_asignacion))>0),'[]'::jsonb)
      INTO jornadas,evaluables,incompletas,tardanzas
      FROM public.tb_asistencia_jornada j LEFT JOIN public.tb_asistencia_carga carga ON carga.id=j.id_carga
      WHERE j.id_colaborador=persona.id AND j.fecha BETWEEN persona.fecha_desde AND corte
        AND (j.id_carga IS NULL OR carga.estado_carga='CONFIRMADA');
    SELECT coalesce(jsonb_agg(jsonb_build_object(
        'tipo',CASE WHEN coalesce(ev.criterios_validacion_snapshot->>'codigo_penalidad',ev.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo) ~ 'UNIFORME$'
          THEN 'UNIFORME' ELSE 'INDISCIPLINA' END,
        'fecha',(ev.fecha_evento AT TIME ZONE 'America/Lima')::date,
        'detalle',coalesce(pt.nombre,'Incidencia confirmada')) ORDER BY ev.fecha_evento,ev.id)
        FILTER(WHERE ev.estado_evento IN('APROBADO','LIQUIDADO')),'[]'::jsonb),
      count(*) FILTER(WHERE ev.estado_evento='PENDIENTE')::int INTO incidencias,incidentes_pendientes
      FROM public.tb_compensacion_evento ev LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
      WHERE ev.id_colaborador_responsable=persona.id AND ev.periodo_imputacion=mes
        AND (ev.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN persona.fecha_desde AND corte
        AND ev.estado_evento IN('PENDIENTE','APROBADO','LIQUIDADO')
        AND coalesce(ev.criterios_validacion_snapshot->>'codigo_penalidad',ev.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo,'') ~ '(UNIFORME|INDISCIPLINA)$';
    causas:=tardanzas||incidencias;
    IF jsonb_array_length(causas)>0 THEN
      estado:='NO_ELEGIBLE'; motivo:='Pierde su aporte por incumplimiento de puntualidad o disciplina'; perdidos:=perdidos+1;
    ELSIF jornadas=0 OR evaluables=0 OR incompletas>0 OR incidentes_pendientes>0 OR puntualidad IS NULL OR puntualidad<=0 THEN
      estado:='PENDIENTE'; pendientes:=pendientes+1;
      motivo:=CASE WHEN incidentes_pendientes>0 THEN 'Incidencias pendientes de revision; no se confirma incumplimiento'
        WHEN puntualidad IS NULL OR puntualidad<=0 THEN 'Bono de puntualidad no configurado o no aplicable'
        WHEN jornadas=0 OR evaluables=0 THEN 'Sin asistencia confirmada evaluable'
        ELSE 'Marcaciones incompletas pendientes de revision' END;
    ELSE estado:='ELEGIBLE'; elegibles:=elegibles+1; motivo:='Conserva el bono con los registros confirmados hasta la fecha'; END IF;
    miembros:=miembros||jsonb_build_array(jsonb_build_object('id',persona.id,'nombre',persona.nombre_completo,'documento',persona.numero_documento,
      'estado',estado,'motivo',motivo,'causas',causas,'bono_puntualidad',CASE WHEN estado='ELEGIBLE' THEN puntualidad ELSE 0 END,
      'id_liquidacion_fuente',NULL,'fecha_desde',persona.fecha_desde,'fecha_hasta',persona.fecha_hasta,'jornadas',jornadas));
  END LOOP;
  importe:=CASE WHEN tarifa.id IS NOT NULL AND tarifa.tipo_calculo='POR_UNIDAD' AND tarifa.monto>=0 AND n>0
    THEN least(round(elegibles*tarifa.monto,2),coalesce(tarifa.tope_importe,round(elegibles*tarifa.monto,2))) END;
  RETURN jsonb_build_object('estado',CASE WHEN n=0 THEN 'SIN_EQUIPO' ELSE 'PROVISIONAL' END,
    'mes_fuente',mes,'fecha_corte',corte,'actualizado_en',now(),'provisional',true,
    'tarifa',tarifa.monto,'importe',importe,'total_equipo',n,'elegibles',elegibles,'perdidos',perdidos,'pendientes',pendientes,
    'miembros',miembros,'bloqueos',CASE WHEN n=0 THEN jsonb_build_array(jsonb_build_object('codigo','SIN_EQUIPO','mensaje','No hay ATC con asignacion vigente en la sede para la fecha evaluada'))
      WHEN tarifa.id IS NULL THEN jsonb_build_array(jsonb_build_object('codigo','SIN_TARIFA','mensaje','Configura la tarifa de liderazgo'))
      ELSE '[]'::jsonb END);
END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liderazgo_seguimiento(date, bigint) FROM PUBLIC, anon, authenticated;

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
      public.f_private_asistencia_minutos_tardanza(aj.entrada_programada,aj.entrada_real,public.f_private_compensacion_tolerancia_asignacion(aj.id_asignacion))::numeric cantidad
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
  JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, t.fecha_inicio, p_id_colaborador) r
    ON r.configuracion ->> 'fuente_operacion' = fo.fuente_operacion
   AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
   AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  WHERE UPPER(BTRIM(es.nombre)) = 'ACTIVO'
    AND co.naturaleza = 'INGRESO'
    AND (co.codigo NOT IN('COMISION_REGISTRO_EFECTIVIZACION','COMISION_AUDITAR_NUEVOS') OR t.cargo_codigo NOT IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS') OR EXISTS(
      SELECT 1 FROM public.tb_cliente cn WHERE cn.id=fo.id_cliente
      AND fo.fecha_atribucion BETWEEN cn.fecha_registro AND cn.fecha_registro+interval '168 hours'
      AND fo.id_operacion=(SELECT first_op.id FROM public.tb_operacion_proceso first_op
        CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(first_op.id) st
        WHERE first_op.id_cliente=cn.id AND st->>'pagada'='true'
          AND (st->>'fecha_pago')::timestamptz BETWEEN cn.fecha_registro AND cn.fecha_registro+interval '168 hours'
        ORDER BY (st->>'fecha_pago')::timestamptz,first_op.id LIMIT 1)))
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
    'clave_origen', CASE WHEN ro.fuente_operacion='CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'
 THEN 'CAPTACION:COMISION_REGISTRO_EFECTIVIZACION:'||ro.id_cliente||':'||p_id_colaborador
 ELSE 'OPERACION:' || ro.id_operacion || ':REGLA:' || ro.id_regla END,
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
    'id_operacion', CASE WHEN ev.datos->>'flujo'='MARKETING_CAPTURA_V1' OR EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion ma JOIN public.tb_compensacion_cargo mc ON mc.id=ma.id_cargo AND mc.codigo='DISENO_MARKETING'
      WHERE ma.id_colaborador=ev.id_colaborador_beneficiario AND (ev.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN ma.fecha_inicio AND coalesce(ma.fecha_fin,'infinity'::date))
      THEN (SELECT min(mr.id_operacion) FROM public.tb_compensacion_evento_referencia mr WHERE mr.id_evento=ev.id AND mr.id_operacion IS NOT NULL) END,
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
      'evidencia', ev.evidencia,
      'referencias_marketing',CASE WHEN ev.datos->>'flujo'='MARKETING_CAPTURA_V1' THEN ev.datos->'fuente_operacion' ELSE NULL END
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
    AND public.f_private_compensacion_marketing_evento_vigente(ev.id)
    AND (NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador cp JOIN public.tb_usuario up ON up.id=cp.id_usuario WHERE cp.id=p_id_colaborador AND up.id_rol=2)
      OR public.f_private_compensacion_pagos_evento_vigente(ev.id))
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
      WHEN penalidad.codigo ~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$' THEN public.f_private_compensacion_pagos_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA') THEN public.f_private_compensacion_marketing_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA') THEN public.f_private_compensacion_atc_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA')
      THEN public.f_private_compensacion_facturacion_descuento_incidente(ev.id)
      ELSE ev.importe_aprobado END AS importe,
      penalidad.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA','JEFE_UNIFORME','JEFE_INDISCIPLINA','FAC_UNIFORME','FAC_INDISCIPLINA','MKT_UNIFORME','MKT_INDISCIPLINA') AS cronologico
  ) efectivo
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND penalidad.codigo <> 'JEFE_ERROR_CUADRO' AND penalidad.codigo !~ '^PAG_[A-Z_]+_ERROR_CUADRO$'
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
  UNION ALL SELECT linea FROM detalle_operaciones WHERE public.f_private_compensacion_captacion_linea_aprobada(linea,p_id_colaborador)
  UNION ALL SELECT linea FROM detalle_eventos
  UNION ALL SELECT j FROM public.f_private_compensacion_marketing_descuentos(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_pagos_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_jefatura_registro_presencial(p_id_periodo,p_id_colaborador) j
    UNION ALL SELECT j FROM public.f_private_compensacion_facturacion_auditoria_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_tiktok_detalles(p_id_periodo,p_id_colaborador) j WHERE public.f_private_compensacion_captacion_linea_aprobada(j,p_id_colaborador)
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
    UNION ALL SELECT x FROM public.f_private_compensacion_pagos_cuadro(p_id_periodo,p_id_colaborador,
      coalesce((SELECT sum((linea->>'importe')::numeric) FROM detalles_base WHERE linea->>'categoria'='COMISION' AND linea->>'naturaleza'='INGRESO'),0)) x
    UNION ALL
    SELECT x FROM public.f_private_compensacion_jefatura_cuadro(p_id_periodo,p_id_colaborador,
      coalesce((SELECT sum((linea->>'importe')::numeric) FROM detalles_base
        WHERE linea->>'categoria'='COMISION' AND linea->>'naturaleza'='INGRESO'),0)) x
  ), bloqueos AS (
  SELECT jsonb_build_object('codigo','MARKETING_FUENTE_EN_REVISION','mensaje','Fuente de Marketing aprobada requiere revision o ajuste autorizado','id_evento',e.id) bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  WHERE (e.id_colaborador_beneficiario=p_id_colaborador OR e.id_colaborador_responsable=p_id_colaborador) AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_marketing_evento_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','PAGOS_FUENTE_EN_REVISION','mensaje','Una fuente aprobada de Pagos requiere nueva revision','id_evento',e.id) bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2
  WHERE c.id=p_id_colaborador AND e.estado_evento='APROBADO' AND e.id_penalidad_tipo IS NULL AND NOT public.f_private_compensacion_pagos_evento_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','FACTURACION_AUDITORIA_EN_REVISION','mensaje','Una fuente de auditoria aprobada requiere nueva revision antes de consolidar','id_evento',e.id) AS bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  WHERE e.id_colaborador_beneficiario=p_id_colaborador AND e.estado_evento='APROBADO' AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
    AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','FACTURACION_INNOVACION_EN_IMPLEMENTACION','mensaje','La propuesta requiere implementacion comprobada antes de consolidar','id_evento',e.id)
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo='PROPUESTA_INNOVACION'
  JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario
  JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=5
  WHERE c.id=p_id_colaborador AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_innovacion_comprobada(e.id)
  UNION ALL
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
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liquidacion_simular(bigint, bigint) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_puntualidad_mes(p_periodo date, p_id_colaborador bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  desde date := date_trunc('month',p_periodo)::date;
  hasta date := (date_trunc('month',p_periodo)+interval '1 month - 1 day')::date;
  referencia date;
  a public.tb_compensacion_asignacion%ROWTYPE;
  r public.tb_compensacion_regla%ROWTYPE;
  jornadas integer; tardanzas integer; incompletas integer; incidencias integer; evaluables integer;
  primera bigint; monto numeric := 0; importe numeric := 0; estado text; motivo text;
  detalle jsonb; concepto bigint; seguimiento jsonb;
BEGIN
  IF p_periodo IS NULL OR p_id_colaborador IS NULL THEN RAISE EXCEPTION 'Mes y colaborador obligatorios'; END IF;
  referencia := LEAST(hasta,(now() AT TIME ZONE 'America/Lima')::date);
  SELECT ax.* INTO a FROM public.tb_compensacion_asignacion ax
    JOIN public.tb_estado e ON e.id=ax.id_estado AND upper(e.nombre)='ACTIVO'
    WHERE ax.id_colaborador=p_id_colaborador AND ax.fecha_inicio<=LEAST(hasta,referencia)
      AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=desde)
    ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1;
  IF a.id IS NOT NULL THEN
    SELECT rx.* INTO r FROM public.f_private_compensacion_reglas_colaborador_fecha(a.id_plan,referencia,p_id_colaborador) rx
      JOIN public.tb_compensacion_concepto co ON co.id=rx.id_concepto AND co.codigo='BONO_PUNTUALIDAD'
      JOIN public.tb_estado ec ON ec.id=co.id_estado AND upper(ec.nombre)='ACTIVO'
      JOIN public.tb_estado er ON er.id=rx.id_estado AND upper(er.nombre)='ACTIVO'
      WHERE (rx.id_cargo IS NULL OR rx.id_cargo=a.id_cargo) AND (rx.id_sucursal IS NULL OR rx.id_sucursal=a.id_sucursal)
      ORDER BY ((rx.id_cargo IS NOT NULL)::int+(rx.id_sucursal IS NOT NULL)::int) DESC,rx.prioridad DESC,rx.id DESC LIMIT 1;
  END IF;
  monto := GREATEST(LEAST(COALESCE(r.monto,0),COALESCE(r.tope_importe,r.monto,0)),0);
  SELECT count(*)::int,
    count(*) FILTER(WHERE public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,public.f_private_compensacion_tolerancia_asignacion(j.id_asignacion))>0)::int,
    count(*) FILTER(WHERE j.estado_dia IN('PENDIENTE','FALTA_ENTRADA','FALTA_SALIDA')
      OR (j.estado_dia='COMPLETO' AND (j.entrada_programada IS NULL OR j.entrada_real IS NULL OR j.salida_real IS NULL)))::int,
    min(j.id) FILTER(WHERE j.entrada_real IS NOT NULL AND j.entrada_programada IS NOT NULL),
    count(*) FILTER(WHERE j.entrada_real IS NOT NULL AND j.entrada_programada IS NOT NULL)::int,
    COALESCE(jsonb_agg(jsonb_build_object('fecha',j.fecha,'entrada_programada',j.entrada_programada,
      'entrada_real',j.entrada_real,'minutos',public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,public.f_private_compensacion_tolerancia_asignacion(j.id_asignacion)))
      ORDER BY j.fecha) FILTER(WHERE public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,public.f_private_compensacion_tolerancia_asignacion(j.id_asignacion))>0),'[]'::jsonb)
    INTO jornadas,tardanzas,incompletas,primera,evaluables,detalle
    FROM public.tb_asistencia_jornada j WHERE j.id_colaborador=p_id_colaborador AND j.fecha BETWEEN desde AND hasta;
  SELECT count(*)::int INTO incidencias FROM public.tb_compensacion_evento ev
    LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
    WHERE ev.id_colaborador_responsable=p_id_colaborador AND ev.periodo_imputacion=desde
      AND ev.estado_evento IN('APROBADO','LIQUIDADO')
      AND COALESCE(ev.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo,'') ~ '(UNIFORME|INDISCIPLINA)$';
  IF tardanzas>0 THEN estado:='PERDIDO'; motivo:='Una tardanza mayor a la tolerancia del cargo ('||public.f_private_compensacion_tolerancia_asignacion(a.id)||' minutos) hace perder el bono de todo el mes';
  ELSIF incidencias>0 THEN estado:='PERDIDO'; motivo:='Incidencia aprobada de uniforme o indisciplina en el mes';
  ELSIF jornadas=0 OR evaluables=0 THEN estado:='SIN_DATOS'; motivo:='Importa y confirma el Excel con entradas y horarios evaluables de este mes';
  ELSIF incompletas>0 THEN estado:='REVISAR'; motivo:='Completa las marcaciones pendientes para evaluar el bono';
  ELSIF r.id IS NULL OR r.tipo_calculo<>'FIJO' OR r.monto IS NULL THEN estado:='SIN_TARIFA'; motivo:='No hay un importe fijo de puntualidad configurado para el colaborador';
  ELSIF monto=0 THEN estado:='NO_APLICA'; motivo:='El importe configurado del bono es S/ 0.00';
  ELSE estado:='CONSERVA'; importe:=monto; motivo:='Sin tardanzas mayores a la tolerancia del cargo ni incidencias aprobadas que retiren el bono'; END IF;
  -- Resumen mensual por persona. La tarifa se resuelve por fecha/asignacion,
  -- no con el cargo actual: conserva importes personalizados y su vigencia.
  WITH dias AS (
    SELECT j.*,
      public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,public.f_private_compensacion_tolerancia_asignacion(j.id_asignacion)) tarde,
      CASE WHEN j.salida_programada IS NULL OR j.salida_real IS NULL THEN 0
        ELSE GREATEST(FLOOR(EXTRACT(EPOCH FROM (j.salida_programada-j.salida_real))/60)::int,0) END anticipada,
      rx.monto tarifa,
      (ca.codigo<>'ASISTENTE_VIRTUAL_PAGOS'
        AND EXTRACT(isodow FROM j.fecha)::smallint=ANY(h.dias_semana)
        AND NOT(j.fecha=ANY(public.f_private_compensacion_calendario_asignacion(ax.id,j.fecha)))) penalizable
    FROM public.tb_asistencia_jornada j
    JOIN public.tb_compensacion_asignacion ax ON ax.id=j.id_asignacion
    JOIN public.tb_compensacion_cargo ca ON ca.id=ax.id_cargo
    CROSS JOIN LATERAL public.f_private_compensacion_jornada_fecha(ax.id_jornada,j.fecha) h
    LEFT JOIN LATERAL (
      SELECT rr.monto FROM public.f_private_compensacion_reglas_colaborador_fecha(ax.id_plan,j.fecha,p_id_colaborador) rr
      JOIN public.tb_compensacion_concepto co ON co.id=rr.id_concepto AND co.codigo='PENALIDAD_TARDANZA'
      JOIN public.tb_estado er ON er.id=rr.id_estado AND upper(er.nombre)='ACTIVO'
      WHERE rr.tipo_calculo='POR_MINUTO'
        AND (rr.id_cargo IS NULL OR rr.id_cargo=ax.id_cargo)
        AND (rr.id_sucursal IS NULL OR rr.id_sucursal=ax.id_sucursal)
      ORDER BY ((rr.id_cargo IS NOT NULL)::int+(rr.id_sucursal IS NOT NULL)::int) DESC,rr.prioridad DESC,rr.id DESC LIMIT 1
    ) rx ON true
    WHERE j.id_colaborador=p_id_colaborador AND j.fecha BETWEEN desde AND hasta
  )
  SELECT jsonb_build_object(
    'minutos_tarde',COALESCE(sum(tarde),0),
    'salidas_anticipadas',count(*) FILTER(WHERE anticipada>0),
    'minutos_salida_anticipada',COALESCE(sum(anticipada),0),
    'descuento_tardanzas',COALESCE(sum(ROUND(tarde*tarifa,2)) FILTER(WHERE penalizable),0),
    'descuento_salidas_anticipadas',COALESCE(sum(ROUND(anticipada*tarifa,2)) FILTER(WHERE penalizable),0),
    'descuentos_sin_tarifa',count(*) FILTER(WHERE penalizable AND (tarde>0 OR anticipada>0) AND tarifa IS NULL),
    'horarios',COALESCE(jsonb_agg(DISTINCT jsonb_build_object(
      'entrada',to_char(entrada_programada AT TIME ZONE 'America/Lima','HH24:MI'),
      'salida',to_char(salida_programada AT TIME ZONE 'America/Lima','HH24:MI')))
      FILTER(WHERE entrada_programada IS NOT NULL AND salida_programada IS NOT NULL),'[]'::jsonb))
  INTO seguimiento FROM dias;
  -- Mostrar el horario asignado aun cuando todavia no hay marcaciones.
  IF seguimiento->'horarios'='[]'::jsonb AND a.id IS NOT NULL THEN
    SELECT seguimiento||jsonb_build_object('horarios',jsonb_build_array(jsonb_build_object(
      'entrada',to_char(h.hora_entrada,'HH24:MI'),'salida',to_char(h.hora_salida,'HH24:MI'))))
      INTO seguimiento FROM public.f_private_compensacion_jornada_fecha(a.id_jornada,referencia) h;
  END IF;
  RETURN COALESCE(seguimiento,'{}'::jsonb)||jsonb_build_object('id_colaborador',p_id_colaborador,'periodo',desde,'estado',estado,'motivo',motivo,
    'tolerancia_minutos',public.f_private_compensacion_tolerancia_asignacion(a.id),'jornadas',jornadas,'tardanzas',tardanzas,'marcaciones_pendientes',incompletas,
    'incidencias',incidencias,'bono_referencia',monto,'importe',importe,'detalle_tardanzas',detalle,
    'id_jornada',primera,'id_asignacion',a.id,'id_regla',r.id,'id_concepto',r.id_concepto,
    'regla_snapshot',to_jsonb(r),'provisional',hasta >= (now() AT TIME ZONE 'America/Lima')::date);
END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_puntualidad_mes(date, bigint) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_puntualidad(p_periodo date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; desde date; hasta date; items jsonb;
BEGIN
  IF p_periodo IS NULL THEN RAISE EXCEPTION 'Selecciona el mes'; END IF;
  ctx:=public.f_private_compensacion_contexto('BONO:BONO_PUNTUALIDAD','CONSULTAR');
  desde:=date_trunc('month',p_periodo)::date;
  hasta:=(desde+interval '1 month - 1 day')::date;
  WITH asignados AS (
    SELECT DISTINCT ON(c.id) c.id,c.nombre_completo,c.numero_documento,ca.nombre cargo,s.nombre sede
    FROM public.tb_compensacion_colaborador c
    JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(e.nombre)='ACTIVO'
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
    JOIN public.tb_sucursal s ON s.id=a.id_sucursal
    WHERE a.fecha_inicio<=hasta AND (a.fecha_fin IS NULL OR a.fecha_fin>=desde)
      AND (ctx->>'alcance'='GLOBAL'
        OR (ctx->>'alcance'='PROPIO' AND c.id=NULLIF(ctx->>'id_colaborador','')::bigint)
        OR (ctx->>'alcance'='SEDE' AND a.id_sucursal=NULLIF(ctx->>'id_sucursal_alcance','')::bigint))
    ORDER BY c.id,a.fecha_inicio DESC,a.id DESC
  )
  SELECT COALESCE(jsonb_agg(public.f_private_compensacion_puntualidad_mes(desde,id)||jsonb_build_object(
    'nombre',nombre_completo,'documento',numero_documento,'cargo',cargo,'sede',sede) ORDER BY nombre_completo),'[]'::jsonb)
    INTO items FROM asignados;
  RETURN jsonb_build_object('periodo',desde,'items',items);
END;
$function$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_puntualidad(date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_puntualidad(date) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_cargo(p_id bigint DEFAULT NULL::bigint, p_busqueda character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONSULTAR'
  );

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', c.id,
    'codigo', c.codigo,
    'nombre', c.nombre,
    'descripcion', c.descripcion,
    'orden', c.orden,
    'minutos_tolerancia', c.minutos_tolerancia,
    'id_estado', c.id_estado,
    'estado_nombre', e.nombre,
    'id_usuario', c.id_usuario,
    'fecha_registro', c.fecha_registro,
    'fecha_actualizacion', c.fecha_actualizacion
  )
  FROM public.tb_compensacion_cargo c
  JOIN public.tb_estado e ON e.id = c.id_estado
  WHERE (p_id IS NULL OR c.id = p_id)
    AND (
      p_busqueda IS NULL
      OR c.codigo ILIKE '%' || TRIM(p_busqueda) || '%'
      OR c.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
    )
    AND (p_id_estado IS NULL OR c.id_estado = p_id_estado)
  ORDER BY c.orden, c.nombre, c.id;
END;
$function$;
REVOKE ALL ON FUNCTION public.f_get_tb_compensacion_cargo(bigint, character varying, bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_compensacion_cargo(bigint, character varying, bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_parametros_guardar(p_id_plan_version bigint, p_cambios jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_item jsonb;
  v_id bigint;
  v_tipo text;
  v_estado text;
  v_actual text;
  v_valor text;
  v_anterior text;
  v_calculo text;
  v_cantidad integer := 0;
BEGIN
  PERFORM public.f_private_compensacion_contexto('CONFIGURACION', 'CONFIGURAR');
  IF p_cambios IS NULL OR jsonb_typeof(p_cambios) <> 'array' THEN
    RAISE EXCEPTION 'Los cambios deben ser una lista';
  END IF;
  IF jsonb_array_length(p_cambios) > 1000 THEN
    RAISE EXCEPTION 'Demasiados parametros en una solicitud';
  END IF;

  SELECT pv.estado_version INTO v_estado
  FROM public.tb_compensacion_plan_version pv
  JOIN public.tb_compensacion_plan p ON p.id = pv.id_plan
  WHERE pv.id = p_id_plan_version
    AND p.codigo = 'PLAN_COMPENSACIONES_GENERAL'
  FOR UPDATE OF pv;
  IF NOT FOUND OR v_estado <> 'BORRADOR' THEN
    RAISE EXCEPTION 'La configuracion ya no es editable. Actualiza la pantalla';
  END IF;
  IF EXISTS (
    SELECT 1 FROM jsonb_array_elements(p_cambios) x
    GROUP BY x->>'tipo', x->>'id' HAVING count(*) > 1
  ) THEN
    RAISE EXCEPTION 'Un parametro no puede enviarse dos veces';
  END IF;

  FOR v_item IN
    SELECT x FROM jsonb_array_elements(p_cambios) x
    ORDER BY x->>'tipo', (x->>'id')::bigint
  LOOP
    v_tipo := v_item->>'tipo';
    v_id := (v_item->>'id')::bigint;
    v_valor := NULLIF(btrim(v_item->>'valor'), '');
    v_anterior := NULLIF(btrim(v_item->>'anterior'), '');
    v_actual := NULL;
    IF v_id IS NULL OR v_valor IS NULL OR v_anterior IS NULL THEN
      RAISE EXCEPTION 'Completa el valor y su referencia anterior';
    END IF;

    CASE v_tipo
      WHEN 'REGLA' THEN
        SELECT CASE WHEN r.tipo_calculo = 'PORCENTAJE' THEN r.porcentaje ELSE r.monto END::text,
               r.tipo_calculo INTO v_actual, v_calculo
        FROM public.tb_compensacion_regla r
        WHERE r.id = v_id AND r.id_plan_version = p_id_plan_version
          AND r.tipo_calculo <> 'FORMULA'
          AND COALESCE(r.configuracion->>'metodo_extra', '') <> 'RECARGO_TRAMOS'
        FOR UPDATE;
      WHEN 'META' THEN
        SELECT m.valor_meta::text INTO v_actual
        FROM public.tb_compensacion_meta_sede m
        WHERE m.id = v_id AND m.id_plan_version = p_id_plan_version FOR UPDATE;
      WHEN 'PENALIDAD' THEN
        SELECT p.monto_referencia::text INTO v_actual
        FROM public.tb_compensacion_penalidad_tipo p
        WHERE p.id = v_id AND p.id_plan_version = p_id_plan_version
          AND p.monto_referencia > 0 FOR UPDATE;
      WHEN 'TOLERANCIA_CARGO' THEN
        -- SQL118: la tolerancia de tardanza se define por cargo; el valor es obligatorio para poder compararlo.
        SELECT c.minutos_tolerancia::text INTO v_actual
        FROM public.tb_compensacion_cargo c
        WHERE c.id = v_id FOR UPDATE;
      WHEN 'ENTRADA', 'SALIDA', 'TOLERANCIA', 'REFRIGERIO' THEN
        SELECT CASE v_tipo
          WHEN 'ENTRADA' THEN to_char(j.hora_entrada, 'HH24:MI')
          WHEN 'SALIDA' THEN to_char(j.hora_salida, 'HH24:MI')
          WHEN 'TOLERANCIA' THEN j.minutos_tolerancia::text
          ELSE j.minutos_descanso::text END INTO v_actual
        FROM public.tb_compensacion_jornada j WHERE j.id = v_id FOR UPDATE;
      ELSE
        RAISE EXCEPTION 'Parametro no permitido';
    END CASE;
    IF v_actual IS NULL THEN
      RAISE EXCEPTION 'El parametro no existe o no pertenece a esta configuracion';
    END IF;

    IF v_tipo IN ('ENTRADA', 'SALIDA') THEN
      IF v_valor !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
         OR v_anterior !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' THEN
        RAISE EXCEPTION 'El horario debe tener formato HH:MM';
      END IF;
      IF v_actual <> v_anterior THEN
        RAISE EXCEPTION 'Otro usuario cambio este parametro. Actualiza antes de guardar';
      END IF;
      IF v_actual = v_valor THEN CONTINUE; END IF;
      PERFORM public.f_patch_tb_compensacion_jornada(
        p_id => v_id,
        p_hora_entrada => CASE WHEN v_tipo = 'ENTRADA' THEN v_valor::time ELSE NULL END,
        p_hora_salida => CASE WHEN v_tipo = 'SALIDA' THEN v_valor::time ELSE NULL END
      );
    ELSE
      IF v_valor !~ '^[0-9]+([.][0-9]+)?$' OR v_anterior !~ '^[0-9]+([.][0-9]+)?$' THEN
        RAISE EXCEPTION 'El importe debe ser un numero no negativo';
      END IF;
      IF v_actual::numeric <> v_anterior::numeric THEN
        RAISE EXCEPTION 'Otro usuario cambio este parametro. Actualiza antes de guardar';
      END IF;
      IF v_actual::numeric = v_valor::numeric THEN CONTINUE; END IF;
      CASE v_tipo
        WHEN 'REGLA' THEN
          IF v_calculo = 'PORCENTAJE' AND v_valor::numeric > 100 THEN
            RAISE EXCEPTION 'El porcentaje no puede superar 100';
          END IF;
          PERFORM public.f_patch_tb_compensacion_regla(
            p_id => v_id,
            p_monto => CASE WHEN v_calculo <> 'PORCENTAJE' THEN v_valor::numeric ELSE NULL END,
            p_porcentaje => CASE WHEN v_calculo = 'PORCENTAJE' THEN v_valor::numeric ELSE NULL END
          );
        WHEN 'META' THEN
          PERFORM public.f_patch_tb_compensacion_meta_sede(p_id => v_id, p_valor_meta => v_valor::numeric);
        WHEN 'PENALIDAD' THEN
          PERFORM public.f_patch_tb_compensacion_penalidad_tipo(p_id => v_id, p_monto_referencia => v_valor::numeric);
        WHEN 'TOLERANCIA_CARGO' THEN
          IF v_valor::numeric > 1440 OR v_valor::numeric <> trunc(v_valor::numeric) THEN
            RAISE EXCEPTION 'La tolerancia debe ser un entero de minutos entre 0 y 1440';
          END IF;
          UPDATE public.tb_compensacion_cargo SET minutos_tolerancia = v_valor::integer, fecha_actualizacion = now() WHERE id = v_id;
        ELSE
          IF v_valor::numeric > 1440 OR v_valor::numeric <> trunc(v_valor::numeric) THEN
            RAISE EXCEPTION 'Los minutos deben ser enteros entre 0 y 1440';
          END IF;
          PERFORM public.f_patch_tb_compensacion_jornada(
            p_id => v_id,
            p_minutos_tolerancia => CASE WHEN v_tipo = 'TOLERANCIA' THEN v_valor::integer ELSE NULL END,
            p_minutos_descanso => CASE WHEN v_tipo = 'REFRIGERIO' THEN v_valor::integer ELSE NULL END
          );
      END CASE;
    END IF;
    v_cantidad := v_cantidad + 1;
  END LOOP;
  RETURN jsonb_build_object('parametros_guardados', v_cantidad);
END;
$function$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_parametros_guardar(bigint, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_parametros_guardar(bigint, jsonb) TO authenticated;

-- DROP informativo; no ejecutar el resultado al instalar.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_tolerancia_asignacion', 'f_private_asistencia_minutos_tardanza', 'f_private_compensacion_atc_descuento_incidente', 'f_private_compensacion_facturacion_descuento_incidente', 'f_private_compensacion_jefatura_descuento_incidente', 'f_private_compensacion_marketing_descuento_incidente', 'f_private_compensacion_pagos_descuento_incidente', 'f_private_asistencia_consolidar_carga', 'f_post_tb_asistencia_solicitud_resolver', 'f_private_compensacion_liderazgo_seguimiento', 'f_private_compensacion_liquidacion_simular', 'f_private_compensacion_puntualidad_mes', 'f_get_compensacion_puntualidad', 'f_get_tb_compensacion_cargo', 'f_post_compensacion_parametros_guardar')
ORDER BY n.nspname,p.proname;
