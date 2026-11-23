CREATE OR REPLACE FUNCTION public.f_get_compensacion_innovacion_implementacion(p_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE ctx jsonb; e public.tb_compensacion_evento%ROWTYPE; independiente boolean;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'CONSULTAR',false);
  SELECT * INTO STRICT e FROM public.tb_compensacion_evento WHERE id=p_id;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento AND codigo='PROPUESTA_INNOVACION') THEN
    RAISE EXCEPTION 'No corresponde a una propuesta de innovacion';
  END IF;
  independiente:=(ctx->>'id_usuario')::bigint<>e.id_usuario_registra AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_colaborador WHERE id IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable)
      AND id_usuario=(ctx->>'id_usuario')::bigint);
  RETURN jsonb_build_object('version',e.fecha_actualizacion,
    'comprobada',public.f_private_compensacion_innovacion_comprobada(p_id),
    'constancia',e.criterios_validacion_snapshot->'innovacion_implementacion',
    'economia',e.criterios_validacion_snapshot->'innovacion_economia',
    'puede_revisar',COALESCE((ctx->>'es_super_admin')::boolean,false) AND independiente,
    'bloqueado',e.estado_evento='LIQUIDADO' OR EXISTS(SELECT 1 FROM public.tb_compensacion_periodo
      WHERE periodo=e.periodo_imputacion AND estado_periodo IN('APROBADO','CERRADO')));
END;
$function$
