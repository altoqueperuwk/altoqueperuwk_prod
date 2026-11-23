CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_linea_aprobada(linea jsonb, p_colaborador bigint)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE fuente jsonb; revision jsonb; cliente bigint;
BEGIN
 IF linea#>>'{datos_origen,fuente_operacion}' IS DISTINCT FROM 'CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS' AND linea->>'concepto_codigo' IS DISTINCT FROM 'COMISION_TIKTOK_LIVE' THEN RETURN true; END IF;
 cliente:=coalesce(linea#>>'{datos_origen,id_cliente}',linea#>>'{datos_origen,id}')::bigint;
 fuente:=public.f_private_compensacion_captacion_fuente(cliente,p_colaborador);
 IF fuente IS NULL THEN RETURN false; END IF;
 IF (fuente->>'canal'='TIKTOK_LIVE') IS DISTINCT FROM (linea->>'concepto_codigo'='COMISION_TIKTOK_LIVE') THEN RETURN false; END IF;
 revision:=public.f_private_compensacion_captacion_revision(fuente||jsonb_build_object('id_colaborador',p_colaborador));
 RETURN revision->>'estado_aprobacion'='APROBADO' AND fuente->>'id_operacion'=linea->>'id_operacion' AND fuente->>'id_regla'=linea->>'id_regla' AND (fuente->>'ganancia')::numeric=(linea->>'importe')::numeric;
END; $function$
