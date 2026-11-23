CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_cuadre_fuente(p_col bigint, p_mes date)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT jsonb_build_object('operaciones',count(*),'pagadas',count(*) FILTER(WHERE d->>'pagada'='true'),
 'cerradas',count(*) FILTER(WHERE d->>'cierre_id' IS NOT NULL),
 'vouchers_validados',count(*) FILTER(WHERE d->>'voucher_estado'='VALIDADO'),
 'total',coalesce(sum((d->>'monto')::numeric) FILTER(WHERE d->>'pagada'='true'),0),
 'huella',md5(coalesce(string_agg(jsonb_build_array(d->>'id',d->>'dni',d->>'monto',d->>'transferencia',d->>'pagada',d->>'fecha_pago',d->>'cierre_id',d->>'voucher_estado')::text,'|' ORDER BY (d->>'id')::bigint),'')),
 'mes_cerrado',(now() AT TIME ZONE 'America/Lima')::date>=(date_trunc('month',p_mes)+interval '1 month')::date,
 'sin_descuadre',NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento e LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=e.id_penalidad_tipo
  WHERE e.id_colaborador_responsable=p_col AND e.periodo_imputacion=date_trunc('month',p_mes)::date AND e.estado_evento IN('PENDIENTE','APROBADO','LIQUIDADO')
  AND coalesce(e.criterios_validacion_snapshot->>'codigo_penalidad',e.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo) ~ '^PAG_[A-Z_]+_DESCUADRE$'))
 FROM public.f_private_compensacion_pagos_fuentes(p_col,p_mes) d;
$function$
