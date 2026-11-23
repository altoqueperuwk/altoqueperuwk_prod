CREATE OR REPLACE FUNCTION public.f_private_compensacion_calificacion_propia()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT jsonb_build_object('id_colaborador',c.id,'id_usuario',u.id,'asesor',c.nombre_completo,'sede',s.nombre)
  FROM public.tb_usuario u
  JOIN public.tb_estado ue ON ue.id=u.id_estado AND upper(btrim(ue.nombre))='ACTIVO'
  JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
  JOIN public.tb_estado ce ON ce.id=c.id_estado AND upper(btrim(ce.nombre))='ACTIVO'
  JOIN LATERAL (SELECT a.id_cargo,a.id_sucursal FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ae ON ae.id=a.id_estado AND upper(btrim(ae.nombre))='ACTIVO'
    WHERE a.id_colaborador=c.id AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1) a ON true
  JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo IN('ATENCION_CLIENTE','JEFE_TIENDA','JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS')
  JOIN public.tb_estado cae ON cae.id=ca.id_estado AND upper(btrim(cae.nombre))='ACTIVO'
  JOIN public.tb_sucursal s ON s.id=a.id_sucursal
  WHERE (u.id_rol<>2 OR public.f_private_compensacion_pagos_perfil(c.id) IS NOT NULL) AND u.auth_user_id=auth.uid() AND c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
    -- Solo ATC: Mi Enlace y QR depende de Calificaciones, no del permiso legacy.
    AND (u.id_rol NOT IN(2,4) OR coalesce(u.flag_super_admin,false) OR EXISTS (
      SELECT 1 FROM public.tb_permiso_usuario pu
      JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu AND pm.ruta='/compensaciones/calificaciones'
      JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=u.id))
    AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date);
$function$
