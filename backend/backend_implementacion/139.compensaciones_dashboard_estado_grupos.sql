-- 139. Dashboard de Compensaciones: filtro de estado en tres grupos (Pendiente / Aprobado / Rechazado).
-- El Dashboard mostraba estados de seguimiento (Cumple, Pago parcial, Pagado, Sin operación...). Se agrupan por significado:
--   PENDIENTE: PENDIENTE, EN_REVISION, ESPERANDO_OPERACION, OPERACION_PENDIENTE, PROVISIONAL, EN_IMPLEMENTACION (y estados sin resolver)
--   Excepción: PROVISIONAL o EN_IMPLEMENTACION con pendiente=false (el motor ya calculó el monto) cuentan como APROBADO.
--   APROBADO:  HABILITADO, APROBADA, PAGO_PARCIAL, PAGADA, ELEGIBLE, LIQUIDADO, VALIDADO (el pago queda como dato aparte)
--   RECHAZADO: RECHAZADO, RECHAZADA, ANULADO, ANULADA, NO_ELEGIBLE, BLOQUEADO, PERDIDO
-- p_estado acepta además GRUPO_PENDIENTE, GRUPO_APROBADO y GRUPO_RECHAZADO. Las claves exactas anteriores siguen válidas
-- (Mis Bonos y Penalidades no cambia). No modifica importes, estados almacenados, alcance ni permisos.
BEGIN;

DROP FUNCTION IF EXISTS public.f_private_compensacion_estado_grupo(text);
CREATE OR REPLACE FUNCTION public.f_private_compensacion_estado_grupo(p_estado text, p_pendiente boolean DEFAULT NULL)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
  SELECT CASE
    WHEN p_estado IN ('HABILITADO','APROBADA','APROBADO','PAGO_PARCIAL','PAGADA','ELEGIBLE','BONO_HABILITADO','LIQUIDADO','VALIDADO','APLICADO','CONSERVA') THEN 'APROBADO'
    WHEN p_estado IN ('PROVISIONAL','EN_IMPLEMENTACION') AND p_pendiente IS NOT DISTINCT FROM false THEN 'APROBADO'
    WHEN p_estado IN ('RECHAZADO','RECHAZADA','ANULADO','ANULADA','NO_ELEGIBLE','BLOQUEADO','PERDIDO') THEN 'RECHAZADO'
    ELSE 'PENDIENTE' END
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_estado_grupo(text,boolean) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_dashboard_filtrar(
 p_datos jsonb,p_mes date,p_estado text DEFAULT NULL,p_desde date DEFAULT NULL,p_hasta date DEFAULT NULL,p_criterio text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog SET timezone='America/Lima' AS $$
DECLARE mes date:=date_trunc('month',p_mes)::date; fin date; desde date; hasta date; registros jsonb;
BEGIN
 fin:=(mes+interval '1 month')::date;
 IF p_desde>p_hasta THEN RAISE EXCEPTION 'Desde no puede ser posterior a Hasta'; END IF;
 IF p_estado IS NOT NULL AND p_estado NOT IN('GRUPO_PENDIENTE','GRUPO_APROBADO','GRUPO_RECHAZADO','PENDIENTE','PROVISIONAL','HABILITADO','APROBADA','PAGO_PARCIAL','PAGADA','ESPERANDO_OPERACION','OPERACION_PENDIENTE')
 THEN RAISE EXCEPTION 'Estado de origen invalido'; END IF;
 IF p_criterio IS NOT NULL AND p_criterio NOT IN('ATENCIONES','CALIFICACIONES') THEN RAISE EXCEPTION 'Criterio invalido'; END IF;
 desde:=greatest(mes,coalesce(p_desde,mes)); hasta:=least(fin,coalesce(p_hasta+1,fin));
 SELECT coalesce(jsonb_agg(r ORDER BY r->>'codigo',r->>'clave'),'[]') INTO registros
 FROM jsonb_array_elements(p_datos->'registros') r
 WHERE (p_estado IS NULL OR r->>'estado'=p_estado
        OR (p_estado LIKE 'GRUPO_%' AND public.f_private_compensacion_estado_grupo(r->>'estado',(r->>'pendiente')::boolean)=substr(p_estado,7)))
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
$$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_dashboard_filtrar(jsonb,date,text,date,date,text) FROM PUBLIC, anon, authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS public.f_private_compensacion_estado_grupo(text,boolean);' AS drop_statement;
