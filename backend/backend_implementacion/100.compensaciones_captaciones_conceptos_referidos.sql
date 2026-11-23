-- Comisiones separadas por concepto. Instalar despues de 99 y de la evolucion de tablas 18/99.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_fuente(p_cliente bigint, p_colaborador bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE usuario bigint; es_pagos boolean:=false; resultado jsonb;
BEGIN
 SELECT id_usuario INTO usuario FROM public.tb_compensacion_colaborador WHERE id=p_colaborador;
 WITH clientes AS MATERIALIZED (
    SELECT c.id,p_colaborador id_colaborador,c.nombre,c.numero_documento documento,c.tipo_documento,c.celular,c.id_comunidad,c.fecha_registro,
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
    WHERE c.id=p_cliente AND c.id_usuario=usuario
  ) SELECT to_jsonb(c) INTO resultado FROM clientes c;
 RETURN resultado;
END; $function$;


CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_huella(j jsonb)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT md5(jsonb_build_object('cliente',j->'id','documento',j->'documento','nombre',j->'nombre',
 'registro',j->'fecha_registro','canal',j->'canal','operacion',j->'id_operacion',
 'pago',j->'fecha_efectiva','monto',j->'monto','regla',j->'id_regla','importe',j->'ganancia',
 'parametros',(SELECT to_jsonb(r) FROM public.tb_compensacion_regla r WHERE r.id=(j->>'id_regla')::bigint),
 'evidencias',CASE WHEN j->>'concepto_codigo'='COMISION_TIKTOK_LIVE' THEN (SELECT jsonb_agg(jsonb_build_object('id',e.id,'estado',e.estado_evento,'evidencia',e.evidencia) ORDER BY e.id)
  FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=e.id
  WHERE ref.id_cliente=(j->>'id')::bigint AND e.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS') ELSE NULL END)::text);
$function$;


CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_fuente_concepto(p_cliente bigint,p_colaborador bigint,p_concepto text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth' AS $function$
DECLARE j jsonb;
BEGIN
 IF p_concepto='COMISION_REGISTRO_EFECTIVIZACION' THEN RETURN public.f_private_compensacion_captacion_fuente(p_cliente,p_colaborador); END IF;
 IF p_concepto IS DISTINCT FROM 'COMISION_TIKTOK_LIVE' THEN RAISE EXCEPTION 'Concepto de captacion invalido'; END IF;
 SELECT x INTO j FROM public.f_private_compensacion_tiktok_clientes(p_colaborador) x WHERE (x->>'id')::bigint=p_cliente;
 RETURN j||jsonb_build_object('concepto_codigo',p_concepto,'canal','TIKTOK_LIVE');
END; $function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_revision(j jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE r public.tb_compensacion_captacion_revision%ROWTYPE; u public.tb_usuario%ROWTYPE;
 h text; estado text; elegible boolean; protegido boolean; propio boolean; permiso boolean; periodo_pago date;
BEGIN
 h:=public.f_private_compensacion_captacion_huella(j);
 SELECT * INTO r FROM public.tb_compensacion_captacion_revision WHERE id_cliente=(j->>'id')::bigint AND id_colaborador=(j->>'id_colaborador')::bigint AND concepto_codigo=coalesce(j->>'concepto_codigo','COMISION_REGISTRO_EFECTIVIZACION') ORDER BY id DESC LIMIT 1;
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
  WHERE x=CASE WHEN j->>'concepto_codigo'='COMISION_TIKTOK_LIVE' THEN '/compensaciones/otros-bonos/tiktok_live' ELSE '/compensaciones/atenciones' END);
 RETURN jsonb_build_object('concepto_codigo',coalesce(j->>'concepto_codigo','COMISION_REGISTRO_EFECTIVIZACION'),'estado_aprobacion',estado,'comision_propuesta',j->'ganancia',
  'ganancia',CASE WHEN estado='APROBADO' THEN (j->>'ganancia')::numeric ELSE 0 END,
  'revision_version',md5(h||coalesce(r.id::text,'')),'motivo_revision',r.motivo,'fecha_revision',r.fecha_revision,
  'revisado_por',(SELECT nombre FROM public.tb_usuario WHERE id=r.id_usuario_revisa),
  'puede_resolver',coalesce(permiso AND NOT propio AND NOT protegido AND elegible AND estado IN('PENDIENTE_APROBACION','REQUIERE_REVISION'),false),
  'bloqueo_revision',CASE WHEN propio THEN 'Requiere un revisor independiente' WHEN protegido THEN 'Periodo o sueldo consolidado: requiere ajuste auditado' WHEN NOT coalesce(elegible,false) THEN 'Primero debe cumplir pago, plazo y regla vigente' ELSE '' END);
END; $function$;


CREATE OR REPLACE FUNCTION public.f_get_compensacion_captacion_revision_concepto(p_cliente bigint, p_colaborador bigint,p_concepto text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE j jsonb; u public.tb_usuario%ROWTYPE; ruta text;
BEGIN
 SELECT u1.* INTO u FROM public.tb_usuario u1 JOIN public.tb_estado s ON s.id=u1.id_estado AND upper(btrim(s.nombre))='ACTIVO' WHERE u1.auth_user_id=auth.uid();
 IF u.id IS NULL OR NOT(coalesce(u.flag_super_admin,false) OR u.id_rol=1) THEN RAISE EXCEPTION 'Revision exclusiva de Administracion'; END IF;
 j:=public.f_private_compensacion_captacion_fuente_concepto(p_cliente,p_colaborador,p_concepto);
 IF j IS NULL THEN RAISE EXCEPTION 'La captacion no existe o cambio de responsable'; END IF;
 ruta:=CASE WHEN p_concepto='COMISION_TIKTOK_LIVE' THEN '/compensaciones/otros-bonos/tiktok_live' ELSE '/compensaciones/atenciones' END;
 IF NOT coalesce(u.flag_super_admin,false) AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements_text(public.f_get_tb_navegacion_x_usuario(u.id)->'rutas_permitidas') x WHERE x=ruta) THEN RAISE EXCEPTION 'No tiene permiso para esta opcion'; END IF;
 RETURN j||public.f_private_compensacion_captacion_revision(j)||jsonb_build_object('historial',
  (SELECT coalesce(jsonb_agg(jsonb_build_object('decision',r.decision,'motivo',r.motivo,'fecha',r.fecha_revision,'usuario',autor.nombre) ORDER BY r.id DESC),'[]') FROM public.tb_compensacion_captacion_revision r JOIN public.tb_usuario autor ON autor.id=r.id_usuario_revisa WHERE r.id_cliente=p_cliente AND r.id_colaborador=p_colaborador AND r.concepto_codigo=p_concepto),
  'notas',(SELECT coalesce(jsonb_agg(jsonb_build_object('nota',n.nota,'fecha',n.fecha_registro,'usuario',autor.nombre) ORDER BY n.id DESC),'[]') FROM public.tb_compensacion_captacion_nota n JOIN public.tb_usuario autor ON autor.id=n.id_usuario WHERE n.id_cliente=p_cliente AND n.id_colaborador=p_colaborador));
END; $function$;


CREATE OR REPLACE FUNCTION public.f_post_compensacion_captacion_resolver_concepto(p_cliente bigint, p_colaborador bigint, p_concepto text, p_version text, p_decision text, p_motivo text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE j jsonb; fuente jsonb; revision jsonb; periodo_pago date;
BEGIN
 j:=public.f_get_compensacion_captacion_revision_concepto(p_cliente,p_colaborador,p_concepto);
 IF p_decision IS NULL OR p_decision NOT IN('APROBADO','RECHAZADO') THEN RAISE EXCEPTION 'Decision invalida'; END IF;
 -- Confirmacion simple: registra la accion sin exigir una nota escrita por el usuario.
 p_motivo:=coalesce(nullif(btrim(p_motivo),''),CASE WHEN p_decision='APROBADO' THEN 'Aprobado mediante confirmacion administrativa' ELSE 'Rechazado mediante confirmacion administrativa' END);
 IF length(btrim(coalesce(p_motivo,'')))<10 THEN RAISE EXCEPTION 'Indica el motivo de la decision (minimo diez caracteres)'; END IF;
 periodo_pago:=date_trunc('month',(j->>'fecha_efectiva')::timestamptz AT TIME ZONE 'America/Lima')::date;
 PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=periodo_pago ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_cliente WHERE id=p_cliente FOR UPDATE;
 PERFORM id FROM public.tb_operacion_proceso WHERE id_cliente=p_cliente OR id_operacion_padre=(j->>'id_operacion')::bigint ORDER BY id FOR SHARE;
 PERFORM id FROM public.tb_compensacion_regla WHERE id=(j->>'id_regla')::bigint FOR SHARE;
 j:=public.f_get_compensacion_captacion_revision_concepto(p_cliente,p_colaborador,p_concepto);
 IF p_version IS NULL OR p_version IS DISTINCT FROM j->>'revision_version' THEN RAISE EXCEPTION 'La captacion o su operacion cambiaron; actualiza antes de decidir'; END IF;
 IF NOT coalesce((j->>'puede_resolver')::boolean,false) THEN RAISE EXCEPTION '%',coalesce(nullif(j->>'bloqueo_revision',''),'La captacion ya fue resuelta o no admite decision'); END IF;
 fuente:=public.f_private_compensacion_captacion_fuente_concepto(p_cliente,p_colaborador,p_concepto);
 INSERT INTO public.tb_compensacion_captacion_revision(id_cliente,id_colaborador,concepto_codigo,decision,motivo,huella,fuente_snapshot,id_usuario_revisa)
 VALUES(p_cliente,p_colaborador,p_concepto,p_decision,btrim(p_motivo),public.f_private_compensacion_captacion_huella(fuente),fuente,(SELECT id FROM public.tb_usuario WHERE auth_user_id=auth.uid()));
 PERFORM public.f_private_compensacion_seguimiento_encolar(periodo_pago,'Decision administrativa de captacion');
 RETURN public.f_get_compensacion_captacion_revision_concepto(p_cliente,p_colaborador,p_concepto);
END; $function$;


CREATE OR REPLACE FUNCTION public.f_post_compensacion_captacion_nota_concepto(p_cliente bigint, p_colaborador bigint, p_concepto text, p_nota text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
BEGIN
 PERFORM public.f_get_compensacion_captacion_revision_concepto(p_cliente,p_colaborador,p_concepto);
 IF p_nota IS NULL OR length(btrim(p_nota)) NOT BETWEEN 1 AND 2000 THEN RAISE EXCEPTION 'Escribe una nota de 1 a 2000 caracteres'; END IF;
 INSERT INTO public.tb_compensacion_captacion_nota(id_cliente,id_colaborador,nota,id_usuario)
 VALUES(p_cliente,p_colaborador,btrim(p_nota),(SELECT id FROM public.tb_usuario WHERE auth_user_id=auth.uid()));
 RETURN public.f_get_compensacion_captacion_revision_concepto(p_cliente,p_colaborador,p_concepto);
END; $function$;


CREATE OR REPLACE FUNCTION public.f_get_compensacion_captacion_revision(p_cliente bigint,p_colaborador bigint) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth' AS $function$ SELECT public.f_get_compensacion_captacion_revision_concepto(p_cliente,p_colaborador,'COMISION_REGISTRO_EFECTIVIZACION'); $function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_captacion_nota(p_cliente bigint,p_colaborador bigint,p_nota text) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth' AS $function$ SELECT public.f_post_compensacion_captacion_nota_concepto(p_cliente,p_colaborador,'COMISION_REGISTRO_EFECTIVIZACION',p_nota); $function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_captacion_resolver(p_cliente bigint,p_colaborador bigint,p_version text,p_decision text,p_motivo text DEFAULT NULL) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth' AS $function$ SELECT public.f_post_compensacion_captacion_resolver_concepto(p_cliente,p_colaborador,'COMISION_REGISTRO_EFECTIVIZACION',p_version,p_decision,p_motivo); $function$;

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
 ), evaluadas AS (SELECT j||jsonb_build_object('canal','TIKTOK_LIVE','concepto_codigo','COMISION_TIKTOK_LIVE','registrado_por',(SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id=(j->>'id_colaborador')::bigint))||public.f_private_compensacion_captacion_revision(j||jsonb_build_object('canal','TIKTOK_LIVE','concepto_codigo','COMISION_TIKTOK_LIVE')) j FROM clientes), filtradas AS (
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
$function$;


CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_linea_aprobada(linea jsonb, p_colaborador bigint)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE fuente jsonb; revision jsonb; cliente bigint;
BEGIN
 IF linea#>>'{datos_origen,fuente_operacion}' IS DISTINCT FROM 'CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS' AND linea->>'concepto_codigo' IS DISTINCT FROM 'COMISION_TIKTOK_LIVE' THEN RETURN true; END IF;
 cliente:=coalesce(linea#>>'{datos_origen,id_cliente}',linea#>>'{datos_origen,id}')::bigint;
 fuente:=public.f_private_compensacion_captacion_fuente_concepto(cliente,p_colaborador,linea->>'concepto_codigo');
 IF fuente IS NULL THEN RETURN false; END IF;
 revision:=public.f_private_compensacion_captacion_revision(fuente||jsonb_build_object('id_colaborador',p_colaborador));
 RETURN revision->>'estado_aprobacion'='APROBADO' AND fuente->>'id_operacion'=linea->>'id_operacion' AND fuente->>'id_regla'=linea->>'id_regla' AND (fuente->>'ganancia')::numeric=(linea->>'importe')::numeric;
END; $function$;


CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_detalles(p_periodo bigint, p_colaborador bigint)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT jsonb_build_object('id_asignacion',j->'id_asignacion','id_plan_version',j->'id_plan_version',
   'fecha_inicio_tramo',pe.fecha_inicio,'fecha_fin_tramo',pe.fecha_fin,
   'id_concepto',co.id,'id_regla',j->'id_regla','tipo_origen','OPERACION',
   'clave_origen','CAPTACION:COMISION_TIKTOK_LIVE:'||(j->>'id')||':'||p_colaborador,
   'id_evento',NULL,'id_jornada',NULL,'id_operacion',j->'id_operacion','id_excepcion',NULL,
   'concepto_codigo',co.codigo,'concepto_nombre',co.nombre,'categoria',co.categoria,'naturaleza',co.naturaleza,
   'regla_snapshot',j->'regla_snapshot','formula_snapshot','primera operación final pagada en 168 horas desde el registro TikTok',
   'base_calculo',j->'monto','cantidad',1,'tarifa',j->'ganancia','importe',j->'ganancia',
   'datos_origen',j||jsonb_build_object('fuente_operacion','TIKTOK_CLIENTE_NUEVO_7_DIAS'))
 FROM public.tb_compensacion_periodo pe CROSS JOIN LATERAL public.f_private_compensacion_tiktok_clientes(p_colaborador) j
 JOIN public.tb_compensacion_concepto co ON co.id=(j->>'id_concepto')::bigint
 WHERE pe.id=p_periodo AND j->>'estado'='BONO_HABILITADO' AND (j->>'ganancia')::numeric IS NOT NULL
   AND ((j->>'fecha_efectiva')::timestamptz AT TIME ZONE pe.zona_horaria)::date BETWEEN pe.fecha_inicio AND pe.fecha_fin;
$function$;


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
    'clave_origen', CASE WHEN ro.fuente_operacion='CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'
 THEN 'CAPTACION:COMISION_REGISTRO_EFECTIVIZACION:'||ro.id_cliente||':'||p_id_colaborador
 ELSE 'OPERACION:' || ro.id_operacion || ':REGLA:' || ro.id_regla END,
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
$function$;


CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_coincidencias(p_id bigint)
RETURNS SETOF jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public' AS $function$
 SELECT jsonb_build_object('id',op.id,'codigo',op.codigo_operacion_deposito_cliente,'banco',op.nombre_banco_cliente,
 'monto',op.monto_deposito_cliente,'fecha',op.fecha_pagado,'porcentaje',op.comision_servicio)
 FROM public.tb_compensacion_referido r JOIN public.tb_compensacion_evento ev ON ev.id=r.id_evento
 JOIN public.tb_operacion_proceso op ON op.id_cliente=r.id_cliente
 WHERE r.id=p_id AND public.f_private_compensacion_referido_elegible(op,r.id_cliente,r.fecha_referencia,1)
 AND op.fecha_pagado BETWEEN r.fecha_referencia AND r.fecha_referencia+interval '168 hours'
 AND op.monto_deposito_cliente=(ev.datos#>>'{declaracion_referido,monto}')::numeric
 AND op.id_banco_cliente=(ev.datos#>>'{declaracion_referido,id_banco}')::bigint
 AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada el WHERE el.id_operacion_proceso=op.id)
 AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_operacion=op.id AND ro.id_evento<>r.id_evento)
 AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento e ON e.id=er.id_evento
 JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE er.id_operacion=op.id AND t.categoria='REFERIDO'
 AND er.id_evento<>r.id_evento AND e.estado_evento IN('PENDIENTE','APROBADO','LIQUIDADO'))
 ORDER BY op.fecha_pagado,op.id;
 $function$;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_match(p_id bigint)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public' AS $function$
 WITH candidatos AS MATERIALIZED(SELECT j FROM public.f_private_compensacion_referido_coincidencias(p_id) j),
 resumen AS(SELECT count(*) n,coalesce(jsonb_agg(j),'[]') items FROM candidatos)
 SELECT jsonb_build_object('estado',CASE WHEN ev.datos->'declaracion_referido' IS NULL THEN 'REQUIERE_DATOS'
 WHEN n=1 THEN 'ENCONTRADO' WHEN n>1 THEN 'AMBIGUO' WHEN now()>r.fecha_referencia+interval '168 hours' THEN 'VENCIDO' ELSE 'ESPERANDO' END,
 'cantidad',n,'operacion',CASE WHEN n=1 THEN items->0 ELSE NULL END)
 FROM resumen CROSS JOIN public.tb_compensacion_referido r JOIN public.tb_compensacion_evento ev ON ev.id=r.id_evento WHERE r.id=p_id;
 $function$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_referido(p_id_tipo_evento bigint, p_id_cliente bigint, p_id_colaborador_referente bigint, p_fecha_referencia timestamp with time zone DEFAULT now(), p_observacion text DEFAULT NULL::text, p_evidencia jsonb DEFAULT '[]'::jsonb, p_clave_origen character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_cliente public.tb_cliente%ROWTYPE;
  v_evento jsonb;
  v_id_evento bigint;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('REFERIDOS', 'REGISTRAR');
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  p_fecha_referencia:=now(); -- El plazo nace al registrar, no de una fecha elegida por el cliente.

  SELECT t.* INTO v_tipo
  FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE t.id = p_id_tipo_evento
    AND t.categoria = 'REFERIDO'
    AND UPPER(es.nombre) = 'ACTIVO';

  IF v_tipo.id IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento de referido no existe o esta inactivo';
  END IF;

  SELECT * INTO v_cliente
  FROM public.tb_cliente
  WHERE id = p_id_cliente;

  IF v_cliente.id IS NULL THEN
    RAISE EXCEPTION 'El cliente referido no existe';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_colaborador
    WHERE id = p_id_colaborador_referente
  ) THEN
    RAISE EXCEPTION 'El colaborador referente no existe';
  END IF;

  v_evento := public.f_post_tb_compensacion_evento(
    p_id_tipo_evento => p_id_tipo_evento,
    p_fecha_evento => COALESCE(p_fecha_referencia, now()),
    p_id_colaborador_beneficiario => p_id_colaborador_referente,
    p_periodo_imputacion => date_trunc(
      'month', COALESCE(p_fecha_referencia, now())
    )::date,
    p_fuente => 'CLIENTE',
    p_clave_origen => p_clave_origen,
    p_titulo => 'Referido: ' || COALESCE(v_cliente.nombre, v_cliente.numero_documento),
    p_descripcion => p_observacion,
    p_datos => jsonb_build_object(
      'flujo_referido','MATCH_7_DIAS_V2',
      'id_cliente', v_cliente.id,
      'tipo_documento', v_cliente.tipo_documento,
      'numero_documento', v_cliente.numero_documento,
      'nombre', v_cliente.nombre
    ),
    p_evidencia => COALESCE(p_evidencia, '[]'::jsonb),
    p_referencias => jsonb_build_array(
      jsonb_build_object(
        'tipo_referencia', 'CLIENTE',
        'id_cliente', v_cliente.id,
        'datos_snapshot', jsonb_build_object(
          'tipo_documento', v_cliente.tipo_documento,
          'numero_documento', v_cliente.numero_documento,
          'nombre', v_cliente.nombre
        )
      )
    )
  );
  v_id_evento := (v_evento ->> 'id')::bigint;

  INSERT INTO public.tb_compensacion_referido (
    id_evento, id_cliente, id_colaborador_referente,
    nombre_referido_snapshot, documento_referido_snapshot,
    fecha_referencia, estado_referido, observacion, id_usuario
  ) VALUES (
    v_id_evento, v_cliente.id, p_id_colaborador_referente,
    COALESCE(NULLIF(TRIM(v_cliente.nombre), ''), v_cliente.numero_documento),
    v_cliente.numero_documento, COALESCE(p_fecha_referencia, now()),
    'PENDIENTE', NULLIF(TRIM(p_observacion), ''), v_id_actor
  ) RETURNING id INTO v_id;

  RETURN jsonb_build_object(
    'id', v_id,
    'id_evento', v_id_evento,
    'estado_referido', 'PENDIENTE',
    'estado_evento', 'BORRADOR',
    'mensaje', 'Referido registrado como borrador'
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'El cliente ya fue atribuido a un referente o la clave de origen esta duplicada';
END;
$function$;


CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_declaracion(p_dni character varying, p_notas character varying, p_clave uuid, p_nombre character varying, p_monto numeric, p_id_banco bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_resultado jsonb; v_banco varchar; v_declaracion jsonb; v_anterior jsonb; v_ctx jsonb; v_nuevo boolean:=false; v_cliente bigint;
BEGIN
  v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','REGISTRAR');
  IF btrim(coalesce(p_dni,'')) !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 digitos'; END IF;
  IF NULLIF(btrim(p_nombre),'') IS NULL OR length(btrim(p_nombre))>250 THEN
    RAISE EXCEPTION 'Ingresa el nombre del referido (hasta 250 caracteres)';
  END IF;
  IF p_monto IS NULL OR p_monto::text IN ('NaN','Infinity','-Infinity') OR p_monto<=0
    OR p_monto<>round(p_monto,2) OR p_monto>999999999999.99 THEN
    RAISE EXCEPTION 'Ingresa un monto mayor a cero, con hasta dos decimales';
  END IF;
  SELECT nombre INTO v_banco FROM public.tb_banco WHERE id=p_id_banco AND id_estado=1;
  IF v_banco IS NULL THEN RAISE EXCEPTION 'Selecciona un banco activo'; END IF;
  -- Serializa altas por documento; un cliente antiguo nunca cambia de captador.
  PERFORM pg_advisory_xact_lock(hashtextextended('CLIENTE:DNI:'||btrim(p_dni),0));
  SELECT id INTO v_cliente FROM public.tb_cliente WHERE tipo_documento=1 AND numero_documento=btrim(p_dni);
  IF v_cliente IS NULL THEN
    BEGIN
      PERFORM public.f_post_tb_cliente(1,btrim(p_dni),btrim(p_nombre),NULL,
       (SELECT id FROM public.tb_comunidad WHERE upper(btrim(nombre))='ATK1' LIMIT 1),
       (SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' LIMIT 1),(v_ctx->>'id_usuario')::bigint);
      v_nuevo:=true;
    EXCEPTION WHEN unique_violation THEN
      IF NOT EXISTS(SELECT 1 FROM public.tb_cliente WHERE tipo_documento=1 AND numero_documento=btrim(p_dni)) THEN RAISE; END IF;
    END;
  END IF;
  -- La función base serializa por usuario/clave y conserva la autorización y el estado pendiente.
  v_resultado := public.f_post_compensacion_referido(p_dni,p_notas,p_clave);
  v_declaracion := jsonb_build_object('nombre',btrim(p_nombre),'monto',p_monto,'id_banco',p_id_banco,'banco',v_banco);
  SELECT datos->'declaracion_referido' INTO v_anterior FROM public.tb_compensacion_evento
    WHERE id=(v_resultado->>'id_evento')::bigint FOR UPDATE;
  IF v_anterior IS NOT NULL THEN
    IF (v_anterior - 'banco') IS DISTINCT FROM (v_declaracion - 'banco') THEN
      RAISE EXCEPTION 'La clave de registro corresponde a otra declaración';
    END IF;
    RETURN v_resultado;
  END IF;
  UPDATE public.tb_compensacion_evento SET datos=COALESCE(datos,'{}'::jsonb)||jsonb_build_object('declaracion_referido',v_declaracion,'cliente_creado_en_referido',v_nuevo,'flujo_referido','MATCH_7_DIAS_V2')
    WHERE id=(v_resultado->>'id_evento')::bigint AND estado_evento='PENDIENTE';
  IF NOT FOUND THEN RAISE EXCEPTION 'Solo se puede declarar un referido pendiente'; END IF;
  UPDATE public.tb_compensacion_referido SET nombre_referido_snapshot=btrim(p_nombre)
    WHERE id=(v_resultado->>'id')::bigint;
  RETURN v_resultado;
END;
$function$;


CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_referido(p_id bigint DEFAULT NULL::bigint, p_id_colaborador_referente bigint DEFAULT NULL::bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_estado_referido character varying DEFAULT NULL::character varying, p_fecha_desde date DEFAULT NULL::date, p_fecha_hasta date DEFAULT NULL::date, p_busqueda character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_tamano integer := LEAST(GREATEST(COALESCE(p_tamano_pagina, 50), 1), 200);
  v_total bigint;
  v_items jsonb;
  v_resumen jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('REFERIDOS', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  WITH base AS (
    SELECT
      r.*,
      public.f_private_compensacion_referido_match(r.id) AS coincidencia,
      ev.estado_evento,
      ev.periodo_imputacion,
      ev.fecha_actualizacion AS version_evento,
      (ev.datos->'declaracion_referido'->>'monto')::numeric AS monto_declarado,
      ev.datos->'declaracion_referido'->>'banco' AS banco_declarado,
      CASE WHEN r.estado_referido='VALIDADO' THEN COALESCE((SELECT sum(ro.importe_comision)
        FROM public.tb_compensacion_referido_operacion ro JOIN public.tb_compensacion_evento e ON e.id=ro.id_evento
        WHERE ro.id_referido=r.id AND e.estado_evento IN ('APROBADO','LIQUIDADO')),0) ELSE ev.importe_aprobado END AS importe_aprobado,
      ev.id_regla_aplicada,
      ev.id_sucursal_origen,
      ev.id_usuario_registra,
      s.nombre AS sucursal_nombre,
      c.nombre_completo AS referente_nombre,
      c.numero_documento AS referente_documento,
      cl.nombre AS cliente_nombre_actual,
      cl.numero_documento AS cliente_documento_actual,
      (SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
        WHERE t.categoria='REFERIDO' AND e.datos->>'id_referido'=r.id::text AND e.estado_evento='PENDIENTE') AS efectivizaciones_pendientes,
      COALESCE((
        SELECT jsonb_agg(to_jsonb(ro) ORDER BY ro.fecha_operacion_snapshot, ro.id)
        FROM public.tb_compensacion_referido_operacion ro
        WHERE ro.id_referido = r.id
      ), '[]'::jsonb) AS operaciones
    FROM public.tb_compensacion_referido r
    JOIN public.tb_compensacion_evento ev ON ev.id = r.id_evento
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    JOIN public.tb_compensacion_colaborador c ON c.id = r.id_colaborador_referente
    JOIN public.tb_cliente cl ON cl.id = r.id_cliente
    LEFT JOIN public.tb_sucursal s ON s.id = ev.id_sucursal_origen
    WHERE public.f_private_compensacion_equipo_visible(v_contexto,r.id_colaborador_referente,(r.fecha_referencia AT TIME ZONE 'America/Lima')::date)
      AND te.categoria = 'REFERIDO'
      AND (p_id IS NULL OR r.id = p_id)
      AND (
        p_id_colaborador_referente IS NULL
        OR r.id_colaborador_referente = p_id_colaborador_referente
      )
      AND (p_id_sucursal IS NULL OR ev.id_sucursal_origen = p_id_sucursal)
      AND (
        p_estado_referido IS NULL
        OR r.estado_referido = UPPER(TRIM(p_estado_referido))
      )
      AND (p_fecha_desde IS NULL OR (r.fecha_referencia AT TIME ZONE 'America/Lima')::date >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR (r.fecha_referencia AT TIME ZONE 'America/Lima')::date <= p_fecha_hasta)
      AND (
        p_busqueda IS NULL
        OR r.nombre_referido_snapshot ILIKE '%' || TRIM(p_busqueda) || '%'
        OR r.documento_referido_snapshot ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (
          v_alcance = 'PROPIO'
          AND r.id_colaborador_referente = v_id_colaborador_actor
        )
        OR (
          v_alcance = 'SEDE'
          AND (
            ev.id_sucursal_origen = v_id_sucursal_alcance
            OR EXISTS (
              SELECT 1
              FROM public.tb_compensacion_asignacion a
              WHERE a.id_colaborador = r.id_colaborador_referente
                AND a.id_sucursal = v_id_sucursal_alcance
                AND a.fecha_inicio <= r.fecha_referencia::date
                AND (a.fecha_fin IS NULL OR a.fecha_fin >= r.fecha_referencia::date)
            )
          )
        )
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), resumen AS (
    SELECT jsonb_build_object(
      'pendientes', COUNT(*) FILTER (WHERE estado_referido = 'PENDIENTE'),
      'validados', COUNT(*) FILTER (WHERE estado_referido = 'VALIDADO'),
      'rechazados', COUNT(*) FILTER (WHERE estado_referido = 'RECHAZADO'),
      'anulados', COUNT(*) FILTER (WHERE estado_referido = 'ANULADO'),
      'efectivizaciones_pendientes', COALESCE(SUM(efectivizaciones_pendientes),0),
      'importe_validado', COALESCE(SUM(importe_aprobado) FILTER (
        WHERE estado_referido = 'VALIDADO'
      ), 0)
    ) AS datos
    FROM base
  ), pagina AS (
    SELECT * FROM base
    ORDER BY fecha_referencia DESC, id DESC
    LIMIT v_tamano OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT conteo.total, resumen.datos,
         COALESCE(
           jsonb_agg(to_jsonb(pagina) ORDER BY pagina.fecha_referencia DESC, pagina.id DESC)
             FILTER (WHERE pagina.id IS NOT NULL),
           '[]'::jsonb
         )
  INTO v_total, v_resumen, v_items
  FROM conteo
  CROSS JOIN resumen
  LEFT JOIN pagina ON true
  GROUP BY conteo.total, resumen.datos;

  RETURN jsonb_build_object(
    'items', COALESCE(v_items, '[]'::jsonb),
    'resumen', COALESCE(v_resumen, '{}'::jsonb),
    'total', COALESCE(v_total, 0),
    'pagina', v_pagina,
    'tamano_pagina', v_tamano,
    'total_paginas', CASE
      WHEN COALESCE(v_total, 0) = 0 THEN 0
      ELSE CEIL(v_total::numeric / v_tamano)::integer
    END
  );
END;
$function$;


CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_operacion(p_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_referido public.tb_compensacion_referido%ROWTYPE; v_config jsonb; v_resultado jsonb; v_tasa numeric;
BEGIN
  SELECT * INTO v_referido FROM public.tb_compensacion_referido WHERE id=p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  PERFORM public.f_private_compensacion_evento_validar_alcance(v_referido.id_evento,'CONSULTAR',false);
  IF v_referido.estado_referido NOT IN ('PENDIENTE','VALIDADO') THEN RETURN NULL; END IF;
  IF v_referido.estado_referido='PENDIENTE' THEN
    RETURN public.f_private_compensacion_referido_match(p_id)->'operacion';
  END IF;
  SELECT t.configuracion INTO v_config FROM public.tb_compensacion_evento e
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE e.id=v_referido.id_evento;
  IF COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida','') !~ '^[0-9]+([.][0-9]+)?$' THEN
    RAISE EXCEPTION 'Falta configurar el porcentaje requerido del referido';
  END IF;
  v_tasa := COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida')::numeric;
  SELECT jsonb_build_object('id',op.id,'codigo',op.codigo_operacion_deposito_cliente,
    'banco',op.nombre_banco_cliente,'monto',op.monto_deposito_cliente,
    'conversacion',(SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=v_referido.id_evento AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1),
    'fecha',COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro))
  INTO v_resultado FROM public.tb_operacion_proceso op
  WHERE public.f_private_compensacion_referido_elegible(op,v_referido.id_cliente,v_referido.fecha_referencia,v_tasa)
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_operacion=op.id AND (ro.id_evento IS DISTINCT FROM v_referido.id_evento OR v_referido.estado_referido<>'PENDIENTE'))
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento e ON e.id=er.id_evento
      JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
      WHERE er.id_operacion=op.id AND t.categoria='REFERIDO' AND (er.id_evento<>v_referido.id_evento OR v_referido.estado_referido<>'PENDIENTE'))
    AND (v_referido.estado_referido<>'PENDIENTE' OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er WHERE er.id_evento=v_referido.id_evento AND er.id_operacion IS NOT NULL)
      OR EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er WHERE er.id_evento=v_referido.id_evento AND er.id_operacion=op.id))
  ORDER BY COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro),op.id LIMIT 1;
  RETURN v_resultado;
END;
$function$;


CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_referido_resolver(p_id bigint, p_decision character varying, p_id_operacion bigint DEFAULT NULL::bigint, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_referido public.tb_compensacion_referido%ROWTYPE; v_contexto jsonb; v_resultado jsonb;
 v_periodo_original date; v_periodo_operacion date; v_fecha_operacion timestamptz;
BEGIN
  SELECT * INTO v_referido FROM public.tb_compensacion_referido WHERE id=p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  SELECT periodo_imputacion INTO v_periodo_original FROM public.tb_compensacion_evento WHERE id=v_referido.id_evento;
  IF upper(btrim(p_decision))='APROBADO' THEN
    SELECT COALESCE(fecha_pagado,fecha_deposito_cliente,fecha_registro) INTO v_fecha_operacion FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
    v_periodo_operacion:=date_trunc('month',v_fecha_operacion AT TIME ZONE 'America/Lima')::date;
  END IF;
  PERFORM id FROM public.tb_compensacion_periodo WHERE periodo IN (v_periodo_original,v_periodo_operacion) ORDER BY id FOR UPDATE;
  -- Orden consistente con Cierres: periodo -> evento -> referido -> operacion.
  v_contexto:=public.f_private_compensacion_evento_validar_alcance(v_referido.id_evento,
    CASE WHEN upper(btrim(p_decision))='APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,true);
  SELECT * INTO v_referido FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
  IF v_referido.estado_referido<>'PENDIENTE' OR v_contexto->>'estado_evento'<>'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden resolver referidos pendientes y enviados';
  END IF;
  IF upper(btrim(p_decision))='APROBADO' THEN
    IF p_id_operacion IS NULL THEN RAISE EXCEPTION 'Debe indicar la primera operacion elegible para aprobar'; END IF;
    IF v_fecha_operacion IS NULL THEN RAISE EXCEPTION 'La operacion indicada no existe o no tiene fecha'; END IF;
    IF v_periodo_original IS DISTINCT FROM (SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=v_referido.id_evento) THEN RAISE EXCEPTION 'El periodo cambio. Intenta nuevamente'; END IF;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=v_periodo_original AND estado_periodo='CERRADO') THEN RAISE EXCEPTION 'El periodo original ya se encuentra cerrado'; END IF;
    PERFORM id FROM public.tb_operacion_proceso WHERE id=p_id_operacion FOR SHARE;
    IF v_fecha_operacion IS DISTINCT FROM (SELECT COALESCE(fecha_pagado,fecha_deposito_cliente,fecha_registro) FROM public.tb_operacion_proceso WHERE id=p_id_operacion) THEN RAISE EXCEPTION 'La fecha de operacion cambio. Intenta nuevamente'; END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('REFERIDO:OPERACION:'||p_id_operacion,0));
    IF NOT EXISTS(SELECT 1 FROM public.f_private_compensacion_referido_coincidencias(p_id) j WHERE (j->>'id')::bigint=p_id_operacion) THEN
      RAISE EXCEPTION 'No coincide: requiere DNI, monto, banco y efectivizacion pagada al 1%% dentro de los siete dias posteriores al registro'; END IF;
    UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('flujo_referido','MATCH_7_DIAS_V2') WHERE id=v_referido.id_evento;
    -- Solo pendientes: la referencia y la tarifa capturada permanecen intactas.
    UPDATE public.tb_compensacion_evento SET fecha_evento=v_fecha_operacion,periodo_imputacion=v_periodo_operacion
    WHERE id=v_referido.id_evento;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=v_referido.id_evento AND id_operacion IS NOT NULL AND id_operacion<>p_id_operacion) THEN
      RAISE EXCEPTION 'El referido ya tiene una operacion vinculada';
    END IF;
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,id_usuario)
    VALUES(v_referido.id_evento,'OPERACION',p_id_operacion,(v_contexto->>'id_usuario')::bigint)
    ON CONFLICT (id_evento,id_operacion) WHERE id_operacion IS NOT NULL DO NOTHING;
    v_resultado:=public.f_post_tb_compensacion_evento_resolver(v_referido.id_evento,'APROBADO',p_comentario,
      (SELECT monto_deposito_cliente FROM public.tb_operacion_proceso WHERE id=p_id_operacion),1);
  ELSE
    v_resultado:=public.f_post_tb_compensacion_evento_resolver(v_referido.id_evento,p_decision,p_comentario);
  END IF;
  RETURN v_resultado||jsonb_build_object('id_referido',p_id,'id_operacion',p_id_operacion);
END;
$function$;


CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_validar(p_evento bigint, p_base numeric, p_cantidad numeric)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_ev public.tb_compensacion_evento%ROWTYPE; v_ref public.tb_compensacion_referido%ROWTYPE;
 v_op public.tb_operacion_proceso%ROWTYPE; v_config jsonb; v_tasa numeric; v_id bigint;
BEGIN
 SELECT * INTO v_ev FROM public.tb_compensacion_evento WHERE id=p_evento;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id_evento=p_evento FOR UPDATE;
 IF NOT FOUND THEN
   IF COALESCE(v_ev.datos->>'id_referido','') !~ '^[0-9]+$' THEN RAISE EXCEPTION 'Falta el referido vinculado'; END IF;
   SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=(v_ev.datos->>'id_referido')::bigint FOR UPDATE;
   IF NOT FOUND OR v_ref.estado_referido<>'VALIDADO' THEN RAISE EXCEPTION 'Primero valida el referido'; END IF;
 ELSIF v_ref.estado_referido<>'PENDIENTE' THEN RAISE EXCEPTION 'El referido no esta pendiente';
 END IF;
 PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'CONSULTAR',false);
 IF v_ev.id_colaborador_beneficiario IS DISTINCT FROM v_ref.id_colaborador_referente THEN RAISE EXCEPTION 'El beneficiario no corresponde al referido'; END IF;
 IF v_ev.id_tipo_evento IS DISTINCT FROM (SELECT id_tipo_evento FROM public.tb_compensacion_evento WHERE id=v_ref.id_evento) THEN RAISE EXCEPTION 'El tipo no corresponde al referido'; END IF;
 IF (SELECT count(*) FROM public.tb_compensacion_evento_referencia WHERE id_evento=p_evento AND id_operacion IS NOT NULL)<>1 THEN
   RAISE EXCEPTION 'El referido requiere exactamente una operacion por evento';
 END IF;
 SELECT id_operacion INTO v_id FROM public.tb_compensacion_evento_referencia WHERE id_evento=p_evento AND id_operacion IS NOT NULL;
 SELECT * INTO v_op FROM public.tb_operacion_proceso WHERE id=v_id FOR SHARE;
 SELECT configuracion INTO v_config FROM public.tb_compensacion_evento_tipo WHERE id=v_ev.id_tipo_evento;
 IF COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida','') !~ '^[0-9]+([.][0-9]+)?$' THEN RAISE EXCEPTION 'Falta configurar el porcentaje requerido'; END IF;
 v_tasa:=COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida')::numeric;
 IF NOT public.f_private_compensacion_referido_elegible(v_op,v_ref.id_cliente,v_ref.fecha_referencia,v_tasa) THEN
   RAISE EXCEPTION 'Operacion no elegible: debe ser una efectivizacion pagada, del mismo cliente y con porcentaje de 1%%';
 END IF;
 IF p_base IS DISTINCT FROM v_op.monto_deposito_cliente OR COALESCE(p_cantidad,1)<>1 THEN RAISE EXCEPTION 'La base debe coincidir con el monto de la operacion'; END IF;
 IF (v_ev.periodo_imputacion IS DISTINCT FROM date_trunc('month',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro) AT TIME ZONE 'America/Lima')::date
   OR v_ev.fecha_evento IS DISTINCT FROM COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro)) THEN RAISE EXCEPTION 'El evento debe conservar la fecha y el periodo de la operacion'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_operacion=v_op.id AND id_evento IS DISTINCT FROM p_evento) THEN RAISE EXCEPTION 'La operacion ya fue consumida por un referido'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_operacion=v_op.id AND ro.id_evento=p_evento
   AND (ro.monto_operacion_snapshot IS DISTINCT FROM v_op.monto_deposito_cliente
     OR ro.porcentaje_operacion_snapshot IS DISTINCT FROM v_op.comision_servicio
     OR ro.banco_snapshot IS DISTINCT FROM v_op.nombre_banco_cliente
     OR ro.fecha_operacion_snapshot IS DISTINCT FROM COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro))) THEN
   RAISE EXCEPTION 'La operacion cambió respecto de su validación original; requiere revisión';
 END IF;
 IF v_ev.datos->>'flujo_referido'='MATCH_7_DIAS_V2' OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_evento=p_evento) THEN
   IF NOT EXISTS(SELECT 1 FROM public.f_private_compensacion_referido_coincidencias(v_ref.id) j WHERE (j->>'id')::bigint=v_op.id) THEN RAISE EXCEPTION 'La operacion no coincide con la declaracion dentro de siete dias'; END IF;
 ELSIF v_ref.id_evento=p_evento AND EXISTS(SELECT 1 FROM public.tb_operacion_proceso op
   WHERE public.f_private_compensacion_referido_elegible(op,v_ref.id_cliente,v_ref.fecha_referencia,v_tasa)
   AND (COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro),op.id)
      < (COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro),v_op.id)) THEN
   RAISE EXCEPTION 'Selecciona la primera operacion elegible para validar el referido';
 END IF;
 RETURN v_ref.id;
END;
$function$;


CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_validar(p_id bigint, p_id_operacion bigint, p_conversacion text DEFAULT NULL::text, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE caso public.tb_compensacion_referido%ROWTYPE; ctx jsonb; existente text; enlace text:=nullif(btrim(p_conversacion),'');
  fecha_operacion timestamptz; periodo_original date;
BEGIN
  SELECT * INTO caso FROM public.tb_compensacion_referido WHERE id=p_id;
  IF caso.id IS NULL THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  IF p_id_operacion IS NULL THEN p_id_operacion:=(public.f_private_compensacion_referido_match(p_id)#>>'{operacion,id}')::bigint; END IF;
  IF p_id_operacion IS NULL THEN RAISE EXCEPTION 'No hay una coincidencia unica; revisa la declaracion'; END IF;
  SELECT periodo_imputacion INTO periodo_original FROM public.tb_compensacion_evento WHERE id=caso.id_evento;
  SELECT coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) INTO fecha_operacion FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
  PERFORM id FROM public.tb_compensacion_periodo WHERE periodo IN(periodo_original,date_trunc('month',fecha_operacion AT TIME ZONE 'America/Lima')::date) ORDER BY id FOR UPDATE;
  ctx:=public.f_private_compensacion_evento_validar_alcance(caso.id_evento,'APROBAR',true);
  SELECT * INTO caso FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
  PERFORM id FROM public.tb_operacion_proceso WHERE id=p_id_operacion FOR SHARE;
  IF periodo_original IS DISTINCT FROM (SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=caso.id_evento)
    OR fecha_operacion IS DISTINCT FROM (SELECT coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) FROM public.tb_operacion_proceso WHERE id=p_id_operacion) THEN
    RAISE EXCEPTION 'El referido o la operacion cambiaron; actualiza antes de validar';
  END IF;
  IF caso.estado_referido<>'PENDIENTE' THEN RAISE EXCEPTION 'Solo se valida un referido pendiente'; END IF;
  SELECT identificador_externo INTO existente FROM public.tb_compensacion_evento_referencia
    WHERE id_evento=caso.id_evento AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1;
  IF enlace IS NULL THEN enlace:=existente; END IF;
  IF enlace IS NOT NULL AND (length(enlace)>250 OR enlace !~ '^https://[^[:space:]]+$') THEN
    RAISE EXCEPTION 'Adjunta el enlace HTTPS de la conversacion que sustenta el referido';
  END IF;
  IF existente IS NOT NULL AND existente IS DISTINCT FROM enlace THEN RAISE EXCEPTION 'El referido ya tiene otra conversacion vinculada'; END IF;
  IF existente IS NULL AND enlace IS NOT NULL THEN
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,identificador_externo,id_usuario)
    VALUES(caso.id_evento,'PANCAKE',enlace,(ctx->>'id_usuario')::bigint);
  END IF;
  RETURN public.f_post_tb_compensacion_referido_resolver(p_id,'APROBADO',p_id_operacion,p_comentario);
END;
$function$;


CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_trazabilidad_validar(p_id_evento bigint)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE; dni text;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  SELECT * INTO tipo FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento;
  IF tipo.categoria IN('LLAMADA','TARJETA_TERCERO') THEN
    IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e
      WHERE e->>'tipo'='SUSTENTO_ATC' AND e->>'url' ~ '^https://[^[:space:]]+$' AND length(e->>'url')<=2000) THEN
      RAISE EXCEPTION 'Adjunta evidencia del contacto o deteccion antes de aprobar'; END IF;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
      LEFT JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
      WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION' AND
        (o.id IS NULL OR btrim(o.dni_cliente) IS DISTINCT FROM ev.datos->>'cliente_documento'
         OR EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id))) THEN
      RAISE EXCEPTION 'La operacion vinculada no esta disponible o no corresponde al cliente'; END IF;
    RETURN;
  END IF;
  IF (tipo.categoria NOT IN('TARJETA_TERCERO','CALIFICACION','REFERIDO') AND tipo.codigo<>'TIKTOK_LIVE')
    OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=ev.id_colaborador_beneficiario AND u.id_rol=4)
    THEN RETURN; END IF;
  dni:=coalesce(nullif(ev.datos->>'cliente_documento',''),nullif(ev.datos->>'numero_documento',''),
    (SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='CLIENTE' ORDER BY id LIMIT 1));
  IF dni IS NULL OR NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_evento_referencia r
    CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(r.id_operacion) d
    WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION' AND (d->>'pagada')::boolean AND d->>'dni'=dni)
    THEN RAISE EXCEPTION 'Vincula una operacion pagada del cliente antes de aprobar el bono'; END IF;
  IF tipo.categoria='REFERIDO' AND ev.datos->>'flujo_referido'='MATCH_7_DIAS_V2' THEN
    IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido rr
      CROSS JOIN LATERAL public.f_private_compensacion_referido_coincidencias(rr.id) j
      JOIN public.tb_compensacion_evento_referencia er ON er.id_operacion=(j->>'id')::bigint AND er.id_evento=ev.id
      WHERE rr.id_evento=ev.id) THEN RAISE EXCEPTION 'El referido no coincide con su efectivizacion dentro de siete dias'; END IF;
    RETURN;
  END IF;
  IF tipo.categoria<>'CALIFICACION' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' AND identificador_externo ~ '^https://[^[:space:]]+$')
    THEN RAISE EXCEPTION 'Vincula la conversacion de Pancake antes de aprobar el bono'; END IF;
END;
$function$;


CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_confirmar(p_evento bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_ev public.tb_compensacion_evento%ROWTYPE; v_ref bigint; v_op public.tb_operacion_proceso%ROWTYPE;
BEGIN
 SELECT * INTO v_ev FROM public.tb_compensacion_evento WHERE id=p_evento;
 IF v_ev.estado_evento='RECHAZADO' THEN
   UPDATE public.tb_compensacion_referido SET estado_referido='RECHAZADO',fecha_actualizacion=now() WHERE id_evento=p_evento;
   RETURN;
 END IF;
 IF v_ev.estado_evento<>'APROBADO' THEN RAISE EXCEPTION 'El evento no esta aprobado'; END IF;
 IF v_ev.criterios_validacion_snapshot->>'tipo_calculo' IS DISTINCT FROM 'PORCENTAJE' THEN RAISE EXCEPTION 'La regla del referido debe ser porcentual'; END IF;
 v_ref:=public.f_private_compensacion_referido_validar(p_evento,v_ev.base_calculo,v_ev.cantidad);
 SELECT op.* INTO v_op FROM public.tb_operacion_proceso op JOIN public.tb_compensacion_evento_referencia er ON er.id_operacion=op.id WHERE er.id_evento=p_evento;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_evento=p_evento
   AND (ro.base_comision IS DISTINCT FROM v_ev.base_calculo OR ro.tasa_referido IS DISTINCT FROM v_ev.tarifa_aplicada
     OR ro.importe_comision IS DISTINCT FROM v_ev.importe_aprobado)) THEN
   RAISE EXCEPTION 'La comisión cambió respecto de su validación original; requiere un ajuste';
 END IF;
 INSERT INTO public.tb_compensacion_referido_operacion(id_referido,id_operacion,id_evento,fecha_operacion_snapshot,banco_snapshot,
   monto_operacion_snapshot,porcentaje_operacion_snapshot,base_comision,tasa_referido,importe_comision,id_usuario)
 VALUES(v_ref,v_op.id,p_evento,COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro),v_op.nombre_banco_cliente,
   v_op.monto_deposito_cliente,v_op.comision_servicio,v_ev.base_calculo,v_ev.tarifa_aplicada,v_ev.importe_aprobado,
   (public.f_private_compensacion_contexto('REFERIDOS','APROBAR')->>'id_usuario')::bigint)
 ON CONFLICT (id_operacion) DO NOTHING;
 IF NOT FOUND AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_operacion=v_op.id AND id_evento=p_evento) THEN
  RAISE EXCEPTION 'La operacion ya fue consumida por otro referido'; END IF;
 UPDATE public.tb_compensacion_referido SET estado_referido='VALIDADO',fecha_actualizacion=now() WHERE id=v_ref AND id_evento=p_evento;
END;
$function$;


CREATE OR REPLACE FUNCTION public.f_private_compensacion_administracion_revision(p_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE actor public.tb_usuario%ROWTYPE; e public.tb_compensacion_evento%ROWTYPE; t public.tb_compensacion_evento_tipo%ROWTYPE;
 rutas text[]; destino text; fuentes jsonb; huella text; propio boolean; protegido boolean; automatico boolean; disponible boolean; permiso boolean; fuente_valida boolean:=true; motivo text:='';
BEGIN
 SELECT u.* INTO actor FROM public.tb_usuario u JOIN public.tb_estado es ON es.id=u.id_estado AND upper(btrim(es.nombre))='ACTIVO'
 WHERE u.auth_user_id=auth.uid();
 IF actor.id IS NULL OR NOT(coalesce(actor.flag_super_admin,false) OR actor.id_rol=1) THEN RAISE EXCEPTION 'Revision exclusiva de Administracion'; END IF;
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 IF e.id IS NULL THEN RAISE EXCEPTION 'El expediente no existe'; END IF;
 SELECT * INTO t FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento;
 SELECT coalesce(array_agg(x),'{}'::text[]) INTO rutas FROM jsonb_array_elements_text(public.f_get_tb_navegacion_x_usuario(actor.id)->'rutas_permitidas') x;
 destino:=CASE WHEN e.id_penalidad_tipo IS NOT NULL THEN '/compensaciones/incidencias'
  WHEN t.codigo IN('AUDITORIA_ACTIVA','DETECCION_ERROR_PAGO','OPERACION_EXTRA','DETECCION_ERROR_MANUAL','CUADRE_PERFECTO') THEN '/compensaciones/auditoria-activa'
  WHEN t.categoria='LLAMADA' THEN '/compensaciones/llamadas' WHEN t.categoria='REFERIDO' THEN '/compensaciones/referidos'
  WHEN t.categoria='CALIFICACION' OR t.codigo='REGISTRO_PRESENCIAL' THEN '/compensaciones/calificaciones'
  WHEN t.categoria='TARJETA_TERCERO' THEN '/compensaciones/tarjetas-erroneas'
  WHEN t.codigo='RECUPERACION_CLIENTE' AND NOT '/compensaciones/otros-bonos/video_viral'=ANY(rutas) THEN '/compensaciones/otros-bonos/recuperacion_cliente'
  WHEN t.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE') THEN '/compensaciones/otros-bonos/video_viral'
  WHEN t.categoria='OTRO' THEN '/compensaciones/otros-bonos/'||lower(t.codigo) ELSE '/compensaciones/evidencias' END;
 permiso:=coalesce(actor.flag_super_admin,false) OR destino=ANY(rutas);
 IF NOT permiso AND NOT '/compensaciones/evidencias'=ANY(rutas) THEN RAISE EXCEPTION 'No tiene acceso al expediente de esta opcion'; END IF;
 propio:=e.id_usuario_registra=actor.id OR EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador WHERE id_usuario=actor.id AND id IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable));
 protegido:=e.estado_evento='LIQUIDADO' OR EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=e.periodo_imputacion AND estado_periodo IN('APROBADO','CERRADO'))
  OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion_detalle d JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion WHERE d.id_evento=p_id AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'));
 automatico:=coalesce(e.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS',false) OR t.codigo IN('BONO_PUNTUALIDAD','LIDERAZGO_SUBORDINADO','COLABORADOR_MES_ATENCIONES','COLABORADOR_MES_CALIFICACIONES')
  OR e.fuente='CLIENTE' AND t.codigo NOT IN('TIKTOK_LIVE','REFERIDO');
 disponible:=permiso AND NOT propio AND NOT protegido AND NOT automatico;
 IF NOT permiso THEN motivo:='La consulta conjunta no permite decidir sin el permiso de la opcion';
 ELSIF propio THEN motivo:='El expediente requiere otro revisor: eres autor, beneficiario o responsable';
 ELSIF protegido THEN motivo:='Periodo o sueldo consolidado; corresponde un ajuste auditado';
 ELSIF automatico THEN motivo:='Seguimiento automatico: se evalua desde sus fuentes, sin aprobacion manual';
 ELSIF e.estado_evento NOT IN('PENDIENTE','APROBADO') THEN motivo:='El estado actual no admite aprobacion'; END IF;
 IF disponible AND e.estado_evento='PENDIENTE' THEN
  BEGIN
   PERFORM public.f_private_compensacion_atc_trazabilidad_validar(p_id);
   IF t.categoria='CALIFICACION' AND NOT public.f_private_compensacion_calificacion_valida(e.datos,e.descripcion,e.id_colaborador_beneficiario,e.criterios_validacion_snapshot->'validez_calificacion') THEN
    RAISE EXCEPTION 'La calificacion no cumple estrellas o requisitos de validez'; END IF;
   IF t.categoria='CALIFICACION' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
    CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(r.id_operacion) d
    WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION' AND d->>'dni'=e.datos->>'cliente_documento') THEN
    RAISE EXCEPTION 'Vincula Efectivizacion pagada o Pago Deuda final con comision cobrada del mismo cliente'; END IF;
   IF e.datos->>'flujo'='MARKETING_CAPTURA_V1' THEN PERFORM public.f_private_compensacion_marketing_validar(p_id); END IF;
  EXCEPTION WHEN raise_exception THEN fuente_valida:=false;motivo:=SQLERRM;
  END;
 END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('tipo',coalesce(o.tipo_servicio,r.tipo_referencia),'codigo',coalesce(nullif(o.codigo_operacion_deposito_cliente,''),r.identificador_externo,'Sin codigo'),
  'estado',CASE WHEN o.id IS NULL THEN 'Sin operacion enlazada' ELSE coalesce(s.valor->>'estado','Pendiente') END,'monto',o.monto_deposito_cliente) ORDER BY r.id),'[]'),
  md5(coalesce(string_agg(to_jsonb(r)::text||coalesce(to_jsonb(o)::text,'')||coalesce(s.valor::text,''),'|' ORDER BY r.id),''))
 INTO fuentes,huella FROM public.tb_compensacion_evento_referencia r LEFT JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
 LEFT JOIN LATERAL(SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) valor) s ON o.id IS NOT NULL
 WHERE r.id_evento=p_id;
 RETURN jsonb_build_object('id',e.id,'version',md5(to_jsonb(e)::text||huella),'estado',e.estado_evento,'destino',destino,
  'puede_revisar',disponible AND e.estado_evento='PENDIENTE','puede_aprobar',disponible AND fuente_valida AND (e.estado_evento='PENDIENTE' OR t.codigo='PROPUESTA_INNOVACION' AND e.estado_evento='APROBADO'),
  'puede_observar',disponible AND e.estado_evento='PENDIENTE','puede_anular',permiso AND NOT propio AND NOT protegido AND NOT automatico AND t.categoria<>'LLAMADA' AND t.codigo<>'PROPUESTA_INNOVACION' AND e.estado_evento IN('BORRADOR','PENDIENTE','RECHAZADO'),
  'bloqueado',NOT permiso OR propio OR protegido OR automatico,'permiso_decision',permiso,'protegido',protegido,'propio',propio,'motivo',motivo,'automatico',automatico,
  'requiere_implementacion',t.codigo='PROPUESTA_INNOVACION' AND NOT public.f_private_compensacion_innovacion_comprobada(p_id),'fuentes',fuentes);
END; $function$;


CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_efectivizacion(p_id bigint, p_id_operacion bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
 SET "TimeZone" TO 'America/Lima'
AS $function$ BEGIN RAISE EXCEPTION 'Registra un nuevo referido para otra visita u operacion; cada declaracion tiene su plazo de siete dias'; END; $function$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_captacion_fuente(bigint,bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_captacion_huella(jsonb) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_captacion_fuente_concepto(bigint,bigint,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_captacion_revision(jsonb) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_captacion_revision_concepto(bigint,bigint,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_captacion_revision_concepto(bigint,bigint,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_captacion_resolver_concepto(bigint,bigint,text,text,text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_captacion_resolver_concepto(bigint,bigint,text,text,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_captacion_nota_concepto(bigint,bigint,text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_captacion_nota_concepto(bigint,bigint,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_captacion_revision(bigint,bigint) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_captacion_revision(bigint,bigint) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_captacion_nota(bigint,bigint,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_captacion_nota(bigint,bigint,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_captacion_resolver(bigint,bigint,text,text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_captacion_resolver(bigint,bigint,text,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_clientes_nuevos(date,integer,integer,bigint,text,text,date,date) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_clientes_nuevos(date,integer,integer,bigint,text,text,date,date) TO authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date) TO authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_captacion_linea_aprobada(jsonb,bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_detalles(bigint,bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liquidacion_simular(bigint,bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_referido_coincidencias(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_referido_match(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_post_tb_compensacion_referido(bigint,bigint,bigint,timestamp with time zone,text,jsonb,character varying) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_tb_compensacion_referido(bigint,bigint,bigint,timestamp with time zone,text,jsonb,character varying) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_referido_declaracion(character varying,character varying,uuid,character varying,numeric,bigint) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_referido_declaracion(character varying,character varying,uuid,character varying,numeric,bigint) TO authenticated;
REVOKE ALL ON FUNCTION public.f_get_tb_compensacion_referido(bigint,bigint,bigint,character varying,date,date,character varying,integer,integer) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_tb_compensacion_referido(bigint,bigint,bigint,character varying,date,date,character varying,integer,integer) TO authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_referido_operacion(bigint) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_referido_operacion(bigint) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_tb_compensacion_referido_resolver(bigint,character varying,bigint,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_tb_compensacion_referido_resolver(bigint,character varying,bigint,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_referido_validar(bigint,numeric,numeric) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_referido_validar(bigint,bigint,text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_referido_validar(bigint,bigint,text,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_trazabilidad_validar(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_referido_confirmar(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_administracion_revision(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_referido_efectivizacion(bigint,bigint) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_referido_efectivizacion(bigint,bigint) TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_captacion_fuente','f_private_compensacion_captacion_huella','f_private_compensacion_captacion_fuente_concepto','f_private_compensacion_captacion_revision','f_get_compensacion_captacion_revision_concepto','f_post_compensacion_captacion_resolver_concepto','f_post_compensacion_captacion_nota_concepto','f_get_compensacion_captacion_revision','f_post_compensacion_captacion_nota','f_post_compensacion_captacion_resolver','f_get_compensacion_clientes_nuevos','f_get_compensacion_tiktok_clientes','f_private_compensacion_captacion_linea_aprobada','f_private_compensacion_tiktok_detalles','f_private_compensacion_liquidacion_simular','f_private_compensacion_referido_coincidencias','f_private_compensacion_referido_match','f_post_tb_compensacion_referido','f_post_compensacion_referido_declaracion','f_get_tb_compensacion_referido','f_get_compensacion_referido_operacion','f_post_tb_compensacion_referido_resolver','f_private_compensacion_referido_validar','f_post_compensacion_referido_validar','f_private_compensacion_atc_trazabilidad_validar','f_private_compensacion_referido_confirmar','f_private_compensacion_administracion_revision','f_post_compensacion_referido_efectivizacion')
ORDER BY n.nspname,p.proname;
