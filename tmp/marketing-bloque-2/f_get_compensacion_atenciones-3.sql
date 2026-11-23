CREATE OR REPLACE FUNCTION public.f_get_compensacion_atenciones(p_mes date, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; resultado jsonb;
BEGIN
  ctx:=public.f_private_compensacion_atencion_contexto();
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  WITH base AS (
    SELECT a.*,u.nombre asesor,ul.nombre usuario_libera,coalesce((d->>'pagada')::boolean,false) operacion_pagada,
      a.estado='VIGENTE' AND coalesce((d->>'pagada')::boolean,false) contabiliza
    FROM public.tb_compensacion_atencion a JOIN public.tb_usuario u ON u.id=a.id_usuario_asesor
    LEFT JOIN public.tb_usuario ul ON ul.id=a.id_usuario_libera
    CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(a.id_operacion_raiz) d
    WHERE ((ctx->>'es_admin')::boolean OR a.id_usuario_asesor=(ctx->>'id_usuario')::bigint)
      AND (a.fecha_atencion AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
      AND (a.fecha_atencion AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
  ), pagina AS (SELECT * FROM base ORDER BY fecha_atencion DESC,id DESC
    LIMIT least(greatest(p_tamano,1),100) OFFSET (greatest(p_pagina,1)-1)*least(greatest(p_tamano,1),100))
  SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(to_jsonb(p)) FROM pagina p),'[]'::jsonb),
    'total',(SELECT count(*) FROM base),'validas',(SELECT count(*) FROM base WHERE contabiliza),
    'liberadas',(SELECT count(*) FROM base WHERE estado='LIBERADA')) INTO resultado;
  RETURN resultado;
END;
$function$
