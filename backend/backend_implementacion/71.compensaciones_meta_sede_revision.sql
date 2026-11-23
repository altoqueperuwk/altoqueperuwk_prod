-- Solicitud y resultado propios de Jefatura. Reutiliza el evento y su revision.
-- Dependencias: 27,48,70. Sin tablas nuevas ni cambios de tarifas.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_meta_sede_revision(p_mes date,p_motivo text,p_enlace text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth
AS $$
DECLARE ctx jsonb; usuario bigint; asignacion public.tb_compensacion_asignacion%ROWTYPE;
  mes date:=date_trunc('month',p_mes)::date; fecha date; tipo bigint; creado jsonb; evidencia jsonb;
BEGIN
  usuario:=public.f_private_compensacion_safetypay_usuario();
  IF NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=usuario AND id_rol=3) THEN
    RAISE EXCEPTION 'La solicitud de revision corresponde a Jefatura'; END IF;
  ctx:=public.f_private_compensacion_contexto('BONO:META_SEDE_SAFETYPAY','REGISTRAR');
  IF mes IS NULL OR nullif(btrim(p_motivo),'') IS NULL THEN RAISE EXCEPTION 'Indica el mes y el motivo de revision'; END IF;
  IF nullif(btrim(p_enlace),'') IS NOT NULL AND btrim(p_enlace)!~ '^https://[^[:space:]]+$' THEN
    RAISE EXCEPTION 'El enlace de sustento debe ser HTTPS'; END IF;
  fecha:=least((now() AT TIME ZONE 'America/Lima')::date,(mes+interval '1 month - 1 day')::date);
  IF fecha<mes THEN RAISE EXCEPTION 'No se puede solicitar revision de un mes futuro'; END IF;
  SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE a.id_colaborador=(ctx->>'id_colaborador')::bigint AND a.id_sucursal=(ctx->>'id_sucursal_alcance')::bigint
      AND a.fecha_inicio<=fecha AND (a.fecha_fin IS NULL OR a.fecha_fin>=fecha)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  IF asignacion.id IS NULL THEN RAISE EXCEPTION 'No tienes asignacion de Jefatura para este mes'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended('meta-sede-revision:'||asignacion.id_colaborador||':'||mes,0));
  SELECT id INTO tipo FROM public.tb_compensacion_evento_tipo WHERE codigo='META_SEDE_SAFETYPAY';
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento WHERE id_tipo_evento=tipo
    AND id_colaborador_beneficiario=asignacion.id_colaborador AND periodo_imputacion=mes
    AND estado_evento IN('BORRADOR','PENDIENTE','APROBADO','LIQUIDADO')) THEN
    RAISE EXCEPTION 'Ya tienes una solicitud en curso o un bono aprobado para este mes; consulta Resultado'; END IF;
  -- El motivo es una declaracion del solicitante, nunca una verificacion de chats.
  evidencia:=jsonb_build_array(jsonb_build_object('tipo','SOLICITUD_REVISION','descripcion',btrim(p_motivo)));
  IF nullif(btrim(p_enlace),'') IS NOT NULL THEN evidencia:=evidencia||jsonb_build_array(jsonb_build_object('tipo','ENLACE','url',btrim(p_enlace))); END IF;
  creado:=public.f_post_tb_compensacion_evento(
    p_id_tipo_evento:=tipo,p_fecha_evento:=(fecha+time '12:00') AT TIME ZONE 'America/Lima',
    p_id_colaborador_beneficiario:=asignacion.id_colaborador,p_id_sucursal_origen:=asignacion.id_sucursal,
    p_periodo_imputacion:=mes,p_titulo:='Solicitud de Revision del Bono SafetyPay',
    p_descripcion:=btrim(p_motivo),p_datos:=jsonb_build_object('flujo','SOLICITUD_META_SEDE_V1'),
    p_evidencia:=evidencia);
  PERFORM public.f_post_tb_compensacion_evento_enviar((creado->>'id')::bigint,btrim(p_motivo));
  RETURN jsonb_build_object('id',creado->'id','estado','PENDIENTE');
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_meta_sede_revisiones(p_mes date,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth
AS $$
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
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_meta_sede_revision(date,text,text),
  public.f_get_compensacion_meta_sede_revisiones(date,integer,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_meta_sede_revision(date,text,text),
  public.f_get_compensacion_meta_sede_revisiones(date,integer,integer) TO authenticated;
NOTIFY pgrst,'reload schema';

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_post_compensacion_meta_sede_revision','f_get_compensacion_meta_sede_revisiones')
ORDER BY n.nspname,p.proname;
