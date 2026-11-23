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
    count(*) FILTER(WHERE public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5)>0)::int,
    count(*) FILTER(WHERE j.estado_dia IN('PENDIENTE','FALTA_ENTRADA','FALTA_SALIDA')
      OR (j.estado_dia='COMPLETO' AND (j.entrada_programada IS NULL OR j.entrada_real IS NULL OR j.salida_real IS NULL)))::int,
    min(j.id) FILTER(WHERE j.entrada_real IS NOT NULL AND j.entrada_programada IS NOT NULL),
    count(*) FILTER(WHERE j.entrada_real IS NOT NULL AND j.entrada_programada IS NOT NULL)::int,
    COALESCE(jsonb_agg(jsonb_build_object('fecha',j.fecha,'entrada_programada',j.entrada_programada,
      'entrada_real',j.entrada_real,'minutos',public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5))
      ORDER BY j.fecha) FILTER(WHERE public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5)>0),'[]'::jsonb)
    INTO jornadas,tardanzas,incompletas,primera,evaluables,detalle
    FROM public.tb_asistencia_jornada j WHERE j.id_colaborador=p_id_colaborador AND j.fecha BETWEEN desde AND hasta;
  SELECT count(*)::int INTO incidencias FROM public.tb_compensacion_evento ev
    LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
    WHERE ev.id_colaborador_responsable=p_id_colaborador AND ev.periodo_imputacion=desde
      AND ev.estado_evento IN('APROBADO','LIQUIDADO')
      AND COALESCE(ev.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo,'') ~ '(UNIFORME|INDISCIPLINA)$';
  IF tardanzas>0 THEN estado:='PERDIDO'; motivo:='Una tardanza mayor a 5 minutos hace perder el bono de todo el mes';
  ELSIF incidencias>0 THEN estado:='PERDIDO'; motivo:='Incidencia aprobada de uniforme o indisciplina en el mes';
  ELSIF jornadas=0 OR evaluables=0 THEN estado:='SIN_DATOS'; motivo:='Importa y confirma el Excel con entradas y horarios evaluables de este mes';
  ELSIF incompletas>0 THEN estado:='REVISAR'; motivo:='Completa las marcaciones pendientes para evaluar el bono';
  ELSIF r.id IS NULL OR r.tipo_calculo<>'FIJO' OR r.monto IS NULL THEN estado:='SIN_TARIFA'; motivo:='No hay un importe fijo de puntualidad configurado para el colaborador';
  ELSIF monto=0 THEN estado:='NO_APLICA'; motivo:='El importe configurado del bono es S/ 0.00';
  ELSE estado:='CONSERVA'; importe:=monto; motivo:='Sin tardanzas mayores a 5 minutos ni incidencias aprobadas que retiren el bono'; END IF;
  -- Resumen mensual por persona. La tarifa se resuelve por fecha/asignacion,
  -- no con el cargo actual: conserva importes personalizados y su vigencia.
  WITH dias AS (
    SELECT j.*,
      public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5) tarde,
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
    'tolerancia_minutos',5,'jornadas',jornadas,'tardanzas',tardanzas,'marcaciones_pendientes',incompletas,
    'incidencias',incidencias,'bono_referencia',monto,'importe',importe,'detalle_tardanzas',detalle,
    'id_jornada',primera,'id_asignacion',a.id,'id_regla',r.id,'id_concepto',r.id_concepto,
    'regla_snapshot',to_jsonb(r),'provisional',hasta >= (now() AT TIME ZONE 'America/Lima')::date);
END;
$function$
