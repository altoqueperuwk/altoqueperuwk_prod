CREATE OR REPLACE FUNCTION public.f_get_compensacion_llamadas_contexto()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_ctx jsonb; v_opciones jsonb;
BEGIN
  v_ctx:=public.f_private_compensacion_llamada_contexto('CONSULTAR');
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre_completo,'sede',s.nombre) ORDER BY c.nombre_completo),'[]'::jsonb)
  INTO v_opciones FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
    JOIN LATERAL(SELECT a.id_sucursal FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE a.id_colaborador=c.id AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1) a ON true
    JOIN public.tb_sucursal s ON s.id=a.id_sucursal
  WHERE (v_ctx->>'alcance'='GLOBAL' OR (v_ctx->>'alcance'='SEDE' AND a.id_sucursal=(v_ctx->>'id_sucursal_alcance')::bigint)
    OR (v_ctx->>'alcance'='PROPIO' AND c.id=(v_ctx->>'id_colaborador')::bigint));
  RETURN v_ctx||jsonb_build_object('colaboradores',v_opciones);
END;
$function$
