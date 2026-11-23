-- Seguimiento diario provisional. No sustituye el calculo confirmado de SQL29
-- ni escribe eventos, equipos o sueldos. Datos hasta la fecha de Lima.
-- El equipo se obtiene de las asignaciones laborales, no de un registro manual.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_liderazgo_equipo(p_mes date,p_id_jefe bigint,p_hasta date DEFAULT NULL)
RETURNS TABLE(id bigint,nombre_completo text,numero_documento text,fecha_desde date,fecha_hasta date,id_asignacion bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public
AS $$
  WITH limite AS (
    SELECT date_trunc('month',p_mes)::date inicio,
      least(coalesce(p_hasta,(date_trunc('month',p_mes)+interval '1 month - 1 day')::date),
        (date_trunc('month',p_mes)+interval '1 month - 1 day')::date) corte
  ), jefe AS (
    SELECT a.*,greatest(a.fecha_inicio,c.fecha_ingreso) inicio_laboral,c.fecha_cese
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    CROSS JOIN limite l
    WHERE a.id_colaborador=p_id_jefe AND a.fecha_inicio<=l.corte AND c.fecha_ingreso<=l.corte
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=l.corte) AND (c.fecha_cese IS NULL OR c.fecha_cese>=l.corte)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
  )
  SELECT DISTINCT ON(c.id) c.id,c.nombre_completo::text,c.numero_documento::text,
    greatest(l.inicio,j.inicio_laboral,a.fecha_inicio,c.fecha_ingreso),
    least(j.fecha_fin,j.fecha_cese,a.fecha_fin,c.fecha_cese),a.id
  FROM public.tb_compensacion_asignacion a
  JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador
  JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
  JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  JOIN jefe j ON j.id_sucursal=a.id_sucursal
  CROSS JOIN limite l
  WHERE c.id<>p_id_jefe AND a.fecha_inicio<=l.corte AND c.fecha_ingreso<=l.corte
    AND (a.fecha_fin IS NULL OR a.fecha_fin>=l.corte) AND (c.fecha_cese IS NULL OR c.fecha_cese>=l.corte)
  ORDER BY c.id,a.fecha_inicio DESC,a.id DESC;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liderazgo_equipo(date,bigint,date) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_liderazgo_seguimiento(p_mes date,p_id_jefe bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth
AS $$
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
  FOR persona IN SELECT * FROM public.f_private_compensacion_liderazgo_equipo(mes,p_id_jefe,corte)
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
        'detalle','Tardanza mayor a la tolerancia de 5 minutos',
        'minutos',public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5)) ORDER BY j.fecha)
        FILTER(WHERE public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5)>0),'[]'::jsonb)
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
    'miembros',miembros,'bloqueos',CASE WHEN n=0 THEN jsonb_build_array(jsonb_build_object('codigo','SIN_EQUIPO','mensaje','No hay ATC con asignacion laboral vigente en la sede del jefe para la fecha evaluada'))
      WHEN tarifa.id IS NULL THEN jsonb_build_array(jsonb_build_object('codigo','SIN_TARIFA','mensaje','Configura la tarifa de liderazgo'))
      ELSE '[]'::jsonb END);
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liderazgo_seguimiento(date,bigint) FROM PUBLIC,anon,authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_liderazgo_equipo','f_private_compensacion_liderazgo_seguimiento')
ORDER BY n.nspname,p.proname;
