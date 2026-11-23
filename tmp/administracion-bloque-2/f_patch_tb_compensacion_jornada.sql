CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_jornada(p_id bigint, p_codigo character varying DEFAULT NULL::character varying, p_nombre character varying DEFAULT NULL::character varying, p_modalidad character varying DEFAULT NULL::character varying, p_hora_entrada time without time zone DEFAULT NULL::time without time zone, p_hora_salida time without time zone DEFAULT NULL::time without time zone, p_minutos_tolerancia integer DEFAULT NULL::integer, p_minutos_descanso integer DEFAULT NULL::integer, p_dias_semana smallint[] DEFAULT NULL::smallint[], p_cruza_medianoche boolean DEFAULT NULL::boolean, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_antes public.tb_compensacion_jornada%ROWTYPE;
  v_despues public.tb_compensacion_jornada%ROWTYPE;
  v_desde date := (statement_timestamp() AT TIME ZONE 'America/Lima')::date;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_antes FROM public.tb_compensacion_jornada WHERE id = p_id FOR UPDATE;
  IF v_antes.id IS NULL THEN
    RAISE EXCEPTION 'La jornada no existe';
  END IF;

  UPDATE public.tb_compensacion_jornada
  SET codigo = CASE WHEN p_codigo IS NULL THEN codigo ELSE UPPER(TRIM(p_codigo)) END,
      nombre = CASE WHEN p_nombre IS NULL THEN nombre ELSE TRIM(p_nombre) END,
      modalidad = CASE WHEN p_modalidad IS NULL THEN modalidad ELSE UPPER(TRIM(p_modalidad)) END,
      hora_entrada = COALESCE(p_hora_entrada, hora_entrada),
      hora_salida = COALESCE(p_hora_salida, hora_salida),
      minutos_tolerancia = COALESCE(p_minutos_tolerancia, minutos_tolerancia),
      minutos_descanso = COALESCE(p_minutos_descanso, minutos_descanso),
      dias_semana = COALESCE(p_dias_semana, dias_semana),
      cruza_medianoche = COALESCE(p_cruza_medianoche, cruza_medianoche),
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id RETURNING * INTO v_despues;

  IF (to_jsonb(v_antes) - ARRAY['id_usuario','fecha_actualizacion','fecha_registro'])
     IS DISTINCT FROM (to_jsonb(v_despues) - ARRAY['id_usuario','fecha_actualizacion','fecha_registro']) THEN
    IF EXISTS (SELECT 1 FROM public.tb_compensacion_periodo pe
      WHERE v_desde BETWEEN pe.fecha_inicio AND pe.fecha_fin
        AND pe.estado_periodo IN ('APROBADO','CERRADO')) THEN
      RAISE EXCEPTION 'El periodo de aplicacion del horario ya esta aprobado o cerrado';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.tb_compensacion_jornada_vigencia WHERE id_jornada = p_id) THEN
      INSERT INTO public.tb_compensacion_jornada_vigencia(id_jornada,fecha_desde,horario_snapshot,id_usuario)
      VALUES (p_id,'-infinity'::date,to_jsonb(v_antes),v_id_actor);
    END IF;
    INSERT INTO public.tb_compensacion_jornada_vigencia(id_jornada,fecha_desde,horario_snapshot,id_usuario)
    VALUES (p_id,v_desde,to_jsonb(v_despues),v_id_actor);
  END IF;

  RETURN (
    SELECT to_jsonb(j)
    FROM public.tb_compensacion_jornada j
    WHERE j.id = p_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe una jornada con ese codigo';
END;
$function$
