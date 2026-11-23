CREATE OR REPLACE FUNCTION public.f_post_compensacion_pancake_certificar(p_mes date, p_justificacion text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE actor bigint; r public.tb_compensacion_pancake_mes%ROWTYPE; BEGIN
 actor:=public.f_private_compensacion_pancake_actor();
 PERFORM pg_advisory_xact_lock(hashtextextended('PANCAKE:'||p_mes::text,0));
 PERFORM public.f_private_compensacion_pancake_abierto(p_mes);
 IF (now() AT TIME ZONE 'America/Lima')::date<p_mes+interval '1 month' OR length(btrim(coalesce(p_justificacion,'')))<20 THEN
 RAISE EXCEPTION 'Certifica después del fin del mes y sustenta cobertura completa'; END IF;
 SELECT * INTO r FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes FOR UPDATE;
 IF r.periodo IS NULL OR EXISTS(SELECT 1 FROM unnest(r.paginas) pg WHERE NOT EXISTS(
 SELECT 1 FROM public.tb_compensacion_pancake_importacion i WHERE i.periodo=p_mes AND i.pagina=pg)) THEN
 RAISE EXCEPTION 'Falta exportación original de alguna página'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_mes_adjudicacion WHERE periodo=p_mes) THEN RAISE EXCEPTION 'Mes adjudicado'; END IF;
 UPDATE public.tb_compensacion_pancake_mes SET certificacion=jsonb_build_object('actor',actor,'fecha',now(),
 'justificacion',p_justificacion,'revision',revision),revision=revision+1 WHERE periodo=p_mes;
 RETURN jsonb_build_object('periodo',p_mes,'estado','CERTIFICADO_POR_ADMINISTRACION');
END $function$
