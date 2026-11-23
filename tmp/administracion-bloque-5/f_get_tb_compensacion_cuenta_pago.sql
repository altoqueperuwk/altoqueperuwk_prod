CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_cuenta_pago(p_id_colaborador bigint, p_id bigint DEFAULT NULL::bigint, p_solo_vigentes boolean DEFAULT false, p_incluir_datos_completos boolean DEFAULT false)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_puede_ver_completo boolean := false;
BEGIN
  v_contexto := public.f_private_compensacion_validar_colaborador(
    p_id_colaborador,
    'CONSULTAR',
    CURRENT_DATE
  );
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(
    v_contexto ->> 'id_colaborador',
    ''
  )::bigint;

  IF COALESCE(p_incluir_datos_completos, false) THEN
    IF v_alcance = 'PROPIO'
       AND p_id_colaborador = v_id_colaborador_actor THEN
      v_puede_ver_completo := true;
    ELSE
      PERFORM public.f_private_compensacion_contexto(
        'LIQUIDACIONES',
        'PAGAR'
      );
      v_puede_ver_completo := true;
    END IF;
  END IF;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', cp.id,
    'id_colaborador', cp.id_colaborador,
    'id_banco', cp.id_banco,
    'banco_nombre', b.nombre,
    'tipo_cuenta', cp.tipo_cuenta,
    'moneda', cp.moneda,
    'numero_cuenta', CASE
      WHEN v_puede_ver_completo THEN cp.numero_cuenta
      ELSE repeat('*', GREATEST(length(cp.numero_cuenta) - 4, 0))
           || right(cp.numero_cuenta, 4)
    END,
    'numero_cci', CASE
      WHEN cp.numero_cci IS NULL THEN NULL
      WHEN v_puede_ver_completo THEN cp.numero_cci
      ELSE repeat('*', GREATEST(length(cp.numero_cci) - 4, 0))
           || right(cp.numero_cci, 4)
    END,
    'titular', cp.titular,
    'es_principal', cp.es_principal,
    'fecha_inicio', cp.fecha_inicio,
    'fecha_fin', cp.fecha_fin,
    'id_estado', cp.id_estado,
    'estado_nombre', e.nombre,
    'fecha_registro', cp.fecha_registro,
    'fecha_actualizacion', cp.fecha_actualizacion
  )
  FROM public.tb_compensacion_cuenta_pago cp
  JOIN public.tb_banco b ON b.id = cp.id_banco
  JOIN public.tb_estado e ON e.id = cp.id_estado
  WHERE cp.id_colaborador = p_id_colaborador
    AND (p_id IS NULL OR cp.id = p_id)
    AND (
      NOT COALESCE(p_solo_vigentes, false)
      OR (
        cp.fecha_inicio <= CURRENT_DATE
        AND (cp.fecha_fin IS NULL OR cp.fecha_fin >= CURRENT_DATE)
      )
    )
  ORDER BY cp.es_principal DESC, cp.fecha_inicio DESC, cp.id DESC;
END;
$function$
