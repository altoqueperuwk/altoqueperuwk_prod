-- Registro ATC desde Gestion comercial > Meta SafetyPay. Dependencias: 03, 44, 47.
-- Reutiliza registro/pago operativos; el permiso requerido es exclusivamente Meta SafetyPay.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_safetypay_usuario()
RETURNS bigint LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path=pg_catalog,public,auth
AS $$
DECLARE usuario bigint;
BEGIN
  SELECT u.id INTO usuario FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE u.auth_user_id=auth.uid() AND u.id_rol IN(3,4) AND (u.id_rol=4 OR EXISTS(
      SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
      JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE c.id_usuario=u.id AND a.id_sucursal=u.id_sucursal AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date))) AND EXISTS(
      SELECT 1 FROM public.tb_permiso_usuario pu
      JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=u.id AND pm.ruta='/compensaciones/otros-bonos/meta_sede_safetypay');
  IF usuario IS NULL THEN RAISE EXCEPTION 'Sin acceso ATC a Meta SafetyPay'; END IF;
  RETURN usuario;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_safetypay_registro_configuracion()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path=pg_catalog,public,auth
AS $$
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
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_safetypay_registro_contexto()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER
SET search_path=pg_catalog,public,auth
AS $$
  SELECT jsonb_build_object('comunidades',public.f_private_compensacion_safetypay_registro_configuracion()->'comunidades');
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_safetypay_operacion(
  p_codigo text,p_documento text,p_tipo_documento bigint,p_monto numeric,p_id_comunidad bigint,p_fecha_deposito date
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path=pg_catalog,public,auth
AS $$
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
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_safetypay_operaciones(p_mes date,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path=pg_catalog,public,auth
AS $$
DECLARE usuario bigint; resultado jsonb;
BEGIN
  usuario:=public.f_private_compensacion_safetypay_usuario();
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  WITH base AS (
    SELECT a.id,a.estado,a.fecha_atencion,op.codigo_operacion_deposito_cliente codigo,op.dni_cliente documento,
      op.monto_deposito_cliente monto,op.nombre_comunidad comunidad,
      coalesce(op.nombre_estado,'Pendiente') estado_operacion,
      a.estado='VIGENTE' AND coalesce((d->>'pagada')::boolean,false) contabiliza
    FROM public.tb_compensacion_atencion a
    JOIN public.tb_operacion_proceso op ON op.id=a.id_operacion_raiz
    CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(op.id) d
    WHERE a.id_usuario_asesor=usuario AND lower(btrim(op.ruta_origen))='safetypay'
      AND (a.fecha_atencion AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
      AND (a.fecha_atencion AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
  ), pagina AS (SELECT * FROM base ORDER BY fecha_atencion DESC,id DESC
    LIMIT least(greatest(p_tamano,1),100) OFFSET (greatest(p_pagina,1)-1)*least(greatest(p_tamano,1),100))
  SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(to_jsonb(p)) FROM pagina p),'[]'::jsonb),
    'total',(SELECT count(*) FROM base)) INTO resultado;
  RETURN resultado;
END;
$$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_safetypay_usuario() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_safetypay_registro_configuracion() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_safetypay_registro_contexto(),
  public.f_post_compensacion_safetypay_operacion(text,text,bigint,numeric,bigint,date),
  public.f_get_compensacion_safetypay_operaciones(date,integer,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_safetypay_registro_contexto(),
  public.f_post_compensacion_safetypay_operacion(text,text,bigint,numeric,bigint,date),
  public.f_get_compensacion_safetypay_operaciones(date,integer,integer) TO authenticated;

NOTIFY pgrst, 'reload schema';

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_post_compensacion_safetypay_operacion')
ORDER BY n.nspname,p.proname;

-- Inventario de firmas afectadas por Jefatura; no ejecuta DROP.
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_private_compensacion_safetypay_usuario') ORDER BY n.nspname,p.proname;
