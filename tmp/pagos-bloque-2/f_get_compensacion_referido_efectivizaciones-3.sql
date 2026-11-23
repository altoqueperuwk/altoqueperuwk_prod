CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_efectivizaciones(p_id bigint, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_ref public.tb_compensacion_referido%ROWTYPE; v_items jsonb; v_total bigint; v_tamano integer:=LEAST(GREATEST(COALESCE(p_tamano,20),1),100);
BEGIN
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
 PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'CONSULTAR',false);
 WITH base AS (
   SELECT e.id,e.estado_evento,e.periodo_imputacion,e.id_usuario_registra,e.importe_aprobado,e.fecha_evento,
     COALESCE(ro.banco_snapshot,er.datos_snapshot->>'nombre_banco') banco,
     COALESCE(ro.monto_operacion_snapshot,(er.datos_snapshot->>'monto_deposito')::numeric) monto,
     ro.tasa_referido
   FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.categoria='REFERIDO'
   LEFT JOIN public.tb_compensacion_referido_operacion ro ON ro.id_evento=e.id
   LEFT JOIN LATERAL(SELECT er.datos_snapshot FROM public.tb_compensacion_evento_referencia er WHERE er.id_evento=e.id AND er.id_operacion IS NOT NULL ORDER BY er.id LIMIT 1) er ON true
   WHERE e.id=v_ref.id_evento OR e.datos->>'id_referido'=p_id::text
 ), pagina AS (SELECT * FROM base ORDER BY fecha_evento DESC,id DESC LIMIT v_tamano OFFSET (GREATEST(COALESCE(p_pagina,1),1)-1)*v_tamano)
 SELECT (SELECT count(*) FROM base),COALESCE(jsonb_agg(to_jsonb(pagina) ORDER BY fecha_evento DESC,id DESC),'[]'::jsonb)
 INTO v_total,v_items FROM pagina;
 RETURN jsonb_build_object('items',v_items,'total',v_total,'total_paginas',ceil(v_total::numeric/v_tamano));
END;
$function$
