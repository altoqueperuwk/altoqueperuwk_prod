CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_consultar(p_id_periodo bigint, p_id_colaborador bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE pe record; r public.tb_compensacion_seguimiento_resultado%ROWTYPE; q record;
BEGIN
 SELECT * INTO pe FROM public.tb_compensacion_periodo WHERE id=p_id_periodo;
 SELECT * INTO r FROM public.tb_compensacion_seguimiento_resultado WHERE periodo=pe.periodo AND id_colaborador=p_id_colaborador;
 SELECT * INTO q FROM public.tb_compensacion_seguimiento_cola WHERE periodo=pe.periodo AND id_colaborador=p_id_colaborador;
 IF pe.estado_periodo IN('APROBADO','CERRADO') OR coalesce(r.congelado,false) OR EXISTS(
   SELECT 1 FROM public.tb_compensacion_liquidacion l WHERE l.id_periodo=p_id_periodo
     AND l.id_colaborador=p_id_colaborador AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')) THEN
   RETURN coalesce(r.resultado,jsonb_build_object('detalles','[]'::jsonb,'bloqueos',jsonb_build_array(jsonb_build_object(
     'codigo','PERIODO_CONGELADO','mensaje','Periodo consolidado: consulta la vista Liquidado.'))));
 END IF;
 IF r.resultado IS NOT NULL AND r.revision=q.revision AND q.revision=q.revision_procesada
   AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_seguimiento_invalidacion i
     WHERE i.periodo=pe.periodo AND i.id_colaborador=p_id_colaborador AND NOT i.procesada)
   AND r.fecha_calculo>=now()-interval '60 seconds' THEN RETURN r.resultado; END IF;
 -- Lectura sin mutaciones. El cron recupera el trabajo; no depender de una pagina abierta.
 RETURN public.f_private_compensacion_liquidacion_simular(p_id_periodo,p_id_colaborador);
END;
$function$
