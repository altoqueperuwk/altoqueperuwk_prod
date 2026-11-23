CREATE OR REPLACE FUNCTION public.f_get_compensacion_mis_bonos_descuentos(p_mes date, p_vista text DEFAULT 'SEGUIMIENTO'::text, p_tipo text DEFAULT NULL::text, p_concepto text DEFAULT NULL::text, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
 SELECT public.f_get_compensacion_mis_bonos_descuentos(p_mes,p_vista,p_tipo,p_concepto,p_pagina,p_tamano,
   NULL::text,NULL::date,NULL::date,NULL::text);
$function$
