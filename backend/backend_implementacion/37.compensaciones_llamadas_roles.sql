-- Llamadas: acceso por rol, aislado de otras evidencias. Sin cambios de tablas.
-- Depende de 02 (funciones de clientes), 18/20/27. Aplicar este archivo y las funciones afectadas de 27 juntos.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_llamada_contexto(p_accion text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_actor public.tb_usuario%ROWTYPE; v_colaborador bigint; v_admin boolean; v_jefe boolean; v_base jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Se requiere una sesión autenticada'; END IF;
  SELECT u.* INTO v_actor FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado
    WHERE u.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO';
  IF v_actor.id IS NULL THEN RAISE EXCEPTION 'El usuario no tiene un perfil operativo activo'; END IF;
  -- Catálogo vigente: 1 Administrador, 3 Jefe de Tienda, 4 Atención al Cliente.
  v_admin:=coalesce(v_actor.flag_super_admin,false) OR coalesce(v_actor.id_rol=1,false); v_jefe:=coalesce(v_actor.id_rol=3,false);
  IF NOT v_admin AND NOT v_jefe AND coalesce(v_actor.id_rol,0)<>4 THEN RAISE EXCEPTION 'Su rol no tiene acceso a Llamadas'; END IF;
  IF p_accion IS NULL OR p_accion NOT IN('CONSULTAR','REGISTRAR','APROBAR','REVISAR')
    OR (p_accion IN('APROBAR','REVISAR') AND NOT (v_admin OR v_jefe)) THEN
    RAISE EXCEPTION 'No tiene permiso para % en Llamadas',p_accion;
  END IF;
  IF NOT v_admin AND v_actor.id_sucursal IS NULL THEN RAISE EXCEPTION 'El usuario debe tener una sede asignada'; END IF;
  v_base:=public.f_private_compensacion_contexto('LLAMADAS',p_accion::varchar);
  SELECT c.id INTO v_colaborador FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE c.id_usuario=v_actor.id ORDER BY c.id LIMIT 1;
  RETURN jsonb_build_object('id_usuario',v_actor.id,'id_sucursal_usuario',v_actor.id_sucursal,
    'id_colaborador',v_colaborador,'es_super_admin',v_admin,'recurso','LLAMADAS','accion',p_accion,
    'alcance',CASE WHEN v_admin THEN 'GLOBAL' WHEN v_jefe THEN 'SEDE' ELSE 'PROPIO' END,
    'id_sucursal_alcance',CASE WHEN NOT v_admin THEN v_actor.id_sucursal END,
    'puede_registrar',true,'puede_aprobar',v_admin OR v_jefe,'puede_revisar',v_admin OR v_jefe,
    'puede_elegir_colaborador',v_admin OR v_jefe);
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_llamada_contexto(text) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_llamadas_contexto()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_ctx jsonb; v_opciones jsonb;
BEGIN
  v_ctx:=public.f_private_compensacion_llamada_contexto('CONSULTAR');
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre_completo,'sede',s.nombre) ORDER BY c.nombre_completo),'[]'::jsonb)
  INTO v_opciones FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
    JOIN LATERAL(SELECT a.id_sucursal FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE a.id_colaborador=c.id AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1) a ON true
    JOIN public.tb_sucursal s ON s.id=a.id_sucursal
  WHERE (v_ctx->>'alcance'='GLOBAL' OR (v_ctx->>'alcance'='SEDE' AND a.id_sucursal=(v_ctx->>'id_sucursal_alcance')::bigint)
    OR (v_ctx->>'alcance'='PROPIO' AND c.id=(v_ctx->>'id_colaborador')::bigint));
  RETURN v_ctx||jsonb_build_object('colaboradores',v_opciones);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_llamada_registrar(
  p_dni varchar,p_nombre varchar,p_clave uuid,p_id_colaborador bigint DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth SET timezone='America/Lima'
AS $$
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
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_llamadas_contexto() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.f_post_compensacion_llamada_registrar(varchar,varchar,uuid,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_llamadas_contexto() TO authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_llamada_registrar(varchar,varchar,uuid,bigint) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_post_compensacion_llamada_registrar','f_private_compensacion_llamada_contexto')
ORDER BY n.nspname,p.proname;
