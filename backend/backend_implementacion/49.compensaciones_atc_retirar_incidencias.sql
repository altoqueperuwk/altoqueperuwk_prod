-- ATC: Incidencias deja de ser una pantalla del asesor por decisión funcional.
-- Aplicar primero la función f_private_compensacion_atc_ruta_permitida de 01
-- actualizada (sin /compensaciones/incidencias). No ejecutar 01 completo para
-- este despliegue. La función de contexto existente en 20 aplica esa política.
-- Requiere sesión administrativa activa. Respaldar función y permisos antes.
-- No borra eventos, penalidades ni descuentos; conserva IDs e historial.
DO $$
DECLARE
  actor bigint;
  inactive bigint;
  permission record;
BEGIN
  SELECT u.id INTO actor FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  WHERE u.auth_user_id=auth.uid() AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false));
  IF actor IS NULL THEN RAISE EXCEPTION 'Retirar Incidencias de ATC requiere una sesion administrativa activa'; END IF;
  IF public.f_private_compensacion_atc_ruta_permitida('/compensaciones/incidencias') THEN
    RAISE EXCEPTION 'Actualizar primero la politica ATC del archivo 01';
  END IF;
  SELECT id INTO inactive FROM public.tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1;
  IF inactive IS NULL THEN RAISE EXCEPTION 'No existe estado INACTIVO'; END IF;
  FOR permission IN
    SELECT pu.id FROM public.tb_permiso_usuario pu
    JOIN public.tb_usuario u ON u.id=pu.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu AND pm.ruta='/compensaciones/incidencias'
    JOIN public.tb_estado e ON e.id=pu.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    ORDER BY pu.id FOR UPDATE OF pu
  LOOP
    PERFORM public.f_patch_tb_permiso_usuario(permission.id,p_id_estado=>inactive,p_id_usuario_registra=>actor);
  END LOOP;
END;
$$;

-- Sin ALTER TABLE, DROP COLUMN ni cambios de funciones en este archivo.
-- El trigger existente conserva la auditoría de permisos desactivados.
