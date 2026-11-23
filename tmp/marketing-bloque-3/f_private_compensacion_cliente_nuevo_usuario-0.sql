CREATE OR REPLACE FUNCTION public.f_private_compensacion_cliente_nuevo_usuario()
 RETURNS bigint
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb;
BEGIN
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=6 AND NOT coalesce(flag_super_admin,false)) THEN
    ctx:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','REGISTRAR');
    RETURN (ctx->>'id_usuario')::bigint;
  END IF;
  ctx:=public.f_private_compensacion_atencion_contexto();
  -- 44 valida sesion y permiso de Atenciones; aqui se limita el perfil de
  -- captura y se exige colaborador activo tambien para los consumidores 56/58.
  IF NOT coalesce((ctx->>'puede_registrar')::boolean,false) OR coalesce((ctx->>'es_admin')::boolean,false)
    OR NOT EXISTS (
      SELECT 1 FROM public.tb_usuario u
      JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
      JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
      WHERE u.id=(ctx->>'id_usuario')::bigint AND u.auth_user_id=auth.uid()
        AND NOT coalesce(u.flag_super_admin,false)
        AND (u.id_rol IN(2,4) OR (u.id_rol=3 AND EXISTS (
          SELECT 1 FROM public.tb_compensacion_asignacion a
          JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
          JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
          JOIN public.tb_estado ect ON ect.id=ca.id_estado AND upper(btrim(ect.nombre))='ACTIVO'
          WHERE a.id_colaborador=c.id
            AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
        )))
    ) THEN
    RAISE EXCEPTION 'Registro exclusivo de ATC o Jefe de Tienda con colaborador activo'; END IF;
  RETURN (ctx->>'id_usuario')::bigint;
END;
$function$
