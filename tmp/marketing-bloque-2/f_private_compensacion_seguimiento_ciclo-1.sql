CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_ciclo(p_limite integer DEFAULT 25)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
BEGIN
 IF NOT pg_try_advisory_xact_lock(hashtextextended('compensacion-seguimiento-ciclo',0)) THEN
   RETURN jsonb_build_object('procesados',0,'errores',0,'ocupado',true);
 END IF;
 PERFORM public.f_private_compensacion_seguimiento_recuperar(p_limite);
 RETURN public.f_private_compensacion_seguimiento_procesar(p_limite);
END;
$function$
