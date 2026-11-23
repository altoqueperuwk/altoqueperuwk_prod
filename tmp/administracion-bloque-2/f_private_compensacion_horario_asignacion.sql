CREATE OR REPLACE FUNCTION public.f_private_compensacion_horario_asignacion(p_id_asignacion bigint, p_fecha date)
 RETURNS tb_compensacion_jornada
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_jornada public.tb_asistencia_jornada%ROWTYPE;
  v_horario public.tb_compensacion_jornada%ROWTYPE; v_id_jornada bigint; v_zona text;
BEGIN
  SELECT id_jornada INTO v_id_jornada FROM public.tb_compensacion_asignacion WHERE id = p_id_asignacion;
  SELECT * INTO v_jornada FROM public.tb_asistencia_jornada
  WHERE id_asignacion = p_id_asignacion AND fecha = p_fecha;
  IF v_jornada.horario_snapshot IS NOT NULL THEN
    SELECT * INTO v_horario FROM jsonb_populate_record(NULL::public.tb_compensacion_jornada, v_jornada.horario_snapshot);
    RETURN v_horario;
  END IF;
  v_horario := public.f_private_compensacion_jornada_fecha(v_id_jornada,p_fecha);
  -- Compatibilidad: horas ya programadas prevalecen sobre el catalogo.
  SELECT zona_horaria INTO v_zona FROM public.tb_asistencia_carga WHERE id = v_jornada.id_carga;
  v_zona := COALESCE(v_zona,'America/Lima');
  IF v_jornada.entrada_programada IS NOT NULL THEN
    v_horario.hora_entrada := (v_jornada.entrada_programada AT TIME ZONE v_zona)::time;
  END IF;
  IF v_jornada.salida_programada IS NOT NULL THEN
    v_horario.hora_salida := (v_jornada.salida_programada AT TIME ZONE v_zona)::time;
  END IF;
  IF v_jornada.entrada_programada IS NOT NULL AND v_jornada.salida_programada IS NOT NULL THEN
    v_horario.cruza_medianoche := (v_jornada.salida_programada AT TIME ZONE v_zona)::date
      > (v_jornada.entrada_programada AT TIME ZONE v_zona)::date;
  END IF;
  RETURN v_horario;
END;
$function$
