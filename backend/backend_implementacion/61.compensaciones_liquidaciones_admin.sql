-- Separar el resumen personal ATC de la gestión administrativa de Liquidaciones.
-- Instalar solo las funciones afectadas de 01,20,52,59 antes de esta migración.
DO $$
DECLARE actor bigint; active bigint; inactive bigint; salary record; own_menu bigint; entry record;
BEGIN
 SELECT u.id INTO actor FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado
 WHERE u.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO' AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false));
 IF actor IS NULL THEN RAISE EXCEPTION 'Se requiere un administrador activo'; END IF;
 SELECT id INTO active FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1;
 SELECT id INTO inactive FROM public.tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1;
 SELECT * INTO salary FROM public.tb_permiso_menu WHERE ruta='/compensaciones/liquidaciones' ORDER BY id LIMIT 1;
 IF salary.id IS NULL OR active IS NULL OR inactive IS NULL THEN RAISE EXCEPTION 'Falta catalogo de Liquidaciones o estados'; END IF;
 SELECT id INTO own_menu FROM public.tb_permiso_menu WHERE ruta='/compensaciones/mis-bonos-descuentos' ORDER BY id LIMIT 1;
 IF own_menu IS NULL THEN
   own_menu:=(public.f_post_tb_permiso_menu(p_nombre=>'Mis Bonos y Descuentos',p_id_padre=>salary.id_padre,
     p_ruta=>'/compensaciones/mis-bonos-descuentos',p_icono=>salary.icono,p_orden=>salary.orden+1,p_id_estado=>active,p_id_usuario=>actor)->>'id')::bigint;
 END IF;
 IF own_menu IS NULL THEN RAISE EXCEPTION 'No se pudo crear la opcion de resumen personal'; END IF;
 -- Transferir exclusivamente a ATC que ya tenía consulta económica autorizada.
 FOR entry IN SELECT DISTINCT pu.id_usuario FROM public.tb_permiso_usuario pu
   JOIN public.tb_usuario u ON u.id=pu.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
   JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu AND pm.ruta='/compensaciones/liquidaciones'
   WHERE pu.id_estado=active
 LOOP
   IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario WHERE id_usuario=entry.id_usuario AND id_permiso_menu=own_menu AND id_estado=active) THEN
     PERFORM public.f_post_tb_permiso_usuario(entry.id_usuario,own_menu,active,actor);
   END IF;
 END LOOP;
 FOR entry IN SELECT pu.id FROM public.tb_permiso_usuario pu
   JOIN public.tb_usuario u ON u.id=pu.id_usuario AND u.id_rol<>1 AND NOT coalesce(u.flag_super_admin,false)
   JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu AND pm.ruta='/compensaciones/liquidaciones'
   WHERE pu.id_estado=active ORDER BY pu.id FOR UPDATE OF pu
 LOOP
   PERFORM public.f_patch_tb_permiso_usuario(entry.id,p_id_estado=>inactive,p_id_usuario_registra=>actor);
 END LOOP;
END;
$$;
NOTIFY pgrst,'reload schema';
-- Sin ALTER TABLE ni eliminación de datos económicos. Historial por triggers existentes.
