CREATE OR REPLACE FUNCTION public.f_private_compensacion_innovacion_distinta(p_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE e public.tb_compensacion_evento%ROWTYPE; huella text;
BEGIN
  SELECT * INTO STRICT e FROM public.tb_compensacion_evento WHERE id=p_id;
  IF NULLIF(btrim(e.titulo),'') IS NULL OR NULLIF(btrim(e.descripcion),'') IS NULL THEN
    RAISE EXCEPTION 'La propuesta requiere titulo y descripcion';
  END IF;
  huella:=lower(regexp_replace(btrim(e.titulo)||' '||btrim(e.descripcion),'[[:space:]]+',' ','g'));
  -- Una misma idea no se paga de nuevo en otro periodo o mediante otra solicitud.
  PERFORM pg_advisory_xact_lock(hashtextextended('innovacion:'||huella,0));
  IF EXISTS (SELECT 1 FROM public.tb_compensacion_evento otra
    JOIN public.tb_compensacion_evento_tipo t ON t.id=otra.id_tipo_evento AND t.codigo='PROPUESTA_INNOVACION'
    WHERE otra.id<>p_id AND otra.estado_evento IN('APROBADO','LIQUIDADO')
      AND (otra.importe_aprobado>0 OR public.f_private_compensacion_innovacion_comprobada(otra.id))
      AND lower(regexp_replace(btrim(otra.titulo)||' '||btrim(otra.descripcion),'[[:space:]]+',' ','g'))=huella
  ) THEN RAISE EXCEPTION 'La misma idea ya tiene un bono reconocido'; END IF;
END;
$function$
