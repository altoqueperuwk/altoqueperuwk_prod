CREATE OR REPLACE FUNCTION public.f_private_compensacion_safetypay_panel_contexto()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; actor public.tb_usuario%ROWTYPE; col bigint; alcance text;
BEGIN
  ctx:=public.f_private_compensacion_contexto('BONO:META_SEDE_SAFETYPAY','CONSULTAR');
  alcance:=ctx->>'alcance';
  SELECT u.* INTO actor FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE u.id=(ctx->>'id_usuario')::bigint AND u.auth_user_id=auth.uid();
  IF actor.id IS NULL OR NOT coalesce((ctx->>'puede_consultar')::boolean,false)
    OR alcance IS NULL OR alcance NOT IN('PROPIO','SEDE','GLOBAL') THEN
    RAISE EXCEPTION 'Consulta SafetyPay no autorizada'; END IF;
  IF alcance='GLOBAL' THEN
    IF NOT coalesce((ctx->>'es_super_admin')::boolean,false)
      OR NOT coalesce(actor.id_rol=1 OR actor.flag_super_admin,false) THEN
      RAISE EXCEPTION 'Alcance global SafetyPay no autorizado'; END IF;
  ELSE
    IF coalesce(actor.flag_super_admin,false) OR actor.id_rol IS NULL
      OR (alcance='PROPIO' AND actor.id_rol<>4)
      OR (alcance='SEDE' AND (actor.id_rol<>3 OR actor.id_sucursal IS NULL
        OR actor.id_sucursal IS DISTINCT FROM (ctx->>'id_sucursal_alcance')::bigint)) THEN
      RAISE EXCEPTION 'Alcance personal o de sede SafetyPay no autorizado'; END IF;
    SELECT c.id INTO col FROM public.tb_compensacion_colaborador c
      JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE c.id=(ctx->>'id_colaborador')::bigint AND c.id_usuario=actor.id;
    IF col IS NULL OR public.f_private_compensacion_safetypay_usuario() IS DISTINCT FROM actor.id THEN
      RAISE EXCEPTION 'Identidad SafetyPay no autorizada'; END IF;
  END IF;
  RETURN ctx;
END;
$function$
