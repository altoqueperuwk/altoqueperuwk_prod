CREATE OR REPLACE FUNCTION public.f_post_compensacion_innovacion_implementar(p_id bigint, p_version timestamp with time zone, p_fecha date, p_evidencia text, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE ctx jsonb; e public.tb_compensacion_evento%ROWTYPE; prueba jsonb; resultado jsonb;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'APROBAR',true);
  SELECT * INTO STRICT e FROM public.tb_compensacion_evento WHERE id=p_id;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento AND codigo='PROPUESTA_INNOVACION') THEN
    RAISE EXCEPTION 'No corresponde a una propuesta de innovacion';
  END IF;
  PERFORM public.f_private_compensacion_innovacion_actor(e,ctx,'APROBAR');
  IF e.estado_evento<>'APROBADO' THEN RAISE EXCEPTION 'Primero debe aprobarse la propuesta'; END IF;
  IF p_fecha IS NULL OR p_fecha<(e.fecha_evento AT TIME ZONE 'America/Lima')::date
    OR p_fecha>(clock_timestamp() AT TIME ZONE 'America/Lima')::date THEN
    RAISE EXCEPTION 'Indique una fecha de implementacion valida';
  END IF;
  IF NULLIF(btrim(p_evidencia),'') IS NULL OR NULLIF(btrim(p_motivo),'') IS NULL THEN
    RAISE EXCEPTION 'La implementacion requiere evidencia y motivo';
  END IF;
  -- Reintento exacto: devuelve el mismo resultado sin crear otra revision ni bono.
  IF public.f_private_compensacion_innovacion_comprobada(p_id) THEN
    prueba:=e.criterios_validacion_snapshot->'innovacion_implementacion';
    IF prueba->>'fecha'=p_fecha::text AND prueba->>'evidencia'=btrim(p_evidencia)
      AND prueba->>'motivo'=btrim(p_motivo) AND prueba->>'id_usuario'=ctx->>'id_usuario' THEN
      RETURN jsonb_build_object('id',p_id,'importe_aprobado',e.importe_aprobado,'comprobada',true,
        'economia',e.criterios_validacion_snapshot->'innovacion_economia');
    END IF;
    RAISE EXCEPTION 'La implementacion ya fue comprobada; no se puede sobrescribir';
  END IF;
  IF p_version IS NULL OR p_version IS DISTINCT FROM e.fecha_actualizacion THEN
    RAISE EXCEPTION 'La propuesta cambio; vuelva a abrir el detalle';
  END IF;
  prueba:=jsonb_build_object('politica','INNOVACION_IMPLEMENTADA_V1','fecha',p_fecha,
    'evidencia',btrim(p_evidencia),'motivo',btrim(p_motivo),'id_usuario',(ctx->>'id_usuario')::bigint,
    'fecha_revision',clock_timestamp());
  INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
    SELECT p_id,COALESCE(MAX(numero_paso),0)+1,'IMPLEMENTACION','APROBADO',btrim(p_motivo),
      (ctx->>'id_usuario')::bigint,prueba FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
  UPDATE public.tb_compensacion_evento SET criterios_validacion_snapshot=criterios_validacion_snapshot ||
    jsonb_build_object('innovacion_implementacion',prueba),
    evidencia=evidencia || jsonb_build_array(jsonb_build_object('tipo','IMPLEMENTACION_INNOVACION','descripcion',btrim(p_evidencia),'fecha',p_fecha)),
    estado_evento='PENDIENTE' WHERE id=p_id;
  -- Reutiliza tarifa, regla, tope de Jefatura y auditoria del resolver existente.
  resultado:=public.f_post_tb_compensacion_evento_resolver(p_id,'APROBADO',p_motivo,0,1);
  -- El resolver valida la regla y aplica sus topes. Cero/parcial no deshace la
  -- constancia real ni autoriza completar el premio mediante otra solicitud.
  RETURN resultado || jsonb_build_object('comprobada',true,'economia',
    (SELECT criterios_validacion_snapshot->'innovacion_economia' FROM public.tb_compensacion_evento WHERE id=p_id));
END;
$function$
