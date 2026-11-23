CREATE OR REPLACE FUNCTION public.f_post_compensacion_colaborador_ficha(p_datos jsonb, p_importes jsonb, p_id bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE resultado jsonb; colaborador bigint; desde date; actor bigint; clave text; valor numeric;
  asignacion public.tb_compensacion_asignacion%ROWTYPE; concepto text;
  previo public.tb_compensacion_colaborador_importe%ROWTYPE;
  cuenta jsonb; cuenta_id bigint;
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
        PERFORM public.f_patch_tb_compensacion_cuenta_pago(
          p_id:=cuenta_id,p_id_banco:=(cuenta->>'idBanco')::bigint,
          p_tipo_cuenta:=(cuenta->>'tipoCuenta')::varchar,p_numero_cuenta:=(cuenta->>'numeroCuenta')::varchar,
          p_es_principal:=(cuenta->>'esPrincipal')::boolean);
      ELSE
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
$function$
