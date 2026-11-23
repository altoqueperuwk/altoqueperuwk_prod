CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_perfil(p_col bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE r jsonb; n integer;
BEGIN
 SELECT count(*),jsonb_agg(jsonb_build_object('codigo',ca.codigo,'nombre',ca.nombre,'fecha_inicio',a.fecha_inicio,'fecha_fin',a.fecha_fin))->0 INTO n,r
 FROM public.tb_usuario u JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
 JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
 JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
 JOIN public.tb_estado ect ON ect.id=ca.id_estado AND upper(btrim(ect.nombre))='ACTIVO'
 WHERE u.auth_user_id=auth.uid() AND u.id_rol=2 AND NOT coalesce(u.flag_super_admin,false) AND c.id=p_col
 AND ca.codigo IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS')
 AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN c.fecha_ingreso AND coalesce(c.fecha_cese,'infinity'::date)
 AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date);
 IF n<>1 THEN RAISE EXCEPTION 'Pagos requiere una asignacion laboral activa, unica y vigente del area'; END IF;
 RETURN r;
END; $function$
