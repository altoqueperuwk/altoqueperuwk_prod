CREATE OR REPLACE FUNCTION public.f_get_compensacion_marketing_operaciones(p_dni text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
BEGIN
 PERFORM public.f_private_compensacion_contexto('BONO:RECUPERACION_CLIENTE','CONSULTAR');
 IF p_dni IS NULL OR p_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de ocho digitos'; END IF;
 RETURN jsonb_build_object('items',coalesce((SELECT jsonb_agg(d ORDER BY (d->>'fecha_pago')::timestamptz DESC,(d->>'id')::bigint DESC)
 FROM (SELECT d FROM public.tb_operacion_proceso o JOIN public.tb_cliente c ON c.id=o.id_cliente AND c.numero_documento=p_dni
 CROSS JOIN LATERAL public.f_private_compensacion_marketing_operacion(o.id,p_dni) d WHERE d->>'pagada'='true'
 ORDER BY (d->>'fecha_pago')::timestamptz DESC,o.id DESC LIMIT 50) s),'[]'));
END; $function$
