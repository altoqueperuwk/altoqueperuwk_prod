CREATE OR REPLACE FUNCTION public.f_get_compensacion_atc_descuentos(p_codigo text, p_mes date, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; items jsonb; total bigint;
BEGIN
  ctx:=public.f_private_compensacion_contexto('MIS_BONOS','CONSULTAR');
  IF ctx->>'alcance'<>'PROPIO' OR NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=4)
    THEN RAISE EXCEPTION 'Consulta exclusiva del perfil personal ATC'; END IF;
  IF p_codigo IS NULL OR p_codigo NOT IN('ATC_ERROR_DATOS','ATC_ABANDONO_CHAT','ATC_MAL_FLUJO','ATC_PROCESO_AIRE','ATC_ERROR_REGISTRO','ATC_UNIFORME','ATC_INDISCIPLINA')
    THEN RAISE EXCEPTION 'Concepto de descuento no permitido'; END IF;
  IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100)
    THEN RAISE EXCEPTION 'Periodo o paginacion invalida'; END IF;
  SELECT count(*) INTO total FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
    WHERE ev.id_colaborador_responsable=(ctx->>'id_colaborador')::bigint AND pt.codigo=p_codigo
      AND ev.estado_evento<>'BORRADOR'
      AND ev.fecha_evento>=date_trunc('month',p_mes)::timestamp AT TIME ZONE 'America/Lima'
      AND ev.fecha_evento<(date_trunc('month',p_mes)+interval '1 month')::timestamp AT TIME ZONE 'America/Lima';
  SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.fecha DESC,q.id DESC),'[]'::jsonb) INTO items FROM (
    SELECT ev.id,ev.fecha_evento fecha,ev.descripcion motivo,ev.estado_evento estado,
      CASE WHEN ev.estado_evento IN('APROBADO','LIQUIDADO') THEN ev.importe_aprobado END importe
    FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
    WHERE ev.id_colaborador_responsable=(ctx->>'id_colaborador')::bigint AND pt.codigo=p_codigo
      AND ev.estado_evento<>'BORRADOR'
      AND ev.fecha_evento>=date_trunc('month',p_mes)::timestamp AT TIME ZONE 'America/Lima'
      AND ev.fecha_evento<(date_trunc('month',p_mes)+interval '1 month')::timestamp AT TIME ZONE 'America/Lima'
    ORDER BY ev.fecha_evento DESC,ev.id DESC LIMIT p_tamano OFFSET ((p_pagina::bigint-1)*p_tamano)
  ) q;
  RETURN jsonb_build_object('items',items,'total',total);
END;
$function$
