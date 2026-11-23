-- 127. Filtros de Registro Nuevo separados: Nombre Cliente y Nombre Colaborador. Aplicar despues de SQL100.
-- Agrega p_nombre_cliente y p_colaborador (opcionales) a las dos consultas; p_documento conserva su comportamiento.
BEGIN;

DROP FUNCTION IF EXISTS public.f_get_compensacion_clientes_nuevos(date,integer,integer,bigint,text,text,date,date);
DROP FUNCTION IF EXISTS public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date);

CREATE OR REPLACE FUNCTION public.f_get_compensacion_clientes_nuevos(p_mes date, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20, p_tipo_documento bigint DEFAULT NULL::bigint, p_documento text DEFAULT ''::text, p_estado text DEFAULT ''::text, p_desde date DEFAULT NULL::date, p_hasta date DEFAULT NULL::date, p_nombre_cliente text DEFAULT ''::text, p_colaborador text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE es_admin boolean; usuario bigint; resultado jsonb; ctx jsonb; es_jefe boolean; es_pagos boolean;
BEGIN
  ctx:=public.f_private_compensacion_atencion_contexto();
 IF coalesce((ctx->>'es_admin')::boolean,false) THEN usuario:=(ctx->>'id_usuario')::bigint;
 ELSE usuario:=public.f_private_compensacion_cliente_nuevo_usuario(); END IF;
 SELECT id_rol=1 OR coalesce(flag_super_admin,false) INTO es_admin FROM public.tb_usuario WHERE id=usuario;
  ctx:=public.f_private_compensacion_atencion_contexto()||jsonb_build_object('id_colaborador',
    (SELECT id FROM public.tb_compensacion_colaborador WHERE id_usuario=usuario LIMIT 1));
  SELECT id_rol=3 AND NOT coalesce(flag_super_admin,false) INTO es_jefe FROM public.tb_usuario WHERE id=usuario;
  SELECT id_rol=2 INTO es_pagos FROM public.tb_usuario WHERE id=usuario;
  IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Consulta o paginacion invalida'; END IF;
  IF p_tipo_documento IS NOT NULL AND p_tipo_documento NOT IN(1,2) THEN RAISE EXCEPTION 'Tipo de documento invalido'; END IF;
  IF coalesce(p_estado,'') NOT IN('','ESPERANDO_OPERACION','OPERACION_PENDIENTE','BONO_HABILITADO','BLOQUEADO','EN_REVISION','PENDIENTE_APROBACION','APROBADO','RECHAZADO','REQUIERE_REVISION') THEN RAISE EXCEPTION 'Estado invalido'; END IF;
  IF p_desde IS NOT NULL AND p_hasta IS NOT NULL AND p_desde>p_hasta THEN RAISE EXCEPTION 'Desde no puede ser posterior a Hasta'; END IF;
  WITH clientes AS MATERIALIZED (
    SELECT c.id,(SELECT id FROM public.tb_compensacion_colaborador WHERE id_usuario=c.id_usuario LIMIT 1) id_colaborador,c.nombre,c.numero_documento documento,c.tipo_documento,c.celular,c.id_comunidad,c.fecha_registro,
      (SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id_usuario=c.id_usuario LIMIT 1) registrado_por,
      c.id_usuario=usuario propio,
      c.id_usuario=usuario AND now()<=c.fecha_registro+interval '168 hours' AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id_cliente=c.id OR regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g')=c.numero_documento) puede_editar,
      c.fecha_registro+interval '168 hours' vence,
      CASE WHEN pagada.id IS NOT NULL AND bono.id_regla IS NULL THEN 'EN_REVISION'
        WHEN pagada.id IS NOT NULL THEN 'BONO_HABILITADO'
        WHEN EXISTS(SELECT 1 FROM public.tb_operacion_proceso x
          WHERE x.id_cliente=c.id AND x.fecha_pagado IS NULL AND upper(btrim(x.nombre_estado))='PAGADO'
            AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(x.id)->>'es_final')::boolean) THEN 'EN_REVISION'
        WHEN now()>c.fecha_registro+interval '168 hours' THEN 'BLOQUEADO'
        WHEN pendiente.id IS NOT NULL THEN 'OPERACION_PENDIENTE' ELSE 'ESPERANDO_OPERACION' END estado,
      coalesce(pagada.codigo_operacion_deposito_cliente,pendiente.codigo_operacion_deposito_cliente) operacion,
      coalesce(pagada.id,pendiente.id) id_operacion,
      coalesce(pagada.tipo_servicio,pendiente.tipo_servicio) servicio,
      coalesce(pagada.monto_deposito_cliente,pendiente.monto_deposito_cliente) monto,
      coalesce(pagada.estado_operacion,pendiente.estado_operacion,'Sin operación') estado_operacion,
      pagada.fecha_efectiva,
      CASE WHEN pagada.id IS NULL THEN 0::numeric ELSE bono.ganancia END ganancia,
      CASE WHEN canal.es_live THEN 'TIKTOK_LIVE' WHEN EXISTS(
 SELECT 1 FROM public.tb_compensacion_referido r JOIN public.tb_compensacion_evento e ON e.id=r.id_evento
 WHERE r.id_cliente=c.id AND e.datos->>'cliente_creado_en_referido'='true'
 AND e.id_usuario_registra=c.id_usuario) THEN 'REFERIDO' ELSE 'GENERAL' END canal,
      bono.id_regla, 'COMISION_REGISTRO_EFECTIVIZACION'::text concepto_codigo
    FROM public.tb_cliente c
    CROSS JOIN LATERAL (SELECT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=ev.id AND ref.id_cliente=c.id
      JOIN public.tb_compensacion_colaborador col ON col.id=ev.id_colaborador_beneficiario AND col.id_usuario=c.id_usuario
      WHERE ev.fuente='CLIENTE' AND ev.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS'
    ) es_live) canal
    LEFT JOIN LATERAL (
      SELECT op.*,(public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz fecha_efectiva,
        public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'estado' estado_operacion
      FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
        AND upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
      ORDER BY (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz,op.id LIMIT 1
    ) pagada ON true
    LEFT JOIN LATERAL (
      SELECT op.*,public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'estado' estado_operacion
      FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'es_final')::boolean
        AND NOT (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
        AND op.fecha_registro BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
      ORDER BY op.fecha_registro,op.id LIMIT 1
    ) pendiente ON true
    LEFT JOIN LATERAL (
      SELECT r.id id_regla,round(least(
        CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100
          ELSE coalesce(r.monto,0) END,
        coalesce(r.tope_importe,CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100
          ELSE coalesce(r.monto,0) END)),2) ganancia
      FROM public.tb_compensacion_colaborador col
      JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=col.id
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      CROSS JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(a.id_plan,(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date,col.id) r
      JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto
      JOIN public.tb_estado er ON er.id=r.id_estado AND upper(btrim(er.nombre))='ACTIVO'
      WHERE pagada.id IS NOT NULL AND col.id_usuario=CASE WHEN es_pagos THEN usuario ELSE c.id_usuario END
        AND a.fecha_inicio<=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date)
        AND (co.codigo='COMISION_REGISTRO_EFECTIVIZACION' OR (es_pagos AND co.codigo='COMISION_AUDITAR_NUEVOS'))
        AND ((NOT es_pagos AND r.configuracion->>'fuente_operacion'='CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS') OR
         (es_pagos AND r.configuracion->>'fuente_operacion'='OPERACION_PAGADA_GESTOR' AND coalesce(pagada.id_usuario_gestor,pagada.id_usuario)=usuario))
        AND (r.id_cargo IS NULL OR r.id_cargo=a.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=a.id_sucursal)
        AND r.tipo_calculo IN('FIJO','POR_UNIDAD','PORCENTAJE')
        AND (r.valor_minimo IS NULL OR greatest(coalesce(pagada.monto_deposito_cliente,0),0)>=r.valor_minimo)
        AND (r.valor_maximo IS NULL OR greatest(coalesce(pagada.monto_deposito_cliente,0),0)<=r.valor_maximo)
      ORDER BY ((r.id_cargo IS NOT NULL)::integer+(r.id_sucursal IS NOT NULL)::integer) DESC,r.prioridad DESC,r.id DESC
      LIMIT 1
    ) bono ON true
    WHERE ((es_admin AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador captador WHERE captador.id_usuario=c.id_usuario)) OR c.id_usuario=usuario OR (es_pagos AND coalesce(pagada.id_usuario_gestor,pagada.id_usuario,pendiente.id_usuario_gestor,pendiente.id_usuario)=usuario) OR (es_jefe AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador propietario
        WHERE propietario.id_usuario=c.id_usuario AND public.f_private_compensacion_equipo_visible(ctx,propietario.id,(c.fecha_registro AT TIME ZONE 'America/Lima')::date))))
      AND (c.fecha_registro AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
      AND (c.fecha_registro AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
  ), evaluadas AS(SELECT c.*,CASE WHEN es_pagos THEN '{}'::jsonb ELSE public.f_private_compensacion_captacion_revision(to_jsonb(c)) END revision FROM clientes c), filtradas AS(SELECT * FROM evaluadas c WHERE (p_tipo_documento IS NULL OR c.tipo_documento=p_tipo_documento)
    AND (coalesce(btrim(p_documento),'')='' OR strpos(c.documento,btrim(p_documento))>0
      OR strpos(lower(coalesce(c.nombre,'')),lower(btrim(p_documento)))>0)
    AND (coalesce(btrim(p_nombre_cliente),'')='' OR strpos(lower(coalesce(c.nombre,'')),lower(btrim(p_nombre_cliente)))>0)
    AND (coalesce(btrim(p_colaborador),'')='' OR strpos(lower(coalesce(c.registrado_por,'')),lower(btrim(p_colaborador)))>0 OR EXISTS (SELECT 1 FROM public.tb_compensacion_colaborador k WHERE k.id=c.id_colaborador AND k.numero_documento=btrim(p_colaborador)))
    AND (coalesce(p_estado,'')='' OR c.estado=p_estado OR c.revision->>'estado_aprobacion'=p_estado)
    AND (p_desde IS NULL OR (c.fecha_registro AT TIME ZONE 'America/Lima')::date>=p_desde)
    AND (p_hasta IS NULL OR (c.fecha_registro AT TIME ZONE 'America/Lima')::date<=p_hasta)),
  pagina AS(SELECT * FROM filtradas ORDER BY fecha_registro DESC,id DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
  SELECT jsonb_build_object('asOf',now(),'dataState',CASE WHEN EXISTS(SELECT 1 FROM clientes WHERE estado='EN_REVISION') THEN 'partial' ELSE 'complete' END,
    'en_revision',(SELECT count(*) FROM clientes WHERE estado='EN_REVISION'),'items',coalesce((SELECT jsonb_agg(to_jsonb(p)||p.revision ORDER BY fecha_registro DESC,id DESC) FROM pagina p),'[]'::jsonb),
    'total_comision',(SELECT coalesce(sum(CASE WHEN es_pagos THEN ganancia ELSE (revision->>'ganancia')::numeric END),0) FROM evaluadas WHERE CASE WHEN es_pagos THEN estado='BONO_HABILITADO' ELSE revision->>'estado_aprobacion'='APROBADO' END),
    'total',(SELECT count(*) FROM filtradas),'habilitados',(SELECT count(*) FROM clientes WHERE estado='BONO_HABILITADO'),
    'esperando',(SELECT count(*) FROM clientes WHERE estado IN('ESPERANDO_OPERACION','OPERACION_PENDIENTE')),
    'bloqueados',(SELECT count(*) FROM clientes WHERE estado='BLOQUEADO')) INTO resultado;
  RETURN resultado;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_tiktok_clientes(p_mes date, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20, p_tipo_documento bigint DEFAULT NULL::bigint, p_documento text DEFAULT ''::text, p_estado text DEFAULT ''::text, p_desde date DEFAULT NULL::date, p_hasta date DEFAULT NULL::date, p_nombre_cliente text DEFAULT ''::text, p_colaborador text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; resultado jsonb;
BEGIN
 ctx:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','CONSULTAR');
 IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Consulta o paginación inválida'; END IF;
 IF p_tipo_documento IS NOT NULL AND p_tipo_documento NOT IN(1,2) THEN RAISE EXCEPTION 'Tipo de documento invalido'; END IF;
 IF coalesce(p_estado,'') NOT IN('','ESPERANDO_OPERACION','OPERACION_PENDIENTE','BONO_HABILITADO','BLOQUEADO','EN_REVISION','PENDIENTE_APROBACION','APROBADO','RECHAZADO','REQUIERE_REVISION') THEN RAISE EXCEPTION 'Estado inválido'; END IF;
 IF p_desde>p_hasta THEN RAISE EXCEPTION 'Desde no puede ser posterior a Hasta'; END IF;
 WITH clientes AS MATERIALIZED (
   SELECT j FROM public.f_private_compensacion_tiktok_clientes(NULL) j
   WHERE (ctx->>'alcance'='GLOBAL' OR (ctx->>'alcance'='PROPIO' AND (j->>'id_usuario')::bigint=(ctx->>'id_usuario')::bigint)
     OR (ctx->>'alcance'='SEDE' AND (j->>'id_sucursal')::bigint=(ctx->>'id_sucursal_alcance')::bigint))
     AND public.f_private_compensacion_equipo_visible(ctx,(j->>'id_colaborador')::bigint,
       ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date)
     AND ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
     AND ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
 ), evaluadas AS (SELECT j||jsonb_build_object('canal','TIKTOK_LIVE','concepto_codigo','COMISION_TIKTOK_LIVE','registrado_por',(SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id=(j->>'id_colaborador')::bigint))||public.f_private_compensacion_captacion_revision(j||jsonb_build_object('canal','TIKTOK_LIVE','concepto_codigo','COMISION_TIKTOK_LIVE')) j FROM clientes), filtradas AS (
   SELECT j FROM evaluadas WHERE (p_tipo_documento IS NULL OR (j->>'tipo_documento')::bigint=p_tipo_documento)
     AND (coalesce(btrim(p_documento),'')='' OR strpos(j->>'documento',btrim(p_documento))>0 OR strpos(lower(j->>'nombre'),lower(btrim(p_documento)))>0)
     AND (coalesce(btrim(p_nombre_cliente),'')='' OR strpos(lower(coalesce(j->>'nombre','')),lower(btrim(p_nombre_cliente)))>0)
     AND (coalesce(btrim(p_colaborador),'')='' OR strpos(lower(coalesce(j->>'registrado_por','')),lower(btrim(p_colaborador)))>0 OR EXISTS (SELECT 1 FROM public.tb_compensacion_colaborador k WHERE k.id=(j->>'id_colaborador')::bigint AND k.numero_documento=btrim(p_colaborador)))
     AND (coalesce(p_estado,'')='' OR j->>'estado'=p_estado OR j->>'estado_aprobacion'=p_estado)
     AND (p_desde IS NULL OR ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date>=p_desde)
     AND (p_hasta IS NULL OR ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date<=p_hasta)
 ), pagina AS (SELECT j FROM filtradas ORDER BY (j->>'fecha_registro')::timestamptz DESC,(j->>'id')::bigint DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('asOf',now(),'dataState',CASE WHEN EXISTS(SELECT 1 FROM clientes WHERE j->>'estado'='EN_REVISION') THEN 'partial' ELSE 'complete' END,
   'en_revision',(SELECT count(*) FROM clientes WHERE j->>'estado'='EN_REVISION'),'items',coalesce((SELECT jsonb_agg(j ORDER BY (j->>'fecha_registro')::timestamptz DESC,(j->>'id')::bigint DESC) FROM pagina),'[]'::jsonb),
   'total',(SELECT count(*) FROM filtradas),'total_comision',(SELECT coalesce(sum((j->>'ganancia')::numeric),0) FROM evaluadas WHERE j->>'estado_aprobacion'='APROBADO'),
   'esperando',(SELECT count(*) FROM clientes WHERE j->>'estado' IN('ESPERANDO_OPERACION','OPERACION_PENDIENTE')),
   'habilitados',(SELECT count(*) FROM clientes WHERE j->>'estado'='BONO_HABILITADO'),
   'bloqueados',(SELECT count(*) FROM clientes WHERE j->>'estado'='BLOQUEADO')) INTO resultado;
 RETURN resultado;
END;
$function$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_clientes_nuevos(date,integer,integer,bigint,text,text,date,date,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_clientes_nuevos(date,integer,integer,bigint,text,text,date,date,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date,text,text) TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;

-- DROP informativo; no ejecutar
-- DROP FUNCTION IF EXISTS public.f_get_compensacion_clientes_nuevos(date,integer,integer,bigint,text,text,date,date,text,text);
-- DROP FUNCTION IF EXISTS public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date,text,text);
