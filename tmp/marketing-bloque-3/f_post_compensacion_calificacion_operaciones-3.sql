CREATE OR REPLACE FUNCTION public.f_post_compensacion_calificacion_operaciones(p_id_evento bigint, p_ids bigint[], p_pancake text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; listado jsonb; d jsonb; ids bigint[]; anteriores bigint[]; snapshots jsonb:='[]'; operacion bigint; dni text; enlace text;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id_evento,'CONSULTAR',true);
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento FOR UPDATE;
  listado:=public.f_get_compensacion_calificacion_operaciones(p_id_evento);
  IF NOT coalesce((listado->>'puede_guardar')::boolean,false) THEN RAISE EXCEPTION 'La calificacion no admite cambios'; END IF;
  IF p_ids IS NULL OR cardinality(p_ids)=0 OR array_position(p_ids,NULL) IS NOT NULL THEN RAISE EXCEPTION 'Selecciona al menos una operacion'; END IF;
  SELECT array_agg(DISTINCT n ORDER BY n) INTO ids FROM unnest(p_ids) n;
  SELECT array_agg(DISTINCT id_operacion ORDER BY id_operacion) INTO anteriores FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='OPERACION';
  IF anteriores IS NOT NULL AND anteriores IS DISTINCT FROM ids THEN RAISE EXCEPTION 'Las operaciones ya fueron guardadas; consulta Visualizar'; END IF;
  dni:=listado->>'dni'; enlace:=nullif(btrim(p_pancake),'');
  IF enlace IS NOT NULL AND (length(enlace)>250 OR enlace !~ '^https://[^[:space:]]+$') THEN RAISE EXCEPTION 'Ingresa un enlace HTTPS valido de Pancake'; END IF;
  IF enlace IS NOT NULL AND listado->>'pancake' IS NOT NULL AND enlace IS DISTINCT FROM listado->>'pancake' THEN RAISE EXCEPTION 'Ya existe una conversacion vinculada'; END IF;
  -- Serializa la seleccion y revalida cada operacion antes de insertar cualquiera.
  PERFORM 1 FROM public.tb_operacion_proceso WHERE id IN(SELECT unnest(ids)) OR id IN(SELECT coalesce(id_operacion_padre,id) FROM public.tb_operacion_proceso WHERE id=ANY(ids)) ORDER BY id FOR UPDATE;
  FOREACH operacion IN ARRAY ids LOOP
    d:=public.f_private_compensacion_calificacion_operacion(operacion);
    IF d IS NULL OR (d->>'id')::bigint IS DISTINCT FROM operacion OR d->>'dni' IS DISTINCT FROM dni THEN
      RAISE EXCEPTION 'Operacion no disponible: debe ser del mismo DNI, Efectivizacion pagada o Pago Deuda con paso 4 completado'; END IF;
    snapshots:=snapshots||jsonb_build_array(d);
  END LOOP;
  INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,datos_snapshot,id_usuario)
    SELECT ev.id,'OPERACION',(s->>'id')::bigint,s,(ctx->>'id_usuario')::bigint FROM jsonb_array_elements(snapshots) s
    WHERE NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='OPERACION' AND id_operacion=(s->>'id')::bigint);
  IF enlace IS NOT NULL THEN
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,identificador_externo,id_usuario)
      SELECT ev.id,'PANCAKE',enlace,(ctx->>'id_usuario')::bigint
      WHERE NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE');
  END IF;
  UPDATE public.tb_compensacion_evento SET fecha_actualizacion=clock_timestamp(),datos=datos||jsonb_build_object(
    'trazabilidad_operacion',snapshots->0,'trazabilidad_operaciones',snapshots,'trazabilidad_usuario',(ctx->>'id_usuario')::bigint) WHERE id=ev.id;
  RETURN jsonb_build_object('guardadas',true,'cantidad',cardinality(ids));
END;
$function$
