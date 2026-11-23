CREATE OR REPLACE FUNCTION public.f_post_compensacion_parametros_guardar(p_id_plan_version bigint, p_cambios jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_item jsonb;
  v_id bigint;
  v_tipo text;
  v_estado text;
  v_actual text;
  v_valor text;
  v_anterior text;
  v_calculo text;
  v_cantidad integer := 0;
BEGIN
  PERFORM public.f_private_compensacion_contexto('CONFIGURACION', 'CONFIGURAR');
  IF p_cambios IS NULL OR jsonb_typeof(p_cambios) <> 'array' THEN
    RAISE EXCEPTION 'Los cambios deben ser una lista';
  END IF;
  IF jsonb_array_length(p_cambios) > 1000 THEN
    RAISE EXCEPTION 'Demasiados parametros en una solicitud';
  END IF;

  SELECT pv.estado_version INTO v_estado
  FROM public.tb_compensacion_plan_version pv
  JOIN public.tb_compensacion_plan p ON p.id = pv.id_plan
  WHERE pv.id = p_id_plan_version
    AND p.codigo = 'PLAN_COMPENSACIONES_GENERAL'
  FOR UPDATE OF pv;
  IF NOT FOUND OR v_estado <> 'BORRADOR' THEN
    RAISE EXCEPTION 'La configuracion ya no es editable. Actualiza la pantalla';
  END IF;
  IF EXISTS (
    SELECT 1 FROM jsonb_array_elements(p_cambios) x
    GROUP BY x->>'tipo', x->>'id' HAVING count(*) > 1
  ) THEN
    RAISE EXCEPTION 'Un parametro no puede enviarse dos veces';
  END IF;

  FOR v_item IN
    SELECT x FROM jsonb_array_elements(p_cambios) x
    ORDER BY x->>'tipo', (x->>'id')::bigint
  LOOP
    v_tipo := v_item->>'tipo';
    v_id := (v_item->>'id')::bigint;
    v_valor := NULLIF(btrim(v_item->>'valor'), '');
    v_anterior := NULLIF(btrim(v_item->>'anterior'), '');
    v_actual := NULL;
    IF v_id IS NULL OR v_valor IS NULL OR v_anterior IS NULL THEN
      RAISE EXCEPTION 'Completa el valor y su referencia anterior';
    END IF;

    CASE v_tipo
      WHEN 'REGLA' THEN
        SELECT CASE WHEN r.tipo_calculo = 'PORCENTAJE' THEN r.porcentaje ELSE r.monto END::text,
               r.tipo_calculo INTO v_actual, v_calculo
        FROM public.tb_compensacion_regla r
        WHERE r.id = v_id AND r.id_plan_version = p_id_plan_version
          AND r.tipo_calculo <> 'FORMULA'
          AND COALESCE(r.configuracion->>'metodo_extra', '') <> 'RECARGO_TRAMOS'
        FOR UPDATE;
      WHEN 'META' THEN
        SELECT m.valor_meta::text INTO v_actual
        FROM public.tb_compensacion_meta_sede m
        WHERE m.id = v_id AND m.id_plan_version = p_id_plan_version FOR UPDATE;
      WHEN 'PENALIDAD' THEN
        SELECT p.monto_referencia::text INTO v_actual
        FROM public.tb_compensacion_penalidad_tipo p
        WHERE p.id = v_id AND p.id_plan_version = p_id_plan_version
          AND p.monto_referencia > 0 FOR UPDATE;
      WHEN 'ENTRADA', 'SALIDA', 'TOLERANCIA', 'REFRIGERIO' THEN
        SELECT CASE v_tipo
          WHEN 'ENTRADA' THEN to_char(j.hora_entrada, 'HH24:MI')
          WHEN 'SALIDA' THEN to_char(j.hora_salida, 'HH24:MI')
          WHEN 'TOLERANCIA' THEN j.minutos_tolerancia::text
          ELSE j.minutos_descanso::text END INTO v_actual
        FROM public.tb_compensacion_jornada j WHERE j.id = v_id FOR UPDATE;
      ELSE
        RAISE EXCEPTION 'Parametro no permitido';
    END CASE;
    IF v_actual IS NULL THEN
      RAISE EXCEPTION 'El parametro no existe o no pertenece a esta configuracion';
    END IF;

    IF v_tipo IN ('ENTRADA', 'SALIDA') THEN
      IF v_valor !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$'
         OR v_anterior !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' THEN
        RAISE EXCEPTION 'El horario debe tener formato HH:MM';
      END IF;
      IF v_actual <> v_anterior THEN
        RAISE EXCEPTION 'Otro usuario cambio este parametro. Actualiza antes de guardar';
      END IF;
      IF v_actual = v_valor THEN CONTINUE; END IF;
      PERFORM public.f_patch_tb_compensacion_jornada(
        p_id => v_id,
        p_hora_entrada => CASE WHEN v_tipo = 'ENTRADA' THEN v_valor::time ELSE NULL END,
        p_hora_salida => CASE WHEN v_tipo = 'SALIDA' THEN v_valor::time ELSE NULL END
      );
    ELSE
      IF v_valor !~ '^[0-9]+([.][0-9]+)?$' OR v_anterior !~ '^[0-9]+([.][0-9]+)?$' THEN
        RAISE EXCEPTION 'El importe debe ser un numero no negativo';
      END IF;
      IF v_actual::numeric <> v_anterior::numeric THEN
        RAISE EXCEPTION 'Otro usuario cambio este parametro. Actualiza antes de guardar';
      END IF;
      IF v_actual::numeric = v_valor::numeric THEN CONTINUE; END IF;
      CASE v_tipo
        WHEN 'REGLA' THEN
          IF v_calculo = 'PORCENTAJE' AND v_valor::numeric > 100 THEN
            RAISE EXCEPTION 'El porcentaje no puede superar 100';
          END IF;
          PERFORM public.f_patch_tb_compensacion_regla(
            p_id => v_id,
            p_monto => CASE WHEN v_calculo <> 'PORCENTAJE' THEN v_valor::numeric ELSE NULL END,
            p_porcentaje => CASE WHEN v_calculo = 'PORCENTAJE' THEN v_valor::numeric ELSE NULL END
          );
        WHEN 'META' THEN
          PERFORM public.f_patch_tb_compensacion_meta_sede(p_id => v_id, p_valor_meta => v_valor::numeric);
        WHEN 'PENALIDAD' THEN
          PERFORM public.f_patch_tb_compensacion_penalidad_tipo(p_id => v_id, p_monto_referencia => v_valor::numeric);
        ELSE
          IF v_valor::numeric > 1440 OR v_valor::numeric <> trunc(v_valor::numeric) THEN
            RAISE EXCEPTION 'Los minutos deben ser enteros entre 0 y 1440';
          END IF;
          PERFORM public.f_patch_tb_compensacion_jornada(
            p_id => v_id,
            p_minutos_tolerancia => CASE WHEN v_tipo = 'TOLERANCIA' THEN v_valor::integer ELSE NULL END,
            p_minutos_descanso => CASE WHEN v_tipo = 'REFRIGERIO' THEN v_valor::integer ELSE NULL END
          );
      END CASE;
    END IF;
    v_cantidad := v_cantidad + 1;
  END LOOP;
  RETURN jsonb_build_object('parametros_guardados', v_cantidad);
END;
$function$
