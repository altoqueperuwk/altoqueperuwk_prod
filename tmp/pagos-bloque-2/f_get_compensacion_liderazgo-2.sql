CREATE OR REPLACE FUNCTION public.f_get_compensacion_liderazgo(p_mes date, p_id_jefe bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; jefe bigint; jefes jsonb; personas jsonb:='[]'; calculo jsonb;
BEGIN
  ctx:=public.f_private_compensacion_contexto('BONO:LIDERAZGO_SUBORDINADO','CONSULTAR');
  IF NOT (ctx->>'es_super_admin')::boolean THEN
    IF (SELECT id_rol FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint)<>3 THEN RAISE EXCEPTION 'Solo administracion o el jefe puede consultar liderazgo'; END IF;
    jefe:=(ctx->>'id_colaborador')::bigint;
    IF jefe IS NULL OR (p_id_jefe IS NOT NULL AND p_id_jefe<>jefe) THEN RAISE EXCEPTION 'Solo puedes consultar tu propio equipo'; END IF;
  ELSE jefe:=p_id_jefe; END IF;
  SELECT coalesce(jsonb_agg(x ORDER BY x->>'nombre'),'[]') INTO jefes FROM (
    SELECT DISTINCT jsonb_build_object('id',c.id,'nombre',c.nombre_completo,'documento',c.numero_documento) x
    FROM public.tb_compensacion_colaborador c JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(e.nombre)='ACTIVO'
    WHERE a.fecha_inicio<=(date_trunc('month',p_mes)+interval '1 month - 1 day')::date AND (a.fecha_fin IS NULL OR a.fecha_fin>=date_trunc('month',p_mes)::date)
      AND ((ctx->>'es_super_admin')::boolean OR c.id=jefe)
  ) q;
  IF jefe IS NULL AND jsonb_array_length(jefes)>0 THEN jefe:=(jefes->0->>'id')::bigint; END IF;
  calculo:=CASE WHEN jefe IS NULL THEN jsonb_build_object('estado','SIN_JEFE','miembros','[]'::jsonb,'bloqueos','[]'::jsonb)
    ELSE public.f_private_compensacion_liderazgo_mes(p_mes,jefe) END;
  RETURN calculo||jsonb_build_object('jefes',jefes,'personas',personas,'puede_configurar',false,'equipo_automatico',true,
    'seguimiento',CASE WHEN jefe IS NOT NULL THEN public.f_private_compensacion_liderazgo_seguimiento(p_mes,jefe) ELSE NULL END);
END;
$function$
