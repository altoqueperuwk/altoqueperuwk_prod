CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento(
  p_id_tipo_evento bigint,
  p_fecha_evento timestamp with time zone,
  p_id_colaborador_beneficiario bigint DEFAULT NULL,
  p_id_colaborador_responsable bigint DEFAULT NULL,
  p_id_sucursal_origen bigint DEFAULT NULL,
  p_id_sucursal_responsable bigint DEFAULT NULL,
  p_periodo_imputacion date DEFAULT NULL,
  p_fuente character varying DEFAULT 'MANUAL',
  p_clave_origen character varying DEFAULT NULL,
  p_titulo character varying DEFAULT NULL,
  p_descripcion text DEFAULT NULL,
  p_datos jsonb DEFAULT '{}'::jsonb,
  p_evidencia jsonb DEFAULT '[]'::jsonb,
  p_referencias jsonb DEFAULT '[]'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_id_actor bigint;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_id_sucursal_origen bigint := p_id_sucursal_origen;
  v_id bigint;
  v_ref jsonb;
  v_tarifa_registro jsonb;
BEGIN
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id=p_id_tipo_evento AND categoria='LLAMADA') THEN
    v_contexto:=public.f_private_compensacion_llamada_contexto('REGISTRAR');
  ELSE
    v_contexto := public.f_private_compensacion_evento_contexto(p_id_tipo_evento, 'REGISTRAR');
  END IF;
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  SELECT t.* INTO v_tipo
  FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE t.id = p_id_tipo_evento
    AND UPPER(es.nombre) = 'ACTIVO';

  IF v_tipo.id IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento no existe o esta inactivo';
  END IF;

  IF v_tipo.codigo = 'BONO_PUNTUALIDAD' THEN
    RAISE EXCEPTION 'El bono de puntualidad se calcula automaticamente desde Asistencia; no se registra manualmente';
  END IF;

  IF v_tipo.categoria NOT IN ('CALIFICACION', 'LLAMADA', 'TARJETA_TERCERO', 'REFERIDO', 'OTRO') THEN
    RAISE EXCEPTION 'El tipo corresponde a otro flujo funcional';
  END IF;

  IF p_fecha_evento IS NULL THEN
    RAISE EXCEPTION 'La fecha del evento es obligatoria';
  END IF;

  IF v_tipo.requiere_beneficiario AND p_id_colaborador_beneficiario IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento requiere un colaborador beneficiario';
  END IF;

  IF v_tipo.requiere_responsable AND p_id_colaborador_responsable IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento requiere un colaborador responsable';
  END IF;

  IF p_id_colaborador_beneficiario IS NULL AND p_id_colaborador_responsable IS NULL THEN
    RAISE EXCEPTION 'Debe indicar al menos un colaborador vinculado';
  END IF;

  IF p_datos IS NULL OR jsonb_typeof(p_datos) <> 'object' THEN
    RAISE EXCEPTION 'Los datos deben enviarse como un objeto JSON';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia debe enviarse como un arreglo JSON';
  END IF;

  IF p_referencias IS NULL OR jsonb_typeof(p_referencias) <> 'array' THEN
    RAISE EXCEPTION 'Las referencias deben enviarse como un arreglo JSON';
  END IF;

  SELECT COALESCE(
    v_id_sucursal_origen,
    (
      SELECT a.id_sucursal
      FROM public.tb_compensacion_asignacion a
      WHERE a.id_colaborador = COALESCE(
          p_id_colaborador_beneficiario,
          p_id_colaborador_responsable
        )
        AND a.fecha_inicio <= p_fecha_evento::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin >= p_fecha_evento::date)
      ORDER BY a.fecha_inicio DESC, a.id DESC
      LIMIT 1
    )
  ) INTO v_id_sucursal_origen;

  IF v_alcance = 'PROPIO'
     AND v_id_colaborador_actor IS DISTINCT FROM p_id_colaborador_beneficiario
     AND v_id_colaborador_actor IS DISTINCT FROM p_id_colaborador_responsable THEN
    RAISE EXCEPTION 'Solo puede registrar eventos propios';
  END IF;

  -- Un responsable propio no autoriza atribuir un bono manual a otra persona.
  IF v_alcance='PROPIO' AND v_tipo.categoria='OTRO' AND (
    p_id_colaborador_beneficiario IS DISTINCT FROM v_id_colaborador_actor
    OR (p_id_colaborador_responsable IS NOT NULL AND p_id_colaborador_responsable IS DISTINCT FROM v_id_colaborador_actor)
  ) THEN RAISE EXCEPTION 'Solo puede registrar bonos con beneficiario propio'; END IF;

  IF v_alcance = 'SEDE' AND v_id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance
     AND p_id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance THEN
    RAISE EXCEPTION 'Solo puede registrar eventos de su sede autorizada';
  END IF;

  IF v_tipo.categoria='LLAMADA' THEN
    IF v_alcance='PROPIO' AND (p_id_colaborador_beneficiario IS DISTINCT FROM v_id_colaborador_actor
      OR (p_id_colaborador_responsable IS NOT NULL AND p_id_colaborador_responsable IS DISTINCT FROM v_id_colaborador_actor)) THEN
      RAISE EXCEPTION 'Solo puede registrar sus propias llamadas';
    END IF;
    IF v_alcance<>'GLOBAL' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE a.id_colaborador=p_id_colaborador_beneficiario AND a.id_sucursal=(v_contexto->>'id_sucursal_alcance')::bigint
        AND a.id_sucursal IS NOT DISTINCT FROM v_id_sucursal_origen
        AND (p_id_sucursal_responsable IS NULL OR p_id_sucursal_responsable=a.id_sucursal)
        AND a.fecha_inicio<=(p_fecha_evento AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(p_fecha_evento AT TIME ZONE 'America/Lima')::date)) THEN
      RAISE EXCEPTION 'Solo puede registrar llamadas de su sede';
    END IF;
  END IF;
  -- Sin tarifa no se registra una promesa de pago ambigua. No se publica nada.
  IF p_id_colaborador_beneficiario IS NOT NULL AND v_tipo.id_concepto IS NOT NULL THEN
    v_tarifa_registro := public.f_private_compensacion_evento_tarifa_registro(
      p_id_tipo_evento, p_id_colaborador_beneficiario, p_fecha_evento
    );
  END IF;

  INSERT INTO public.tb_compensacion_evento (
    id_tipo_evento, id_colaborador_beneficiario, id_colaborador_responsable,
    id_sucursal_origen, id_sucursal_responsable, fecha_evento,
    periodo_imputacion, fuente, clave_origen, titulo, descripcion,
    datos, evidencia, estado_evento, id_usuario_registra, criterios_validacion_snapshot
  ) VALUES (
    p_id_tipo_evento, p_id_colaborador_beneficiario, p_id_colaborador_responsable,
    v_id_sucursal_origen, p_id_sucursal_responsable, p_fecha_evento,
    COALESCE(p_periodo_imputacion, date_trunc('month', p_fecha_evento)::date),
    UPPER(TRIM(COALESCE(p_fuente, 'MANUAL'))), NULLIF(TRIM(p_clave_origen), ''),
    NULLIF(TRIM(p_titulo), ''), NULLIF(TRIM(p_descripcion), ''),
    p_datos, p_evidencia, 'BORRADOR', v_id_actor, COALESCE(v_tarifa_registro, '{}'::jsonb)
  ) RETURNING id INTO v_id;

  FOR v_ref IN SELECT value FROM jsonb_array_elements(p_referencias)
  LOOP
    IF jsonb_typeof(v_ref) <> 'object' THEN
      RAISE EXCEPTION 'Cada referencia debe ser un objeto JSON';
    END IF;

    INSERT INTO public.tb_compensacion_evento_referencia (
      id_evento, tipo_referencia, id_cliente, id_operacion,
      identificador_externo, datos_snapshot, id_usuario
    ) VALUES (
      v_id,
      UPPER(TRIM(COALESCE(v_ref ->> 'tipo_referencia', 'OTRA'))),
      NULLIF(v_ref ->> 'id_cliente', '')::bigint,
      NULLIF(v_ref ->> 'id_operacion', '')::bigint,
      NULLIF(TRIM(v_ref ->> 'identificador_externo'), ''),
      COALESCE(v_ref -> 'datos_snapshot', '{}'::jsonb),
      v_id_actor
    );
  END LOOP;

  RETURN jsonb_build_object(
    'id', v_id,
    'estado_evento', 'BORRADOR',
    'mensaje', 'Evento registrado como borrador'
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'La clave de origen o alguna referencia ya fue registrada';
END;
$$;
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
