-- Seleccion multiple por calificacion. Dependencias: 20, 35, 44, 52 y 57.
-- No altera tarifas, estados de aprobacion ni importes.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_calificacion_operacion(p_id bigint)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
  WITH raiz AS (
    SELECT r.* FROM public.tb_operacion_proceso o
    JOIN public.tb_operacion_proceso r ON r.id=coalesce(o.id_operacion_padre,o.id)
    WHERE o.id=p_id
  ), final AS (
    SELECT r.id raiz,r.dni_cliente dni_raiz,r.nombre_cliente cliente_raiz,r.codigo_operacion_deposito_cliente codigo_raiz,
      upper(regexp_replace(btrim(r.tipo_servicio),'[^a-zA-Z0-9]+','_','g')) servicio_raiz,o.*
    FROM raiz r CROSS JOIN LATERAL (
      SELECT op.* FROM public.tb_operacion_proceso op
      WHERE (op.id=r.id OR op.id_operacion_padre=r.id)
        AND coalesce(upper(btrim(op.tipo_flujo_pago_deuda)),'') NOT IN('RETORNO','RETORNO_DIRECTO','SOLICITUD')
      ORDER BY (op.id_operacion_padre IS NOT NULL) DESC,op.id DESC LIMIT 1
    ) o
  )
  SELECT jsonb_build_object('id',o.id,'raiz',o.raiz,
    'codigo',coalesce(nullif(btrim(o.codigo_operacion_deposito_cliente),''),o.codigo_raiz),'dni',coalesce(nullif(btrim(o.dni_cliente),''),btrim(o.dni_raiz)),
    'cliente',coalesce(nullif(btrim(o.nombre_cliente),''),o.cliente_raiz),
    'servicio',CASE WHEN o.servicio_raiz='EFECTIVIZACION' THEN 'Efectivización' ELSE 'Pago Deuda' END,
    'monto',o.monto_deposito_cliente,'fecha',coalesce(o.fecha_deposito_cliente,o.fecha_registro),
    'pagada',true,'estado','Pagado','paso',CASE WHEN o.servicio_raiz='EFECTIVIZACION' THEN NULL ELSE 4 END)
  FROM final o
  WHERE o.servicio_raiz IN('EFECTIVIZACION','PAGO_DEUDA','PAGO_DE_DEUDA')
    AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id)->>'pagada')::boolean,false)
    AND (o.servicio_raiz='EFECTIVIZACION' OR EXISTS(
      SELECT 1 FROM public.tb_operacion_caja c WHERE c.id_operacion_proceso=o.raiz AND c.tipo_origen='PAGO_DEUDA_COMISION'));
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_calificacion_operacion(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificacion_operaciones(p_id_evento bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth AS $$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; dni text; items jsonb; vinculadas jsonb;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id_evento,'CONSULTAR',false);
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento AND categoria='CALIFICACION')
    THEN RAISE EXCEPTION 'El registro no es una calificacion'; END IF;
  dni:=ev.datos->>'cliente_documento';
  IF dni IS NULL OR dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'La calificacion no tiene un DNI valido'; END IF;
  SELECT coalesce(jsonb_agg(r.datos_snapshot||jsonb_build_object('id',r.id_operacion,'vinculada',true) ORDER BY r.id),'[]')
    INTO vinculadas FROM public.tb_compensacion_evento_referencia r WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION';
  IF jsonb_array_length(vinculadas)>0 THEN items:=vinculadas;
  ELSE
    SELECT coalesce(jsonb_agg(d||jsonb_build_object('vinculada',false) ORDER BY (d->>'id')::bigint DESC),'[]') INTO items
    FROM public.tb_operacion_proceso o CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(o.id) d
    WHERE o.id_operacion_padre IS NULL AND btrim(o.dni_cliente)=dni AND d->>'dni'=dni AND d IS NOT NULL;
  END IF;
  RETURN jsonb_build_object('items',items,'dni',dni,'guardadas',jsonb_array_length(vinculadas)>0,
    'puede_guardar',ev.estado_evento IN('BORRADOR','PENDIENTE') AND
      NOT EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=ev.periodo_imputacion AND estado_periodo='CERRADO') AND
      (coalesce((ctx->>'es_super_admin')::boolean,false) OR EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint
        AND (id_rol IN(1,4) OR (id_rol=3 AND ev.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint)))),
    'pancake',(SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1));
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_calificacion_operaciones(bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_calificacion_operaciones(bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_calificacion_operaciones(p_id_evento bigint,p_ids bigint[],p_pancake text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth AS $$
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
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_calificacion_operaciones(bigint,bigint[],text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_calificacion_operaciones(bigint,bigint[],text) TO authenticated;

NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_private_compensacion_calificacion_operacion','f_get_compensacion_calificacion_operaciones','f_post_compensacion_calificacion_operaciones')
ORDER BY n.nspname,p.proname;

-- Inventario de firmas afectadas por Jefatura; no ejecuta DROP.
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_get_compensacion_calificacion_operaciones') ORDER BY n.nspname,p.proname;
