-- Consulta personal ATC. No crea premios, periodos, liquidaciones ni pagos.
-- Dependencias: 20, 23, 27, 30 y 42. Ejecutar despues de ellas.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_atc_bono_seguimiento(
  p_codigo text, p_mes date
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  ctx jsonb; a public.tb_compensacion_asignacion%ROWTYPE;
  mes date; fin date; meta jsonb; calculo jsonb; periodo_id bigint;
  codigo text := upper(btrim(p_codigo));
BEGIN
  IF codigo IS NULL OR codigo NOT IN ('META_SEDE_SAFETYPAY','COLABORADOR_MES_ATENCIONES') THEN
    RAISE EXCEPTION 'Bono de seguimiento no permitido';
  END IF;
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  mes := date_trunc('month',p_mes)::date;
  fin := (mes + interval '1 month - 1 day')::date;
  ctx := public.f_private_compensacion_contexto(('BONO:'||codigo)::varchar,'CONSULTAR');
  IF ctx->>'alcance' <> 'PROPIO' OR NOT EXISTS (
    SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=4
  ) THEN RAISE EXCEPTION 'Esta consulta corresponde al perfil personal ATC'; END IF;
  SELECT ax.* INTO a FROM public.tb_compensacion_asignacion ax
    JOIN public.tb_estado e ON e.id=ax.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE ax.id_colaborador=(ctx->>'id_colaborador')::bigint
      AND ax.fecha_inicio<=fin AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=fin)
    ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1;
  IF a.id IS NULL THEN RETURN jsonb_build_object('estado','SIN_ASIGNACION','mes',mes); END IF;
  IF codigo='COLABORADOR_MES_ATENCIONES' THEN
    RETURN jsonb_build_object('estado','FUENTE_PENDIENTE','mes',mes,
      'fuente','PANCAKE_MENSUAL','mensaje','Falta integrar las atenciones efectivas mensuales de Pancake. No hay ganador automatico calculado.');
  END IF;
  meta := public.f_private_compensacion_meta_evaluar(a.id_plan,a.id_sucursal,mes);
  SELECT id INTO periodo_id FROM public.tb_compensacion_periodo WHERE periodo=mes;
  IF periodo_id IS NOT NULL THEN
    calculo := public.f_private_compensacion_meta_area_calcular(periodo_id,a.id_colaborador);
  END IF;
  -- No devolver meta_snapshot, reglas ni poblacion con identidades de terceros.
  RETURN jsonb_build_object('mes',mes,'estado',CASE
      WHEN (meta->>'valor_meta')::numeric IS NULL OR (meta->>'valor_meta')::numeric<=0 THEN 'SIN_META'
      WHEN periodo_id IS NULL THEN 'SIN_PERIODO' ELSE 'PROVISIONAL' END,
    'fuente',meta->>'fuente', 'meta',jsonb_build_object(
      'objetivo',meta->'valor_meta','acumulado',meta->'acumulado',
      'operaciones',meta->'operaciones','porcentaje',meta->'porcentaje',
      'heredada',meta->'meta_heredada','periodo_origen',meta->'periodo_origen'),
    'importe_provisional',calculo#>'{detalles,0,importe}',
    'pendientes',COALESCE((SELECT jsonb_agg(jsonb_build_object('codigo',b->>'codigo','mensaje',b->>'mensaje'))
      FROM jsonb_array_elements(COALESCE(calculo->'bloqueos','[]'::jsonb)) b),'[]'::jsonb));
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_atc_bono_seguimiento(text,date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_atc_bono_seguimiento(text,date) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_get_compensacion_atc_bono_seguimiento')
ORDER BY n.nspname, p.proname;
