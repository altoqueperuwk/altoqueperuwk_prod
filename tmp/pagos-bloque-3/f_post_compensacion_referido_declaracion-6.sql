CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_declaracion(p_dni character varying, p_notas character varying, p_clave uuid, p_nombre character varying, p_monto numeric, p_id_banco bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_resultado jsonb; v_banco varchar; v_declaracion jsonb; v_anterior jsonb;
BEGIN
  PERFORM public.f_private_compensacion_contexto('REFERIDOS','REGISTRAR');
  IF NULLIF(btrim(p_nombre),'') IS NULL OR length(btrim(p_nombre))>250 THEN
    RAISE EXCEPTION 'Ingresa el nombre del referido (hasta 250 caracteres)';
  END IF;
  IF p_monto IS NULL OR p_monto::text IN ('NaN','Infinity','-Infinity') OR p_monto<=0
    OR p_monto<>round(p_monto,2) OR p_monto>999999999999.99 THEN
    RAISE EXCEPTION 'Ingresa un monto mayor a cero, con hasta dos decimales';
  END IF;
  SELECT nombre INTO v_banco FROM public.tb_banco WHERE id=p_id_banco AND id_estado=1;
  IF v_banco IS NULL THEN RAISE EXCEPTION 'Selecciona un banco activo'; END IF;
  -- La función base serializa por usuario/clave y conserva la autorización y el estado pendiente.
  v_resultado := public.f_post_compensacion_referido(p_dni,p_notas,p_clave);
  v_declaracion := jsonb_build_object('nombre',btrim(p_nombre),'monto',p_monto,'id_banco',p_id_banco,'banco',v_banco);
  SELECT datos->'declaracion_referido' INTO v_anterior FROM public.tb_compensacion_evento
    WHERE id=(v_resultado->>'id_evento')::bigint FOR UPDATE;
  IF v_anterior IS NOT NULL THEN
    IF (v_anterior - 'banco') IS DISTINCT FROM (v_declaracion - 'banco') THEN
      RAISE EXCEPTION 'La clave de registro corresponde a otra declaración';
    END IF;
    RETURN v_resultado;
  END IF;
  UPDATE public.tb_compensacion_evento SET datos=COALESCE(datos,'{}'::jsonb)||jsonb_build_object('declaracion_referido',v_declaracion)
    WHERE id=(v_resultado->>'id_evento')::bigint AND estado_evento='PENDIENTE';
  IF NOT FOUND THEN RAISE EXCEPTION 'Solo se puede declarar un referido pendiente'; END IF;
  UPDATE public.tb_compensacion_referido SET nombre_referido_snapshot=btrim(p_nombre)
    WHERE id=(v_resultado->>'id')::bigint;
  RETURN v_resultado;
END;
$function$
