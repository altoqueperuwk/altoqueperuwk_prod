CREATE OR REPLACE FUNCTION public.f_private_compensacion_safetypay_registro_configuracion()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE usuario bigint; caja jsonb; servicio record; comunidades jsonb;
BEGIN
  usuario:=public.f_private_compensacion_safetypay_usuario();
  caja:=public.f_get_tb_ruta_operacion_caja_ingreso_principal('safetypay');
  SELECT cs.id,cs.nombre INTO servicio FROM public.tb_codigo_servicio cs
    JOIN public.tb_estado e ON e.id=cs.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE upper(btrim(cs.tipo))='EFECTIVIZACION' AND cs.nombre ILIKE '%SafetyPay%'
    ORDER BY cs.id LIMIT 1;
  IF caja IS NULL OR servicio.id IS NULL THEN RAISE EXCEPTION 'SafetyPay no tiene caja o servicio configurados'; END IF;
  SELECT coalesce(jsonb_agg(x ORDER BY x.nombre),'[]'::jsonb) INTO comunidades FROM (
    SELECT DISTINCT c.id,c.nombre FROM public.tb_comunidad c
    JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    JOIN public.tb_reglas_efectivizacion r ON r.id_comunidad=c.id
    JOIN public.tb_estado er ON er.id=r.id_estado AND upper(btrim(er.nombre))='ACTIVO'
    WHERE r.id_codigo_servicio=servicio.id AND r.id_banco=(caja->>'id_banco')::bigint
  ) x;
  IF jsonb_array_length(comunidades)=0 THEN RAISE EXCEPTION 'SafetyPay no tiene comunidades con reglas activas'; END IF;
  RETURN jsonb_build_object('id_usuario',usuario,'caja',caja,'servicio',to_jsonb(servicio),'comunidades',comunidades);
END;
$function$
