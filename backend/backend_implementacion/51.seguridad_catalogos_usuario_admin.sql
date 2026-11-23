-- Endurece las lecturas de usuarios/permisos y la navegación por identidad.
-- Instalación aditiva; no altera filas ni asignaciones de permisos existentes.

CREATE OR REPLACE FUNCTION public.f_private_sistema_es_admin_actual()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT auth.role() = 'service_role'
    OR EXISTS (
      SELECT 1
      FROM public.tb_usuario u
      JOIN public.tb_estado e ON e.id = u.id_estado
      WHERE u.auth_user_id = auth.uid()
        AND upper(btrim(e.nombre)) = 'ACTIVO'
        AND (u.id_rol = 1 OR coalesce(u.flag_super_admin, false))
    );
$$;
REVOKE ALL ON FUNCTION public.f_private_sistema_es_admin_actual() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.f_private_sistema_es_admin_actual() TO service_role;

CREATE OR REPLACE FUNCTION public.f_get_tb_usuario(
  p_id bigint DEFAULT NULL,
  p_username character varying DEFAULT NULL,
  p_password character varying DEFAULT NULL,
  p_email character varying DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_flag_super_admin boolean DEFAULT NULL,
  p_id_rol bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL
)
RETURNS SETOF jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT jsonb_build_object(
    'id', t.id, 'username', t.username, 'email', t.email, 'nombre', t.nombre,
    'auth_user_id', t.auth_user_id, 'flag_super_admin', t.flag_super_admin,
    'id_rol', t.id_rol, 'rol_nombre', r.nombre, 'id_sucursal', t.id_sucursal,
    'nombre_sucursal', s.nombre, 'id_estado', t.id_estado, 'estado_nombre', e.nombre,
    'fecha_registro', t.fecha_registro
  )
  FROM public.tb_usuario t
  LEFT JOIN public.tb_rol r ON r.id = t.id_rol
  LEFT JOIN public.tb_estado e ON e.id = t.id_estado
  LEFT JOIN public.tb_sucursal s ON s.id = t.id_sucursal
  WHERE (public.f_private_sistema_es_admin_actual()
         OR auth.role() = 'service_role'
         OR t.auth_user_id = auth.uid()
         OR lower(t.email) = lower(coalesce(auth.jwt()->>'email', '')))
    AND (p_id IS NULL OR t.id = p_id)
    AND (p_username IS NULL OR t.username ILIKE '%' || p_username || '%')
    AND (p_password IS NULL OR t.password = p_password)
    AND (p_email IS NULL OR t.email ILIKE '%' || p_email || '%')
    AND (p_nombre IS NULL OR t.nombre ILIKE '%' || p_nombre || '%')
    AND (p_flag_super_admin IS NULL OR t.flag_super_admin = p_flag_super_admin)
    AND (p_id_rol IS NULL OR t.id_rol = p_id_rol)
    AND (p_id_estado IS NULL OR t.id_estado = p_id_estado)
    AND (p_fecha_registro_desde IS NULL OR t.fecha_registro >= p_fecha_registro_desde)
    AND (p_fecha_registro_hasta IS NULL OR t.fecha_registro <= p_fecha_registro_hasta)
    AND (p_id_sucursal IS NULL OR t.id_sucursal = p_id_sucursal)
  ORDER BY t.id;
$$;
REVOKE ALL ON FUNCTION public.f_get_tb_usuario(bigint,character varying,character varying,character varying,character varying,boolean,bigint,bigint,timestamp with time zone,timestamp with time zone,bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_usuario(bigint,character varying,character varying,character varying,character varying,boolean,bigint,bigint,timestamp with time zone,timestamp with time zone,bigint) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.f_get_tb_usuario_his(
  p_id bigint DEFAULT NULL,
  p_username character varying DEFAULT NULL,
  p_password character varying DEFAULT NULL,
  p_email character varying DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_flag_super_admin boolean DEFAULT NULL,
  p_id_rol bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL
)
RETURNS SETOF jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  IF NOT public.f_private_sistema_es_admin_actual() THEN
    RAISE EXCEPTION 'Solo administración puede consultar el historial de usuarios';
  END IF;
  RETURN QUERY
  SELECT to_jsonb(t) - 'password'
  FROM public.tb_usuario_his t
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_username IS NULL OR t.username ILIKE '%' || p_username || '%')
    AND (p_password IS NULL OR t.password = p_password)
    AND (p_email IS NULL OR t.email ILIKE '%' || p_email || '%')
    AND (p_nombre IS NULL OR t.nombre ILIKE '%' || p_nombre || '%')
    AND (p_flag_super_admin IS NULL OR t.flag_super_admin = p_flag_super_admin)
    AND (p_id_rol IS NULL OR t.id_rol = p_id_rol)
    AND (p_id_estado IS NULL OR t.id_estado = p_id_estado)
    AND (p_fecha_registro_desde IS NULL OR t.fecha_registro >= p_fecha_registro_desde)
    AND (p_fecha_registro_hasta IS NULL OR t.fecha_registro <= p_fecha_registro_hasta)
    AND (p_id_sucursal IS NULL OR t.id_sucursal = p_id_sucursal)
  ORDER BY t.fecha_registro, t.id;
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_tb_usuario_his(bigint,character varying,character varying,character varying,character varying,boolean,bigint,bigint,timestamp with time zone,timestamp with time zone,bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_usuario_his(bigint,character varying,character varying,character varying,character varying,boolean,bigint,bigint,timestamp with time zone,timestamp with time zone,bigint) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.f_get_tb_permiso_usuario(
  p_id bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_id_permiso_menu bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario_registra bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL
)
RETURNS SETOF jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  IF NOT public.f_private_sistema_es_admin_actual() THEN
    RAISE EXCEPTION 'Solo administración puede consultar permisos de usuarios';
  END IF;
  RETURN QUERY
  SELECT jsonb_build_object(
    'id', t.id, 'id_usuario', t.id_usuario, 'usuario_nombre', u.nombre,
    'id_permiso_menu', t.id_permiso_menu, 'menu_nombre', pm.nombre,
    'menu_ruta', pm.ruta, 'id_estado', t.id_estado, 'estado_nombre', e.nombre,
    'id_usuario_registra', t.id_usuario_registra, 'usuario_registra_nombre', ur.nombre,
    'fecha_registro', t.fecha_registro
  )
  FROM public.tb_permiso_usuario t
  LEFT JOIN public.tb_usuario u ON u.id = t.id_usuario
  LEFT JOIN public.tb_permiso_menu pm ON pm.id = t.id_permiso_menu
  LEFT JOIN public.tb_estado e ON e.id = t.id_estado
  LEFT JOIN public.tb_usuario ur ON ur.id = t.id_usuario_registra
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_id_usuario IS NULL OR t.id_usuario = p_id_usuario)
    AND (p_id_permiso_menu IS NULL OR t.id_permiso_menu = p_id_permiso_menu)
    AND (p_id_estado IS NULL OR t.id_estado = p_id_estado)
    AND (p_id_usuario_registra IS NULL OR t.id_usuario_registra = p_id_usuario_registra)
    AND (p_fecha_registro_desde IS NULL OR t.fecha_registro >= p_fecha_registro_desde)
    AND (p_fecha_registro_hasta IS NULL OR t.fecha_registro <= p_fecha_registro_hasta)
  ORDER BY t.id_usuario, t.id_permiso_menu, t.id;
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_tb_permiso_usuario(bigint,bigint,bigint,bigint,bigint,timestamp with time zone,timestamp with time zone) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_permiso_usuario(bigint,bigint,bigint,bigint,bigint,timestamp with time zone,timestamp with time zone) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.f_get_tb_permiso_usuario_his(
  p_id bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_id_permiso_menu bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario_registra bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL
)
RETURNS SETOF jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  IF NOT public.f_private_sistema_es_admin_actual() THEN
    RAISE EXCEPTION 'Solo administración puede consultar el historial de permisos';
  END IF;
  RETURN QUERY
  SELECT to_jsonb(t)
  FROM public.tb_permiso_usuario_his t
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_id_usuario IS NULL OR t.id_usuario = p_id_usuario)
    AND (p_id_permiso_menu IS NULL OR t.id_permiso_menu = p_id_permiso_menu)
    AND (p_id_estado IS NULL OR t.id_estado = p_id_estado)
    AND (p_id_usuario_registra IS NULL OR t.id_usuario_registra = p_id_usuario_registra)
    AND (p_fecha_registro_desde IS NULL OR t.fecha_registro >= p_fecha_registro_desde)
    AND (p_fecha_registro_hasta IS NULL OR t.fecha_registro <= p_fecha_registro_hasta)
  ORDER BY t.fecha_registro, t.id;
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_tb_permiso_usuario_his(bigint,bigint,bigint,bigint,bigint,timestamp with time zone,timestamp with time zone) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_permiso_usuario_his(bigint,bigint,bigint,bigint,bigint,timestamp with time zone,timestamp with time zone) TO authenticated, service_role;

-- La navegación solo puede consultarse para la identidad de la sesión; no
-- convierte un ID recibido por RPC en una vía de suplantación de menú.
CREATE OR REPLACE FUNCTION public.f_get_tb_navegacion_x_usuario(p_id_usuario bigint)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_es_super_admin boolean := false;
  v_es_jefe_tienda boolean := false;
  v_usuario jsonb := '{}'::jsonb;
  v_nombres text[];
  v_rutas text[];
  v_menus jsonb := '[]'::jsonb;
BEGIN
  IF p_id_usuario IS NULL OR (
    coalesce(auth.role(), '') <> 'service_role'
    AND NOT EXISTS (
      SELECT 1 FROM public.tb_usuario actor
      JOIN public.tb_estado estado ON estado.id=actor.id_estado AND upper(btrim(estado.nombre))='ACTIVO'
      WHERE actor.id=p_id_usuario
        AND (actor.auth_user_id=auth.uid() OR lower(actor.email)=lower(coalesce(auth.jwt()->>'email','')))
    )
  ) THEN
    RAISE EXCEPTION 'Solo puedes consultar la navegación de tu propia sesión';
  END IF;

  SELECT jsonb_build_object('id',u.id,'nombre',u.nombre,'email',u.email,'flag_super_admin',u.flag_super_admin),
    coalesce(u.flag_super_admin,false),(u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false))
  INTO v_usuario,v_es_super_admin,v_es_jefe_tienda
  FROM public.tb_usuario u WHERE u.id=p_id_usuario;
  IF v_usuario='{}'::jsonb THEN RETURN jsonb_build_object('usuario',NULL,'menus','[]'::jsonb,'rutas_permitidas','[]'::jsonb,'nombres_permitidos','[]'::jsonb); END IF;

  IF v_es_super_admin THEN
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden,pm.id),NULL),array_remove(array_agg(pm.ruta ORDER BY pm.orden,pm.id),NULL)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO');
  ELSE
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden,pm.id),NULL),array_remove(array_agg(pm.ruta ORDER BY pm.orden,pm.id),NULL)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    LEFT JOIN public.tb_permiso_usuario pu ON pu.id_permiso_menu=pm.id AND pu.id_usuario=p_id_usuario
      AND pu.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
      AND (pu.id IS NOT NULL OR (v_es_jefe_tienda AND pm.ruta='/sistema/permiso-usuario'));
  END IF;

  WITH permitidos AS (
    SELECT DISTINCT pm.* FROM public.tb_permiso_menu pm
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
      AND (v_es_super_admin OR pm.nombre=ANY(coalesce(v_nombres,ARRAY[]::text[])) OR pm.id IN (
        SELECT child.id_padre FROM public.tb_permiso_menu child
        WHERE child.nombre=ANY(coalesce(v_nombres,ARRAY[]::text[])) AND child.id_padre IS NOT NULL))
  ), raices AS (SELECT p.* FROM permitidos p WHERE p.id_padre IS NULL)
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',r.id,'nombre',r.nombre,'ruta',r.ruta,'icono',r.icono,'orden',r.orden,
    'children',coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre,'ruta',c.ruta,'icono',c.icono,'orden',c.orden)
      ORDER BY c.orden,c.id) FROM permitidos c WHERE c.id_padre=r.id),'[]'::jsonb)) ORDER BY r.orden,r.id),'[]'::jsonb)
  INTO v_menus FROM raices r;
  RETURN jsonb_build_object('usuario',v_usuario,'menus',coalesce(v_menus,'[]'::jsonb),
    'rutas_permitidas',to_jsonb(coalesce(v_rutas,ARRAY[]::text[])),
    'nombres_permitidos',to_jsonb(coalesce(v_nombres,ARRAY[]::text[])));
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_tb_navegacion_x_usuario(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_navegacion_x_usuario(bigint) TO authenticated, service_role;

-- Revoca toda sobrecarga heredada de edición directa; las Edge Functions
-- administrativas siguen usando service_role y validan actor/permisos.
DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT p.oid::regprocedure AS firma
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname IN ('f_patch_tb_usuario','f_patch_tb_usuario_auth')
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated',r.firma);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO service_role',r.firma);
  END LOOP;
END $$;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN (
  'f_private_sistema_es_admin_actual',
  'f_get_tb_usuario',
  'f_get_tb_usuario_his',
  'f_get_tb_permiso_usuario',
  'f_get_tb_permiso_usuario_his',
  'f_get_tb_navegacion_x_usuario',
  'f_patch_tb_usuario',
  'f_patch_tb_usuario_auth'
)
ORDER BY n.nspname, p.proname;
