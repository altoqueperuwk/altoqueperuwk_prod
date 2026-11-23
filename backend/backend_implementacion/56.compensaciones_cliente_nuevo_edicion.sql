-- Edicion propia, sin operacion asociada y dentro de 168 horas. Requiere 55.
CREATE OR REPLACE FUNCTION public.f_patch_compensacion_cliente_nuevo(p_id bigint,p_documento text,p_nombre text,p_tipo_documento bigint DEFAULT 1,p_celular text DEFAULT NULL,p_id_comunidad bigint DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE usuario bigint; cliente public.tb_cliente%ROWTYPE;
BEGIN
  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
  -- Operaciones no tiene FK que serialice el alta con cambios de documento.
  -- Tomar el bloqueo antes del cliente evita inversion con el flujo bancario.
  SET LOCAL lock_timeout='3s';
  LOCK TABLE public.tb_operacion_proceso IN SHARE MODE;
  LOCK TABLE public.tb_cliente IN SHARE ROW EXCLUSIVE MODE;
  SELECT * INTO cliente FROM public.tb_cliente WHERE id=p_id FOR UPDATE;
  IF cliente.id IS NULL OR cliente.id_usuario IS DISTINCT FROM usuario THEN RAISE EXCEPTION 'Solo puedes editar tus propios clientes'; END IF;
  IF clock_timestamp()>cliente.fecha_registro+interval '168 hours' THEN RAISE EXCEPTION 'El plazo de siete dias para editar ha vencido'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id_cliente=p_id OR regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g') IN(cliente.numero_documento,p_documento)) THEN
    RAISE EXCEPTION 'El cliente ya tiene una operacion vinculada y no puede editarse'; END IF;
  IF coalesce(length(btrim(p_nombre)),0)<3 OR length(btrim(p_nombre))>200 THEN RAISE EXCEPTION 'Ingresa el nombre completo (3 a 200 caracteres)'; END IF;
  IF coalesce(p_celular,'')<>'' AND p_celular !~ '^[0-9]{9}$' THEN RAISE EXCEPTION 'El celular requiere 9 digitos'; END IF;
  IF p_id_comunidad IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.tb_comunidad co JOIN public.tb_estado e ON e.id=co.id_estado WHERE co.id=p_id_comunidad AND upper(e.nombre)='ACTIVO') THEN RAISE EXCEPTION 'Comunidad no disponible'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended('cliente-nuevo:'||p_tipo_documento||':'||p_documento,0));
  -- Revalidar DESPUES del bloqueo: una alta/edicion puede haber ganado la carrera.
  IF (public.f_get_compensacion_cliente_nuevo_validar(p_documento,p_tipo_documento,p_id)->>'existe')::boolean THEN RAISE EXCEPTION 'El documento ya pertenece a otro cliente'; END IF;
  IF clock_timestamp()>cliente.fecha_registro+interval '168 hours' THEN RAISE EXCEPTION 'El plazo de siete dias para editar ha vencido'; END IF;
  UPDATE public.tb_cliente SET tipo_documento=p_tipo_documento,numero_documento=p_documento,nombre=btrim(p_nombre),celular=nullif(p_celular,'')::bigint,id_comunidad=p_id_comunidad WHERE id=p_id;
  RETURN jsonb_build_object('id',p_id,'fecha_registro',cliente.fecha_registro);
EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'El documento ya pertenece a otro cliente';
  WHEN lock_not_available THEN RAISE EXCEPTION 'Hay operaciones en curso. Intenta editar nuevamente';
END;
$$;
REVOKE ALL ON FUNCTION public.f_patch_compensacion_cliente_nuevo(bigint,text,text,bigint,text,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_patch_compensacion_cliente_nuevo(bigint,text,text,bigint,text,bigint) TO authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_patch_compensacion_cliente_nuevo') ORDER BY n.nspname,p.proname;
