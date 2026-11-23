CREATE OR REPLACE FUNCTION public.f_get_compensacion_facturacion_auditoria_operaciones(p_dni character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE ctx jsonb; items jsonb;
BEGIN
  ctx:=public.f_private_compensacion_facturacion_auditoria_contexto('CONSULTAR');
  IF p_dni IS NULL OR p_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 digitos'; END IF;
  SELECT coalesce(jsonb_agg(q.d ORDER BY q.fecha_registro DESC,q.id DESC),'[]'::jsonb) INTO items FROM (
    SELECT o.id,o.fecha_registro,d FROM public.tb_operacion_proceso o
    CROSS JOIN LATERAL public.f_private_compensacion_facturacion_auditoria_operacion(o.id,p_dni) d
    WHERE btrim(o.dni_cliente)=p_dni AND d IS NOT NULL
    ORDER BY o.fecha_registro DESC,o.id DESC LIMIT 100
  ) q;
  RETURN jsonb_build_object('dni',p_dni,'items',items,'limite',100);
END;
$function$
