CREATE OR REPLACE FUNCTION public.f_get_compensacion_pagos_operaciones(p_dni text, p_tipo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; items jsonb;
BEGIN
 IF p_tipo IS NULL OR p_tipo NOT IN('REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') OR coalesce(p_dni,'') !~ '^[0-9]{8}$' THEN
   RAISE EXCEPTION 'Indica concepto y DNI de ocho digitos'; END IF;
 ctx:=public.f_private_compensacion_contexto(CASE WHEN p_tipo='REPORTE_ABANDONO' THEN 'BONO:REPORTE_ABANDONO' ELSE 'AUDITORIA' END,'CONSULTAR');
 PERFORM public.f_private_compensacion_pagos_perfil((ctx->>'id_colaborador')::bigint);
 SELECT coalesce(jsonb_agg(q.d),'[]') INTO items FROM (
   SELECT d FROM public.tb_operacion_proceso o
   CROSS JOIN LATERAL public.f_private_compensacion_pagos_operacion(o.id,(ctx->>'id_usuario')::bigint) d
   WHERE btrim(o.dni_cliente)=p_dni AND d IS NOT NULL
     AND (p_tipo<>'DETECCION_ERROR_MANUAL' OR (upper(d->>'estado')='PENDIENTE' AND NOT(d->>'pagada')::boolean AND NOT(d->>'transferida')::boolean))
   ORDER BY o.fecha_registro DESC,o.id DESC LIMIT 20) q;
 RETURN jsonb_build_object('items',items);
END; $function$
