CREATE OR REPLACE FUNCTION public.f_get_compensacion_colaborador_importes(p_id_cargo bigint, p_id_sucursal bigint, p_id_plan bigint, p_fecha date, p_id_colaborador bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; fin jsonb; valores jsonb;
BEGIN
  ctx:=public.f_private_compensacion_contexto('COLABORADORES','CONSULTAR');
  IF ctx->>'alcance'='SEDE' AND p_id_sucursal IS DISTINCT FROM (ctx->>'id_sucursal_alcance')::bigint THEN RAISE EXCEPTION 'Sede no autorizada'; END IF;
  IF p_id_colaborador IS NOT NULL THEN PERFORM public.f_private_compensacion_validar_colaborador(p_id_colaborador,'CONSULTAR',p_fecha); END IF;
  BEGIN
    IF p_id_colaborador IS NOT NULL THEN fin:=public.f_private_compensacion_liquidacion_validar_alcance(p_id_colaborador,'CONSULTAR',p_fecha);
    ELSE
      fin:=public.f_private_compensacion_contexto('LIQUIDACIONES','CONSULTAR');
      IF fin->>'alcance'='PROPIO' OR (fin->>'alcance'='SEDE' AND p_id_sucursal IS DISTINCT FROM (fin->>'id_sucursal_alcance')::bigint) THEN RETURN jsonb_build_object('puede_personalizar',false); END IF;
    END IF;
  EXCEPTION WHEN raise_exception THEN RETURN jsonb_build_object('puede_personalizar',false); END;
  SELECT jsonb_object_agg(codigo,monto) INTO valores FROM (
    SELECT DISTINCT ON(co.codigo) co.codigo,r.monto
    FROM public.f_private_compensacion_reglas_colaborador_fecha(p_id_plan,p_fecha,p_id_colaborador) r
    JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto
    JOIN public.tb_estado er ON er.id=r.id_estado AND UPPER(er.nombre)='ACTIVO'
    WHERE co.codigo IN ('SUELDO_BASE','PENALIDAD_TARDANZA','BONO_PUNTUALIDAD')
      AND (r.id_cargo IS NULL OR r.id_cargo=p_id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=p_id_sucursal)
    ORDER BY co.codigo,((r.id_cargo IS NOT NULL)::integer+(r.id_sucursal IS NOT NULL)::integer) DESC,r.prioridad DESC,r.id DESC
  ) reglas;
  RETURN jsonb_build_object('puede_personalizar',true,'sueldo_mensual',valores->'SUELDO_BASE',
    'penalidad_minuto',valores->'PENALIDAD_TARDANZA','bono_puntualidad',valores->'BONO_PUNTUALIDAD');
END;
$function$
