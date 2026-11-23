CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_periodo_abrir(p_periodo date, p_nombre character varying DEFAULT NULL::character varying, p_zona_horaria character varying DEFAULT 'America/Lima'::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_periodo date;
  v_fecha_fin date;
  v_nombre character varying;
  v_zona_horaria character varying;
  v_id bigint;
  v_creado boolean := false;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'LIQUIDACIONES',
    'REGISTRAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'La apertura de periodos requiere alcance GLOBAL';
  END IF;

  IF p_periodo IS NULL THEN
    RAISE EXCEPTION 'El mes del periodo es obligatorio';
  END IF;

  v_periodo := date_trunc('month', p_periodo)::date;
  v_fecha_fin := (v_periodo + INTERVAL '1 month - 1 day')::date;
  v_zona_horaria := COALESCE(
    NULLIF(TRIM(p_zona_horaria), ''),
    'America/Lima'
  );
  v_nombre := COALESCE(
    NULLIF(TRIM(p_nombre), ''),
    to_char(v_periodo, 'TMMonth YYYY')
  );

  IF NOT EXISTS (
    SELECT 1
    FROM pg_timezone_names
    WHERE name = v_zona_horaria
  ) THEN
    RAISE EXCEPTION 'La zona horaria indicada no existe: %', v_zona_horaria;
  END IF;

  INSERT INTO public.tb_compensacion_periodo (
    periodo,
    nombre,
    fecha_inicio,
    fecha_fin,
    zona_horaria,
    estado_periodo,
    numero_calculo,
    id_usuario_abre,
    id_usuario_actualiza
  ) VALUES (
    v_periodo,
    v_nombre,
    v_periodo,
    v_fecha_fin,
    v_zona_horaria,
    'ABIERTO',
    0,
    v_id_actor,
    v_id_actor
  )
  ON CONFLICT (periodo) DO NOTHING
  RETURNING id INTO v_id;

  IF v_id IS NOT NULL THEN
    v_creado := true;
  ELSE
    SELECT id INTO v_id
    FROM public.tb_compensacion_periodo
    WHERE periodo = v_periodo;
  END IF;

  RETURN (
    SELECT jsonb_build_object(
      'id', pe.id,
      'periodo', pe.periodo,
      'nombre', pe.nombre,
      'fecha_inicio', pe.fecha_inicio,
      'fecha_fin', pe.fecha_fin,
      'zona_horaria', pe.zona_horaria,
      'estado_periodo', pe.estado_periodo,
      'numero_calculo', pe.numero_calculo,
      'creado', v_creado,
      'mensaje', CASE
        WHEN v_creado THEN 'Periodo abierto correctamente'
        ELSE 'El periodo ya se encontraba registrado'
      END
    )
    FROM public.tb_compensacion_periodo pe
    WHERE pe.id = v_id
  );
END;
$function$
