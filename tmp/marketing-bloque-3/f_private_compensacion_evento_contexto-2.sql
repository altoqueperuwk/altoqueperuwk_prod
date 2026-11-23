CREATE OR REPLACE FUNCTION public.f_private_compensacion_evento_contexto(p_id_tipo bigint, p_accion character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_tipo public.tb_compensacion_evento_tipo%ROWTYPE; v_recurso varchar;
BEGIN
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id=p_id_tipo;
  IF v_tipo.id IS NULL THEN RAISE EXCEPTION 'El tipo de evento no existe'; END IF;
  IF v_tipo.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA') AND p_accion<>'CONSULTAR' THEN
    RAISE EXCEPTION 'Los reportes de Facturacion se gestionan exclusivamente en su auditoria especializada';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false))
    AND v_tipo.codigo NOT IN('BONO_PUNTUALIDAD','PROPUESTA_INNOVACION','SEGURIDAD_TARJETA','META_SEDE_SAFETYPAY',
      'REGISTRO_PRESENCIAL','LIDERAZGO_SUBORDINADO','CALIFICACION_PRESENCIAL','REFERIDO','LLAMADA_CONTACTO','TIKTOK_LIVE','AUDITORIA_ACTIVA') THEN
    RAISE EXCEPTION 'El concepto no corresponde a las responsabilidades de Jefatura';
  END IF;
  IF v_tipo.codigo='LIDERAZGO_SUBORDINADO' AND p_accion<>'CONSULTAR' THEN
    RAISE EXCEPTION 'El bono de liderazgo es automatico; configura el equipo y consulta el mes anterior';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=5 AND NOT coalesce(u.flag_super_admin,false))
    AND v_tipo.codigo NOT IN('BONO_PUNTUALIDAD','PROPUESTA_INNOVACION','REFERIDO','DETECCION_ERROR_PAGO','OPERACION_EXTRA') THEN
    RAISE EXCEPTION 'El concepto no corresponde al perfil de Facturacion';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=2 AND NOT coalesce(u.flag_super_admin,false)) THEN
    IF v_tipo.codigo NOT IN('PROPUESTA_INNOVACION','REFERIDO','REGISTRO_PRESENCIAL','CALIFICACION_PRESENCIAL','TIKTOK_LIVE','REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') THEN
      RAISE EXCEPTION 'El concepto no corresponde al perfil de Pagos'; END IF;
    IF v_tipo.codigo IN('REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') AND p_accion<>'CONSULTAR' THEN
      RAISE EXCEPTION 'Las detecciones requieren la captura operativa especializada'; END IF;
  END IF;
  IF v_tipo.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') AND upper(p_accion) IN('REGISTRAR','EDITAR') THEN
    RAISE EXCEPTION 'Utiliza la captura especializada de Marketing'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=6 AND NOT coalesce(flag_super_admin,false)) AND v_tipo.codigo NOT IN('PROPUESTA_INNOVACION','TIKTOK_LIVE','REFERIDO','VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') THEN
    RAISE EXCEPTION 'El concepto no corresponde a Marketing'; END IF;
  -- La bandeja conjunta permite abrir el detalle; sus permisos no habilitan escritura.
  IF p_accion='CONSULTAR' THEN
    BEGIN
      RETURN public.f_private_compensacion_contexto('EVIDENCIAS','CONSULTAR');
    EXCEPTION WHEN raise_exception THEN
      NULL;
    END;
  END IF;
  IF v_tipo.categoria='LLAMADA' THEN
    RETURN public.f_private_compensacion_llamada_contexto(p_accion::text);
  END IF;
  v_recurso:=CASE v_tipo.categoria
    WHEN 'LLAMADA' THEN 'LLAMADAS' WHEN 'REFERIDO' THEN 'REFERIDOS'
    WHEN 'CALIFICACION' THEN 'CALIFICACIONES' WHEN 'TARJETA_TERCERO' THEN 'TARJETAS'
    WHEN 'AUDITORIA_PAGO' THEN CASE WHEN v_tipo.codigo IN('AUDITORIA_ACTIVA','DETECCION_ERROR_PAGO','OPERACION_EXTRA','DETECCION_ERROR_MANUAL') THEN 'AUDITORIA' ELSE 'INCIDENCIAS' END
    WHEN 'OTRO' THEN 'BONO:'||v_tipo.codigo ELSE 'EVIDENCIAS' END;
  RETURN public.f_private_compensacion_contexto(v_recurso,p_accion);
END;
$function$
