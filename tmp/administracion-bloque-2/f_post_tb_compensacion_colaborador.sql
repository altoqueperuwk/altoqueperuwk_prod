CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_colaborador(p_tipo_documento character varying, p_numero_documento character varying, p_nombres character varying, p_apellido_paterno character varying, p_apellido_materno character varying, p_nombre_completo character varying, p_fecha_ingreso date, p_id_cargo bigint, p_id_sucursal bigint, p_id_jornada bigint, p_id_plan bigint, p_id_usuario bigint DEFAULT NULL::bigint, p_email character varying DEFAULT NULL::character varying, p_celular character varying DEFAULT NULL::character varying, p_codigo_huellero character varying DEFAULT NULL::character varying, p_modalidad character varying DEFAULT 'PRESENCIAL'::character varying, p_id_estado bigint DEFAULT NULL::bigint)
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
  v_id_estado bigint;
  v_id_colaborador bigint;
  v_id_asignacion bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'COLABORADORES',
    'REGISTRAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  IF v_alcance = 'PROPIO' THEN
    RAISE EXCEPTION 'Un acceso propio no puede registrar colaboradores';
  END IF;

  IF v_alcance = 'SEDE' AND p_id_sucursal IS DISTINCT FROM v_id_sucursal_alcance THEN
    RAISE EXCEPTION 'Solo puede registrar colaboradores en su sede autorizada';
  END IF;

  IF NULLIF(TRIM(p_numero_documento), '') IS NULL
     OR NULLIF(TRIM(p_nombres), '') IS NULL
     OR NULLIF(TRIM(p_nombre_completo), '') IS NULL
     OR p_fecha_ingreso IS NULL
     OR p_id_usuario IS NULL THEN
    RAISE EXCEPTION 'Usuario, documento, nombres, nombre completo y fecha de ingreso son obligatorios';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (SELECT e.id FROM public.tb_estado e WHERE UPPER(e.nombre) = 'ACTIVO' ORDER BY e.id LIMIT 1)
  ) INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar el colaborador';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.tb_usuario WHERE id = p_id_usuario) THEN
    RAISE EXCEPTION 'El usuario vinculado no existe';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.tb_compensacion_cargo WHERE id = p_id_cargo) THEN
    RAISE EXCEPTION 'El cargo seleccionado no existe';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.tb_sucursal WHERE id = p_id_sucursal) THEN
    RAISE EXCEPTION 'La sucursal seleccionada no existe';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.tb_compensacion_jornada WHERE id = p_id_jornada) THEN
    RAISE EXCEPTION 'La jornada seleccionada no existe';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.tb_compensacion_plan WHERE id = p_id_plan) THEN
    RAISE EXCEPTION 'El plan seleccionado no existe';
  END IF;

  PERFORM public.f_private_compensacion_usuario_vincular_auth(p_id_usuario);

  INSERT INTO public.tb_compensacion_colaborador (
    id_usuario,
    tipo_documento,
    numero_documento,
    nombres,
    apellido_paterno,
    apellido_materno,
    nombre_completo,
    email,
    celular,
    codigo_huellero,
    fecha_ingreso,
    id_estado,
    id_usuario_registra
  ) VALUES (
    p_id_usuario,
    UPPER(TRIM(COALESCE(p_tipo_documento, 'DNI'))),
    TRIM(p_numero_documento),
    TRIM(p_nombres),
    NULLIF(TRIM(p_apellido_paterno), ''),
    NULLIF(TRIM(p_apellido_materno), ''),
    TRIM(p_nombre_completo),
    NULLIF(LOWER(TRIM(p_email)), ''),
    NULLIF(TRIM(p_celular), ''),
    NULLIF(TRIM(p_codigo_huellero), ''),
    p_fecha_ingreso,
    v_id_estado,
    v_id_actor
  )
  RETURNING id INTO v_id_colaborador;

  INSERT INTO public.tb_compensacion_asignacion (
    id_colaborador,
    id_cargo,
    id_sucursal,
    id_jornada,
    id_plan,
    fecha_inicio,
    modalidad,
    id_estado,
    id_usuario
  ) VALUES (
    v_id_colaborador,
    p_id_cargo,
    p_id_sucursal,
    p_id_jornada,
    p_id_plan,
    p_fecha_ingreso,
    UPPER(TRIM(COALESCE(p_modalidad, 'PRESENCIAL'))),
    v_id_estado,
    v_id_actor
  )
  RETURNING id INTO v_id_asignacion;

  RETURN jsonb_build_object(
    'id', v_id_colaborador,
    'id_asignacion', v_id_asignacion,
    'mensaje', 'Colaborador y asignacion inicial registrados correctamente'
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'El documento, usuario o codigo de huellero ya pertenece a otro colaborador';
END;
$function$
