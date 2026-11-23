-- 145. Incidencias en solo lectura para el perfil Marketing (rol 6).
-- Hallazgo D1: marketing (usuario 91) recibia "Marketing: capturas propias con revision independiente" en las tres RPC de lectura
-- de Incidencias porque f_private_compensacion_contexto('INCIDENCIAS','CONSULTAR') no admite el recurso INCIDENCIAS para el rol 6.
-- Solucion acotada (patron SQL 143): se extiende f_private_compensacion_incidencias_contexto_lectura() con una rama para el rol 6.
-- Marketing exige asignacion vigente DISENO_MARKETING (f_private_compensacion_marketing_perfil) y el menu /compensaciones/incidencias,
-- y recibe alcance PROPIO con solo_responsable=true (solo incidencias donde es el colaborador responsable), sin capacidades de
-- registrar, revisar ni aprobar. La rama del rol 2 (Pagos) y la delegacion para el resto de perfiles quedan identicas a SQL 143.
-- No cambian f_private_compensacion_contexto ni ninguna funcion f_post_/f_put_ (huella md5 identica).
BEGIN;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_incidencias_contexto_lectura()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE v_rol bigint; v_super boolean; v_ctx jsonb; v_col bigint; v_usr bigint;
BEGIN
 SELECT u.id_rol,coalesce(u.flag_super_admin,false),u.id INTO v_rol,v_super,v_usr FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE u.auth_user_id=auth.uid() LIMIT 1;
 IF v_rol IS NULL OR v_rol NOT IN(2,6) OR v_super THEN
  RETURN public.f_private_compensacion_contexto('INCIDENCIAS','CONSULTAR');
 END IF;
 v_ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 v_col:=(v_ctx->>'id_colaborador')::bigint;
 IF v_rol=2 THEN PERFORM public.f_private_compensacion_pagos_perfil(v_col);
 ELSE PERFORM public.f_private_compensacion_marketing_perfil(v_col); END IF;
 IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
   JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
   JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
   WHERE pu.id_usuario=v_usr AND pm.ruta='/compensaciones/incidencias') THEN
  RAISE EXCEPTION 'No tiene acceso a la opción de Sistema: /compensaciones/incidencias'; END IF;
 RETURN v_ctx||jsonb_build_object('recurso','INCIDENCIAS','accion','CONSULTAR','alcance','PROPIO','solo_responsable',true,
  'id_sucursal_alcance',NULL,'puede_consultar',true,'puede_registrar',false,'puede_editar',false,'puede_revisar',false,
  'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_incidencias_contexto_lectura() FROM PUBLIC,anon,authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
