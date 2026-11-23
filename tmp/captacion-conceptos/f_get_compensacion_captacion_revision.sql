CREATE OR REPLACE FUNCTION public.f_get_compensacion_captacion_revision(p_cliente bigint, p_colaborador bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE j jsonb; u public.tb_usuario%ROWTYPE; ruta text;
BEGIN
 SELECT u1.* INTO u FROM public.tb_usuario u1 JOIN public.tb_estado s ON s.id=u1.id_estado AND upper(btrim(s.nombre))='ACTIVO' WHERE u1.auth_user_id=auth.uid();
 IF u.id IS NULL OR NOT(coalesce(u.flag_super_admin,false) OR u.id_rol=1) THEN RAISE EXCEPTION 'Revision exclusiva de Administracion'; END IF;
 j:=public.f_private_compensacion_captacion_fuente(p_cliente,p_colaborador);
 IF j IS NULL THEN RAISE EXCEPTION 'La captacion no existe o cambio de responsable'; END IF;
 ruta:=CASE WHEN j->>'canal'='TIKTOK_LIVE' THEN '/compensaciones/otros-bonos/tiktok_live' ELSE '/compensaciones/atenciones' END;
 IF NOT coalesce(u.flag_super_admin,false) AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements_text(public.f_get_tb_navegacion_x_usuario(u.id)->'rutas_permitidas') x WHERE x=ruta) THEN RAISE EXCEPTION 'No tiene permiso para esta opcion'; END IF;
 RETURN j||public.f_private_compensacion_captacion_revision(j)||jsonb_build_object('historial',
  (SELECT coalesce(jsonb_agg(jsonb_build_object('decision',r.decision,'motivo',r.motivo,'fecha',r.fecha_revision,'usuario',autor.nombre) ORDER BY r.id DESC),'[]') FROM public.tb_compensacion_captacion_revision r JOIN public.tb_usuario autor ON autor.id=r.id_usuario_revisa WHERE r.id_cliente=p_cliente AND r.id_colaborador=p_colaborador),
  'notas',(SELECT coalesce(jsonb_agg(jsonb_build_object('nota',n.nota,'fecha',n.fecha_registro,'usuario',autor.nombre) ORDER BY n.id DESC),'[]') FROM public.tb_compensacion_captacion_nota n JOIN public.tb_usuario autor ON autor.id=n.id_usuario WHERE n.id_cliente=p_cliente AND n.id_colaborador=p_colaborador));
END; $function$
