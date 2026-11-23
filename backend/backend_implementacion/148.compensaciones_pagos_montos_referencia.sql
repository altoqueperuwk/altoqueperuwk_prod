-- 148. Pagos: monto de referencia por concepto para la ayuda del Dashboard (pedido c-3 de Pagos).
-- Funcion de solo lectura f_get_compensacion_montos_referencia(): para un usuario de Pagos (rol 2) devuelve un objeto
-- {codigo_del_dashboard: monto} con el monto configurado (tb_compensacion_penalidad_tipo.monto_referencia) del tipo de penalidad
-- ACTIVO de su cargo vigente hoy. Los codigos por cargo (PAG_OPERADOR_ALTA_DEMANDA_UNIFORME, PAG_JEFE_RETRASO_VOUCHER, ...) se
-- normalizan al codigo del Dashboard (PAG_UNIFORME, PAG_RETRASO_VOUCHER, ...). Se omiten montos 0 (descuentos porcentuales).
-- Cualquier otro rol recibe {}. No modifica datos ni funciones existentes.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_montos_referencia()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE actor public.tb_usuario%ROWTYPE; col bigint; cargo bigint; resultado jsonb;
BEGIN
 IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Se requiere una sesion autenticada'; END IF;
 SELECT u.* INTO actor FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE u.auth_user_id=auth.uid() LIMIT 1;
 IF actor.id IS NULL THEN RAISE EXCEPTION 'El usuario autenticado no tiene un perfil operativo activo'; END IF;
 IF actor.id_rol IS DISTINCT FROM 2 THEN RETURN '{}'::jsonb; END IF;
 SELECT c.id INTO col FROM public.tb_compensacion_colaborador c JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE c.id_usuario=actor.id LIMIT 1;
 SELECT a.id_cargo INTO cargo FROM public.tb_compensacion_asignacion a JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO'
  WHERE a.id_colaborador=col AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
  ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
 IF cargo IS NULL THEN RETURN '{}'::jsonb; END IF;
 SELECT coalesce(jsonb_object_agg(x.concepto,x.monto),'{}'::jsonb) INTO resultado FROM (
  SELECT 'PAG_'||substring(p.codigo FROM '(RETRASO_VOUCHER|CIERRE_INCOMPLETO|DESCUADRE|UNIFORME|INDISCIPLINA|ERROR_CUADRO|ERROR_PAGO_CRITICO)$') concepto, max(p.monto_referencia) monto
  FROM public.tb_compensacion_penalidad_tipo p JOIN public.tb_estado ep ON ep.id=p.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
  WHERE p.id_cargo=cargo AND p.codigo LIKE 'PAG\_%' AND p.monto_referencia>0
   AND substring(p.codigo FROM '(RETRASO_VOUCHER|CIERRE_INCOMPLETO|DESCUADRE|UNIFORME|INDISCIPLINA|ERROR_CUADRO|ERROR_PAGO_CRITICO)$') IS NOT NULL
  GROUP BY 1) x;
 RETURN resultado;
END; $function$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_montos_referencia() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_montos_referencia() TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
