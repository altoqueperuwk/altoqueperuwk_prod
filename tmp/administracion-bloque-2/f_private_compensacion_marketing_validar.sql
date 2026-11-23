CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_validar(p_evento bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE e public.tb_compensacion_evento%ROWTYPE; t text; camp public.tb_compensacion_marketing_campana%ROWTYPE; cfg jsonb; op jsonb; anterior timestamptz; pago timestamptz;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_evento;
 SELECT codigo INTO t FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento;
 IF e.id IS NULL OR e.datos->>'flujo' IS DISTINCT FROM 'MARKETING_CAPTURA_V1' THEN RAISE EXCEPTION 'El caso requiere captura de Marketing trazable'; END IF;
 IF coalesce(jsonb_array_length(e.evidencia),0)=0 THEN RAISE EXCEPTION 'Adjunta evidencia antes de revisar'; END IF;
 IF t IN('VIDEO_VIRAL','RECUPERACION_CLIENTE') THEN
  SELECT * INTO camp FROM public.tb_compensacion_marketing_campana WHERE id=(e.datos#>>'{captura,campana_id}')::bigint AND id_colaborador=e.id_colaborador_beneficiario;
  IF camp.id IS NULL THEN RAISE EXCEPTION 'Campana no disponible'; END IF;
 END IF;
 IF t='VIDEO_VIRAL' THEN
  cfg:=e.criterios_validacion_snapshot#>'{regla_registro,configuracion}';
  IF cfg->>'vistas_minimas' IS NULL OR cfg->>'reacciones_minimas' IS NULL OR cfg->>'comentarios_minimos' IS NULL THEN RAISE EXCEPTION 'Falta la configuracion de metricas'; END IF;
  IF date_trunc('month',e.fecha_evento AT TIME ZONE 'America/Lima') IS DISTINCT FROM date_trunc('month',(e.datos->>'fecha_medicion')::timestamptz AT TIME ZONE 'America/Lima') THEN RAISE EXCEPTION 'La medicion debe corresponder al mes de publicacion'; END IF;
  IF (e.datos#>>'{captura,vistas}')::bigint<(cfg->>'vistas_minimas')::bigint OR (e.datos#>>'{captura,likes}')::bigint<(cfg->>'reacciones_minimas')::bigint
   OR (e.datos#>>'{captura,comentarios}')::bigint<(cfg->>'comentarios_minimos')::bigint THEN RAISE EXCEPTION 'El video aun no cumple los tres minimos'; END IF;
  RETURN jsonb_build_object('tipo',t,'campana',camp.id,'metricas',cfg);
 ELSIF t='RECUPERACION_CLIENTE' THEN
  op:=public.f_private_compensacion_marketing_operacion((e.datos#>>'{captura,operacion_id}')::bigint,e.datos#>>'{captura,dni}');
  IF op IS NULL OR op->>'pagada'<>'true' THEN RAISE EXCEPTION 'La operacion final debe estar pagada'; END IF;
  pago:=(op->>'fecha_pago')::timestamptz;
  IF date_trunc('month',e.fecha_evento AT TIME ZONE 'America/Lima') IS DISTINCT FROM date_trunc('month',pago AT TIME ZONE 'America/Lima') THEN RAISE EXCEPTION 'La recuperacion debe imputarse al mes del pago'; END IF;
  IF camp.fecha_registro>pago OR camp.fecha_inicio>(pago AT TIME ZONE 'America/Lima')::date THEN RAISE EXCEPTION 'La campana debe estar registrada antes del retorno'; END IF;
  SELECT max((d->>'fecha_pago')::timestamptz) INTO anterior FROM public.tb_operacion_proceso o
  CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) d
  WHERE o.id_cliente=(op->>'id_cliente')::bigint AND o.id<>(op->>'id')::bigint AND d->>'pagada'='true' AND (d->>'fecha_pago')::timestamptz<pago;
  IF anterior IS NULL OR pago-anterior<=interval '60 days' THEN RAISE EXCEPTION 'Requiere historial previo y mas de 60 dias sin operar'; END IF;
  RETURN jsonb_build_object('tipo',t,'operacion',op,'pago_anterior',anterior,'dias_inactivo',extract(epoch from pago-anterior)/86400);
 ELSIF t='ALERTA_TEMPRANA' THEN
  IF e.datos#>>'{captura,motivo_tipo}'='CHAT_SIN_RESPUESTA' AND e.fecha_registro-(e.datos#>>'{captura,desde}')::timestamptz<=interval '20 minutes' THEN RAISE EXCEPTION 'El chat debe superar veinte minutos sin respuesta al reportar'; END IF;
  RETURN jsonb_build_object('tipo',t,'responsable',e.id_colaborador_responsable,'requiere_confirmacion_humana',true);
 ELSE RAISE EXCEPTION 'Concepto de Marketing invalido'; END IF;
END; $function$
