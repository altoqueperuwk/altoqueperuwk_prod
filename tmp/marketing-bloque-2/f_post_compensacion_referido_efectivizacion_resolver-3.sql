CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_efectivizacion_resolver(p_id bigint, p_decision character varying, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_base numeric;
BEGIN
 PERFORM public.f_private_compensacion_evento_validar_alcance(p_id,
   CASE WHEN upper(btrim(p_decision))='APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,true);
 IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
   WHERE e.id=p_id AND t.categoria='REFERIDO' AND e.datos ? 'id_referido') THEN RAISE EXCEPTION 'Selecciona una efectivizacion adicional'; END IF;
 SELECT op.monto_deposito_cliente INTO v_base FROM public.tb_operacion_proceso op JOIN public.tb_compensacion_evento_referencia er ON er.id_operacion=op.id WHERE er.id_evento=p_id;
 RETURN public.f_post_tb_compensacion_evento_resolver(p_id,p_decision,p_comentario,v_base,1);
END;
$function$
