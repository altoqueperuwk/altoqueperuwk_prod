-- ATC: retiro de pantallas de evaluación y bandeja general.
-- Instalar SOLO la política ATC de 01 y el contexto actualizado de 20 antes.
-- No ejecutar 01/20 completos sobre una base existente.
-- Conserva registros, importes y permisos administrativos. Requiere actor administrador.
DO $$
DECLARE actor bigint; inactive bigint; permission record;
BEGIN
 SELECT u.id INTO actor FROM public.tb_usuario u
 JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
 WHERE u.auth_user_id=auth.uid() AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false));
 IF actor IS NULL THEN RAISE EXCEPTION 'El ajuste de alcance ATC requiere un administrador activo'; END IF;
 IF public.f_private_compensacion_atc_ruta_permitida('/compensaciones/evidencias')
   OR public.f_private_compensacion_atc_ruta_permitida('/compensaciones/otros-bonos/colaborador_mes_atenciones')
 THEN RAISE EXCEPTION 'Actualizar primero la politica ATC de 01'; END IF;
 SELECT id INTO inactive FROM public.tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1;
 IF inactive IS NULL THEN RAISE EXCEPTION 'No existe estado INACTIVO'; END IF;
 FOR permission IN
   SELECT pu.id FROM public.tb_permiso_usuario pu
   JOIN public.tb_usuario u ON u.id=pu.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
   JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
   JOIN public.tb_estado e ON e.id=pu.id_estado AND upper(btrim(e.nombre))='ACTIVO'
   WHERE pm.ruta IN('/compensaciones/evidencias','/compensaciones/otros-bonos/colaborador_mes_atenciones')
   ORDER BY pu.id FOR UPDATE OF pu
 LOOP
   PERFORM public.f_patch_tb_permiso_usuario(permission.id,p_id_estado=>inactive,p_id_usuario_registra=>actor);
 END LOOP;
END;
$$;
NOTIFY pgrst,'reload schema';
-- Sin cambios de tablas ni funciones; el trigger existente registra el historial.
