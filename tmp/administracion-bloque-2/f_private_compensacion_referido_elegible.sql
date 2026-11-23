CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_elegible(p_op tb_operacion_proceso, p_cliente bigint, p_fecha timestamp with time zone, p_tasa numeric)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
 SELECT COALESCE(p_op.id_cliente=p_cliente AND upper(btrim(p_op.nombre_estado))='PAGADO'
   AND p_op.monto_deposito_cliente>0 AND p_tasa=1 AND p_op.comision_servicio=1
   AND COALESCE(p_op.comision_monto_extra_servicio,0)=0
   AND NOT COALESCE(p_op.flag_derivado,false) AND p_op.id_operacion_padre IS NULL
   -- Se permite registrar el referido después del pago; la aprobación sigue siendo administrativa.
   -- Criterio conservador: solo efectivizaciones identificadas. No POS/Link ni Pago Deuda.
   AND upper(btrim(p_op.tipo_servicio)) IN ('EFECTIVIZACION','EFECTIVIZACIÓN')
   AND NULLIF(btrim(p_op.tipo_flujo_pago_deuda),'') IS NULL
   AND lower(COALESCE(p_op.ruta_origen,'')) NOT IN ('pagodeuda','pago-deuda','pos','linkpago')
   AND lower(COALESCE(p_op.ruta_destino,'')) NOT IN ('pagodeuda','pago-deuda','pos','linkpago')
   AND upper(COALESCE(p_op.nombre_codigo_servicio,'')) !~ '(PAGO.*(DEUDA|TARJETA)|COMERCIAL)',false);
$function$
