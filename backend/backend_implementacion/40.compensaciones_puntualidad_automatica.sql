-- Puntualidad mensual automática. Instalar después de 25, 22 y 30.
-- Sin tablas nuevas, triggers ni eventos manuales: la fuente son las jornadas
-- consolidadas del Excel y sus correcciones, con cinco minutos de tolerancia.

CREATE OR REPLACE FUNCTION public.f_get_compensacion_puntualidad(p_periodo date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb; desde date; hasta date; items jsonb;
BEGIN
  IF p_periodo IS NULL THEN RAISE EXCEPTION 'Selecciona el mes'; END IF;
  ctx:=public.f_private_compensacion_contexto('BONO:BONO_PUNTUALIDAD','CONSULTAR');
  desde:=date_trunc('month',p_periodo)::date;
  hasta:=(desde+interval '1 month - 1 day')::date;
  WITH asignados AS (
    SELECT DISTINCT ON(c.id) c.id,c.nombre_completo,c.numero_documento,ca.nombre cargo,s.nombre sede
    FROM public.tb_compensacion_colaborador c
    JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(e.nombre)='ACTIVO'
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
    JOIN public.tb_sucursal s ON s.id=a.id_sucursal
    WHERE a.fecha_inicio<=hasta AND (a.fecha_fin IS NULL OR a.fecha_fin>=desde)
      AND (ctx->>'alcance'='GLOBAL'
        OR (ctx->>'alcance'='PROPIO' AND c.id=NULLIF(ctx->>'id_colaborador','')::bigint)
        OR (ctx->>'alcance'='SEDE' AND a.id_sucursal=NULLIF(ctx->>'id_sucursal_alcance','')::bigint))
    ORDER BY c.id,a.fecha_inicio DESC,a.id DESC
  )
  SELECT COALESCE(jsonb_agg(public.f_private_compensacion_puntualidad_mes(desde,id)||jsonb_build_object(
    'nombre',nombre_completo,'documento',numero_documento,'cargo',cargo,'sede',sede) ORDER BY nombre_completo),'[]'::jsonb)
    INTO items FROM asignados;
  RETURN jsonb_build_object('periodo',desde,'items',items,'tolerancia_minutos',5);
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_puntualidad(date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_puntualidad(date) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_get_compensacion_puntualidad')
ORDER BY n.nspname,p.proname;
