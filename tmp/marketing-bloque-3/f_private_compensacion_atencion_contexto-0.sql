CREATE OR REPLACE FUNCTION public.f_private_compensacion_atencion_contexto()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE u public.tb_usuario%ROWTYPE; admin boolean;
BEGIN
  SELECT x.* INTO u FROM public.tb_usuario x JOIN public.tb_estado e ON e.id=x.id_estado
    WHERE x.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO';
  IF u.id IS NULL THEN RAISE EXCEPTION 'Sesion operativa requerida'; END IF;
  admin:=coalesce(u.flag_super_admin,false) OR coalesce(u.id_rol=1,false);
  IF NOT admin AND (u.id_rol NOT IN(2,3,4) OR NOT EXISTS (
    SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado ep ON ep.id=pu.id_estado JOIN public.tb_estado em ON em.id=pm.id_estado
    WHERE pu.id_usuario=u.id AND pm.ruta='/compensaciones/atenciones'
      AND upper(btrim(ep.nombre))='ACTIVO' AND upper(btrim(em.nombre))='ACTIVO'
  )) THEN RAISE EXCEPTION 'Sin acceso a Atenciones en Sistema'; END IF;
  IF NOT admin AND u.id_rol=3 AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
    JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE c.id_usuario=u.id AND a.id_sucursal=u.id_sucursal AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)) THEN
    RAISE EXCEPTION 'Jefatura requiere una asignacion laboral vigente en su sede'; END IF;
  IF NOT admin AND u.id_rol=2 THEN
    PERFORM public.f_private_compensacion_pagos_perfil((SELECT id FROM public.tb_compensacion_colaborador WHERE id_usuario=u.id));
  END IF;
  RETURN jsonb_build_object('id_usuario',u.id,'es_admin',admin,'puede_registrar',NOT admin AND u.id_rol IN(2,3,4));
END;
$function$
