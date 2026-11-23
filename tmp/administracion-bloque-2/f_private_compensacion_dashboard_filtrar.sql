CREATE OR REPLACE FUNCTION public.f_private_compensacion_dashboard_filtrar(p_datos jsonb, p_mes date, p_estado text DEFAULT NULL::text, p_desde date DEFAULT NULL::date, p_hasta date DEFAULT NULL::date, p_criterio text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
 SET "TimeZone" TO 'America/Lima'
AS $function$
DECLARE mes date:=date_trunc('month',p_mes)::date; fin date; desde date; hasta date; registros jsonb;
BEGIN
 fin:=(mes+interval '1 month')::date;
 IF p_desde>p_hasta THEN RAISE EXCEPTION 'Desde no puede ser posterior a Hasta'; END IF;
 IF p_estado IS NOT NULL AND p_estado NOT IN('PENDIENTE','PROVISIONAL','HABILITADO','APROBADA','PAGO_PARCIAL','PAGADA','ESPERANDO_OPERACION','OPERACION_PENDIENTE','EN_IMPLEMENTACION','EN_REVISION')
 THEN RAISE EXCEPTION 'Estado de origen invalido'; END IF;
 IF p_criterio IS NOT NULL AND p_criterio NOT IN('ATENCIONES','CALIFICACIONES') THEN RAISE EXCEPTION 'Criterio invalido'; END IF;
 desde:=greatest(mes,coalesce(p_desde,mes)); hasta:=least(fin,coalesce(p_hasta+1,fin));
 SELECT coalesce(jsonb_agg(r ORDER BY r->>'codigo',r->>'clave'),'[]') INTO registros
 FROM jsonb_array_elements(p_datos->'registros') r
 WHERE (p_estado IS NULL OR r->>'estado'=p_estado)
   AND (p_criterio IS NULL OR (r->>'codigo'='BONO_COLABORADOR_MES' AND r->>'concepto_origen'=
     CASE p_criterio WHEN 'ATENCIONES' THEN 'BONO_COLABORADOR_ATENCIONES' ELSE 'BONO_COLABORADOR_CALIFICACIONES' END))
   AND ((p_desde IS NULL AND p_hasta IS NULL) OR (desde<hasta
   AND (CASE WHEN nullif(r->>'fecha_filtro','') IS NULL THEN desde=mes AND hasta=fin
     WHEN length(r->>'fecha_filtro')=10 THEN (r->>'fecha_filtro')::date>=desde AND (r->>'fecha_filtro')::date<hasta
     ELSE (r->>'fecha_filtro')::timestamptz>=(desde::timestamp AT TIME ZONE 'America/Lima')
       AND (r->>'fecha_filtro')::timestamptz<(hasta::timestamp AT TIME ZONE 'America/Lima') END)));
 RETURN p_datos||jsonb_build_object('registros',registros,'filtros',jsonb_build_object(
   'estado',p_estado,'desde',desde,'hasta_exclusivo',hasta,'criterio',p_criterio,'zona','America/Lima'),
   'nota_fechas','Rango intersectado con el mes de imputación en Lima. Líneas sin fecha diaria verificable solo se incluyen al consultar el mes completo.');
END;
$function$
