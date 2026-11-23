CREATE OR REPLACE FUNCTION public.f_get_compensacion_facturacion_auditoria(p_desde date, p_hasta date, p_estado character varying DEFAULT NULL::character varying, p_dni character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE ctx jsonb; resultado jsonb;
BEGIN
  ctx:=public.f_private_compensacion_facturacion_auditoria_contexto('CONSULTAR');
  IF p_desde IS NULL OR p_hasta IS NULL OR p_hasta<p_desde OR p_hasta-p_desde>366 THEN RAISE EXCEPTION 'Rango de fechas invalido (maximo 366 dias)'; END IF;
  IF p_dni IS NOT NULL AND p_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'DNI invalido'; END IF;
  IF p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100)
    OR (p_estado IS NOT NULL AND p_estado NOT IN('PENDIENTE','APROBADO','RECHAZADO','LIQUIDADO')) THEN
    RAISE EXCEPTION 'Estado o paginacion invalida'; END IF;
  WITH base AS (
    SELECT e.*,t.codigo tipo,c.nombre_completo beneficiario,
      (e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(e.id)) requiere_revision,
      coalesce(e.datos->'operacion'->>'cliente','Sin operacion vinculada') cliente,
      (SELECT jsonb_agg(to_jsonb(r) ORDER BY r.numero_paso) FROM public.tb_compensacion_evento_revision r WHERE r.id_evento=e.id) revisiones
    FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
    JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario
    WHERE e.datos->>'flujo'='FACTURACION_AUDITORIA_V1' AND t.categoria='AUDITORIA_PAGO'
      AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA')
      AND ((ctx->>'es_admin')::boolean OR (e.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint AND e.id_usuario_registra=(ctx->>'id_usuario')::bigint))
      AND e.fecha_evento>=(p_desde::timestamp AT TIME ZONE 'America/Lima') AND e.fecha_evento<((p_hasta+1)::timestamp AT TIME ZONE 'America/Lima')
      AND (p_estado IS NULL OR e.estado_evento=p_estado) AND (p_dni IS NULL OR e.datos->>'cliente_documento'=p_dni)
  ), pag AS (SELECT base.*,
      public.f_private_compensacion_facturacion_auditoria_operacion(
        (datos->'operacion'->>'id')::bigint,datos->>'cliente_documento') operacion_actual FROM base ORDER BY fecha_evento DESC,id DESC
    LIMIT least(greatest(coalesce(p_tamano,20),1),100) OFFSET (greatest(coalesce(p_pagina,1),1)-1)*least(greatest(coalesce(p_tamano,20),1),100))
  SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(to_jsonb(pag) ORDER BY fecha_evento DESC,id DESC) FROM pag),'[]'::jsonb),
    'total',(SELECT count(*) FROM base),'pendientes',(SELECT count(*) FROM base WHERE estado_evento='PENDIENTE' OR requiere_revision),
    'aprobado',(SELECT coalesce(sum(importe_aprobado),0) FROM base WHERE estado_evento IN('APROBADO','LIQUIDADO') AND NOT requiere_revision)) INTO resultado;
  RETURN resultado;
END;
$function$
