CREATE OR REPLACE FUNCTION public.f_post_compensacion_safetypay_operacion(p_codigo text, p_documento text, p_tipo_documento bigint, p_monto numeric, p_id_comunidad bigint, p_fecha_deposito date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE contexto jsonb; comunidad jsonb; pendiente record; usuario public.tb_usuario%ROWTYPE; resultado jsonb; fecha timestamptz;
BEGIN
  contexto:=public.f_private_compensacion_safetypay_registro_configuracion();
  SELECT * INTO usuario FROM public.tb_usuario WHERE id=(contexto->>'id_usuario')::bigint;
  IF nullif(btrim(p_codigo),'') IS NULL OR length(btrim(p_codigo))>100 THEN RAISE EXCEPTION 'Ingresa un codigo de operacion de hasta 100 caracteres'; END IF;
  IF p_tipo_documento IS NULL OR p_tipo_documento NOT IN(1,2) OR p_documento IS NULL
    OR (p_tipo_documento=1 AND p_documento !~ '^[0-9]{8}$')
    OR (p_tipo_documento=2 AND p_documento !~ '^[0-9]{9}$') THEN RAISE EXCEPTION 'Documento invalido'; END IF;
  IF p_monto IS NULL OR p_monto::text IN('NaN','Infinity','-Infinity') OR p_monto<=0 OR p_monto>=100000 OR round(p_monto,2)<>p_monto THEN
    RAISE EXCEPTION 'El monto debe ser mayor a cero y menor a S/ 100,000.00, con hasta dos decimales'; END IF;
  IF p_fecha_deposito IS NULL THEN RAISE EXCEPTION 'La fecha de deposito es obligatoria'; END IF;
  SELECT x INTO comunidad FROM jsonb_array_elements(contexto->'comunidades') x WHERE (x->>'id')::bigint=p_id_comunidad;
  IF comunidad IS NULL THEN RAISE EXCEPTION 'Comunidad no disponible para SafetyPay'; END IF;
  SELECT id,nombre INTO pendiente FROM public.tb_estado WHERE upper(btrim(nombre))='PENDIENTE' ORDER BY id LIMIT 1;
  IF pendiente.id IS NULL THEN RAISE EXCEPTION 'Falta el estado Pendiente'; END IF;
  fecha:=(p_fecha_deposito+(now() AT TIME ZONE 'America/Lima')::time) AT TIME ZONE 'America/Lima';
  resultado:=public.f_post_tb_operacion_proceso(
    p_id_codigo_servicio=>(contexto#>>'{servicio,id}')::bigint,p_nombre_codigo_servicio=>contexto#>>'{servicio,nombre}',
    p_tipo_servicio=>'EFECTIVIZACION',p_id_comunidad=>p_id_comunidad,p_nombre_comunidad=>comunidad->>'nombre',
    p_tipo_documento_cliente=>p_tipo_documento,p_dni_cliente=>p_documento,
    p_monto_deposito_cliente=>round(p_monto,2),p_codigo_operacion_deposito_cliente=>btrim(p_codigo),p_fecha_deposito_cliente=>fecha,
    p_id_empresa_ingreso=>(contexto#>>'{caja,id_empresa}')::bigint,p_nombre_empresa_ingreso=>contexto#>>'{caja,nombre_empresa}',
    p_id_estado=>pendiente.id,p_nombre_estado=>pendiente.nombre,p_id_usuario=>usuario.id,p_nombre_usuario=>usuario.nombre,
    p_id_usuario_gestor=>usuario.id,p_nombre_usuario_gestor=>usuario.nombre,p_ruta_actual=>'safetypay',p_fecha_pendiente=>now());
  -- Una respuesta de error operativa revierte tambien cualquier INSERT previo.
  IF resultado IS NULL OR resultado ? 'error' OR resultado->>'id' IS NULL THEN
    RAISE EXCEPTION '%',coalesce(resultado->>'error','No se pudo registrar SafetyPay');
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_atencion WHERE id_operacion_raiz=(resultado->>'id')::bigint
      AND id_usuario_asesor=usuario.id AND estado='VIGENTE') THEN
    RAISE EXCEPTION 'No se confirmo la vinculacion de SafetyPay a tu atencion';
  END IF;
  RETURN resultado;
END;
$function$
