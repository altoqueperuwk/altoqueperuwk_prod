CREATE OR REPLACE FUNCTION public.f_post_compensacion_llamada(p_dni character varying, p_nombre character varying, p_clave uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
 SET "TimeZone" TO 'America/Lima'
AS $function$
DECLARE v_contexto jsonb; v_colaborador bigint; v_tipo bigint; v_evento jsonb;
  v_fecha timestamptz := now(); v_clave text; v_existente public.tb_compensacion_evento%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_llamada_contexto('REGISTRAR');
  v_colaborador := NULLIF(v_contexto->>'id_colaborador','')::bigint;
  IF v_colaborador IS NULL THEN
    RAISE EXCEPTION 'Tu usuario no tiene un colaborador activo asociado. Solicita que vinculen tu cuenta.';
  END IF;
  IF p_dni IS NULL OR btrim(p_dni) !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  IF p_nombre IS NULL OR length(btrim(p_nombre)) = 0 OR length(btrim(p_nombre)) > 200 THEN
    RAISE EXCEPTION 'Ingresa el nombre del cliente (máximo 200 caracteres)';
  END IF;
  IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro'; END IF;
  v_clave := 'LLAMADA:' || (v_contexto->>'id_usuario') || ':' || p_clave::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_clave,0));
  SELECT * INTO v_existente FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=v_clave;
  IF FOUND THEN
    IF v_existente.datos->>'cliente_documento' IS DISTINCT FROM btrim(p_dni)
       OR v_existente.datos->>'cliente_nombre' IS DISTINCT FROM btrim(p_nombre) THEN
      RAISE EXCEPTION 'La clave de registro ya corresponde a otra llamada';
    END IF;
    RETURN jsonb_build_object('id',v_existente.id,'estado_evento',v_existente.estado_evento);
  END IF;
  SELECT t.id INTO v_tipo FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE t.codigo='LLAMADA_CONTACTO' AND t.categoria='LLAMADA';
  IF v_tipo IS NULL THEN RAISE EXCEPTION 'El registro de llamadas no está habilitado'; END IF;
  v_evento := public.f_post_tb_compensacion_evento(
    p_id_tipo_evento => v_tipo, p_fecha_evento => v_fecha,
    p_id_colaborador_beneficiario => v_colaborador,
    p_periodo_imputacion => date_trunc('month',v_fecha AT TIME ZONE 'America/Lima')::date,
    p_clave_origen => v_clave::varchar,
    p_datos => jsonb_build_object('cliente_documento',btrim(p_dni),'cliente_nombre',btrim(p_nombre)),
    -- Sustento estructurado de captura, no prueba externa ni aprobación automática.
    p_evidencia => jsonb_build_array(jsonb_build_object('tipo','REGISTRO_LLAMADA',
      'documento',btrim(p_dni),'nombre',btrim(p_nombre),'fecha',v_fecha,
      'id_usuario_registra',(v_contexto->>'id_usuario')::bigint)),
    p_referencias => jsonb_build_array(jsonb_build_object('tipo_referencia','CLIENTE',
      'identificador_externo',btrim(p_dni),'datos_snapshot',jsonb_build_object('documento',btrim(p_dni),'nombre',btrim(p_nombre))))
  );
  -- Ambas funciones se ejecutan dentro de la misma transacción RPC.
  RETURN public.f_post_tb_compensacion_evento_enviar((v_evento->>'id')::bigint);
END;
$function$
