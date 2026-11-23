CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_encolar(p_periodo date, p_motivo text)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE filas integer;
BEGIN
 IF p_periodo IS NULL THEN RETURN 0; END IF;
 INSERT INTO public.tb_compensacion_seguimiento_invalidacion(periodo,id_colaborador,motivo)
 SELECT DISTINCT date_trunc('month',p_periodo)::date,c.id,left(p_motivo,120)
 FROM public.tb_compensacion_colaborador c
 JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
 WHERE EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
   JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
   WHERE a.id_colaborador=c.id AND a.fecha_inicio<(date_trunc('month',p_periodo)+interval '1 month')::date
     AND coalesce(a.fecha_fin,'infinity'::date)>=date_trunc('month',p_periodo)::date)
 ORDER BY c.id;
 -- Append-only: un pago no toca filas que el worker mantiene bloqueadas.
 -- La agrupacion por colaborador/mes ocurre al consumir, no al registrar el pago.
 GET DIAGNOSTICS filas=ROW_COUNT;
 RETURN filas;
END;
$function$
