CREATE OR REPLACE FUNCTION public.f_get_compensacion_mis_bonos_descuentos_detalle(p_mes date, p_vista text, p_concepto text, p_pagina integer, p_tamano integer, p_estado text, p_desde date, p_hasta date, p_criterio text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE datos jsonb; resultado jsonb; nombre text;
BEGIN
 IF p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Paginacion invalida'; END IF;
 datos:=public.f_private_compensacion_dashboard_filtrar(
   public.f_private_compensacion_mis_bonos_datos(p_mes,p_vista),p_mes,p_estado,p_desde,p_hasta,p_criterio);
 SELECT concepto INTO nombre FROM public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint) WHERE codigo=p_concepto;
 IF nombre IS NULL THEN RAISE EXCEPTION 'Concepto invalido'; END IF;
 WITH filas AS(SELECT r||jsonb_build_object('id',r->>'clave') r FROM jsonb_array_elements(datos->'registros') r WHERE r->>'codigo'=p_concepto),
 pagina AS(SELECT r FROM filas ORDER BY r->>'fecha' DESC,r->>'clave' LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(r ORDER BY r->>'fecha' DESC,r->>'clave') FROM pagina),'[]'),
   'total',(SELECT count(*) FROM filas),'pagina',p_pagina,'tamano_pagina',p_tamano,'total_paginas',ceil((SELECT count(*) FROM filas)::numeric/p_tamano),
   'codigo',p_concepto,'concepto',nombre) INTO resultado;
 RETURN (datos-ARRAY['registros','perfil_rol'])||resultado;
END;
$function$
