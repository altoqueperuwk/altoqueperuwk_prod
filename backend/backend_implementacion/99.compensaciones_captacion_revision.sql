-- Decisiones de captación: historial append-only; no altera clientes ni operaciones.
CREATE TABLE IF NOT EXISTS public.tb_compensacion_captacion_revision (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 id_cliente bigint NOT NULL REFERENCES public.tb_cliente(id),
 id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
 decision text NOT NULL CHECK(decision IN('APROBADO','RECHAZADO')),
 motivo text NOT NULL CHECK(length(btrim(motivo))>=10),
 huella text NOT NULL, fuente_snapshot jsonb NOT NULL,
 id_usuario_revisa bigint NOT NULL REFERENCES public.tb_usuario(id),
 fecha_revision timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX IF NOT EXISTS idx_captacion_revision_fuente ON public.tb_compensacion_captacion_revision(id_cliente,id_colaborador,id DESC);
-- CAPTACION_CONCEPTOS_100_BEGIN: cada concepto conserva su decision independiente.
ALTER TABLE public.tb_compensacion_captacion_revision ADD COLUMN IF NOT EXISTS concepto_codigo text NOT NULL DEFAULT 'COMISION_REGISTRO_EFECTIVIZACION';
UPDATE public.tb_compensacion_captacion_revision SET concepto_codigo='COMISION_TIKTOK_LIVE'
WHERE concepto_codigo='COMISION_REGISTRO_EFECTIVIZACION' AND fuente_snapshot->>'canal'='TIKTOK_LIVE' AND NOT fuente_snapshot ? 'concepto_codigo';
CREATE INDEX IF NOT EXISTS idx_captacion_revision_concepto ON public.tb_compensacion_captacion_revision(id_cliente,id_colaborador,concepto_codigo,id DESC);
-- CAPTACION_CONCEPTOS_100_END
ALTER TABLE public.tb_compensacion_captacion_revision ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tb_compensacion_captacion_revision FROM PUBLIC,anon,authenticated;

-- Las notas son comentarios independientes: nunca cambian la decision economica.
CREATE TABLE IF NOT EXISTS public.tb_compensacion_captacion_nota (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 id_cliente bigint NOT NULL REFERENCES public.tb_cliente(id),
 id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
 nota text NOT NULL CHECK(length(btrim(nota)) BETWEEN 1 AND 2000),
 id_usuario bigint NOT NULL REFERENCES public.tb_usuario(id),
 fecha_registro timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX IF NOT EXISTS idx_captacion_nota_cliente ON public.tb_compensacion_captacion_nota(id_cliente,id_colaborador,id DESC);
ALTER TABLE public.tb_compensacion_captacion_nota ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tb_compensacion_captacion_nota FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_fuente(p_cliente bigint,p_colaborador bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE usuario bigint; es_pagos boolean:=false; resultado jsonb;
BEGIN
 SELECT id_usuario INTO usuario FROM public.tb_compensacion_colaborador WHERE id=p_colaborador;
 WITH live AS MATERIALIZED (
    SELECT j FROM public.tb_compensacion_colaborador col
      CROSS JOIN LATERAL public.f_private_compensacion_tiktok_clientes(col.id) j
      WHERE col.id=p_colaborador
  ), clientes AS MATERIALIZED (
    SELECT c.id,p_colaborador id_colaborador,c.nombre,c.numero_documento documento,c.tipo_documento,c.celular,c.id_comunidad,c.fecha_registro,
      (SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id_usuario=c.id_usuario LIMIT 1) registrado_por,
      c.id_usuario=usuario propio,
      c.id_usuario=usuario AND now()<=c.fecha_registro+interval '168 hours' AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id_cliente=c.id OR regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g')=c.numero_documento) puede_editar,
      c.fecha_registro+interval '168 hours' vence,
      CASE WHEN canal.es_live AND live.j IS NULL THEN 'EN_REVISION'
        WHEN live.j IS NOT NULL THEN live.j->>'estado'
        WHEN pagada.id IS NOT NULL AND bono.id_regla IS NULL THEN 'EN_REVISION'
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
      CASE WHEN live.j IS NOT NULL THEN (live.j->>'ganancia')::numeric
        WHEN canal.es_live THEN NULL WHEN pagada.id IS NULL THEN 0::numeric ELSE bono.ganancia END ganancia,
      CASE WHEN canal.es_live THEN 'TIKTOK_LIVE' ELSE 'GENERAL' END canal,
      CASE WHEN canal.es_live THEN (live.j->>'id_regla')::bigint ELSE bono.id_regla END id_regla
    FROM public.tb_cliente c
    LEFT JOIN live ON (live.j->>'id')::bigint=c.id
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
    WHERE c.id=p_cliente AND c.id_usuario=usuario
  ) SELECT to_jsonb(c) INTO resultado FROM clientes c;
 RETURN resultado;
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_captacion_fuente(bigint,bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_huella(j jsonb)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT md5(jsonb_build_object('cliente',j->'id','documento',j->'documento','nombre',j->'nombre',
 'registro',j->'fecha_registro','canal',j->'canal','operacion',j->'id_operacion',
 'pago',j->'fecha_efectiva','monto',j->'monto','regla',j->'id_regla','importe',j->'ganancia',
 'parametros',(SELECT to_jsonb(r) FROM public.tb_compensacion_regla r WHERE r.id=(j->>'id_regla')::bigint),
 'evidencias',(SELECT jsonb_agg(jsonb_build_object('id',e.id,'estado',e.estado_evento,'evidencia',e.evidencia) ORDER BY e.id)
  FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=e.id
  WHERE ref.id_cliente=(j->>'id')::bigint AND e.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS'))::text);
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_captacion_huella(jsonb) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_revision(j jsonb)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE r public.tb_compensacion_captacion_revision%ROWTYPE; u public.tb_usuario%ROWTYPE;
 h text; estado text; elegible boolean; protegido boolean; propio boolean; permiso boolean; periodo_pago date;
BEGIN
 h:=public.f_private_compensacion_captacion_huella(j);
 SELECT * INTO r FROM public.tb_compensacion_captacion_revision WHERE id_cliente=(j->>'id')::bigint AND id_colaborador=(j->>'id_colaborador')::bigint ORDER BY id DESC LIMIT 1;
 SELECT * INTO u FROM public.tb_usuario WHERE auth_user_id=auth.uid();
 elegible:=j->>'estado'='BONO_HABILITADO' AND (j->>'ganancia')::numeric>0
  AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada WHERE id_operacion_proceso=(j->>'id_operacion')::bigint)
  AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado((j->>'id_operacion')::bigint)->>'pagada')::boolean,false);
 estado:=CASE WHEN NOT coalesce(elegible,false) THEN 'NO_ELEGIBLE' WHEN r.id IS NULL THEN 'PENDIENTE_APROBACION'
  WHEN r.huella IS DISTINCT FROM h THEN 'REQUIERE_REVISION' ELSE r.decision END;
 periodo_pago:=date_trunc('month',(j->>'fecha_efectiva')::timestamptz AT TIME ZONE 'America/Lima')::date;
 protegido:=EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=periodo_pago AND estado_periodo IN('APROBADO','CERRADO')) OR EXISTS(
  SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo p ON p.id=l.id_periodo
  WHERE l.id_colaborador=(j->>'id_colaborador')::bigint AND p.periodo=periodo_pago AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'));
 propio:=EXISTS(SELECT 1 FROM public.tb_cliente WHERE id=(j->>'id')::bigint AND id_usuario=u.id)
  OR EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador WHERE id=(j->>'id_colaborador')::bigint AND id_usuario=u.id);
 permiso:=coalesce(u.flag_super_admin,false) OR u.id_rol=1 AND EXISTS(
  SELECT 1 FROM jsonb_array_elements_text(public.f_get_tb_navegacion_x_usuario(u.id)->'rutas_permitidas') x
  WHERE x=CASE WHEN j->>'canal'='TIKTOK_LIVE' THEN '/compensaciones/otros-bonos/tiktok_live' ELSE '/compensaciones/atenciones' END);
 RETURN jsonb_build_object('estado_aprobacion',estado,'comision_propuesta',j->'ganancia',
  'ganancia',CASE WHEN estado='APROBADO' THEN (j->>'ganancia')::numeric ELSE 0 END,
  'revision_version',md5(h||coalesce(r.id::text,'')),'motivo_revision',r.motivo,'fecha_revision',r.fecha_revision,
  'revisado_por',(SELECT nombre FROM public.tb_usuario WHERE id=r.id_usuario_revisa),
  'puede_resolver',coalesce(permiso AND NOT propio AND NOT protegido AND elegible AND estado IN('PENDIENTE_APROBACION','REQUIERE_REVISION'),false),
  'bloqueo_revision',CASE WHEN propio THEN 'Requiere un revisor independiente' WHEN protegido THEN 'Periodo o sueldo consolidado: requiere ajuste auditado' WHEN NOT coalesce(elegible,false) THEN 'Primero debe cumplir pago, plazo y regla vigente' ELSE '' END);
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_captacion_revision(jsonb) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_captacion_revision(p_cliente bigint,p_colaborador bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE j jsonb; u public.tb_usuario%ROWTYPE; ruta text;
BEGIN
 SELECT u1.* INTO u FROM public.tb_usuario u1 JOIN public.tb_estado s ON s.id=u1.id_estado AND upper(btrim(s.nombre))='ACTIVO' WHERE u1.auth_user_id=auth.uid();
 IF u.id IS NULL OR NOT(coalesce(u.flag_super_admin,false) OR u.id_rol=1) THEN RAISE EXCEPTION 'Revision exclusiva de Administracion'; END IF;
 j:=public.f_private_compensacion_captacion_fuente(p_cliente,p_colaborador);
 IF j IS NULL THEN RAISE EXCEPTION 'La captacion no existe o cambio de responsable'; END IF;
 ruta:=CASE WHEN j->>'canal'='TIKTOK_LIVE' THEN '/compensaciones/otros-bonos/tiktok_live' ELSE '/compensaciones/atenciones' END;
 IF NOT coalesce(u.flag_super_admin,false) AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements_text(public.f_get_tb_navegacion_x_usuario(u.id)->'rutas_permitidas') x WHERE x=ruta) THEN RAISE EXCEPTION 'No tiene permiso para esta opcion'; END IF;
 RETURN j||public.f_private_compensacion_captacion_revision(j)||jsonb_build_object('historial',
  (SELECT coalesce(jsonb_agg(jsonb_build_object('decision',r.decision,'motivo',r.motivo,'fecha',r.fecha_revision,'usuario',autor.nombre) ORDER BY r.id DESC),'[]') FROM public.tb_compensacion_captacion_revision r JOIN public.tb_usuario autor ON autor.id=r.id_usuario_revisa WHERE r.id_cliente=p_cliente AND r.id_colaborador=p_colaborador),
  'notas',(SELECT coalesce(jsonb_agg(jsonb_build_object('nota',n.nota,'fecha',n.fecha_registro,'usuario',autor.nombre) ORDER BY n.id DESC),'[]') FROM public.tb_compensacion_captacion_nota n JOIN public.tb_usuario autor ON autor.id=n.id_usuario WHERE n.id_cliente=p_cliente AND n.id_colaborador=p_colaborador));
END; $$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_captacion_revision(bigint,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_captacion_revision(bigint,bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_captacion_nota(p_cliente bigint,p_colaborador bigint,p_nota text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
BEGIN
 PERFORM public.f_get_compensacion_captacion_revision(p_cliente,p_colaborador);
 IF p_nota IS NULL OR length(btrim(p_nota)) NOT BETWEEN 1 AND 2000 THEN RAISE EXCEPTION 'Escribe una nota de 1 a 2000 caracteres'; END IF;
 INSERT INTO public.tb_compensacion_captacion_nota(id_cliente,id_colaborador,nota,id_usuario)
 VALUES(p_cliente,p_colaborador,btrim(p_nota),(SELECT id FROM public.tb_usuario WHERE auth_user_id=auth.uid()));
 RETURN public.f_get_compensacion_captacion_revision(p_cliente,p_colaborador);
END; $$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_captacion_nota(bigint,bigint,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_captacion_nota(bigint,bigint,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_captacion_resolver(p_cliente bigint,p_colaborador bigint,p_version text,p_decision text,p_motivo text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE j jsonb; fuente jsonb; revision jsonb; periodo_pago date;
BEGIN
 j:=public.f_get_compensacion_captacion_revision(p_cliente,p_colaborador);
 IF p_decision IS NULL OR p_decision NOT IN('APROBADO','RECHAZADO') THEN RAISE EXCEPTION 'Decision invalida'; END IF;
 -- Confirmacion simple: registra la accion sin exigir una nota escrita por el usuario.
 p_motivo:=coalesce(nullif(btrim(p_motivo),''),CASE WHEN p_decision='APROBADO' THEN 'Aprobado mediante confirmacion administrativa' ELSE 'Rechazado mediante confirmacion administrativa' END);
 IF length(btrim(coalesce(p_motivo,'')))<10 THEN RAISE EXCEPTION 'Indica el motivo de la decision (minimo diez caracteres)'; END IF;
 periodo_pago:=date_trunc('month',(j->>'fecha_efectiva')::timestamptz AT TIME ZONE 'America/Lima')::date;
 PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=periodo_pago ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_cliente WHERE id=p_cliente FOR UPDATE;
 PERFORM id FROM public.tb_operacion_proceso WHERE id_cliente=p_cliente OR id_operacion_padre=(j->>'id_operacion')::bigint ORDER BY id FOR SHARE;
 PERFORM id FROM public.tb_compensacion_regla WHERE id=(j->>'id_regla')::bigint FOR SHARE;
 j:=public.f_get_compensacion_captacion_revision(p_cliente,p_colaborador);
 IF p_version IS NULL OR p_version IS DISTINCT FROM j->>'revision_version' THEN RAISE EXCEPTION 'La captacion o su operacion cambiaron; actualiza antes de decidir'; END IF;
 IF NOT coalesce((j->>'puede_resolver')::boolean,false) THEN RAISE EXCEPTION '%',coalesce(nullif(j->>'bloqueo_revision',''),'La captacion ya fue resuelta o no admite decision'); END IF;
 fuente:=public.f_private_compensacion_captacion_fuente(p_cliente,p_colaborador);
 INSERT INTO public.tb_compensacion_captacion_revision(id_cliente,id_colaborador,decision,motivo,huella,fuente_snapshot,id_usuario_revisa)
 VALUES(p_cliente,p_colaborador,p_decision,btrim(p_motivo),public.f_private_compensacion_captacion_huella(fuente),fuente,(SELECT id FROM public.tb_usuario WHERE auth_user_id=auth.uid()));
 PERFORM public.f_private_compensacion_seguimiento_encolar(periodo_pago,'Decision administrativa de captacion');
 RETURN public.f_get_compensacion_captacion_revision(p_cliente,p_colaborador);
END; $$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_captacion_resolver(bigint,bigint,text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_captacion_resolver(bigint,bigint,text,text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_linea_aprobada(linea jsonb,p_colaborador bigint)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE fuente jsonb; revision jsonb; cliente bigint;
BEGIN
 IF linea#>>'{datos_origen,fuente_operacion}' IS DISTINCT FROM 'CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS' AND linea->>'concepto_codigo' IS DISTINCT FROM 'COMISION_TIKTOK_LIVE' THEN RETURN true; END IF;
 cliente:=coalesce(linea#>>'{datos_origen,id_cliente}',linea#>>'{datos_origen,id}')::bigint;
 fuente:=public.f_private_compensacion_captacion_fuente(cliente,p_colaborador);
 IF fuente IS NULL THEN RETURN false; END IF;
 IF (fuente->>'canal'='TIKTOK_LIVE') IS DISTINCT FROM (linea->>'concepto_codigo'='COMISION_TIKTOK_LIVE') THEN RETURN false; END IF;
 revision:=public.f_private_compensacion_captacion_revision(fuente||jsonb_build_object('id_colaborador',p_colaborador));
 RETURN revision->>'estado_aprobacion'='APROBADO' AND fuente->>'id_operacion'=linea->>'id_operacion' AND fuente->>'id_regla'=linea->>'id_regla' AND (fuente->>'ganancia')::numeric=(linea->>'importe')::numeric;
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_captacion_linea_aprobada(jsonb,bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_clientes_nuevos(p_mes date, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20, p_tipo_documento bigint DEFAULT NULL::bigint, p_documento text DEFAULT ''::text, p_estado text DEFAULT ''::text, p_desde date DEFAULT NULL::date, p_hasta date DEFAULT NULL::date)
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
  WITH live AS MATERIALIZED (
    SELECT j FROM public.tb_compensacion_colaborador col
      CROSS JOIN LATERAL public.f_private_compensacion_tiktok_clientes(col.id) j
      WHERE (col.id_usuario=usuario OR es_jefe OR es_admin) AND EXISTS(SELECT 1 FROM public.tb_cliente cliente_live WHERE cliente_live.id_usuario=col.id_usuario
        AND (cliente_live.fecha_registro AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
        AND (cliente_live.fecha_registro AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
        AND (es_admin OR public.f_private_compensacion_equipo_visible(ctx,col.id,(cliente_live.fecha_registro AT TIME ZONE 'America/Lima')::date)))
  ), clientes AS MATERIALIZED (
    SELECT c.id,(SELECT id FROM public.tb_compensacion_colaborador WHERE id_usuario=c.id_usuario LIMIT 1) id_colaborador,c.nombre,c.numero_documento documento,c.tipo_documento,c.celular,c.id_comunidad,c.fecha_registro,
      (SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id_usuario=c.id_usuario LIMIT 1) registrado_por,
      c.id_usuario=usuario propio,
      c.id_usuario=usuario AND now()<=c.fecha_registro+interval '168 hours' AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id_cliente=c.id OR regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g')=c.numero_documento) puede_editar,
      c.fecha_registro+interval '168 hours' vence,
      CASE WHEN canal.es_live AND live.j IS NULL THEN 'EN_REVISION'
        WHEN live.j IS NOT NULL THEN live.j->>'estado'
        WHEN pagada.id IS NOT NULL AND bono.id_regla IS NULL THEN 'EN_REVISION'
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
      CASE WHEN live.j IS NOT NULL THEN (live.j->>'ganancia')::numeric
        WHEN canal.es_live THEN NULL WHEN pagada.id IS NULL THEN 0::numeric ELSE bono.ganancia END ganancia,
      CASE WHEN canal.es_live THEN 'TIKTOK_LIVE' ELSE 'GENERAL' END canal,
      CASE WHEN canal.es_live THEN (live.j->>'id_regla')::bigint ELSE bono.id_regla END id_regla
    FROM public.tb_cliente c
    LEFT JOIN live ON (live.j->>'id')::bigint=c.id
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
$function$
;
CREATE OR REPLACE FUNCTION public.f_get_compensacion_tiktok_clientes(p_mes date, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20, p_tipo_documento bigint DEFAULT NULL::bigint, p_documento text DEFAULT ''::text, p_estado text DEFAULT ''::text, p_desde date DEFAULT NULL::date, p_hasta date DEFAULT NULL::date)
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
 ), evaluadas AS (SELECT j||jsonb_build_object('canal','TIKTOK_LIVE','registrado_por',(SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id=(j->>'id_colaborador')::bigint))||public.f_private_compensacion_captacion_revision(j||jsonb_build_object('canal','TIKTOK_LIVE')) j FROM clientes), filtradas AS (
   SELECT j FROM evaluadas WHERE (p_tipo_documento IS NULL OR (j->>'tipo_documento')::bigint=p_tipo_documento)
     AND (coalesce(btrim(p_documento),'')='' OR strpos(j->>'documento',btrim(p_documento))>0 OR strpos(lower(j->>'nombre'),lower(btrim(p_documento)))>0)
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
$function$
;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_simular(p_id_periodo bigint, p_id_colaborador bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
WITH periodo AS (
  SELECT *
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo
), colaborador AS (
  SELECT *
  FROM public.tb_compensacion_colaborador
  WHERE id = p_id_colaborador
), tramos_base AS (
  SELECT
    a.id AS id_asignacion,
    a.id_cargo,
    a.id_sucursal,
    a.id_jornada,
    a.id_plan,
    pv.id AS id_plan_version,
    GREATEST(a.fecha_inicio, pv.fecha_inicio, hv.fecha_inicio, ip.fecha_inicio, pe.fecha_inicio, c.fecha_ingreso) AS fecha_inicio,
    LEAST(
      COALESCE(a.fecha_fin, pe.fecha_fin),
      COALESCE(pv.fecha_fin, pe.fecha_fin),
      COALESCE(hv.fecha_fin, pe.fecha_fin),
      ip.fecha_fin,
      pe.fecha_fin,
      COALESCE(c.fecha_cese, pe.fecha_fin)
    ) AS fecha_fin,
    ca.codigo AS cargo_codigo,
    ca.nombre AS cargo_nombre,
    s.nombre AS sucursal_nombre,
    j.codigo AS jornada_codigo,
    j.nombre AS jornada_nombre,
    j.dias_semana AS jornada_dias_semana,
    public.f_private_compensacion_calendario_asignacion(
      a.id, GREATEST(a.fecha_inicio, pv.fecha_inicio, hv.fecha_inicio, pe.fecha_inicio, c.fecha_ingreso)
    ) AS fechas_no_laborables,
    GREATEST(FLOOR(EXTRACT(EPOCH FROM (
      (DATE '2000-01-01' + CASE WHEN j.cruza_medianoche THEN 1 ELSE 0 END + j.hora_salida)
      - (DATE '2000-01-01' + j.hora_entrada)
    )) / 60)::integer - j.minutos_descanso, 0) AS minutos_ordinarios,
    pl.codigo AS plan_codigo,
    pl.nombre AS plan_nombre,
    pv.numero_version
  FROM periodo pe
  JOIN colaborador c ON true
  JOIN public.tb_compensacion_asignacion a
    ON a.id_colaborador = c.id
   AND a.fecha_inicio <= pe.fecha_fin
   AND (a.fecha_fin IS NULL OR a.fecha_fin >= pe.fecha_inicio)
  JOIN LATERAL public.f_private_compensacion_configuracion_tramos(a.id_plan) pv
    ON true
   AND pv.fecha_inicio <= pe.fecha_fin
   AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= pe.fecha_inicio)
  JOIN public.tb_compensacion_cargo ca ON ca.id = a.id_cargo
  JOIN public.tb_sucursal s ON s.id = a.id_sucursal
  JOIN LATERAL public.f_private_compensacion_jornada_tramos(a.id_jornada) hv
    ON hv.fecha_inicio <= pe.fecha_fin AND (hv.fecha_fin IS NULL OR hv.fecha_fin >= pe.fecha_inicio)
  CROSS JOIN LATERAL public.f_private_compensacion_jornada_fecha(a.id_jornada,
    GREATEST(a.fecha_inicio,pv.fecha_inicio,hv.fecha_inicio,pe.fecha_inicio,c.fecha_ingreso)) j
  JOIN public.tb_compensacion_plan pl ON pl.id = a.id_plan
  CROSS JOIN LATERAL public.f_private_compensacion_importes_tramos(p_id_colaborador,pe.fecha_inicio,pe.fecha_fin) ip
), tramos AS (
  SELECT
    tb.*,
    (tb.fecha_fin - tb.fecha_inicio + 1)::integer AS dias_calendario,
    public.f_private_compensacion_dias_programados(
      pe.fecha_inicio, pe.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
    ) AS dias_laborables_periodo,
    public.f_private_compensacion_dias_programados(
      tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
    ) AS dias_laborables_tramo,
    CASE WHEN tb.cargo_codigo = 'ASISTENTE_VIRTUAL_PAGOS' THEN
      public.f_private_compensacion_dias_programados(
        tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
      )::numeric
    ELSE (
      SELECT COUNT(*)::numeric
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = p_id_colaborador
        AND aj.id_asignacion = tb.id_asignacion
        AND aj.fecha BETWEEN tb.fecha_inicio AND tb.fecha_fin
        AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(tb.jornada_dias_semana)
        AND NOT (aj.fecha = ANY(tb.fechas_no_laborables))
        AND aj.estado_dia IN ('COMPLETO', 'JUSTIFICADO', 'VACACIONES', 'LICENCIA')
    ) END AS dias_pagables_laborables,
    CASE WHEN tb.cargo_codigo = 'ASISTENTE_VIRTUAL_PAGOS' THEN
      public.f_private_compensacion_dias_programados(
        tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
      )::numeric
    ELSE COALESCE((
      SELECT COUNT(*)::numeric
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = p_id_colaborador
        AND aj.id_asignacion = tb.id_asignacion
        AND aj.fecha BETWEEN tb.fecha_inicio AND tb.fecha_fin
        AND aj.estado_dia IN (
          'COMPLETO', 'JUSTIFICADO', 'VACACIONES', 'LICENCIA'
        )
    ), 0) END AS dias_pagables
  FROM tramos_base tb
  CROSS JOIN periodo pe
  WHERE tb.fecha_fin >= tb.fecha_inicio
), reglas_sueldo AS (
  SELECT
    t.*,
    r.id AS id_regla,
    r.id_concepto,
    r.tipo_calculo,
    r.monto,
    r.configuracion AS regla_configuracion,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza
  FROM tramos t
  LEFT JOIN LATERAL (
    SELECT regla.*
    FROM public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, t.fecha_inicio, p_id_colaborador) regla
    JOIN public.tb_compensacion_concepto concepto
      ON concepto.id = regla.id_concepto
    JOIN public.tb_estado es ON es.id = regla.id_estado
    WHERE concepto.categoria = 'SUELDO'
      AND (regla.id_cargo IS NULL OR regla.id_cargo = t.id_cargo)
      AND (regla.id_sucursal IS NULL OR regla.id_sucursal = t.id_sucursal)
      AND UPPER(es.nombre) = 'ACTIVO'
    ORDER BY
      ((regla.id_cargo IS NOT NULL)::integer +
       (regla.id_sucursal IS NOT NULL)::integer) DESC,
      regla.prioridad DESC,
      regla.id DESC
    LIMIT 1
  ) r ON true
  LEFT JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
), detalle_sueldo AS (
  SELECT jsonb_build_object(
    'id_asignacion', rs.id_asignacion,
    'id_plan_version', rs.id_plan_version,
    'fecha_inicio_tramo', rs.fecha_inicio,
    'fecha_fin_tramo', rs.fecha_fin,
    'id_concepto', rs.id_concepto,
    'id_regla', rs.id_regla,
    'tipo_origen', 'ASIGNACION',
    'clave_origen', 'SUELDO:' || rs.id_asignacion || ':' || rs.id_plan_version || ':' || rs.fecha_inicio,
    'id_evento', NULL,
    'id_jornada', NULL,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', rs.concepto_codigo,
    'concepto_nombre', rs.concepto_nombre,
    'categoria', rs.categoria,
    'naturaleza', rs.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', rs.tipo_calculo,
      'monto', rs.monto,
      'configuracion', rs.regla_configuracion,
      'id_plan_version', rs.id_plan_version
    ),
    'formula_snapshot', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN 'monto * dias_pagables'
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN 'monto / dias_laborables_periodo * dias_pagables_laborables'
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN 'monto / divisor_dias * dias_pagables'
      ELSE 'monto * dias_calendario_tramo / dias_calendario_periodo'
    END,
    'base_calculo', rs.monto,
    'cantidad', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.dias_pagables
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.dias_pagables_laborables
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.dias_pagables
      ELSE rs.dias_calendario
    END,
    'tarifa', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.monto
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.monto / NULLIF(rs.dias_laborables_periodo, 0)
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.monto / NULLIF(COALESCE(
          CASE
            WHEN rs.regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
              THEN (rs.regla_configuracion ->> 'divisor_dias')::numeric
            ELSE NULL
          END,
          EXTRACT(day FROM pe.fecha_fin)::numeric
        ), 0)
      ELSE rs.monto / EXTRACT(day FROM pe.fecha_fin)::numeric
    END,
    'importe', ROUND(CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.monto * rs.dias_pagables
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.monto / NULLIF(rs.dias_laborables_periodo, 0) * rs.dias_pagables_laborables
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.monto / NULLIF(COALESCE(
          CASE
            WHEN rs.regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
              THEN (rs.regla_configuracion ->> 'divisor_dias')::numeric
            ELSE NULL
          END,
          EXTRACT(day FROM pe.fecha_fin)::numeric
        ), 0) * rs.dias_pagables
      ELSE rs.monto * rs.dias_calendario / EXTRACT(day FROM pe.fecha_fin)::numeric
    END, 2),
    'datos_origen', jsonb_build_object(
      'dias_calendario', rs.dias_calendario,
      'dias_pagables', rs.dias_pagables,
      'dias_laborables_periodo', rs.dias_laborables_periodo,
      'dias_laborables_tramo', rs.dias_laborables_tramo,
      'dias_pagables_laborables', rs.dias_pagables_laborables,
      'requiere_huellero', rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS',
      'fechas_no_laborables', rs.fechas_no_laborables,
      'cargo', rs.cargo_nombre,
      'sucursal', rs.sucursal_nombre,
      'plan', rs.plan_nombre
    )
  ) AS linea
  FROM reglas_sueldo rs
  CROSS JOIN periodo pe
  WHERE rs.id_regla IS NOT NULL
    AND rs.tipo_calculo IN ('FIJO', 'POR_DIA')
    AND COALESCE(
      rs.regla_configuracion ->> 'metodo_prorrateo',
      'DIAS_CALENDARIO'
    ) IN ('DIAS_CALENDARIO', 'DIAS_PAGABLES', 'DIAS_LABORABLES')
), reglas_asistencia AS (
  SELECT DISTINCT ON (aj.id, co.id, fuente.codigo)
    t.id_asignacion,
    t.id_plan_version,
    t.fecha_inicio,
    t.fecha_fin,
    aj.id AS id_jornada_asistencia,
    aj.fecha,
    aj.minutos_tardanza,
    aj.minutos_extra,
    aj.estado_dia,
    fuente.codigo AS fuente_asistencia,
    rs.monto AS sueldo_mensual,
    rs.tipo_calculo AS sueldo_tipo_calculo,
    t.dias_laborables_periodo,
    CASE WHEN aj.horario_snapshot IS NOT NULL THEN
      GREATEST(COALESCE(FLOOR(EXTRACT(EPOCH FROM (aj.salida_programada-aj.entrada_programada))/60)::integer
        - (aj.horario_snapshot->>'minutos_descanso')::integer,t.minutos_ordinarios),0)
      ELSE t.minutos_ordinarios END AS minutos_ordinarios,
    r.id,
    r.id_concepto,
    r.id_cargo,
    r.id_sucursal,
    r.tipo_calculo,
    r.monto,
    r.porcentaje,
    r.valor_minimo,
    r.valor_maximo,
    r.tope_importe,
    r.prioridad,
    r.configuracion,
    r.id_estado,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza,
    fuente.cantidad AS cantidad_origen
  FROM tramos t
  JOIN reglas_sueldo rs ON rs.id_asignacion = t.id_asignacion
    AND rs.id_plan_version = t.id_plan_version AND rs.fecha_inicio = t.fecha_inicio
  JOIN public.tb_asistencia_jornada aj
    ON aj.id_asignacion = t.id_asignacion
   AND aj.id_colaborador = p_id_colaborador
   AND aj.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
  CROSS JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, aj.fecha, p_id_colaborador) r
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  CROSS JOIN LATERAL (
    SELECT 'MINUTOS_TARDANZA'::text codigo,
      public.f_private_asistencia_minutos_tardanza(aj.entrada_programada,aj.entrada_real,5)::numeric cantidad
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_TARDANZA'
    UNION ALL
    SELECT 'MINUTOS_SALIDA_ANTICIPADA',
      GREATEST(FLOOR(EXTRACT(EPOCH FROM (aj.salida_programada-aj.salida_real))/60),0)
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_TARDANZA'
      AND r.tipo_calculo='POR_MINUTO' AND aj.salida_programada IS NOT NULL AND aj.salida_real IS NOT NULL
    UNION ALL
    SELECT 'MINUTOS_EXTRA',CASE WHEN aj.estado_dia='COMPLETO' THEN aj.minutos_extra::numeric ELSE 0 END
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_EXTRA'
  ) fuente
  WHERE r.configuracion ->> 'fuente_asistencia' IN (
      'MINUTOS_TARDANZA', 'MINUTOS_EXTRA'
    )
    AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
    AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
    AND UPPER(es.nombre) = 'ACTIVO'
    AND t.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(t.jornada_dias_semana)
    AND NOT (aj.fecha = ANY(t.fechas_no_laborables))
  ORDER BY aj.id, co.id, fuente.codigo,
    ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC, r.id DESC
), detalle_asistencia AS (
  SELECT jsonb_build_object(
    'id_asignacion', ra.id_asignacion,
    'id_plan_version', ra.id_plan_version,
    'fecha_inicio_tramo', ra.fecha_inicio,
    'fecha_fin_tramo', ra.fecha_fin,
    'id_concepto', ra.id_concepto,
    'id_regla', ra.id,
    'tipo_origen', 'ASISTENCIA',
    'clave_origen', 'ASISTENCIA:' || ra.id_jornada_asistencia || ':' || ra.id_concepto ||
      CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA' THEN ':SALIDA_ANTICIPADA' ELSE '' END,
    'id_evento', NULL,
    'id_jornada', ra.id_jornada_asistencia,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', ra.concepto_codigo,
    'concepto_nombre', CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA'
      THEN 'Descuento por salida anticipada' ELSE ra.concepto_nombre END,
    'categoria', ra.categoria,
    'naturaleza', ra.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', ra.tipo_calculo,
      'monto', ra.monto,
      'configuracion', ra.configuracion
    ),
    'formula_snapshot', CASE WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
      THEN 'valor_minuto_ordinario * (minutos_primer_tramo * (1+recargo_primero/100) + minutos_siguientes * (1+recargo_siguiente/100))'
      ELSE 'monto * cantidad_asistencia' END,
    'base_calculo', ra.cantidad_origen,
    'cantidad', ra.cantidad_origen,
    'tarifa', CASE WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
      THEN ra.sueldo_mensual / NULLIF(ra.dias_laborables_periodo * ra.minutos_ordinarios, 0)
      ELSE ra.monto END,
    'importe', ROUND(CASE
      WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS' THEN
        public.f_private_compensacion_importe_extra(ra.cantidad_origen::integer,
          ra.sueldo_mensual / NULLIF(ra.dias_laborables_periodo * ra.minutos_ordinarios, 0), ra.configuracion)
      WHEN ra.tipo_calculo = 'FIJO' THEN ra.monto
      ELSE ra.monto * ra.cantidad_origen
    END, 2),
    'datos_origen', jsonb_build_object(
      'fecha', ra.fecha,
      'estado_dia', ra.estado_dia,
      'minutos_tardanza', ra.minutos_tardanza,
      'minutos_extra', ra.minutos_extra,
      'fuente_asistencia', ra.fuente_asistencia,
      'minutos_salida_anticipada', CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA' THEN ra.cantidad_origen ELSE 0 END,
      'sueldo_mensual', ra.sueldo_mensual,
      'dias_laborables_periodo', ra.dias_laborables_periodo,
      'minutos_ordinarios', ra.minutos_ordinarios
    )
  ) AS linea
  FROM reglas_asistencia ra
  WHERE ra.cantidad_origen > 0
    AND ra.tipo_calculo IN ('FIJO', 'POR_MINUTO', 'POR_UNIDAD')
    AND (ra.configuracion ->> 'metodo_extra' IS DISTINCT FROM 'RECARGO_TRAMOS'
      OR (ra.sueldo_tipo_calculo = 'FIJO' AND ra.sueldo_mensual > 0
        AND ra.dias_laborables_periodo > 0 AND ra.minutos_ordinarios > 0))
), operaciones_pagadas AS (
  SELECT
    op.*,
    COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
      AS fecha_atribucion,
    GREATEST(COALESCE(op.monto_deposito_cliente, 0), 0)::numeric
      AS base_operacion
  FROM periodo pe
  JOIN public.tb_operacion_proceso op
    ON UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
   AND (
     COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
     AT TIME ZONE pe.zona_horaria
   )::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
  WHERE NOT EXISTS (
    SELECT 1
    FROM public.tb_operacion_proceso_eliminada oe
    WHERE oe.id_operacion_proceso = op.id
  )
), fuentes_operacion AS (
  SELECT
    op.id AS id_operacion,
    op.fecha_atribucion,
    op.base_operacion,
    op.codigo_operacion_deposito_cliente,
    op.id_cliente,
    op.dni_cliente,
    op.nombre_cliente,
    op.tipo_servicio,
    'OPERACION_PAGADA_GESTOR'::text AS fuente_operacion
  FROM operaciones_pagadas op
  JOIN colaborador c
    ON COALESCE(op.id_usuario_gestor, op.id_usuario) = c.id_usuario

  UNION ALL

  SELECT
    primera.id AS id_operacion,
    primera.fecha_atribucion,
    GREATEST(COALESCE(primera.monto_deposito_cliente, 0), 0)::numeric,
    primera.codigo_operacion_deposito_cliente,
    primera.id_cliente,
    primera.dni_cliente,
    primera.nombre_cliente,
    primera.tipo_servicio,
    'CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'::text
  FROM periodo pe
  JOIN colaborador c ON c.id_usuario IS NOT NULL
  JOIN public.tb_cliente cli ON cli.id_usuario = c.id_usuario
  JOIN LATERAL (
    SELECT
      op.*,
      (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        AS fecha_atribucion
    FROM public.tb_operacion_proceso op
    WHERE op.id_cliente = cli.id
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_operacion_proceso_eliminada oe
        WHERE oe.id_operacion_proceso = op.id
      )
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        >= cli.fecha_registro
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        <= cli.fecha_registro + INTERVAL '7 days'
    ORDER BY
      (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz,
      op.id
    LIMIT 1
  ) primera ON true
  WHERE (
    primera.fecha_atribucion AT TIME ZONE pe.zona_horaria
  )::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
), reglas_operacion AS (
  SELECT DISTINCT ON (fo.id_operacion, r.id_concepto)
    t.id_asignacion,
    t.id_plan_version,
    t.fecha_inicio,
    t.fecha_fin,
    fo.*,
    r.id AS id_regla,
    r.id_concepto,
    r.tipo_calculo,
    r.monto,
    r.porcentaje,
    r.tope_importe,
    r.configuracion,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza
  FROM fuentes_operacion fo
  JOIN tramos t
    ON (fo.fecha_atribucion AT TIME ZONE (
      SELECT zona_horaria FROM periodo LIMIT 1
    ))::date BETWEEN t.fecha_inicio AND t.fecha_fin
  JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, t.fecha_inicio, p_id_colaborador) r
    ON r.configuracion ->> 'fuente_operacion' = fo.fuente_operacion
   AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
   AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  WHERE UPPER(BTRIM(es.nombre)) = 'ACTIVO'
    AND co.naturaleza = 'INGRESO'
    AND (co.codigo NOT IN('COMISION_REGISTRO_EFECTIVIZACION','COMISION_AUDITAR_NUEVOS') OR t.cargo_codigo NOT IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS') OR EXISTS(
      SELECT 1 FROM public.tb_cliente cn WHERE cn.id=fo.id_cliente
      AND fo.fecha_atribucion BETWEEN cn.fecha_registro AND cn.fecha_registro+interval '168 hours'
      AND fo.id_operacion=(SELECT first_op.id FROM public.tb_operacion_proceso first_op
        CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(first_op.id) st
        WHERE first_op.id_cliente=cn.id AND st->>'pagada'='true'
          AND (st->>'fecha_pago')::timestamptz BETWEEN cn.fecha_registro AND cn.fecha_registro+interval '168 hours'
        ORDER BY (st->>'fecha_pago')::timestamptz,first_op.id LIMIT 1)))
    AND co.categoria IN ('BONO', 'COMISION')
    AND r.tipo_calculo IN ('FIJO', 'POR_UNIDAD', 'PORCENTAJE')
    AND (r.valor_minimo IS NULL OR fo.base_operacion >= r.valor_minimo)
    AND (r.valor_maximo IS NULL OR fo.base_operacion <= r.valor_maximo)
  ORDER BY
    fo.id_operacion,
    r.id_concepto,
    ((r.id_cargo IS NOT NULL)::integer +
     (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC,
    r.id DESC
), detalle_operaciones AS (
  SELECT jsonb_build_object(
    'id_asignacion', ro.id_asignacion,
    'id_plan_version', ro.id_plan_version,
    'fecha_inicio_tramo', ro.fecha_inicio,
    'fecha_fin_tramo', ro.fecha_fin,
    'id_concepto', ro.id_concepto,
    'id_regla', ro.id_regla,
    'tipo_origen', 'OPERACION',
    'clave_origen', 'OPERACION:' || ro.id_operacion || ':REGLA:' || ro.id_regla,
    'id_evento', NULL,
    'id_jornada', NULL,
    'id_operacion', ro.id_operacion,
    'id_excepcion', NULL,
    'concepto_codigo', ro.concepto_codigo,
    'concepto_nombre', ro.concepto_nombre,
    'categoria', ro.categoria,
    'naturaleza', ro.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', ro.tipo_calculo,
      'monto', ro.monto,
      'porcentaje', ro.porcentaje,
      'tope_importe', ro.tope_importe,
      'configuracion', ro.configuracion
    ),
    'formula_snapshot', CASE ro.tipo_calculo
      WHEN 'PORCENTAJE' THEN 'monto_deposito_cliente * porcentaje / 100'
      ELSE 'monto fijo por operacion elegible'
    END,
    'base_calculo', ro.base_operacion,
    'cantidad', 1,
    'tarifa', CASE
      WHEN ro.tipo_calculo = 'PORCENTAJE' THEN ro.porcentaje
      ELSE ro.monto
    END,
    'importe', ROUND(LEAST(
      calculo.importe_calculado,
      COALESCE(ro.tope_importe, calculo.importe_calculado)
    ), 2),
    'datos_origen', jsonb_build_object(
      'fuente_operacion', ro.fuente_operacion,
      'fecha_atribucion', ro.fecha_atribucion,
      'codigo_operacion', ro.codigo_operacion_deposito_cliente,
      'id_cliente', ro.id_cliente,
      'dni_cliente', ro.dni_cliente,
      'nombre_cliente', ro.nombre_cliente,
      'tipo_servicio', ro.tipo_servicio,
      'monto_deposito_cliente', ro.base_operacion
    )
  ) AS linea
  FROM reglas_operacion ro
  CROSS JOIN LATERAL (
    SELECT CASE
      WHEN ro.tipo_calculo = 'PORCENTAJE'
        THEN ro.base_operacion * COALESCE(ro.porcentaje, 0) / 100
      ELSE COALESCE(ro.monto, 0)
    END AS importe_calculado
  ) calculo
  WHERE calculo.importe_calculado > 0
), detalle_eventos AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL,
    'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL,
    'fecha_fin_tramo', NULL,
    'id_concepto', co.id,
    'id_regla', ev.id_regla_aplicada,
    'tipo_origen', 'EVENTO',
    'clave_origen', 'EVENTO:' || ev.id,
    'id_evento', ev.id,
    'id_jornada', NULL,
    'id_operacion', CASE WHEN ev.datos->>'flujo'='MARKETING_CAPTURA_V1' OR EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion ma JOIN public.tb_compensacion_cargo mc ON mc.id=ma.id_cargo AND mc.codigo='DISENO_MARKETING'
      WHERE ma.id_colaborador=ev.id_colaborador_beneficiario AND (ev.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN ma.fecha_inicio AND coalesce(ma.fecha_fin,'infinity'::date))
      THEN (SELECT min(mr.id_operacion) FROM public.tb_compensacion_evento_referencia mr WHERE mr.id_evento=ev.id AND mr.id_operacion IS NOT NULL) END,
    'id_excepcion', NULL,
    'concepto_codigo', co.codigo,
    'concepto_nombre', co.nombre,
    'categoria', co.categoria,
    'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'importe aprobado del evento',
    'base_calculo', COALESCE(ev.base_calculo, 0),
    'cantidad', COALESCE(ev.cantidad, 1),
    'tarifa', COALESCE(ev.tarifa_aplicada, ev.importe_aprobado, 0),
    'importe', ev.importe_aprobado,
    'datos_origen', jsonb_build_object(
      'tipo_evento', te.codigo,
      'categoria_evento', te.categoria,
      'fecha_evento', ev.fecha_evento,
      'evidencia', ev.evidencia,
      'referencias_marketing',CASE WHEN ev.datos->>'flujo'='MARKETING_CAPTURA_V1' THEN ev.datos->'fuente_operacion' ELSE NULL END
    )
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_beneficiario = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co ON co.id = te.id_concepto
  WHERE te.categoria NOT IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND public.f_private_compensacion_marketing_evento_vigente(ev.id)
    AND (NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador cp JOIN public.tb_usuario up ON up.id=cp.id_usuario WHERE cp.id=p_id_colaborador AND up.id_rol=2)
      OR public.f_private_compensacion_pagos_evento_vigente(ev.id))
    AND ev.datos->>'flujo' IS DISTINCT FROM 'TIKTOK_CLIENTE_NUEVO_7_DIAS'
    AND co.codigo NOT IN ('BONO_PUNTUALIDAD','BONO_LIDERAZGO')
    -- Una incidencia posterior a la revision afecta el bono todavia no liquidado.
    -- Pendiente: retener para revisar; confirmado: no aplica. Sin alterar pagos historicos.
    AND (te.codigo<>'META_SEDE_SAFETYPAY' OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_asignacion a
      CROSS JOIN LATERAL public.f_private_compensacion_meta_sede_chats(a.id_sucursal,ev.periodo_imputacion) ch
      WHERE a.id=(ev.criterios_validacion_snapshot->>'id_asignacion')::bigint
        AND ((ch->>'pendientes')::bigint>0 OR (ch->>'confirmados')::bigint>0)))
), detalle_incidencia_descuento AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', (ev.criterios_validacion_snapshot ->> 'id_concepto_descuento')::bigint,
    'id_regla', NULL, 'tipo_origen', 'EVENTO',
    'clave_origen', 'INCIDENCIA_DESCUENTO:' || ev.id,
    'id_evento', ev.id, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', CASE WHEN efectivo.cronologico THEN 'Incidencia confirmada posterior a perdida de puntualidad; orden cronologico del hecho' ELSE 'descuento aprobado de incidencia' END,
    'base_calculo', 1, 'cantidad', 1,
    'tarifa', efectivo.importe, 'importe', efectivo.importe,
    'datos_origen', jsonb_build_object('id_penalidad_tipo', ev.id_penalidad_tipo,
      'importe_snapshot_original',ev.importe_aprobado,'evaluacion_cronologica',efectivo.cronologico)
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_responsable = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co
    ON co.id = (ev.criterios_validacion_snapshot ->> 'id_concepto_descuento')::bigint
  CROSS JOIN LATERAL (
    SELECT coalesce(ev.criterios_validacion_snapshot->>'codigo_penalidad',
      (SELECT pt.codigo FROM public.tb_compensacion_penalidad_tipo pt WHERE pt.id=ev.id_penalidad_tipo),'') AS codigo
  ) penalidad
  CROSS JOIN LATERAL (
    SELECT CASE WHEN penalidad.codigo IN('JEFE_UNIFORME','JEFE_INDISCIPLINA')
      THEN public.f_private_compensacion_jefatura_descuento_incidente(ev.id)
      WHEN penalidad.codigo ~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$' THEN public.f_private_compensacion_pagos_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA') THEN public.f_private_compensacion_marketing_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA') THEN public.f_private_compensacion_atc_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA')
      THEN public.f_private_compensacion_facturacion_descuento_incidente(ev.id)
      ELSE ev.importe_aprobado END AS importe,
      penalidad.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA','JEFE_UNIFORME','JEFE_INDISCIPLINA','FAC_UNIFORME','FAC_INDISCIPLINA','MKT_UNIFORME','MKT_INDISCIPLINA') AS cronologico
  ) efectivo
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND penalidad.codigo <> 'JEFE_ERROR_CUADRO' AND penalidad.codigo !~ '^PAG_[A-Z_]+_ERROR_CUADRO$'
), detalle_incidencia_bono AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', (ev.criterios_validacion_snapshot ->> 'id_concepto_bono_reportante')::bigint,
    'id_regla', NULL, 'tipo_origen', 'EVENTO',
    'clave_origen', 'INCIDENCIA_BONO:' || ev.id,
    'id_evento', ev.id, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'bono aprobado al reportante',
    'base_calculo', 1, 'cantidad', 1,
    'tarifa', (ev.criterios_validacion_snapshot ->> 'importe_bono_reportante')::numeric,
    'importe', (ev.criterios_validacion_snapshot ->> 'importe_bono_reportante')::numeric,
    'datos_origen', jsonb_build_object('id_penalidad_tipo', ev.id_penalidad_tipo)
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_beneficiario = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co
    ON co.id = (ev.criterios_validacion_snapshot ->> 'id_concepto_bono_reportante')::bigint
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND COALESCE(
      NULLIF(ev.criterios_validacion_snapshot ->> 'importe_bono_reportante', '')::numeric,
      0
    ) > 0
    AND ev.datos->>'rol_reportante_registro' IS DISTINCT FROM '5'
), detalle_ajustes AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', aj.id_concepto, 'id_regla', NULL,
    'tipo_origen', 'AJUSTE', 'clave_origen', 'AJUSTE:' || aj.id,
    'id_evento', NULL, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', aj.naturaleza,
    'regla_snapshot', '{}'::jsonb, 'formula_snapshot', 'ajuste aprobado',
    'base_calculo', aj.monto, 'cantidad', 1, 'tarifa', aj.monto, 'importe', aj.monto,
    'datos_origen', jsonb_build_object('motivo', aj.motivo, 'evidencia', aj.evidencia)
  ) AS linea
  FROM public.tb_compensacion_ajuste aj
  JOIN public.tb_compensacion_concepto co ON co.id = aj.id_concepto
  WHERE aj.id_periodo_destino = p_id_periodo
    AND aj.id_colaborador = p_id_colaborador
    AND aj.estado_ajuste = 'APROBADO'
), metas_auto AS (
  SELECT public.f_private_compensacion_meta_area_calcular(p_id_periodo,p_id_colaborador) AS datos
), puntualidad_auto AS (
  SELECT public.f_private_compensacion_puntualidad_mes(pe.periodo,p_id_colaborador) AS datos FROM periodo pe
), liderazgo_auto AS (
  SELECT public.f_private_compensacion_liderazgo_mes(pe.periodo,p_id_colaborador) AS datos FROM periodo pe
  ), detalles_base AS (
  SELECT linea FROM detalle_sueldo
  UNION ALL SELECT linea FROM detalle_asistencia
  UNION ALL SELECT linea FROM detalle_operaciones WHERE public.f_private_compensacion_captacion_linea_aprobada(linea,p_id_colaborador)
  UNION ALL SELECT linea FROM detalle_eventos
  UNION ALL SELECT j FROM public.f_private_compensacion_marketing_descuentos(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_pagos_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_jefatura_registro_presencial(p_id_periodo,p_id_colaborador) j
    UNION ALL SELECT j FROM public.f_private_compensacion_facturacion_auditoria_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_tiktok_detalles(p_id_periodo,p_id_colaborador) j WHERE public.f_private_compensacion_captacion_linea_aprobada(j,p_id_colaborador)
  UNION ALL SELECT linea FROM detalle_incidencia_descuento
  UNION ALL SELECT linea FROM detalle_incidencia_bono
  UNION ALL SELECT linea FROM detalle_ajustes
  UNION ALL SELECT x FROM metas_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'detalles') x
  UNION ALL SELECT x || jsonb_build_object('id_asignacion',t.id_asignacion,'id_plan_version',t.id_plan_version,
    'fecha_inicio_tramo',t.fecha_inicio,'fecha_fin_tramo',t.fecha_fin)
    FROM liderazgo_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'detalles') x
    CROSS JOIN LATERAL (SELECT tx.* FROM tramos tx WHERE tx.id_asignacion=(x->>'id_asignacion')::bigint
      ORDER BY tx.fecha_fin DESC,tx.fecha_inicio DESC LIMIT 1) t
  UNION ALL SELECT jsonb_build_object(
    'id_asignacion',t.id_asignacion,'id_plan_version',t.id_plan_version,
    'fecha_inicio_tramo',t.fecha_inicio,'fecha_fin_tramo',t.fecha_fin,
    'id_concepto',(b.datos->>'id_concepto')::bigint,'id_regla',(b.datos->>'id_regla')::bigint,
    'tipo_origen','ASISTENCIA','clave_origen','PUNTUALIDAD:'||(b.datos->>'periodo')||':'||p_id_colaborador,
    'id_evento',NULL,'id_jornada',(b.datos->>'id_jornada')::bigint,'id_operacion',NULL,'id_excepcion',NULL,
    'concepto_codigo','BONO_PUNTUALIDAD','concepto_nombre','Bono puntualidad y disciplina',
    'categoria','BONO','naturaleza','INGRESO','regla_snapshot',b.datos->'regla_snapshot',
    'formula_snapshot','Bono mensual automático: sin tardanzas mayores a 5 minutos',
    'base_calculo',1,'cantidad',1,'tarifa',(b.datos->>'importe')::numeric,
    'importe',(b.datos->>'importe')::numeric,'datos_origen',b.datos)
    FROM puntualidad_auto b
    JOIN public.tb_asistencia_jornada j ON j.id=(b.datos->>'id_jornada')::bigint
    JOIN tramos t ON t.id_asignacion=(b.datos->>'id_asignacion')::bigint
      AND j.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
    WHERE b.datos->>'estado'='CONSERVA' AND (b.datos->>'importe')::numeric>0
  ), detalles AS (
    SELECT linea FROM detalles_base
    UNION ALL SELECT x FROM public.f_private_compensacion_pagos_cuadro(p_id_periodo,p_id_colaborador,
      coalesce((SELECT sum((linea->>'importe')::numeric) FROM detalles_base WHERE linea->>'categoria'='COMISION' AND linea->>'naturaleza'='INGRESO'),0)) x
    UNION ALL
    SELECT x FROM public.f_private_compensacion_jefatura_cuadro(p_id_periodo,p_id_colaborador,
      coalesce((SELECT sum((linea->>'importe')::numeric) FROM detalles_base
        WHERE linea->>'categoria'='COMISION' AND linea->>'naturaleza'='INGRESO'),0)) x
  ), bloqueos AS (
  SELECT jsonb_build_object('codigo','MARKETING_FUENTE_EN_REVISION','mensaje','Fuente de Marketing aprobada requiere revision o ajuste autorizado','id_evento',e.id) bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  WHERE (e.id_colaborador_beneficiario=p_id_colaborador OR e.id_colaborador_responsable=p_id_colaborador) AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_marketing_evento_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','PAGOS_FUENTE_EN_REVISION','mensaje','Una fuente aprobada de Pagos requiere nueva revision','id_evento',e.id) bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2
  WHERE c.id=p_id_colaborador AND e.estado_evento='APROBADO' AND e.id_penalidad_tipo IS NULL AND NOT public.f_private_compensacion_pagos_evento_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','FACTURACION_AUDITORIA_EN_REVISION','mensaje','Una fuente de auditoria aprobada requiere nueva revision antes de consolidar','id_evento',e.id) AS bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  WHERE e.id_colaborador_beneficiario=p_id_colaborador AND e.estado_evento='APROBADO' AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
    AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','FACTURACION_INNOVACION_EN_IMPLEMENTACION','mensaje','La propuesta requiere implementacion comprobada antes de consolidar','id_evento',e.id)
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo='PROPUESTA_INNOVACION'
  JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario
  JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=5
  WHERE c.id=p_id_colaborador AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_innovacion_comprobada(e.id)
  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'SIN_ASIGNACION',
    'mensaje', 'El colaborador no tiene tramos de asignacion con matriz publicada'
  ) AS bloqueo
  WHERE NOT EXISTS (SELECT 1 FROM tramos)

  UNION ALL
  SELECT jsonb_build_object('codigo', 'CALENDARIO_ANIO_PENDIENTE',
    'mensaje', 'El calendario de feriados de la regla no cubre el anio del periodo', 'id_regla', rs.id_regla)
  FROM reglas_sueldo rs CROSS JOIN periodo pe
  WHERE rs.regla_configuracion ? 'calendario_anio'
    AND rs.regla_configuracion ->> 'calendario_anio' IS DISTINCT FROM EXTRACT(year FROM pe.periodo)::integer::text

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'SIN_REGLA_SUELDO',
    'mensaje', 'Un tramo no tiene regla de sueldo FIJO o POR_DIA',
    'id_asignacion', id_asignacion,
    'id_plan_version', id_plan_version
  )
  FROM reglas_sueldo
  WHERE id_regla IS NULL
     OR tipo_calculo NOT IN ('FIJO', 'POR_DIA')
     OR COALESCE(
       regla_configuracion ->> 'metodo_prorrateo',
       'DIAS_CALENDARIO'
     ) NOT IN ('DIAS_CALENDARIO', 'DIAS_PAGABLES', 'DIAS_LABORABLES')
     OR (
       regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
       AND (tipo_calculo <> 'FIJO' OR dias_laborables_periodo <= 0)
     )
     OR (
       COALESCE(
         regla_configuracion ->> 'metodo_prorrateo',
         'DIAS_CALENDARIO'
       ) = 'DIAS_PAGABLES'
       AND regla_configuracion ? 'divisor_dias'
       AND (
         regla_configuracion ->> 'divisor_dias' !~ '^[0-9]+([.][0-9]+)?$'
         OR CASE
           WHEN regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
             THEN (regla_configuracion ->> 'divisor_dias')::numeric <= 0
           ELSE true
         END
       )
     )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_INCOMPLETA',
    'mensaje', 'Faltan jornadas consolidadas para un tramo con prorrateo por asistencia',
    'id_asignacion', rs.id_asignacion,
    'jornadas_esperadas', esperado.jornadas_esperadas,
    'jornadas_registradas', esperado.jornadas_registradas
  )
  FROM reglas_sueldo rs
  JOIN LATERAL (
    SELECT
      (
        SELECT COUNT(*)
        FROM generate_series(rs.fecha_inicio, rs.fecha_fin, INTERVAL '1 day') gs
        JOIN public.tb_compensacion_jornada jo ON jo.id = rs.id_jornada
        WHERE EXTRACT(isodow FROM gs)::smallint = ANY(jo.dias_semana)
          AND NOT (gs::date = ANY(rs.fechas_no_laborables))
      ) AS jornadas_esperadas,
      (
        SELECT COUNT(*)
        FROM public.tb_asistencia_jornada aj
        WHERE aj.id_asignacion = rs.id_asignacion
          AND aj.id_colaborador = p_id_colaborador
          AND aj.fecha BETWEEN rs.fecha_inicio AND rs.fecha_fin
          AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(rs.jornada_dias_semana)
          AND NOT (aj.fecha = ANY(rs.fechas_no_laborables))
      ) AS jornadas_registradas
  ) esperado ON true
  WHERE COALESCE(
      rs.regla_configuracion ->> 'metodo_prorrateo',
      'DIAS_CALENDARIO'
    ) IN ('DIAS_PAGABLES', 'DIAS_LABORABLES')
    AND rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND esperado.jornadas_registradas < esperado.jornadas_esperadas

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_MARCACION_INCOMPLETA',
    'mensaje', 'Una marcacion incompleta requiere resolucion antes de liquidar',
    'id_asignacion', rs.id_asignacion,
    'id_jornada', aj.id,
    'fecha', aj.fecha,
    'estado_dia', aj.estado_dia
  )
  FROM reglas_sueldo rs
  JOIN public.tb_asistencia_jornada aj ON aj.id_asignacion = rs.id_asignacion
    AND aj.id_colaborador = p_id_colaborador
    AND aj.fecha BETWEEN rs.fecha_inicio AND rs.fecha_fin
  WHERE rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND (rs.tipo_calculo = 'POR_DIA'
      OR COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO')
        IN ('DIAS_PAGABLES', 'DIAS_LABORABLES'))
    AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(rs.jornada_dias_semana)
    AND NOT (aj.fecha = ANY(rs.fechas_no_laborables))
    AND aj.estado_dia IN ('FALTA_ENTRADA', 'FALTA_SALIDA', 'PENDIENTE')

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'REGLA_ASISTENCIA_NO_SOPORTADA',
    'mensaje', 'Una regla automatica de asistencia usa un tipo de calculo no soportado',
    'id_regla', id,
    'tipo_calculo', tipo_calculo
  )
  FROM reglas_asistencia
  WHERE tipo_calculo NOT IN ('FIJO', 'POR_MINUTO', 'POR_UNIDAD')
     OR (configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
       AND (sueldo_tipo_calculo IS DISTINCT FROM 'FIJO' OR sueldo_mensual IS NULL
         OR sueldo_mensual <= 0 OR dias_laborables_periodo <= 0 OR minutos_ordinarios <= 0))

  UNION ALL
  SELECT jsonb_build_object('codigo', 'TRABAJO_NO_LABORABLE_PENDIENTE',
    'mensaje', 'Hay trabajo registrado fuera del calendario; requiere evaluar compensacion o descanso',
    'id_jornada', aj.id, 'fecha', aj.fecha)
  FROM tramos t JOIN public.tb_asistencia_jornada aj ON aj.id_asignacion = t.id_asignacion
    AND aj.id_colaborador = p_id_colaborador AND aj.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
  WHERE t.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS' AND aj.estado_dia = 'COMPLETO'
    AND (aj.fecha = ANY(t.fechas_no_laborables)
      OR EXTRACT(isodow FROM aj.fecha)::smallint <> ALL(t.jornada_dias_semana))

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_PENDIENTE',
    'mensaje', 'Existen solicitudes de asistencia pendientes'
  )
  WHERE EXISTS (
    SELECT 1
    FROM public.tb_asistencia_solicitud so
    JOIN public.tb_asistencia_jornada aj ON aj.id = so.id_jornada
    JOIN periodo pe ON true
    WHERE so.id_colaborador = p_id_colaborador
      AND so.estado_solicitud = 'PENDIENTE'
      AND aj.fecha BETWEEN pe.fecha_inicio AND pe.fecha_fin
  )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'EVENTO_PENDIENTE',
    'mensaje', 'Existen eventos monetarios pendientes de decision'
  )
  WHERE EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    JOIN periodo pe ON true
    WHERE ev.periodo_imputacion = pe.periodo
      AND te.codigo <> 'BONO_PUNTUALIDAD'
      -- El evento de captura TikTok sigue pendiente: la conversion se calcula
      -- desde operaciones finales y la cuota de jefatura tiene revision propia.
      AND NOT (te.codigo='TIKTOK_LIVE' AND ev.fuente='CLIENTE'
        AND ev.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS')
      AND ev.estado_evento IN ('BORRADOR', 'PENDIENTE')
      AND p_id_colaborador IN (
        ev.id_colaborador_beneficiario,
        ev.id_colaborador_responsable
      )
      AND (
        te.id_concepto IS NOT NULL
        OR te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
      )
  )

  UNION ALL
  SELECT jsonb_build_object('codigo','META_SEDE_CHATS_EN_REVISION',
    'mensaje','El bono de meta de sede requiere revisar reportes de chats; un pendiente no lo anula')
  WHERE EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento AND te.codigo='META_SEDE_SAFETYPAY'
    JOIN periodo pe ON pe.periodo=ev.periodo_imputacion
    JOIN public.tb_compensacion_asignacion a ON a.id=(ev.criterios_validacion_snapshot->>'id_asignacion')::bigint
    CROSS JOIN LATERAL public.f_private_compensacion_meta_sede_chats(a.id_sucursal,ev.periodo_imputacion) ch
    WHERE ev.id_colaborador_beneficiario=p_id_colaborador AND ev.estado_evento='APROBADO'
      AND (ch->>'pendientes')::bigint>0)

  UNION ALL
  SELECT jsonb_build_object('codigo','CUOTA_TIKTOK_PENDIENTE',
    'mensaje','Hay conversiones TikTok de Jefatura pagadas cuya cuota de sede aun no tiene revision administrativa')
  WHERE EXISTS (
    SELECT 1 FROM public.f_private_compensacion_tiktok_clientes(p_id_colaborador) j
    JOIN periodo pe ON ((j->>'fecha_efectiva')::timestamptz AT TIME ZONE pe.zona_horaria)::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
    WHERE j->'requiere_cuota'='true'::jsonb AND j->>'estado_operacion'='Pagado'
      AND j#>'{revision_cuota,cuota_cumplida}' IS NULL
  )
  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'EXCEPCION_NO_IMPLEMENTADA',
    'mensaje', 'Existe una excepcion aprobada que requiere definir modo ADICION o REEMPLAZO',
    'id_excepcion', ex.id
  )
  FROM public.tb_compensacion_excepcion ex
  JOIN periodo pe ON true
  WHERE ex.id_colaborador = p_id_colaborador
    AND ex.estado_aprobacion = 'APROBADA'
    AND ex.fecha_inicio <= pe.fecha_fin
    AND (ex.fecha_fin IS NULL OR ex.fecha_fin >= pe.fecha_inicio)
  UNION ALL
  SELECT x FROM metas_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'bloqueos') x
  UNION ALL
  SELECT x FROM liderazgo_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'bloqueos') x
), totales AS (
  SELECT
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'SUELDO' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_sueldo,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'BONO' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_bonos,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'COMISION' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_comisiones,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'naturaleza' = 'DESCUENTO'
    ), 0) AS total_descuentos
  FROM detalles
)
SELECT jsonb_build_object(
  'periodo', (SELECT to_jsonb(pe) FROM periodo pe),
  'colaborador', (SELECT jsonb_build_object(
    'id', c.id,
    'tipo_documento', c.tipo_documento,
    'numero_documento', c.numero_documento,
    'nombre_completo', c.nombre_completo
  ) FROM colaborador c),
  'tramos', COALESCE((SELECT jsonb_agg(jsonb_build_object(
    'id_asignacion', t.id_asignacion,
    'id_plan_version', t.id_plan_version,
    'fecha_inicio', t.fecha_inicio,
    'fecha_fin', t.fecha_fin,
    'dias_calendario', t.dias_calendario,
    'dias_pagables', t.dias_pagables,
    'dias_laborables_periodo', t.dias_laborables_periodo,
    'dias_laborables_tramo', t.dias_laborables_tramo,
    'dias_pagables_laborables', t.dias_pagables_laborables,
    'asignacion_snapshot', jsonb_build_object(
      'id_cargo', t.id_cargo, 'cargo_codigo', t.cargo_codigo, 'cargo_nombre', t.cargo_nombre,
      'id_sucursal', t.id_sucursal, 'sucursal_nombre', t.sucursal_nombre,
      'id_jornada', t.id_jornada, 'jornada_codigo', t.jornada_codigo,
      'jornada_nombre', t.jornada_nombre, 'id_plan', t.id_plan,
      'plan_codigo', t.plan_codigo, 'plan_nombre', t.plan_nombre,
      'numero_version', t.numero_version
    )
  ) ORDER BY t.fecha_inicio, t.id_asignacion) FROM tramos t), '[]'::jsonb),
  'detalles', COALESCE((SELECT jsonb_agg(linea ORDER BY linea ->> 'clave_origen') FROM detalles), '[]'::jsonb),
  'bloqueos', COALESCE((SELECT jsonb_agg(bloqueo) FROM bloqueos), '[]'::jsonb),
  'puede_calcular', NOT EXISTS (SELECT 1 FROM bloqueos),
  'total_sueldo', ROUND(t.total_sueldo, 2),
  'total_bonos', ROUND(t.total_bonos, 2),
  'total_comisiones', ROUND(t.total_comisiones, 2),
  'total_descuentos', ROUND(t.total_descuentos, 2),
  'total_pagar', ROUND(
    t.total_sueldo + t.total_bonos + t.total_comisiones - t.total_descuentos,
    2
  )
)
FROM totales t;
$function$
;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE p.proname IN ('f_post_compensacion_captacion_resolver') ORDER BY n.nspname,p.proname;
