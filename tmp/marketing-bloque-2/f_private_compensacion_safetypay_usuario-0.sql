CREATE OR REPLACE FUNCTION public.f_private_compensacion_safetypay_usuario()
 RETURNS bigint
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE usuario bigint;
BEGIN
  SELECT u.id INTO usuario FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE u.auth_user_id=auth.uid() AND u.id_rol IN(3,4) AND (u.id_rol=4 OR EXISTS(
      SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
      JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE c.id_usuario=u.id AND a.id_sucursal=u.id_sucursal AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date))) AND EXISTS(
      SELECT 1 FROM public.tb_permiso_usuario pu
      JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=u.id AND pm.ruta='/compensaciones/otros-bonos/meta_sede_safetypay');
  IF usuario IS NULL THEN RAISE EXCEPTION 'Sin acceso ATC a Meta SafetyPay'; END IF;
  RETURN usuario;
END;
$function$
