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
      AND j.entrada_real>j.entrada_programada+interval '5 minutes'
  ) INTO perdio;
  -- 20/dia y 15/hecho proceden de la penalidad registrada, no de constantes.
  RETURN CASE WHEN perdio THEN pt.monto_referencia ELSE 0::numeric END;
END;
$function$
