CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_huella(j jsonb)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT md5(jsonb_build_object('cliente',j->'id','documento',j->'documento','nombre',j->'nombre',
 'registro',j->'fecha_registro','canal',j->'canal','operacion',j->'id_operacion',
 'pago',j->'fecha_efectiva','monto',j->'monto','regla',j->'id_regla','importe',j->'ganancia',
 'parametros',(SELECT to_jsonb(r) FROM public.tb_compensacion_regla r WHERE r.id=(j->>'id_regla')::bigint),
 'evidencias',(SELECT jsonb_agg(jsonb_build_object('id',e.id,'estado',e.estado_evento,'evidencia',e.evidencia) ORDER BY e.id)
  FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=e.id
  WHERE ref.id_cliente=(j->>'id')::bigint AND e.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS'))::text);
$function$
