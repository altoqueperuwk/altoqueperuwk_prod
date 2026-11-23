CREATE OR REPLACE FUNCTION public.f_delete_compensacion_atc_safetypay_codigo(p_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE op public.tb_operacion_proceso%ROWTYPE; respuesta jsonb;
BEGIN
  op:=public.f_private_compensacion_safetypay_bloquear(p_id);
  respuesta:=public.f_patch_tb_operacion_proceso_eliminar(p_id,op.id_usuario);
  IF respuesta IS NULL OR respuesta ? 'error' THEN RAISE EXCEPTION '%',coalesce(respuesta->>'error','No se confirmo la eliminacion'); END IF;
  -- La operacion eliminada ya no contabiliza por la consulta operativa. Conservar
  -- el vinculo permite una restauracion administrativa sin perder la trazabilidad.
  UPDATE public.tb_compensacion_atencion SET operacion_snapshot=operacion_snapshot||jsonb_build_object(
    'historial_safetypay',coalesce(operacion_snapshot->'historial_safetypay','[]'::jsonb)||jsonb_build_array(
      jsonb_build_object('accion','ELIMINAR_RECUPERABLE','fecha',now(),'id_usuario',op.id_usuario)))
    WHERE id_operacion_raiz=p_id AND id_usuario_asesor=op.id_usuario AND estado='VIGENTE';
  RETURN jsonb_build_object('id',p_id,'recuperable',true);
END;
$function$
