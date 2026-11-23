CREATE OR REPLACE FUNCTION public.f_post_compensacion_atc_safetypay_codigo(p_codigo text, p_documento text, p_tipo_documento bigint, p_monto numeric, p_id_comunidad bigint, p_fecha_deposito date, p_codigo_cliente text, p_tarjeta text, p_banco text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE resultado jsonb; usuario bigint;
BEGIN
  usuario:=public.f_private_compensacion_safetypay_usuario();
  IF p_monto IS NULL OR p_monto::text IN('NaN','Infinity','-Infinity') OR p_monto<=0 OR p_monto>=100000 OR round(p_monto,2)<>p_monto THEN
    RAISE EXCEPTION 'El monto debe ser mayor a cero y menor a S/ 100,000.00, con hasta dos decimales'; END IF;
  IF p_codigo_cliente IS NULL OR p_codigo_cliente !~ '^[0-9]{6}$' THEN RAISE EXCEPTION 'El codigo cliente requiere 6 digitos'; END IF;
  IF p_tarjeta IS NULL OR p_tarjeta !~ '^[0-9]{4}$' THEN RAISE EXCEPTION 'La tarjeta requiere sus ultimos 4 digitos'; END IF;
  IF p_banco IS NULL OR p_banco NOT IN('CMR','IBK','IO') THEN RAISE EXCEPTION 'Banco SafetyPay no valido'; END IF;
  resultado:=public.f_post_compensacion_safetypay_operacion(p_codigo,p_documento,p_tipo_documento,p_monto,p_id_comunidad,p_fecha_deposito);
  UPDATE public.tb_operacion_proceso SET numero_tarjeta=p_tarjeta WHERE id=(resultado->>'id')::bigint AND id_usuario=usuario;
  UPDATE public.tb_compensacion_atencion SET operacion_snapshot=operacion_snapshot||jsonb_build_object('safetypay',
    jsonb_build_object('codigo_cliente',p_codigo_cliente,'banco',p_banco,'fuente','REGISTRO_ATC_SAFETYPAY_V1'))
    WHERE id_operacion_raiz=(resultado->>'id')::bigint AND id_usuario_asesor=usuario AND estado='VIGENTE';
  IF NOT FOUND THEN RAISE EXCEPTION 'No se confirmo la trazabilidad SafetyPay'; END IF;
  RETURN resultado;
END;
$function$
