CREATE OR REPLACE FUNCTION public.f_put_tb_compensacion_acceso(p_id_usuario bigint, p_recurso character varying, p_alcance character varying, p_id_sucursal bigint DEFAULT NULL::bigint, p_puede_consultar boolean DEFAULT false, p_puede_registrar boolean DEFAULT false, p_puede_editar boolean DEFAULT false, p_puede_revisar boolean DEFAULT false, p_puede_aprobar boolean DEFAULT false, p_puede_pagar boolean DEFAULT false, p_puede_cerrar boolean DEFAULT false, p_puede_configurar boolean DEFAULT false, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_id_estado bigint;
  v_id bigint;
  v_recurso character varying := UPPER(TRIM(COALESCE(p_recurso, '')));
  v_alcance character varying := UPPER(TRIM(COALESCE(p_alcance, '')));
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF NOT COALESCE((v_contexto ->> 'es_super_admin')::boolean, false)
     AND v_contexto ->> 'alcance' <> 'GLOBAL' THEN
    RAISE EXCEPTION 'Solo un acceso global puede administrar permisos de compensaciones';
  END IF;

  IF v_recurso NOT IN (
    'RESUMEN', 'COLABORADORES', 'ASISTENCIA', 'EVIDENCIAS',
    'INCIDENCIAS', 'LIQUIDACIONES', 'CIERRES', 'CONFIGURACION', 'REPORTES'
  ) THEN
    RAISE EXCEPTION 'El recurso de compensaciones no es valido';
  END IF;

  IF v_alcance NOT IN ('PROPIO', 'SEDE', 'GLOBAL') THEN
    RAISE EXCEPTION 'El alcance debe ser PROPIO, SEDE o GLOBAL';
  END IF;

  IF (v_alcance = 'SEDE' AND p_id_sucursal IS NULL)
     OR (v_alcance IN ('PROPIO', 'GLOBAL') AND p_id_sucursal IS NOT NULL) THEN
    RAISE EXCEPTION 'La sucursal informada no corresponde al alcance seleccionado';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM public.tb_usuario WHERE id = p_id_usuario) THEN
    RAISE EXCEPTION 'El usuario seleccionado no existe';
  END IF;

  IF p_id_sucursal IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.tb_sucursal WHERE id = p_id_sucursal) THEN
    RAISE EXCEPTION 'La sucursal seleccionada no existe';
  END IF;

  IF p_id_estado IS NULL THEN
    SELECT e.id INTO v_id_estado
    FROM public.tb_estado e
    WHERE UPPER(e.nombre) = 'ACTIVO'
    ORDER BY e.id
    LIMIT 1;
  ELSE
    v_id_estado := p_id_estado;
  END IF;

  IF v_id_estado IS NULL
     OR NOT EXISTS (SELECT 1 FROM public.tb_estado WHERE id = v_id_estado) THEN
    RAISE EXCEPTION 'El estado seleccionado no existe';
  END IF;

  INSERT INTO public.tb_compensacion_acceso (
    id_usuario,
    recurso,
    alcance,
    id_sucursal,
    puede_consultar,
    puede_registrar,
    puede_editar,
    puede_revisar,
    puede_aprobar,
    puede_pagar,
    puede_cerrar,
    puede_configurar,
    id_estado,
    id_usuario_registra
  ) VALUES (
    p_id_usuario,
    v_recurso,
    v_alcance,
    p_id_sucursal,
    COALESCE(p_puede_consultar, false),
    COALESCE(p_puede_registrar, false),
    COALESCE(p_puede_editar, false),
    COALESCE(p_puede_revisar, false),
    COALESCE(p_puede_aprobar, false),
    COALESCE(p_puede_pagar, false),
    COALESCE(p_puede_cerrar, false),
    COALESCE(p_puede_configurar, false),
    v_id_estado,
    v_id_actor
  )
  ON CONFLICT (id_usuario, recurso)
  DO UPDATE SET
    alcance = EXCLUDED.alcance,
    id_sucursal = EXCLUDED.id_sucursal,
    puede_consultar = EXCLUDED.puede_consultar,
    puede_registrar = EXCLUDED.puede_registrar,
    puede_editar = EXCLUDED.puede_editar,
    puede_revisar = EXCLUDED.puede_revisar,
    puede_aprobar = EXCLUDED.puede_aprobar,
    puede_pagar = EXCLUDED.puede_pagar,
    puede_cerrar = EXCLUDED.puede_cerrar,
    puede_configurar = EXCLUDED.puede_configurar,
    id_estado = EXCLUDED.id_estado,
    id_usuario_registra = EXCLUDED.id_usuario_registra,
    fecha_actualizacion = now()
  RETURNING id INTO v_id;

  RETURN (
    SELECT jsonb_build_object(
      'id', a.id,
      'id_usuario', a.id_usuario,
      'recurso', a.recurso,
      'alcance', a.alcance,
      'id_sucursal', a.id_sucursal,
      'puede_consultar', a.puede_consultar,
      'puede_registrar', a.puede_registrar,
      'puede_editar', a.puede_editar,
      'puede_revisar', a.puede_revisar,
      'puede_aprobar', a.puede_aprobar,
      'puede_pagar', a.puede_pagar,
      'puede_cerrar', a.puede_cerrar,
      'puede_configurar', a.puede_configurar,
      'id_estado', a.id_estado,
      'fecha_actualizacion', a.fecha_actualizacion
    )
    FROM public.tb_compensacion_acceso a
    WHERE a.id = v_id
  );
END;
$function$
