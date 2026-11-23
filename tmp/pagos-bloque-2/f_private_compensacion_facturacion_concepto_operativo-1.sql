CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_concepto_operativo(p_codigo text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
 SELECT coalesce(p_codigo IN('ATC_ERROR_DATOS','ATC_ERROR_REGISTRO','ATC_MAL_FLUJO','JEFE_ERROR_SUPERVISION','JEFE_ERROR_CUADRO')
   OR p_codigo ~ '^PAG_[A-Z_]+_(DESCUADRE|ERROR_CUADRO|ERROR_PAGO_CRITICO|RETRASO_VOUCHER|CIERRE_INCOMPLETO)$',false);
$function$
