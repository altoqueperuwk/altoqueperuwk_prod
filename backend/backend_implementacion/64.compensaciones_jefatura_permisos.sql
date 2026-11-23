-- Aplicar despues de 63 y funciones actualizadas de 20/27/29/35/44/55/59/62.
-- Solo ajusta permisos de jefes que YA tenian acceso a Compensaciones. Sin cambios economicos ni de tablas.
DO $$
DECLARE admin bigint; activo bigint; inactivo bigint; padre bigint; nuevo bigint; jefe record; permiso record; resultado jsonb;
BEGIN
 SELECT id INTO admin FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND (id_rol=1 OR coalesce(flag_super_admin,false));
 IF admin IS NULL THEN RAISE EXCEPTION 'La migracion requiere administracion'; END IF;
 SELECT id INTO activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1;
 SELECT id INTO inactivo FROM public.tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1;
 SELECT id_padre INTO padre FROM public.tb_permiso_menu WHERE ruta='/compensaciones/resumen' ORDER BY id LIMIT 1;
 IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_menu WHERE ruta='/compensaciones/auditoria-activa') THEN
   resultado:=public.f_post_tb_permiso_menu('Auditoria Activa',padre,'/compensaciones/auditoria-activa','shield',65,activo,admin);
 END IF;
 FOR jefe IN SELECT DISTINCT u.id FROM public.tb_usuario u JOIN public.tb_permiso_usuario pu ON pu.id_usuario=u.id
   JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
   WHERE u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false) AND pm.ruta LIKE '/compensaciones/%'
 LOOP
   FOR permiso IN SELECT pm.id FROM public.tb_permiso_menu pm WHERE pm.ruta IN('/compensaciones/resumen','/compensaciones/atenciones','/compensaciones/auditoria-activa','/compensaciones/mis-bonos-descuentos') LOOP
     IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario WHERE id_usuario=jefe.id AND id_permiso_menu=permiso.id AND id_estado=activo) THEN
       SELECT id INTO nuevo FROM public.tb_permiso_usuario WHERE id_usuario=jefe.id AND id_permiso_menu=permiso.id ORDER BY id LIMIT 1;
       IF nuevo IS NULL THEN PERFORM public.f_post_tb_permiso_usuario(jefe.id,permiso.id,activo,admin);
       ELSE PERFORM public.f_patch_tb_permiso_usuario(nuevo,jefe.id,permiso.id,activo,admin); END IF;
     END IF;
   END LOOP;
   FOR permiso IN SELECT pu.id,pu.id_permiso_menu FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
     WHERE pu.id_usuario=jefe.id AND pu.id_estado=activo AND pm.ruta LIKE '/compensaciones/%'
       AND NOT public.f_private_compensacion_jefatura_ruta_permitida(pm.ruta)
   LOOP PERFORM public.f_patch_tb_permiso_usuario(permiso.id,jefe.id,permiso.id_permiso_menu,inactivo,admin); END LOOP;
 END LOOP;
END;
$$;
NOTIFY pgrst,'reload schema';
