CREATE OR REPLACE FUNCTION public.f_post_compensacion_meta_jefatura_resolver(p_id bigint, p_comentario text, p_cuotas_cumplidas boolean DEFAULT NULL::boolean, p_calidad_cumplida boolean DEFAULT NULL::boolean, p_sin_chats_descuidados boolean DEFAULT NULL::boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_contexto jsonb;
BEGIN
  v_contexto:=public.f_private_compensacion_evento_validar_alcance(p_id,'APROBAR',true);
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
    WHERE ev.id=p_id AND t.codigo='META_SEDE_SAFETYPAY' AND ev.estado_evento='PENDIENTE') THEN
    RAISE EXCEPTION 'Selecciona una evidencia pendiente de meta de jefatura';
  END IF;
  -- Parametros antiguos conservados por compatibilidad; no validan ni acreditan cuotas/calidad.
  IF p_sin_chats_descuidados IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'Confirma ausencia de descuido de chats';
  END IF;
  UPDATE public.tb_compensacion_evento SET criterios_validacion_snapshot=criterios_validacion_snapshot||jsonb_build_object(
    'revision_meta_jefatura',jsonb_build_object('id_usuario',(v_contexto->>'id_usuario')::bigint,'fecha',now(),
      'politica','META_100_CHATS_V2','sin_chats_descuidados',p_sin_chats_descuidados,
      'metodo','DECLARACION_REVISOR_CON_EVIDENCIA')) WHERE id=p_id;
  RETURN public.f_post_tb_compensacion_evento_resolver(p_id,'APROBADO',p_comentario);
END;
$function$
