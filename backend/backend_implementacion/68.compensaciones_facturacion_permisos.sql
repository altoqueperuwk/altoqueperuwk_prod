-- Permisos de Facturacion. Solo usuarios que ya tenian Compensaciones.
-- No modifica asignaciones, importes ni permisos operativos de bancos.
DO $$
DECLARE admin bigint; activo bigint; inactivo bigint; padre bigint; actor record; permiso record; existente bigint; resultado jsonb;
BEGIN
 SELECT id INTO admin FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND (id_rol=1 OR coalesce(flag_super_admin,false));
 IF admin IS NULL THEN RAISE EXCEPTION 'La migracion requiere administracion'; END IF;
 SELECT id INTO activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1;
 SELECT id INTO inactivo FROM public.tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1;
 IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_menu WHERE ruta='/compensaciones/auditoria-activa') THEN
   SELECT id_padre INTO padre FROM public.tb_permiso_menu WHERE ruta='/compensaciones/resumen' ORDER BY id LIMIT 1;
   resultado:=public.f_post_tb_permiso_menu('Auditoria de Operaciones',padre,'/compensaciones/auditoria-activa','shield',65,activo,admin);
 END IF;
 FOR actor IN SELECT DISTINCT u.id,u.id_rol,coalesce(u.flag_super_admin,false) AS es_super FROM public.tb_usuario u JOIN public.tb_permiso_usuario pu ON pu.id_usuario=u.id
   JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
   WHERE (u.id_rol=5 OR u.id_rol=1 OR coalesce(u.flag_super_admin,false)) AND pm.ruta LIKE '/compensaciones/%'
 LOOP
   FOR permiso IN SELECT pm.id FROM public.tb_permiso_menu pm WHERE pm.ruta LIKE '/compensaciones/%' AND
     ((actor.id_rol=5 AND NOT actor.es_super AND public.f_private_compensacion_facturacion_ruta_permitida(pm.ruta))
       OR ((actor.id_rol<>5 OR actor.es_super) AND pm.ruta='/compensaciones/auditoria-activa'))
   LOOP
     IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario WHERE id_usuario=actor.id AND id_permiso_menu=permiso.id AND id_estado=activo) THEN
       SELECT id INTO existente FROM public.tb_permiso_usuario WHERE id_usuario=actor.id AND id_permiso_menu=permiso.id ORDER BY id LIMIT 1;
       IF existente IS NULL THEN PERFORM public.f_post_tb_permiso_usuario(actor.id,permiso.id,activo,admin);
       ELSE PERFORM public.f_patch_tb_permiso_usuario(existente,actor.id,permiso.id,activo,admin); END IF;
     END IF;
   END LOOP;
   IF actor.id_rol=5 AND NOT actor.es_super THEN
     FOR permiso IN SELECT pu.id,pu.id_permiso_menu FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
       WHERE pu.id_usuario=actor.id AND pu.id_estado=activo AND pm.ruta LIKE '/compensaciones/%'
         AND NOT public.f_private_compensacion_facturacion_ruta_permitida(pm.ruta)
     LOOP PERFORM public.f_patch_tb_permiso_usuario(permiso.id,actor.id,permiso.id_permiso_menu,inactivo,admin); END LOOP;
   END IF;
 END LOOP;
END;
$$;
NOTIFY pgrst,'reload schema';
