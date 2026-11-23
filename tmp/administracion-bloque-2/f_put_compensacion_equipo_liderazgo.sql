CREATE OR REPLACE FUNCTION public.f_put_compensacion_equipo_liderazgo(p_id_jefe bigint, p_id_subordinado bigint, p_desde date, p_hasta date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; existente public.tb_compensacion_equipo_liderazgo%ROWTYPE; relacion_id bigint;
BEGIN
  ctx:=public.f_private_compensacion_contexto('BONO:LIDERAZGO_SUBORDINADO','CONSULTAR');
  IF NOT (ctx->>'es_super_admin')::boolean THEN RAISE EXCEPTION 'Solo administracion configura equipos'; END IF;
  IF p_desde IS NULL OR p_desde<>date_trunc('month',p_desde)::date OR (p_hasta IS NOT NULL AND (p_hasta<p_desde OR p_hasta<>(date_trunc('month',p_hasta)+interval '1 month - 1 day')::date)) THEN RAISE EXCEPTION 'La vigencia debe cubrir meses completos'; END IF;
  IF p_id_jefe=p_id_subordinado THEN RAISE EXCEPTION 'El jefe no puede ser su propio subordinado'; END IF;
  PERFORM 1 FROM public.tb_compensacion_colaborador WHERE id=p_id_subordinado FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'El colaborador no existe'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    WHERE a.id_colaborador=p_id_jefe AND a.fecha_inicio<=p_desde AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_desde)) THEN RAISE EXCEPTION 'El responsable no tiene cargo de jefe vigente'; END IF;
  SELECT * INTO existente FROM public.tb_compensacion_equipo_liderazgo WHERE id_subordinado=p_id_subordinado AND fecha_desde=p_desde;
  IF existente.id IS NOT NULL AND existente.id_jefe=p_id_jefe AND existente.fecha_hasta IS NOT DISTINCT FROM p_hasta THEN RETURN jsonb_build_object('id',existente.id); END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_equipo_liderazgo WHERE id_subordinado=p_id_subordinado AND id<>coalesce(existente.id,0)
    AND daterange(fecha_desde,coalesce(fecha_hasta,'infinity'::date),'[]') && daterange(p_desde,coalesce(p_hasta,'infinity'::date),'[]')) THEN RAISE EXCEPTION 'El subordinado ya tiene un jefe en esa vigencia'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo p ON p.id=l.id_periodo
    WHERE l.id_colaborador IN(p_id_jefe,existente.id_jefe) AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')
    AND p.periodo>least(p_desde,coalesce(existente.fecha_desde,p_desde)) AND p.periodo<=(
      CASE WHEN existente.id IS NULL THEN coalesce(p_hasta,'infinity'::date)
        WHEN p_hasta IS NULL OR existente.fecha_hasta IS NULL THEN 'infinity'::date
        ELSE greatest(p_hasta,existente.fecha_hasta) END + interval '1 month')::date) THEN
    RAISE EXCEPTION 'La vigencia afecta un sueldo de jefatura aprobado; no se puede modificar';
  END IF;
  INSERT INTO public.tb_compensacion_equipo_liderazgo(id_jefe,id_subordinado,fecha_desde,fecha_hasta,id_usuario)
  VALUES(p_id_jefe,p_id_subordinado,p_desde,p_hasta,(ctx->>'id_usuario')::bigint)
  ON CONFLICT(id_subordinado,fecha_desde) DO UPDATE SET id_jefe=excluded.id_jefe,fecha_hasta=excluded.fecha_hasta,id_usuario=excluded.id_usuario
  RETURNING id INTO relacion_id;
  RETURN jsonb_build_object('id',relacion_id);
END;
$function$
