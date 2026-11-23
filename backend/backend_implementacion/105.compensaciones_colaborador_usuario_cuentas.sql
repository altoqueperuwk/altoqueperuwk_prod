-- Edicion de Colaboradores: usuario inmutable y baja logica de cuentas.
-- Aplicar despues de 95/98. Parche selectivo; no reinstalar SQL20/95 completos.
-- Sin ALTER TABLE ni eliminacion fisica de cuentas/historial de pagos.
BEGIN;
CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_colaborador(p_id bigint, p_id_usuario bigint DEFAULT NULL::bigint, p_tipo_documento character varying DEFAULT NULL::character varying, p_numero_documento character varying DEFAULT NULL::character varying, p_nombres character varying DEFAULT NULL::character varying, p_apellido_paterno character varying DEFAULT NULL::character varying, p_apellido_materno character varying DEFAULT NULL::character varying, p_nombre_completo character varying DEFAULT NULL::character varying, p_email character varying DEFAULT NULL::character varying, p_celular character varying DEFAULT NULL::character varying, p_codigo_huellero character varying DEFAULT NULL::character varying, p_fecha_ingreso date DEFAULT NULL::date, p_fecha_cese date DEFAULT NULL::date, p_motivo_cese text DEFAULT NULL::text, p_id_estado bigint DEFAULT NULL::bigint)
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
  v_actual public.tb_compensacion_colaborador%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'COLABORADORES',
    'EDITAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  SELECT * INTO v_actual
  FROM public.tb_compensacion_colaborador
  WHERE id = p_id FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RAISE EXCEPTION 'El colaborador no existe';
  END IF;

  IF v_alcance = 'PROPIO' THEN
    RAISE EXCEPTION 'La edicion de la ficha laboral requiere alcance de sede o global';
  END IF;

  IF v_alcance = 'SEDE' AND NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_asignacion a
    WHERE a.id_colaborador = p_id
      AND a.id_sucursal = v_id_sucursal_alcance
      AND a.fecha_inicio <= CURRENT_DATE
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= CURRENT_DATE)
  ) THEN
    RAISE EXCEPTION 'El colaborador no pertenece a su sede autorizada';
  END IF;

  IF p_numero_documento IS NOT NULL
     AND NULLIF(TRIM(p_numero_documento), '') IS NULL THEN
    RAISE EXCEPTION 'El numero de documento no puede quedar vacio';
  END IF;

  IF p_nombre_completo IS NOT NULL
     AND NULLIF(TRIM(p_nombre_completo), '') IS NULL THEN
    RAISE EXCEPTION 'El nombre completo no puede quedar vacio';
  END IF;

  IF p_fecha_cese IS NOT NULL
     AND p_fecha_cese < COALESCE(p_fecha_ingreso, v_actual.fecha_ingreso) THEN
    RAISE EXCEPTION 'La fecha de cese no puede ser anterior a la fecha de ingreso';
  END IF;

  IF EXISTS(WITH cambios AS(
    SELECT least(p_fecha_ingreso,v_actual.fecha_ingreso) desde,greatest(p_fecha_ingreso,v_actual.fecha_ingreso)-1 hasta
     WHERE p_fecha_ingreso IS NOT NULL AND p_fecha_ingreso<>v_actual.fecha_ingreso
    UNION ALL SELECT least(p_fecha_cese,coalesce(v_actual.fecha_cese,'infinity'::date))+1,
      greatest(p_fecha_cese,coalesce(v_actual.fecha_cese,'infinity'::date))
     WHERE p_fecha_cese IS NOT NULL AND p_fecha_cese IS DISTINCT FROM v_actual.fecha_cese
   ) SELECT 1 FROM cambios d JOIN public.tb_compensacion_periodo pe ON daterange(pe.fecha_inicio,pe.fecha_fin,'[]') && daterange(d.desde,greatest(d.desde,d.hasta),'[]')
    WHERE pe.estado_periodo IN('APROBADO','CERRADO') OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l
      WHERE l.id_periodo=pe.id AND l.id_colaborador=p_id AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'))) THEN
    RAISE EXCEPTION 'La fecha laboral afecta un periodo o sueldo aprobado';
  END IF;
  IF p_id_usuario IS NOT NULL AND p_id_usuario IS DISTINCT FROM v_actual.id_usuario THEN
    RAISE EXCEPTION 'El usuario vinculado al colaborador no se puede cambiar';
  END IF;
  PERFORM public.f_private_compensacion_usuario_vincular_auth(COALESCE(p_id_usuario,v_actual.id_usuario));

  UPDATE public.tb_compensacion_colaborador
  SET tipo_documento = CASE WHEN p_tipo_documento IS NULL THEN tipo_documento ELSE UPPER(TRIM(p_tipo_documento)) END,
      numero_documento = CASE WHEN p_numero_documento IS NULL THEN numero_documento ELSE TRIM(p_numero_documento) END,
      nombres = CASE WHEN p_nombres IS NULL THEN nombres ELSE TRIM(p_nombres) END,
      apellido_paterno = CASE WHEN p_apellido_paterno IS NULL THEN apellido_paterno ELSE NULLIF(TRIM(p_apellido_paterno), '') END,
      apellido_materno = CASE WHEN p_apellido_materno IS NULL THEN apellido_materno ELSE NULLIF(TRIM(p_apellido_materno), '') END,
      nombre_completo = CASE WHEN p_nombre_completo IS NULL THEN nombre_completo ELSE TRIM(p_nombre_completo) END,
      email = CASE WHEN p_email IS NULL THEN email ELSE NULLIF(LOWER(TRIM(p_email)), '') END,
      celular = CASE WHEN p_celular IS NULL THEN celular ELSE NULLIF(TRIM(p_celular), '') END,
      codigo_huellero = CASE WHEN p_codigo_huellero IS NULL THEN codigo_huellero ELSE NULLIF(TRIM(p_codigo_huellero), '') END,
      fecha_ingreso = COALESCE(p_fecha_ingreso, fecha_ingreso),
      fecha_cese = COALESCE(p_fecha_cese, fecha_cese),
      motivo_cese = CASE WHEN p_motivo_cese IS NULL THEN motivo_cese ELSE NULLIF(TRIM(p_motivo_cese), '') END,
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario_registra = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT jsonb_build_object(
      'id', c.id,
      'id_usuario', c.id_usuario,
      'tipo_documento', c.tipo_documento,
      'numero_documento', c.numero_documento,
      'nombre_completo', c.nombre_completo,
      'email', c.email,
      'celular', c.celular,
      'codigo_huellero', c.codigo_huellero,
      'fecha_ingreso', c.fecha_ingreso,
      'fecha_cese', c.fecha_cese,
      'motivo_cese', c.motivo_cese,
      'id_estado', c.id_estado,
      'fecha_actualizacion', c.fecha_actualizacion
    )
    FROM public.tb_compensacion_colaborador c
    WHERE c.id = p_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'El documento, usuario o codigo de huellero ya pertenece a otro colaborador';
END;
$function$
;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_colaborador_ficha(
  p_datos jsonb, p_importes jsonb, p_id bigint DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE resultado jsonb; colaborador bigint; desde date; actor bigint; clave text; valor numeric;
  asignacion public.tb_compensacion_asignacion%ROWTYPE; concepto text;
  previo public.tb_compensacion_colaborador_importe%ROWTYPE;
  cuenta jsonb; cuenta_id bigint; estado_inactivo bigint;
BEGIN
  IF jsonb_typeof(p_datos) IS DISTINCT FROM 'object' THEN RAISE EXCEPTION 'Datos de ficha invalidos'; END IF;
  PERFORM public.f_private_compensacion_contexto('COLABORADORES',CASE WHEN p_id IS NULL THEN 'REGISTRAR' ELSE 'EDITAR' END);
  desde:=CASE WHEN p_id IS NULL THEN (p_datos->>'p_fecha_ingreso')::date ELSE (now() AT TIME ZONE 'America/Lima')::date END;
  PERFORM id FROM public.tb_compensacion_periodo WHERE fecha_fin>=desde ORDER BY id FOR UPDATE;
  IF p_id IS NOT NULL THEN PERFORM id FROM public.tb_compensacion_colaborador WHERE id=p_id FOR UPDATE; END IF;
  IF p_id IS NULL THEN
    resultado:=public.f_post_tb_compensacion_colaborador(
      p_tipo_documento:=p_datos->>'p_tipo_documento',p_numero_documento:=p_datos->>'p_numero_documento',
      p_nombres:=p_datos->>'p_nombres',p_apellido_paterno:=p_datos->>'p_apellido_paterno',p_apellido_materno:=p_datos->>'p_apellido_materno',
      p_nombre_completo:=p_datos->>'p_nombre_completo',p_fecha_ingreso:=(p_datos->>'p_fecha_ingreso')::date,
      p_id_cargo:=(p_datos->>'p_id_cargo')::bigint,p_id_sucursal:=(p_datos->>'p_id_sucursal')::bigint,
      p_id_jornada:=(p_datos->>'p_id_jornada')::bigint,p_id_plan:=(p_datos->>'p_id_plan')::bigint,
      p_id_usuario:=(p_datos->>'p_id_usuario')::bigint,p_codigo_huellero:=p_datos->>'p_numero_documento',
      p_modalidad:=p_datos->>'p_modalidad',p_id_estado:=(p_datos->>'p_id_estado')::bigint);
    desde:=(p_datos->>'p_fecha_ingreso')::date;
  ELSE
    resultado:=public.f_patch_tb_compensacion_colaborador(p_id:=p_id,
      p_id_usuario:=(p_datos->>'p_id_usuario')::bigint,p_tipo_documento:=p_datos->>'p_tipo_documento',
      p_numero_documento:=p_datos->>'p_numero_documento',p_nombre_completo:=p_datos->>'p_nombre_completo',
      p_codigo_huellero:=p_datos->>'p_numero_documento',p_fecha_ingreso:=(p_datos->>'p_fecha_ingreso')::date,
      p_fecha_cese:=(p_datos->>'p_fecha_cese')::date,p_motivo_cese:=p_datos->>'p_motivo_cese',p_id_estado:=(p_datos->>'p_id_estado')::bigint);
    desde:=(now() AT TIME ZONE 'America/Lima')::date;
  END IF;
  colaborador:=(resultado->>'id')::bigint;
  -- Una ficha: datos, asignacion y cuentas se confirman en la misma transaccion.
  IF p_id IS NOT NULL AND p_datos ? 'p_id_cargo' THEN
    SELECT * INTO asignacion FROM public.tb_compensacion_asignacion a WHERE a.id_colaborador=colaborador
      AND a.fecha_inicio<=desde AND (a.fecha_fin IS NULL OR a.fecha_fin>=desde)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
    IF asignacion.id IS NULL OR ROW(asignacion.id_cargo,asignacion.id_sucursal,asignacion.id_jornada,asignacion.id_plan,asignacion.modalidad)
      IS DISTINCT FROM ROW((p_datos->>'p_id_cargo')::bigint,(p_datos->>'p_id_sucursal')::bigint,
        (p_datos->>'p_id_jornada')::bigint,(p_datos->>'p_id_plan')::bigint,(p_datos->>'p_modalidad')::varchar) THEN
      PERFORM public.f_post_tb_compensacion_asignacion_cambio(
        p_id_colaborador:=colaborador,p_id_cargo:=(p_datos->>'p_id_cargo')::bigint,
        p_id_sucursal:=(p_datos->>'p_id_sucursal')::bigint,p_id_jornada:=(p_datos->>'p_id_jornada')::bigint,
        p_id_plan:=(p_datos->>'p_id_plan')::bigint,p_fecha_inicio:=desde,
        p_modalidad:=(p_datos->>'p_modalidad')::varchar);
    END IF;
  END IF;
  IF p_datos ? 'cuentas' THEN
    IF jsonb_typeof(p_datos->'cuentas') IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'Cuentas invalidas'; END IF;
    FOR cuenta IN SELECT value FROM jsonb_array_elements(p_datos->'cuentas') LOOP
      cuenta_id:=(cuenta->>'id')::bigint;
      IF cuenta_id IS NOT NULL THEN
        PERFORM id FROM public.tb_compensacion_cuenta_pago WHERE id=cuenta_id AND id_colaborador=colaborador FOR UPDATE;
        IF NOT FOUND THEN RAISE EXCEPTION 'La cuenta no pertenece al colaborador'; END IF;
        IF COALESCE((cuenta->>'eliminar')::boolean,false) THEN
          SELECT id INTO estado_inactivo FROM public.tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1;
          IF estado_inactivo IS NULL THEN RAISE EXCEPTION 'Estado Inactivo no configurado'; END IF;
          PERFORM public.f_patch_tb_compensacion_cuenta_pago(
            p_id:=cuenta_id,p_id_estado:=estado_inactivo,p_es_principal:=false);
        ELSE
          PERFORM public.f_patch_tb_compensacion_cuenta_pago(
          p_id:=cuenta_id,p_id_banco:=(cuenta->>'idBanco')::bigint,
          p_tipo_cuenta:=(cuenta->>'tipoCuenta')::varchar,p_numero_cuenta:=(cuenta->>'numeroCuenta')::varchar,
          p_es_principal:=(cuenta->>'esPrincipal')::boolean);
        END IF;
      ELSE
        IF COALESCE((cuenta->>'eliminar')::boolean,false) THEN RAISE EXCEPTION 'No se puede retirar una cuenta sin identificador'; END IF;
        PERFORM public.f_post_tb_compensacion_cuenta_pago(
          p_id_colaborador:=colaborador,p_id_banco:=(cuenta->>'idBanco')::bigint,
          p_tipo_cuenta:=(cuenta->>'tipoCuenta')::varchar,p_numero_cuenta:=(cuenta->>'numeroCuenta')::varchar,
          p_titular:=(p_datos->>'p_nombre_completo')::varchar,p_fecha_inicio:=desde,
          p_es_principal:=COALESCE((cuenta->>'esPrincipal')::boolean,false));
      END IF;
    END LOOP;
  END IF;
  IF p_importes IS NULL THEN RETURN resultado; END IF;
  IF jsonb_typeof(p_importes) IS DISTINCT FROM 'object' OR NOT (p_importes ?& ARRAY['sueldo_mensual','penalidad_minuto','bono_puntualidad'])
    OR EXISTS(SELECT 1 FROM jsonb_object_keys(p_importes) k WHERE k NOT IN ('sueldo_mensual','penalidad_minuto','bono_puntualidad')) THEN
    RAISE EXCEPTION 'Importes individuales invalidos';
  END IF;
  FOREACH clave IN ARRAY ARRAY['sueldo_mensual','penalidad_minuto','bono_puntualidad'] LOOP
    IF jsonb_typeof(p_importes->clave) NOT IN ('number','null') THEN RAISE EXCEPTION 'El importe % debe ser numerico',clave; END IF;
    valor:=(p_importes->>clave)::numeric;
    IF valor<0 OR valor>99999999 OR valor<>round(valor,2) THEN RAISE EXCEPTION 'Importe fuera de rango o con mas de dos decimales'; END IF;
  END LOOP;
  actor:=(public.f_private_compensacion_liquidacion_validar_alcance(colaborador,'CONSULTAR',desde)->>'id_usuario')::bigint;
  SELECT * INTO asignacion FROM public.tb_compensacion_asignacion a WHERE a.id_colaborador=colaborador
    AND a.fecha_inicio<=desde AND (a.fecha_fin IS NULL OR a.fecha_fin>=desde) ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  FOREACH clave IN ARRAY ARRAY['sueldo_mensual','penalidad_minuto','bono_puntualidad'] LOOP
    concepto:=CASE clave WHEN 'sueldo_mensual' THEN 'SUELDO_BASE' WHEN 'penalidad_minuto' THEN 'PENALIDAD_TARDANZA' ELSE 'BONO_PUNTUALIDAD' END;
    IF (p_importes->>clave) IS NOT NULL AND NOT EXISTS (
      SELECT 1 FROM public.f_private_compensacion_reglas_fecha(asignacion.id_plan,desde) r
      JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto
      JOIN public.tb_estado er ON er.id=r.id_estado AND upper(er.nombre)='ACTIVO'
      WHERE co.codigo=concepto AND (r.id_cargo IS NULL OR r.id_cargo=asignacion.id_cargo)
        AND (r.id_sucursal IS NULL OR r.id_sucursal=asignacion.id_sucursal)
    ) THEN RAISE EXCEPTION 'Guarda primero los valores del cargo en Configuracion antes de personalizar %',clave; END IF;
  END LOOP;
  SELECT * INTO previo FROM public.tb_compensacion_colaborador_importe WHERE id_colaborador=colaborador AND fecha_desde<=desde ORDER BY fecha_desde DESC LIMIT 1;
  IF previo.id IS NOT NULL AND previo.sueldo_mensual IS NOT DISTINCT FROM (p_importes->>'sueldo_mensual')::numeric
    AND previo.penalidad_minuto IS NOT DISTINCT FROM (p_importes->>'penalidad_minuto')::numeric
    AND previo.bono_puntualidad IS NOT DISTINCT FROM (p_importes->>'bono_puntualidad')::numeric THEN RETURN resultado; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE estado_periodo='CERRADO' AND fecha_fin>=desde) THEN
    RAISE EXCEPTION 'Los importes no pueden modificar un periodo cerrado';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador_importe WHERE id_colaborador=colaborador AND fecha_desde>desde) THEN
    RAISE EXCEPTION 'Existe una condicion futura; revise su fecha de ingreso';
  END IF;
  INSERT INTO public.tb_compensacion_colaborador_importe(id_colaborador,fecha_desde,sueldo_mensual,penalidad_minuto,bono_puntualidad,id_usuario)
  VALUES(colaborador,desde,(p_importes->>'sueldo_mensual')::numeric,(p_importes->>'penalidad_minuto')::numeric,(p_importes->>'bono_puntualidad')::numeric,actor)
  ON CONFLICT(id_colaborador,fecha_desde) DO UPDATE SET sueldo_mensual=EXCLUDED.sueldo_mensual,
    penalidad_minuto=EXCLUDED.penalidad_minuto,bono_puntualidad=EXCLUDED.bono_puntualidad,id_usuario=EXCLUDED.id_usuario;
  RETURN resultado;
END;
$$;

COMMIT;
NOTIFY pgrst, 'reload schema';

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_patch_tb_compensacion_colaborador', 'f_post_compensacion_colaborador_ficha')
ORDER BY n.nspname, p.proname;
