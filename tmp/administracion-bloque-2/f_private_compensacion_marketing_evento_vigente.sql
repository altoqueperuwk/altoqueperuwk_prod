CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_evento_vigente(p_id bigint)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE e public.tb_compensacion_evento%ROWTYPE; tipo text;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 IF e.id IS NULL THEN RETURN false; END IF;
 IF e.datos->>'flujo' IS DISTINCT FROM 'MARKETING_CAPTURA_V1' AND NOT EXISTS(
  SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='DISENO_MARKETING'
  WHERE a.id_colaborador=e.id_colaborador_beneficiario AND (e.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN RETURN true; END IF;
 SELECT codigo INTO tipo FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento;
 IF tipo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') THEN
  PERFORM public.f_private_compensacion_marketing_validar(e.id);
  IF tipo='ALERTA_TEMPRANA' AND e.estado_evento IN('APROBADO','LIQUIDADO') AND e.datos#>>'{revision_marketing,id_concepto_descuento}' IS NULL THEN RETURN false; END IF;
  IF tipo='VIDEO_VIRAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x WHERE x.id<>e.id AND x.id_tipo_evento=e.id_tipo_evento AND x.estado_evento IN('APROBADO','LIQUIDADO')
    AND public.f_private_compensacion_marketing_publicacion(x.datos#>>'{captura,publicacion}')=public.f_private_compensacion_marketing_publicacion(e.datos#>>'{captura,publicacion}') AND (x.fecha_registro,x.id)<(e.fecha_registro,e.id)) THEN RETURN false; END IF;
  IF tipo='ALERTA_TEMPRANA' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x WHERE x.id<>e.id AND x.id_tipo_evento=e.id_tipo_evento AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_colaborador_responsable=e.id_colaborador_responsable
    AND (x.fecha_evento AT TIME ZONE 'America/Lima')::date=(e.fecha_evento AT TIME ZONE 'America/Lima')::date
    AND lower(btrim(x.datos#>>'{captura,conversacion}'))=lower(btrim(e.datos#>>'{captura,conversacion}')) AND (x.fecha_registro,x.id)<(e.fecha_registro,e.id)) THEN RETURN false; END IF;
  RETURN true;
 ELSIF tipo='PROPUESTA_INNOVACION' THEN RETURN public.f_private_compensacion_innovacion_comprobada(p_id);
 ELSIF tipo='REFERIDO' THEN
  RETURN EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro JOIN public.tb_compensacion_referido r ON r.id=ro.id_referido
    JOIN public.tb_operacion_proceso o ON o.id=ro.id_operacion JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
    WHERE ro.id_evento=e.id AND r.estado_referido='VALIDADO' AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id)
      AND public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id)->>'pagada'='true' AND public.f_private_compensacion_referido_elegible(o,r.id_cliente,r.fecha_referencia,
      coalesce(t.configuracion->>'porcentaje_operacion_requerido',t.configuracion->>'tasa_operacion_requerida')::numeric)
      AND ro.monto_operacion_snapshot IS NOT DISTINCT FROM o.monto_deposito_cliente AND ro.porcentaje_operacion_snapshot IS NOT DISTINCT FROM o.comision_servicio
      AND ro.banco_snapshot IS NOT DISTINCT FROM o.nombre_banco_cliente AND ro.fecha_operacion_snapshot IS NOT DISTINCT FROM coalesce(o.fecha_pagado,o.fecha_deposito_cliente,o.fecha_registro));
 ELSIF tipo='TIKTOK_LIVE' AND e.datos->>'flujo' IS DISTINCT FROM 'TIKTOK_CLIENTE_NUEVO_7_DIAS' THEN RETURN false;
 END IF;
 RETURN true;
EXCEPTION WHEN raise_exception OR data_exception THEN RETURN false;
END; $function$
