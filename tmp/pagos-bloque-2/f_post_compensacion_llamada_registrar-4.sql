CREATE OR REPLACE FUNCTION public.f_post_compensacion_llamada_registrar(p_dni character varying, p_nombre character varying, p_clave uuid, p_id_colaborador bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
 SET "TimeZone" TO 'America/Lima'
AS $function$
DECLARE v_ctx jsonb; v_colaborador bigint; v_sede bigint; v_tipo bigint; v_clave text;
  v_cliente jsonb; v_cliente_id bigint; v_estado_cliente bigint;
  v_existente public.tb_compensacion_evento%ROWTYPE; v_evento jsonb; v_fecha timestamptz:=now();
BEGIN
  v_ctx:=public.f_private_compensacion_llamada_contexto('REGISTRAR');
  v_colaborador:=coalesce(p_id_colaborador,(v_ctx->>'id_colaborador')::bigint);
  IF v_colaborador IS NULL THEN RAISE EXCEPTION 'Selecciona el colaborador al que corresponde la llamada'; END IF;
  IF v_ctx->>'alcance'='PROPIO' AND v_colaborador IS DISTINCT FROM (v_ctx->>'id_colaborador')::bigint THEN
    RAISE EXCEPTION 'Solo puede registrar sus propias llamadas';
  END IF;
  IF p_dni IS NULL OR btrim(p_dni)!~'^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  IF p_nombre IS NULL OR length(btrim(p_nombre)) NOT BETWEEN 1 AND 200 THEN RAISE EXCEPTION 'Ingresa el nombre del cliente (máximo 200 caracteres)'; END IF;
  IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro'; END IF;
  v_clave:='LLAMADA:'||(v_ctx->>'id_usuario')||':'||p_clave::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_clave,0));
  SELECT * INTO v_existente FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=v_clave;
  IF FOUND THEN
    IF v_existente.id_colaborador_beneficiario IS DISTINCT FROM v_colaborador
      OR v_existente.datos->>'cliente_documento' IS DISTINCT FROM btrim(p_dni)
      OR v_existente.datos->>'cliente_nombre' IS DISTINCT FROM btrim(p_nombre) THEN RAISE EXCEPTION 'La clave ya corresponde a otra llamada'; END IF;
    RETURN jsonb_build_object('id',v_existente.id,'estado_evento',v_existente.estado_evento);
  END IF;
  SELECT a.id_sucursal INTO v_sede FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
    JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador
    JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
    WHERE a.id_colaborador=v_colaborador AND a.fecha_inicio<=v_fecha::date AND (a.fecha_fin IS NULL OR a.fecha_fin>=v_fecha::date)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  IF v_sede IS NULL THEN RAISE EXCEPTION 'El colaborador no tiene asignación laboral activa'; END IF;
  IF v_ctx->>'alcance'<>'GLOBAL' AND v_sede IS DISTINCT FROM (v_ctx->>'id_sucursal_alcance')::bigint THEN
    RAISE EXCEPTION 'Solo puede registrar llamadas de su sede';
  END IF;
  SELECT t.id INTO v_tipo FROM public.tb_compensacion_evento_tipo t JOIN public.tb_estado e ON e.id=t.id_estado
    WHERE t.codigo='LLAMADA_CONTACTO' AND t.categoria='LLAMADA' AND upper(btrim(e.nombre))='ACTIVO';
  IF v_tipo IS NULL THEN RAISE EXCEPTION 'El registro de llamadas no está habilitado'; END IF;
  -- Cliente y llamada se guardan en la misma transacción. No modificar datos en un reintento ya registrado.
  PERFORM pg_advisory_xact_lock(hashtextextended('CLIENTE:DNI:'||btrim(p_dni),0));
  SELECT x INTO v_cliente FROM public.f_get_tb_cliente(p_tipo_documento=>1::bigint,p_numero_documento=>btrim(p_dni)::varchar) x
    WHERE x->>'numero_documento'=btrim(p_dni) LIMIT 1;
  IF v_cliente IS NULL THEN
    SELECT id INTO v_estado_cliente FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1;
    IF v_estado_cliente IS NULL THEN RAISE EXCEPTION 'Falta configurar el estado activo de clientes'; END IF;
    BEGIN
      v_cliente:=public.f_post_tb_cliente(p_tipo_documento=>1::bigint,p_numero_documento=>btrim(p_dni)::varchar,
        p_nombre=>btrim(p_nombre)::varchar,p_id_estado=>v_estado_cliente,p_id_usuario=>(v_ctx->>'id_usuario')::bigint);
    EXCEPTION WHEN unique_violation THEN
      -- Otro módulo puede haber creado el mismo documento sin tomar este bloqueo.
      SELECT x INTO v_cliente FROM public.f_get_tb_cliente(p_tipo_documento=>1::bigint,p_numero_documento=>btrim(p_dni)::varchar) x
        WHERE x->>'numero_documento'=btrim(p_dni) LIMIT 1;
      IF v_cliente IS NULL THEN RAISE; END IF;
    END;
  END IF;
  v_cliente_id:=(v_cliente->>'id')::bigint;
  IF v_cliente_id IS NULL THEN RAISE EXCEPTION 'No se pudo guardar el cliente'; END IF;
  IF v_cliente->>'nombre' IS DISTINCT FROM btrim(p_nombre) THEN
    PERFORM public.f_patch_tb_cliente(p_id=>v_cliente_id,p_nombre=>btrim(p_nombre)::varchar);
  END IF;
  v_evento:=public.f_post_tb_compensacion_evento(p_id_tipo_evento=>v_tipo,p_fecha_evento=>v_fecha,
    p_id_colaborador_beneficiario=>v_colaborador,p_id_sucursal_origen=>v_sede,p_clave_origen=>v_clave::varchar,
    p_datos=>jsonb_build_object('cliente_documento',btrim(p_dni),'cliente_nombre',btrim(p_nombre)),
    p_evidencia=>jsonb_build_array(jsonb_build_object('tipo','REGISTRO_LLAMADA','documento',btrim(p_dni),'nombre',btrim(p_nombre),'fecha',v_fecha)),
    p_referencias=>jsonb_build_array(jsonb_build_object('tipo_referencia','CLIENTE','id_cliente',v_cliente_id,'identificador_externo',btrim(p_dni),
      'datos_snapshot',jsonb_build_object('documento',btrim(p_dni),'nombre',btrim(p_nombre)))));
  RETURN public.f_post_tb_compensacion_evento_enviar((v_evento->>'id')::bigint);
END;
$function$
