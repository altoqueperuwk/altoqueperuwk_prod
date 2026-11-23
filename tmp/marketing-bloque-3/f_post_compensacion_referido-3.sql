CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido(p_dni character varying, p_notas character varying, p_clave uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
 SET "TimeZone" TO 'America/Lima'
AS $function$
DECLARE
  v_contexto jsonb; v_colaborador bigint; v_cliente bigint; v_tipo bigint;
  v_clave text; v_resultado jsonb; v_existente record;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('REFERIDOS','REGISTRAR');
  v_colaborador := NULLIF(v_contexto->>'id_colaborador','')::bigint;
  IF v_colaborador IS NULL THEN RAISE EXCEPTION 'Tu usuario no tiene un colaborador activo asociado'; END IF;
  IF p_dni IS NULL OR btrim(p_dni) !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  IF length(COALESCE(p_notas,'')) > 2000 THEN RAISE EXCEPTION 'Las notas admiten hasta 2000 caracteres'; END IF;
  IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro'; END IF;
  v_clave := 'REFERIDO:' || (v_contexto->>'id_usuario') || ':' || p_clave::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_clave,0));
  SELECT r.id,r.id_evento,r.documento_referido_snapshot,e.descripcion,e.estado_evento
  INTO v_existente FROM public.tb_compensacion_referido r
  JOIN public.tb_compensacion_evento e ON e.id=r.id_evento
  WHERE e.fuente='CLIENTE' AND e.clave_origen=v_clave;
  IF FOUND THEN
    IF v_existente.documento_referido_snapshot IS DISTINCT FROM btrim(p_dni)
      OR COALESCE(v_existente.descripcion,'') IS DISTINCT FROM btrim(COALESCE(p_notas,'')) THEN
      RAISE EXCEPTION 'La clave de registro corresponde a otro referido';
    END IF;
    RETURN jsonb_build_object('id',v_existente.id,'id_evento',v_existente.id_evento,'estado_evento',v_existente.estado_evento);
  END IF;
  SELECT id INTO v_cliente FROM public.tb_cliente
  WHERE tipo_documento=1 AND numero_documento=btrim(p_dni);
  IF v_cliente IS NULL THEN RAISE EXCEPTION 'El DNI debe pertenecer a un cliente registrado en Operaciones'; END IF;
  SELECT t.id INTO v_tipo FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  WHERE t.codigo='REFERIDO' AND t.categoria='REFERIDO';
  IF v_tipo IS NULL THEN RAISE EXCEPTION 'El registro de referidos no está habilitado'; END IF;
  v_resultado := public.f_post_tb_compensacion_referido(v_tipo,v_cliente,v_colaborador,now(),
    NULLIF(btrim(p_notas),''),jsonb_build_array(jsonb_build_object('tipo','DECLARACION_REFERIDO',
      'documento',btrim(p_dni),'fecha',now(),'id_usuario_registra',(v_contexto->>'id_usuario')::bigint)),v_clave::varchar);
  PERFORM public.f_post_tb_compensacion_evento_enviar((v_resultado->>'id_evento')::bigint);
  RETURN v_resultado || jsonb_build_object('estado_evento','PENDIENTE','mensaje','Referido guardado. Pendiente de validación.');
END;
$function$
