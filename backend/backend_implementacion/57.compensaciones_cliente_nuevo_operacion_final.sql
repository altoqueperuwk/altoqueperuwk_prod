-- Fuente comun para registro nuevo: operacion final, nunca retorno/intermedio.
-- Instalar antes de las funciones actualizadas de 30, 32, 33, 34 y 55.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_cliente_nuevo_operacion_estado(p_id bigint)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 WITH datos AS (
   SELECT o.*,r.id raiz,r.nombre_estado estado_raiz,r.fecha_pagado fecha_pago_raiz,
     upper(regexp_replace(btrim(coalesce(o.tipo_servicio,'')),'[^a-zA-Z0-9]+','_','g')) servicio,
     upper(btrim(coalesce(o.tipo_flujo_pago_deuda,''))) flujo,
     upper(regexp_replace(btrim(coalesce(o.tipo_servicio,'')),'[^a-zA-Z0-9]+','_','g')) IN('PAGO_DEUDA','PAGO_DE_DEUDA') deuda
   FROM public.tb_operacion_proceso o
   JOIN public.tb_operacion_proceso r ON r.id=coalesce(o.id_operacion_padre,o.id)
   WHERE o.id=p_id
 ), candidata AS (
   SELECT d.*,
     servicio IN('EFECTIVIZACION','POS','LINKPAGO','LINK_PAGO','LINK_WEB','PAGO_DEUDA','PAGO_DE_DEUDA')
     AND flujo NOT IN('RETORNO','RETORNO_DIRECTO')
     AND CASE WHEN deuda THEN id=coalesce((SELECT max(b.id) FROM public.tb_operacion_proceso b
         WHERE b.id_operacion_padre=d.raiz AND upper(btrim(coalesce(b.tipo_flujo_pago_deuda,'')))='BANCO'),raiz)
       ELSE id=(SELECT f.id FROM public.tb_operacion_proceso f WHERE f.id=d.raiz OR f.id_operacion_padre=d.raiz
         ORDER BY (f.id_operacion_padre IS NOT NULL) DESC,f.id DESC LIMIT 1) END
     AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso IN(d.id,d.raiz)) es_final
   FROM datos d
 ), resultado AS (
   SELECT c.*,es_final AND upper(btrim(coalesce(nombre_estado,'')))='PAGADO'
     AND fecha_pagado IS NOT NULL
     AND (NOT deuda OR (flujo='BANCO' AND fecha_pago_raiz IS NOT NULL
       AND upper(btrim(coalesce(estado_raiz,'')))='PAGADO'
       AND coalesce(resultado_comision_servicio,0)>0
       AND (SELECT coalesce(sum(m.monto_ingreso),0) FROM public.tb_operacion_caja m
         WHERE m.id_operacion_proceso=c.raiz AND upper(btrim(m.tipo_origen))='PAGO_DEUDA_COMISION'
           AND upper(btrim(m.tipo_movimiento))='INGRESO' AND m.monto_ingreso>0
           AND m.fecha_registro IS NOT NULL)>=resultado_comision_servicio
       AND EXISTS(SELECT 1 FROM public.tb_operacion_caja m
         WHERE m.id_operacion_proceso=c.raiz AND upper(btrim(m.tipo_origen))='PAGO_DEUDA_COMISION'
           AND upper(btrim(m.tipo_movimiento))='INGRESO' AND m.monto_ingreso>0
           AND m.fecha_registro IS NOT NULL))) pagada
   FROM candidata c
 )
 SELECT jsonb_build_object('es_final',es_final,'pagada',pagada,
   'fecha_pago',CASE WHEN NOT pagada THEN NULL WHEN deuda THEN greatest(fecha_pagado,fecha_pago_raiz,
     (SELECT max(m.fecha_registro) FROM public.tb_operacion_caja m WHERE m.id_operacion_proceso=resultado.raiz
       AND upper(btrim(m.tipo_origen))='PAGO_DEUDA_COMISION' AND upper(btrim(m.tipo_movimiento))='INGRESO' AND m.monto_ingreso>0))
     ELSE fecha_pagado END,
   'estado',CASE WHEN pagada THEN 'Pagado' WHEN deuda AND upper(btrim(coalesce(nombre_estado,'')))='PAGADO'
     THEN 'Pendiente comisión' ELSE coalesce(nullif(nombre_estado,''),'Pendiente') END)
 FROM resultado;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_cliente_nuevo_operacion_estado(bigint) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_cliente_nuevo_operacion_estado') ORDER BY n.nspname,p.proname;
