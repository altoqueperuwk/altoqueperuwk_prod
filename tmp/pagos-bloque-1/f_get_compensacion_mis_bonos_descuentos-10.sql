CREATE OR REPLACE FUNCTION public.f_get_compensacion_mis_bonos_descuentos(p_mes date, p_vista text, p_tipo text, p_concepto text, p_pagina integer, p_tamano integer, p_estado text, p_desde date, p_hasta date, p_criterio text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE datos jsonb; resultado jsonb; disponible boolean;
BEGIN
 IF p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100)
   OR (p_tipo IS NOT NULL AND p_tipo NOT IN('BONO','COMISION','DESCUENTO')) THEN RAISE EXCEPTION 'Filtro o paginacion invalida'; END IF;
 datos:=public.f_private_compensacion_dashboard_filtrar(
   public.f_private_compensacion_mis_bonos_datos(p_mes,p_vista),p_mes,p_estado,p_desde,p_hasta,p_criterio);
 disponible:=(datos->>'periodo_disponible')::boolean AND (p_vista='SEGUIMIENTO' OR (datos->>'liquidacion_disponible')::boolean);
 IF p_concepto IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint) WHERE codigo=p_concepto)
 THEN RAISE EXCEPTION 'Concepto invalido'; END IF;
 WITH filas AS (
   SELECT ca.codigo,ca.concepto,ca.tipo,coalesce(sum((r->>'cantidad')::numeric) FILTER(WHERE NOT (r->>'pendiente')::boolean),0) cantidad,
     count(*) FILTER(WHERE (r->>'pendiente')::boolean) pendientes,
     CASE WHEN (datos->>'periodo_disponible')::boolean AND (p_vista='SEGUIMIENTO' OR (datos->>'liquidacion_disponible')::boolean)
       THEN CASE WHEN count(*) FILTER(WHERE (r->>'pendiente')::boolean)>0 AND count(*) FILTER(WHERE NOT (r->>'pendiente')::boolean)=0 THEN NULL ELSE coalesce(sum((r->>'importe')::numeric) FILTER(WHERE NOT (r->>'pendiente')::boolean),0) END END importe
   FROM public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint) ca LEFT JOIN jsonb_array_elements(datos->'registros') r ON r->>'codigo'=ca.codigo
   WHERE (p_tipo IS NULL OR ca.tipo=p_tipo) AND (p_concepto IS NULL OR ca.codigo=p_concepto)
     AND (p_criterio IS NULL OR ca.codigo='BONO_COLABORADOR_MES')
     AND ((p_estado IS NULL AND p_desde IS NULL AND p_hasta IS NULL AND p_criterio IS NULL) OR r IS NOT NULL)
   GROUP BY ca.codigo,ca.concepto,ca.tipo
 ), pagina AS(SELECT * FROM filas ORDER BY tipo,codigo LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY tipo,codigo) FROM pagina p),'[]'),
   'total',(SELECT count(*) FROM filas),'pagina',p_pagina,'tamano_pagina',p_tamano,
   'total_paginas',ceil((SELECT count(*) FROM filas)::numeric/p_tamano),
   'conceptos',(SELECT jsonb_agg(jsonb_build_object('codigo',codigo,'concepto',concepto,'tipo',tipo) ORDER BY concepto) FROM public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint)),
   'kpis',(SELECT jsonb_build_object('bonos',CASE WHEN disponible THEN coalesce(sum(importe) FILTER(WHERE tipo='BONO'),0) END,'comisiones',CASE WHEN disponible THEN coalesce(sum(importe) FILTER(WHERE tipo='COMISION'),0) END,
     'descuentos',CASE WHEN disponible THEN coalesce(sum(importe) FILTER(WHERE tipo='DESCUENTO'),0) END,'neto',CASE WHEN disponible THEN coalesce(sum(CASE WHEN tipo='DESCUENTO' THEN -importe ELSE importe END),0) END,'pendientes',coalesce(sum(pendientes),0)) FROM filas)) INTO resultado;
 RETURN (datos-ARRAY['registros','perfil_rol'])||resultado||jsonb_build_object('disponible',(datos->>'periodo_disponible')::boolean AND (p_vista='SEGUIMIENTO' OR (datos->>'liquidacion_disponible')::boolean),'aviso',CASE WHEN NOT (datos->>'periodo_disponible')::boolean THEN 'No existe un periodo configurado para este mes.' WHEN p_vista='LIQUIDADO' AND NOT (datos->>'liquidacion_disponible')::boolean THEN 'Aún no existe una liquidación vigente aprobada para este periodo.' WHEN p_vista='SEGUIMIENTO' AND coalesce((datos->>'seguimiento_consolidado')::boolean,false) THEN
 'Periodo consolidado: se conservan los importes aprobados. Cambios posteriores requieren revision y ajuste autorizado; no se recalcula el pago.'
 WHEN p_vista='SEGUIMIENTO' THEN 'Importes provisionales del motor de preliquidación. Los registros pendientes no generan importes; esta vista no acredita un pago.' || CASE WHEN jsonb_array_length(coalesce(datos->'advertencias','[]'))>0 THEN ' El motor tiene observaciones: '||(SELECT string_agg(b->>'mensaje','; ') FROM jsonb_array_elements(datos->'advertencias') b) ELSE '' END END);
END;
$function$
