CREATE OR REPLACE FUNCTION public.f_patch_compensacion_atc_safetypay_codigo(p_id bigint, p_codigo text, p_documento text, p_tipo_documento bigint, p_monto numeric, p_id_comunidad bigint, p_fecha_deposito date, p_codigo_cliente text, p_tarjeta text, p_banco text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE op public.tb_operacion_proceso%ROWTYPE; config jsonb; comunidad jsonb; cliente public.tb_cliente%ROWTYPE;
  activo bigint; respuesta jsonb; fecha timestamptz; antes jsonb;
BEGIN
  op:=public.f_private_compensacion_safetypay_bloquear(p_id);
  config:=public.f_private_compensacion_safetypay_registro_configuracion();
  IF nullif(btrim(p_codigo),'') IS NULL OR length(btrim(p_codigo))>100 THEN RAISE EXCEPTION 'Ingresa el codigo de operacion de hasta 100 caracteres'; END IF;
  IF p_tipo_documento IS NULL OR p_tipo_documento NOT IN(1,2) OR p_documento IS NULL
    OR (p_tipo_documento=1 AND p_documento !~ '^[0-9]{8}$') OR (p_tipo_documento=2 AND p_documento !~ '^[0-9]{9}$') THEN RAISE EXCEPTION 'Documento invalido'; END IF;
  IF p_monto IS NULL OR p_monto::text IN('NaN','Infinity','-Infinity') OR p_monto<=0 OR p_monto>=100000 OR round(p_monto,2)<>p_monto THEN
    RAISE EXCEPTION 'El monto debe ser mayor a cero y menor a S/ 100,000.00, con hasta dos decimales'; END IF;
  IF p_codigo_cliente IS NULL OR p_codigo_cliente !~ '^[0-9]{6}$' THEN RAISE EXCEPTION 'El codigo cliente requiere 6 digitos'; END IF;
  IF p_tarjeta IS NULL OR p_tarjeta !~ '^[0-9]{4}$' THEN RAISE EXCEPTION 'La tarjeta requiere sus ultimos 4 digitos'; END IF;
  IF p_banco IS NULL OR p_banco NOT IN('CMR','IBK','IO') THEN RAISE EXCEPTION 'Banco SafetyPay no valido'; END IF;
  IF p_fecha_deposito IS NULL THEN RAISE EXCEPTION 'La fecha de deposito es obligatoria'; END IF;
  SELECT x INTO comunidad FROM jsonb_array_elements(config->'comunidades') x WHERE (x->>'id')::bigint=p_id_comunidad;
  IF comunidad IS NULL THEN RAISE EXCEPTION 'Comunidad no disponible para SafetyPay'; END IF;
  fecha:=(p_fecha_deposito+coalesce((op.fecha_deposito_cliente AT TIME ZONE 'America/Lima')::time,'12:00'::time)) AT TIME ZONE 'America/Lima';
  -- Misma llave de duplicidad de la creacion operativa. Se excluye solo la propia fila.
  PERFORM pg_advisory_xact_lock(hashtextextended(concat_ws('|',op.id_codigo_servicio::text,upper(btrim(p_codigo)),round(p_monto,2)::text),0));
  IF EXISTS(SELECT 1 FROM public.tb_operacion_proceso x WHERE x.id<>p_id AND x.id_codigo_servicio=op.id_codigo_servicio
      AND round(coalesce(x.monto_deposito_cliente,0),2)=round(p_monto,2)
      AND upper(btrim(x.codigo_operacion_deposito_cliente))=upper(btrim(p_codigo))
      AND x.fecha_deposito_cliente::date BETWEEN fecha::date-7 AND fecha::date+7) THEN RAISE EXCEPTION 'Operacion duplicada por monto, codigo, servicio y deposito'; END IF;
  SELECT id INTO activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1;
  SELECT * INTO cliente FROM public.tb_cliente c WHERE c.tipo_documento=p_tipo_documento AND c.numero_documento=p_documento ORDER BY c.id LIMIT 1;
  IF cliente.id IS NULL THEN
    respuesta:=public.f_post_tb_cliente(p_tipo_documento,p_documento::varchar,NULL::varchar,NULL::bigint,p_id_comunidad,activo,op.id_usuario);
    SELECT * INTO cliente FROM public.tb_cliente c WHERE c.id=(respuesta->>'id')::bigint;
  END IF;
  IF cliente.id IS NULL THEN RAISE EXCEPTION 'No se confirmo el cliente'; END IF;
  antes:=jsonb_build_object('codigo',op.codigo_operacion_deposito_cliente,'documento',op.dni_cliente,'monto',op.monto_deposito_cliente,
    'comunidad',op.id_comunidad,'fecha',op.fecha_deposito_cliente,'tarjeta',op.numero_tarjeta);
  respuesta:=public.f_patch_tb_operacion_proceso_base(p_id=>p_id,p_id_comunidad=>p_id_comunidad,p_nombre_comunidad=>(comunidad->>'nombre')::varchar,
    p_id_cliente=>cliente.id,p_dni_cliente=>p_documento::varchar,p_nombre_cliente=>coalesce(cliente.nombre,'')::varchar,
    p_monto_deposito_cliente=>p_monto,p_codigo_operacion_deposito_cliente=>btrim(p_codigo)::varchar,p_fecha_deposito_cliente=>fecha);
  IF respuesta IS NULL OR respuesta ? 'error' THEN RAISE EXCEPTION '%',coalesce(respuesta->>'error','No se confirmo la edicion'); END IF;
  UPDATE public.tb_operacion_proceso SET numero_tarjeta=p_tarjeta WHERE id=p_id;
  UPDATE public.tb_compensacion_atencion SET fecha_atencion=fecha,
    operacion_snapshot=operacion_snapshot||jsonb_build_object('codigo',btrim(p_codigo),'dni',p_documento,'cliente',cliente.nombre,
      'monto',p_monto,'fecha',fecha,'safetypay',jsonb_build_object('codigo_cliente',p_codigo_cliente,'banco',p_banco,'fuente','REGISTRO_ATC_SAFETYPAY_V1'),
      'historial_safetypay',coalesce(operacion_snapshot->'historial_safetypay','[]'::jsonb)||jsonb_build_array(jsonb_build_object(
        'accion','EDITAR','fecha',now(),'id_usuario',op.id_usuario,'antes',antes,'safetypay_anterior',operacion_snapshot->'safetypay'))
    ) WHERE id_operacion_raiz=p_id AND id_usuario_asesor=op.id_usuario AND estado='VIGENTE';
  IF NOT FOUND THEN RAISE EXCEPTION 'No se confirmo la trazabilidad SafetyPay'; END IF;
  RETURN jsonb_build_object('id',p_id);
END;
$function$
