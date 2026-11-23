CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_ajuste_catalogo(p_id_periodo_destino bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_colaboradores jsonb;
  v_conceptos jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('LIQUIDACIONES', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo_destino;

  IF v_periodo.id IS NULL THEN
    RAISE EXCEPTION 'El periodo destino no existe';
  END IF;

  WITH vigentes AS (
    SELECT DISTINCT ON (a.id_colaborador)
      a.id_colaborador, a.id_sucursal
    FROM public.tb_compensacion_asignacion a
    WHERE a.fecha_inicio <= v_periodo.fecha_fin
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_periodo.fecha_inicio)
    ORDER BY a.id_colaborador, a.fecha_inicio DESC, a.id DESC
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', c.id,
    'nombre', c.nombre_completo,
    'documento', c.numero_documento,
    'id_sucursal', v.id_sucursal,
    'sucursal', s.nombre
  ) ORDER BY c.nombre_completo), '[]'::jsonb)
  INTO v_colaboradores
  FROM vigentes v
  JOIN public.tb_compensacion_colaborador c ON c.id = v.id_colaborador
  JOIN public.tb_sucursal s ON s.id = v.id_sucursal
  JOIN public.tb_estado ec ON ec.id = c.id_estado
  WHERE UPPER(ec.nombre) = 'ACTIVO'
    AND (
      v_alcance = 'GLOBAL'
      OR (v_alcance = 'SEDE' AND v.id_sucursal = v_id_sucursal_alcance)
      OR (v_alcance = 'PROPIO' AND c.id = v_id_colaborador_actor)
    );

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', c.id,
    'codigo', c.codigo,
    'nombre', c.nombre,
    'categoria', c.categoria,
    'naturaleza', c.naturaleza
  ) ORDER BY c.categoria, c.nombre), '[]'::jsonb)
  INTO v_conceptos
  FROM public.tb_compensacion_concepto c
  JOIN public.tb_estado ec ON ec.id = c.id_estado
  WHERE UPPER(ec.nombre) = 'ACTIVO'
    AND c.naturaleza IN ('INGRESO', 'DESCUENTO');

  RETURN jsonb_build_object(
    'periodo', to_jsonb(v_periodo),
    'colaboradores', v_colaboradores,
    'conceptos', v_conceptos
  );
END;
$function$
