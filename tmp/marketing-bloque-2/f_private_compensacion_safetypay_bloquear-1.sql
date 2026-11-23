CREATE OR REPLACE FUNCTION public.f_private_compensacion_safetypay_bloquear(p_id bigint)
 RETURNS tb_operacion_proceso
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE usuario bigint; op public.tb_operacion_proceso%ROWTYPE;
BEGIN
  usuario:=public.f_private_compensacion_safetypay_usuario();
  PERFORM 1 FROM public.tb_operacion_proceso x WHERE x.id=p_id OR x.id_operacion_padre=p_id ORDER BY x.id FOR UPDATE;
  SELECT * INTO op FROM public.tb_operacion_proceso WHERE id=p_id;
  IF op.id IS NULL OR op.id_usuario IS DISTINCT FROM usuario OR op.id_operacion_padre IS NOT NULL
    OR upper(btrim(coalesce(op.tipo_servicio,'')))<>'EFECTIVIZACION'
    OR lower(btrim(coalesce(op.ruta_origen,'')))<>'safetypay'
    OR lower(btrim(coalesce(nullif(op.ruta_destino,''),op.ruta_origen,'')))<>'safetypay' THEN
    RAISE EXCEPTION 'Solo puedes modificar tus operaciones SafetyPay pendientes'; END IF;
  IF upper(btrim(coalesce(op.nombre_estado,'')))<>'PENDIENTE' OR op.fecha_pagado IS NOT NULL
    OR EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=p_id)
    OR EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=p_id)
    OR EXISTS(SELECT 1 FROM public.tb_operacion_caja m WHERE m.id_operacion_proceso=p_id
      AND (m.id_caja_cierre IS NOT NULL OR upper(m.tipo_movimiento)='SALIDA')) THEN
    RAISE EXCEPTION 'La operacion ya no esta PENDIENTE o tiene procesamiento/cierre asociado. Actualiza la pantalla'; END IF;
  RETURN op;
END;
$function$
