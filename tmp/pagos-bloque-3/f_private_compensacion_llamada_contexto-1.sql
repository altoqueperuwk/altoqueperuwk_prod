CREATE OR REPLACE FUNCTION public.f_private_compensacion_llamada_contexto(p_accion text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_actor public.tb_usuario%ROWTYPE; v_colaborador bigint; v_admin boolean; v_jefe boolean; v_base jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Se requiere una sesión autenticada'; END IF;
  SELECT u.* INTO v_actor FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado
    WHERE u.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO';
  IF v_actor.id IS NULL THEN RAISE EXCEPTION 'El usuario no tiene un perfil operativo activo'; END IF;
  -- Catálogo vigente: 1 Administrador, 3 Jefe de Tienda, 4 Atención al Cliente.
  v_admin:=coalesce(v_actor.flag_super_admin,false) OR coalesce(v_actor.id_rol=1,false); v_jefe:=coalesce(v_actor.id_rol=3,false);
  IF NOT v_admin AND NOT v_jefe AND coalesce(v_actor.id_rol,0)<>4 THEN RAISE EXCEPTION 'Su rol no tiene acceso a Llamadas'; END IF;
  IF p_accion IS NULL OR p_accion NOT IN('CONSULTAR','REGISTRAR','APROBAR','REVISAR')
    OR (p_accion IN('APROBAR','REVISAR') AND NOT (v_admin OR v_jefe)) THEN
    RAISE EXCEPTION 'No tiene permiso para % en Llamadas',p_accion;
  END IF;
  IF NOT v_admin AND v_actor.id_sucursal IS NULL THEN RAISE EXCEPTION 'El usuario debe tener una sede asignada'; END IF;
  v_base:=public.f_private_compensacion_contexto('LLAMADAS',p_accion::varchar);
  SELECT c.id INTO v_colaborador FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE c.id_usuario=v_actor.id ORDER BY c.id LIMIT 1;
  RETURN jsonb_build_object('id_usuario',v_actor.id,'id_sucursal_usuario',v_actor.id_sucursal,
    'id_colaborador',v_colaborador,'es_super_admin',v_admin,'recurso','LLAMADAS','accion',p_accion,
    'alcance',CASE WHEN v_admin THEN 'GLOBAL' WHEN v_jefe THEN 'SEDE' ELSE 'PROPIO' END,
    'id_sucursal_alcance',CASE WHEN NOT v_admin THEN v_actor.id_sucursal END,
    'puede_registrar',true,'puede_aprobar',v_admin OR v_jefe,'puede_revisar',v_admin OR v_jefe,
    'puede_elegir_colaborador',v_admin OR v_jefe);
END;
$function$
