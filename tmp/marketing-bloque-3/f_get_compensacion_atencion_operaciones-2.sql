CREATE OR REPLACE FUNCTION public.f_get_compensacion_atencion_operaciones(p_codigo text, p_dni text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; items jsonb;
  codigo text:=nullif(btrim(p_codigo),''); dni text:=nullif(btrim(p_dni),'');
BEGIN
  ctx:=public.f_private_compensacion_atencion_contexto();
  IF codigo IS NULL AND dni IS NULL THEN RAISE EXCEPTION 'Ingresa DNI o codigo de operacion'; END IF;
  IF codigo IS NOT NULL AND (length(codigo)<3 OR length(codigo)>100) THEN RAISE EXCEPTION 'El codigo debe tener entre 3 y 100 caracteres'; END IF;
  IF dni IS NOT NULL AND dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'El DNI debe tener 8 digitos'; END IF;
  SELECT coalesce(jsonb_agg(q.d),'[]'::jsonb) INTO items FROM (
    SELECT DISTINCT ON((d->>'raiz')::bigint) d FROM public.tb_operacion_proceso op
    CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(op.id) d
    WHERE op.id_operacion_padre IS NULL
      AND (codigo IS NULL OR strpos(lower(coalesce(op.codigo_operacion_deposito_cliente,'')),lower(codigo))>0
        OR strpos(lower(coalesce(d->>'codigo','')),lower(codigo))>0)
      AND (dni IS NULL OR d->>'dni'=dni)
      AND (d->>'pagada')::boolean
      AND d->>'fecha' IS NOT NULL
      AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_atencion a
        WHERE a.id_operacion_raiz=(d->>'raiz')::bigint AND a.estado='VIGENTE')
    ORDER BY (d->>'raiz')::bigint LIMIT 30
  ) q;
  RETURN items;
END;
$function$
