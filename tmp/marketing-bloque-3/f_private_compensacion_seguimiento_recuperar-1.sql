CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_recuperar(p_limite integer DEFAULT 100)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE filas integer;
BEGIN
 IF p_limite IS NULL OR p_limite NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'Limite invalido'; END IF;
 INSERT INTO public.tb_compensacion_seguimiento_cola(periodo,id_colaborador,motivo)
 SELECT p.periodo,c.id,'RECUPERACION'
 FROM public.tb_compensacion_periodo p CROSS JOIN public.tb_compensacion_colaborador c
 JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
 LEFT JOIN public.tb_compensacion_seguimiento_resultado r ON r.periodo=p.periodo AND r.id_colaborador=c.id
 LEFT JOIN public.tb_compensacion_seguimiento_cola q ON q.periodo=p.periodo AND q.id_colaborador=c.id
 WHERE p.estado_periodo IN('ABIERTO','EN_CALCULO','EN_REVISION','OBSERVADO','REABIERTO')
   AND (q.periodo IS NULL OR q.revision=q.revision_procesada)
   AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_seguimiento_invalidacion i
     WHERE i.periodo=p.periodo AND i.id_colaborador=c.id AND NOT i.procesada)
   AND (r.fecha_calculo IS NULL OR r.fecha_calculo<now()-interval '60 seconds')
   AND EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
     JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
     WHERE a.id_colaborador=c.id AND a.fecha_inicio<p.periodo+interval '1 month'
       AND coalesce(a.fecha_fin,'infinity'::date)>=p.periodo)
 ORDER BY r.fecha_calculo NULLS FIRST,p.periodo,c.id LIMIT p_limite
 ON CONFLICT(periodo,id_colaborador) DO UPDATE SET revision=tb_compensacion_seguimiento_cola.revision+1,
   motivo='RECUPERACION',disponible_desde=now(),ultima_transaccion=txid_current(),fecha_evento=now();
 GET DIAGNOSTICS filas=ROW_COUNT;
 RETURN filas;
END;
$function$
