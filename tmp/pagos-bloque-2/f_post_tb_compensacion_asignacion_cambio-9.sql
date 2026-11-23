CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_asignacion_cambio(p_id_colaborador bigint, p_id_cargo bigint, p_id_sucursal bigint, p_id_jornada bigint, p_id_plan bigint, p_fecha_inicio date, p_modalidad character varying DEFAULT 'PRESENCIAL'::character varying, p_observacion text DEFAULT NULL::text, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_alcance character varying;
  v_id_sucursal_alcance bigint;
  v_colaborador public.tb_compensacion_colaborador%ROWTYPE;
  v_actual public.tb_compensacion_asignacion%ROWTYPE;
  v_id_estado bigint;
  v_id bigint;
BEGIN
  IF p_fecha_inicio IS NULL THEN
    RAISE EXCEPTION 'La fecha de inicio es obligatoria';
  END IF;

  SELECT *
  INTO v_colaborador
  FROM public.tb_compensacion_colaborador
  WHERE id = p_id_colaborador
  FOR UPDATE;

  IF v_colaborador.id IS NULL THEN
    RAISE EXCEPTION 'El colaborador no existe';
  END IF;

  v_contexto := public.f_private_compensacion_contexto(
    'COLABORADORES',
    'EDITAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  IF v_alcance = 'PROPIO' THEN
    RAISE EXCEPTION 'Un acceso propio no puede modificar asignaciones laborales';
  END IF;

  IF p_fecha_inicio < v_colaborador.fecha_ingreso THEN
    RAISE EXCEPTION 'La asignacion no puede iniciar antes del ingreso del colaborador';
  END IF;

  IF v_colaborador.fecha_cese IS NOT NULL
     AND p_fecha_inicio > v_colaborador.fecha_cese THEN
    RAISE EXCEPTION 'La asignacion no puede iniciar despues del cese del colaborador';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.estado_periodo = 'CERRADO'
      AND p_fecha_inicio BETWEEN pe.fecha_inicio AND pe.fecha_fin
  ) THEN
    RAISE EXCEPTION 'No se puede modificar una asignacion dentro de un periodo cerrado';
  END IF;

  SELECT a.*
  INTO v_actual
  FROM public.tb_compensacion_asignacion a
  WHERE a.id_colaborador = p_id_colaborador
    AND a.fecha_inicio <= p_fecha_inicio
    AND (a.fecha_fin IS NULL OR a.fecha_fin >= p_fecha_inicio)
  ORDER BY a.fecha_inicio DESC, a.id DESC
  LIMIT 1
  FOR UPDATE;

  IF v_actual.id IS NOT NULL
     AND v_actual.fecha_inicio = p_fecha_inicio
     AND EXISTS (
       SELECT 1
       FROM public.tb_compensacion_periodo pe
       WHERE pe.estado_periodo = 'CERRADO'
         AND daterange(pe.fecha_inicio, pe.fecha_fin, '[]')
             && daterange(
               v_actual.fecha_inicio,
               COALESCE(v_actual.fecha_fin, 'infinity'::date),
               '[]'
             )
     ) THEN
    RAISE EXCEPTION 'No se puede corregir una asignacion que alcanza periodos cerrados';
  END IF;

  IF v_alcance = 'SEDE' AND (
    v_actual.id IS NULL
    OR v_actual.id_sucursal IS DISTINCT FROM v_id_sucursal_alcance
    OR p_id_sucursal IS DISTINCT FROM v_id_sucursal_alcance
  ) THEN
    RAISE EXCEPTION 'Un acceso de sede no puede trasladar colaboradores entre sedes';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_cargo WHERE id = p_id_cargo
  ) THEN
    RAISE EXCEPTION 'El cargo seleccionado no existe';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_sucursal WHERE id = p_id_sucursal
  ) THEN
    RAISE EXCEPTION 'La sucursal seleccionada no existe';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_jornada WHERE id = p_id_jornada
  ) THEN
    RAISE EXCEPTION 'La jornada seleccionada no existe';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_plan WHERE id = p_id_plan
  ) THEN
    RAISE EXCEPTION 'El plan seleccionado no existe';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (
      SELECT e.id
      FROM public.tb_estado e
      WHERE UPPER(e.nombre) = 'ACTIVO'
      ORDER BY e.id
      LIMIT 1
    )
  )
  INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar la asignacion';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_asignacion a
    WHERE a.id_colaborador = p_id_colaborador
      AND a.id IS DISTINCT FROM v_actual.id
      AND daterange(
        a.fecha_inicio,
        COALESCE(a.fecha_fin, 'infinity'::date),
        '[]'
      ) && daterange(p_fecha_inicio, 'infinity'::date, '[]')
  ) THEN
    RAISE EXCEPTION 'Existe otra asignacion que se superpone con la nueva vigencia';
  END IF;

  IF v_actual.id IS NOT NULL AND v_actual.fecha_inicio = p_fecha_inicio THEN
    UPDATE public.tb_compensacion_asignacion
    SET id_cargo = p_id_cargo,
        id_sucursal = p_id_sucursal,
        id_jornada = p_id_jornada,
        id_plan = p_id_plan,
        modalidad = UPPER(TRIM(COALESCE(p_modalidad, modalidad))),
        observacion = NULLIF(TRIM(p_observacion), ''),
        id_estado = v_id_estado,
        id_usuario = v_id_actor,
        fecha_actualizacion = now()
    WHERE id = v_actual.id
    RETURNING id INTO v_id;
  ELSE
    IF v_actual.id IS NOT NULL THEN
      UPDATE public.tb_compensacion_asignacion
      SET fecha_fin = p_fecha_inicio - 1,
          id_usuario = v_id_actor,
          fecha_actualizacion = now()
      WHERE id = v_actual.id;
    END IF;

    INSERT INTO public.tb_compensacion_asignacion (
      id_colaborador,
      id_cargo,
      id_sucursal,
      id_jornada,
      id_plan,
      fecha_inicio,
      modalidad,
      observacion,
      id_estado,
      id_usuario
    ) VALUES (
      p_id_colaborador,
      p_id_cargo,
      p_id_sucursal,
      p_id_jornada,
      p_id_plan,
      p_fecha_inicio,
      UPPER(TRIM(COALESCE(p_modalidad, 'PRESENCIAL'))),
      NULLIF(TRIM(p_observacion), ''),
      v_id_estado,
      v_id_actor
    )
    RETURNING id INTO v_id;
  END IF;

  RETURN (
    SELECT jsonb_build_object(
      'id', a.id,
      'id_colaborador', a.id_colaborador,
      'id_cargo', a.id_cargo,
      'id_sucursal', a.id_sucursal,
      'id_jornada', a.id_jornada,
      'id_plan', a.id_plan,
      'fecha_inicio', a.fecha_inicio,
      'fecha_fin', a.fecha_fin,
      'modalidad', a.modalidad,
      'id_estado', a.id_estado,
      'mensaje', CASE
        WHEN v_actual.id IS NOT NULL AND v_actual.fecha_inicio = p_fecha_inicio
          THEN 'Asignacion corregida correctamente'
        ELSE 'Cambio de asignacion registrado correctamente'
      END
    )
    FROM public.tb_compensacion_asignacion a
    WHERE a.id = v_id
  );
END;
$function$
