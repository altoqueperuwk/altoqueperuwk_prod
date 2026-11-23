CREATE OR REPLACE FUNCTION public.f_get_compensacion_meta_sede_revisiones(p_mes date, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; usuario bigint; resultado jsonb;
BEGIN
  usuario:=public.f_private_compensacion_safetypay_usuario();
  IF NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=usuario AND id_rol=3) THEN
    RAISE EXCEPTION 'El resultado de revision corresponde a Jefatura'; END IF;
  ctx:=public.f_private_compensacion_contexto('BONO:META_SEDE_SAFETYPAY','CONSULTAR');
  IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN
    RAISE EXCEPTION 'Mes o paginacion invalida'; END IF;
  WITH propias AS MATERIALIZED (
    SELECT ev.id,ev.estado_evento estado,ev.descripcion motivo,ev.fecha_registro fecha_solicitud,
      ev.importe_aprobado,rev.comentario respuesta,rev.decision,rev.fecha_revision fecha_respuesta,u.nombre revisor
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento AND t.codigo='META_SEDE_SAFETYPAY'
    LEFT JOIN LATERAL(SELECT r.* FROM public.tb_compensacion_evento_revision r
      WHERE r.id_evento=ev.id AND r.decision IN('APROBADO','RECHAZADO','OBSERVADO','ANULADO')
      ORDER BY r.numero_paso DESC,r.id DESC LIMIT 1) rev ON true
    LEFT JOIN public.tb_usuario u ON u.id=rev.id_usuario_revisor
    WHERE ev.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint
      AND ev.periodo_imputacion=date_trunc('month',p_mes)::date
  ), pagina AS(SELECT * FROM propias ORDER BY fecha_solicitud DESC,id DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
  SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY fecha_solicitud DESC,id DESC) FROM pagina p),'[]'::jsonb),
    'total',(SELECT count(*) FROM propias),'pagina',p_pagina,'tamano',p_tamano) INTO resultado;
  RETURN resultado;
END;
$function$
