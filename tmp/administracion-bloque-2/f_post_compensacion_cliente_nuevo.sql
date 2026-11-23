CREATE OR REPLACE FUNCTION public.f_post_compensacion_cliente_nuevo(p_documento text, p_nombre text, p_tipo_documento bigint DEFAULT 1, p_celular text DEFAULT NULL::text, p_id_comunidad bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE usuario bigint; activo bigint; nuevo public.tb_cliente%ROWTYPE;
BEGIN
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=6 AND NOT coalesce(flag_super_admin,false)) THEN RAISE EXCEPTION 'Marketing registra clientes mediante TikTok Live con evidencia'; END IF;
  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
  PERFORM public.f_get_compensacion_cliente_nuevo_validar(p_documento,p_tipo_documento);
  IF coalesce(length(btrim(p_nombre)),0)<3 OR length(btrim(p_nombre))>200 THEN RAISE EXCEPTION 'Ingresa el nombre completo (3 a 200 caracteres)'; END IF;
  IF coalesce(p_celular,'')<>'' AND p_celular !~ '^[0-9]{9}$' THEN RAISE EXCEPTION 'El celular requiere 9 digitos'; END IF;
  IF p_id_comunidad IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.tb_comunidad co JOIN public.tb_estado e ON e.id=co.id_estado WHERE co.id=p_id_comunidad AND upper(e.nombre)='ACTIVO') THEN RAISE EXCEPTION 'Comunidad no disponible'; END IF;
  -- Mismo orden que 56. Serializa tambien escritores legacy sin advisory lock.
  SET LOCAL lock_timeout='3s';
  LOCK TABLE public.tb_operacion_proceso IN SHARE MODE;
  LOCK TABLE public.tb_cliente IN SHARE ROW EXCLUSIVE MODE;
  PERFORM pg_advisory_xact_lock(hashtextextended('cliente-nuevo:'||p_tipo_documento||':'||p_documento,0));
  IF (public.f_get_compensacion_cliente_nuevo_validar(p_documento,p_tipo_documento)->>'existe')::boolean THEN
    RAISE EXCEPTION 'El cliente ya existe. No corresponde un nuevo registro ni cambiar su creador'; END IF;
  SELECT id INTO activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1;
  IF activo IS NULL THEN RAISE EXCEPTION 'Falta configurar el estado Activo'; END IF;
  INSERT INTO public.tb_cliente(tipo_documento,numero_documento,nombre,celular,id_comunidad,id_estado,id_usuario)
    VALUES(p_tipo_documento,p_documento,btrim(p_nombre),nullif(p_celular,'')::bigint,p_id_comunidad,activo,usuario) RETURNING * INTO nuevo;
  RETURN jsonb_build_object('id',nuevo.id,'fecha_registro',nuevo.fecha_registro,'vence',nuevo.fecha_registro+interval '168 hours','estado','ESPERANDO_OPERACION');
EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'El cliente ya existe. No corresponde un nuevo registro';
END;
$function$
