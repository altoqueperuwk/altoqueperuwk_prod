-- ATC: retirar unicamente asignaciones ajenas al perfil, sin conceder rutas nuevas.
-- Ejecutar despues de las funciones ATC de 01 y 20, dentro de una transaccion.
-- Requiere contexto auth.uid() de un administrador activo autorizado para el despliegue.
-- Conservar respaldo de permisos/historial y de las funciones antes de aplicar.
DO $$
DECLARE
  actor bigint;
  inactive bigint;
  permission record;
BEGIN
  SELECT u.id INTO actor FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id=u.id_estado AND upper(e.nombre)='ACTIVO'
    WHERE u.auth_user_id=auth.uid() AND (u.id_rol=1 OR COALESCE(u.flag_super_admin,false));
  IF actor IS NULL THEN RAISE EXCEPTION 'La migracion ATC requiere una sesion administrativa activa'; END IF;
  SELECT id INTO inactive FROM public.tb_estado WHERE upper(nombre)='INACTIVO' ORDER BY id LIMIT 1;
  IF inactive IS NULL THEN RAISE EXCEPTION 'No existe estado INACTIVO para conservar las asignaciones'; END IF;
  FOR permission IN
    SELECT pu.id FROM public.tb_permiso_usuario pu
    JOIN public.tb_usuario u ON u.id=pu.id_usuario AND u.id_rol=4 AND NOT COALESCE(u.flag_super_admin,false)
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado e ON e.id=pu.id_estado AND upper(e.nombre)='ACTIVO'
    WHERE pm.ruta LIKE '/compensaciones/%'
      AND NOT public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text)
    ORDER BY pu.id FOR UPDATE OF pu
  LOOP
    PERFORM public.f_patch_tb_permiso_usuario(permission.id,p_id_estado=>inactive,p_id_usuario_registra=>actor);
  END LOOP;
END;
$$;

-- No modifica tablas ni definiciones de funciones. Historial mediante el trigger existente.
