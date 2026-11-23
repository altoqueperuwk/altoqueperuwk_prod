CREATE OR REPLACE FUNCTION public.f_private_compensacion_evento_tarifa_registro(p_id_tipo_evento bigint, p_id_colaborador bigint, p_fecha timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_fecha date := (p_fecha AT TIME ZONE 'America/Lima')::date;
  v_asignacion public.tb_compensacion_asignacion%ROWTYPE;
  v_regla public.tb_compensacion_regla%ROWTYPE;
  v_concepto bigint;
BEGIN
  SELECT id_concepto INTO v_concepto
  FROM public.tb_compensacion_evento_tipo WHERE id = p_id_tipo_evento;
  SELECT a.* INTO v_asignacion
  FROM public.tb_compensacion_asignacion a
  JOIN public.tb_estado es ON es.id = a.id_estado AND UPPER(es.nombre) = 'ACTIVO'
  WHERE a.id_colaborador = p_id_colaborador
    AND a.fecha_inicio <= v_fecha AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
  ORDER BY a.fecha_inicio DESC, a.id DESC LIMIT 1;
  SELECT r.* INTO v_regla
  FROM public.f_private_compensacion_reglas_colaborador_fecha(v_asignacion.id_plan, v_fecha, p_id_colaborador) r
  JOIN public.tb_estado es ON es.id = r.id_estado AND UPPER(es.nombre) = 'ACTIVO'
  WHERE r.id_concepto = v_concepto
    AND (r.id_cargo IS NULL OR r.id_cargo = v_asignacion.id_cargo)
    AND (r.id_sucursal IS NULL OR r.id_sucursal = v_asignacion.id_sucursal)
  ORDER BY ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC, r.id DESC LIMIT 1;
  IF v_regla.id IS NULL OR v_regla.tipo_calculo = 'FORMULA' THEN
    RAISE EXCEPTION 'No hay una tarifa aplicable para registrar esta evidencia';
  END IF;
  RETURN jsonb_build_object(
    'politica_tarifa', 'REGISTRO_V1',
    'validez_calificacion', (SELECT configuracion->'validez_calificacion' FROM public.tb_compensacion_evento_tipo WHERE id=p_id_tipo_evento),
    'fecha_captura_tarifa', statement_timestamp(),
    'id_tipo_evento_registro', p_id_tipo_evento,
    'id_beneficiario_registro', p_id_colaborador,
    'id_asignacion_registro', v_asignacion.id,
    'regla_registro', to_jsonb(v_regla)
  );
END;
$function$
