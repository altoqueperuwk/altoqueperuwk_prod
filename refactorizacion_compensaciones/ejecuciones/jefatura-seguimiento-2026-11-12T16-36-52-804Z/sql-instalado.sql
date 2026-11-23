-- SQL115. Control diario auditado, correccion y expediente personal.
-- Aplicar despues de SQL114. No crea tarifas, pagos ni integracion Pancake.
CREATE TABLE IF NOT EXISTS public.tb_compensacion_calidad_diaria (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
  id_sucursal bigint NOT NULL REFERENCES public.tb_sucursal(id),
  fecha date NOT NULL,
  mensajes integer NOT NULL CHECK(mensajes BETWEEN 0 AND 100000),
  respuestas integer NOT NULL CHECK(respuestas BETWEEN 0 AND 100000),
  calidad_conforme boolean NOT NULL,
  notas text NOT NULL CHECK(length(notas) BETWEEN 5 AND 2000),
  meta_mensajes integer,
  meta_respuestas integer,
  id_usuario bigint NOT NULL REFERENCES public.tb_usuario(id),
  actualizado_en timestamptz NOT NULL DEFAULT now(),
  version integer NOT NULL DEFAULT 1,
  historial jsonb NOT NULL DEFAULT '[]',
  UNIQUE(id_colaborador,fecha)
);
ALTER TABLE public.tb_compensacion_calidad_diaria ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tb_compensacion_calidad_diaria FROM PUBLIC,anon,authenticated;

CREATE TABLE IF NOT EXISTS public.tb_compensacion_hallazgo_correccion (
  id_evento bigint PRIMARY KEY REFERENCES public.tb_compensacion_evento(id),
  estado text NOT NULL CHECK(estado IN('PENDIENTE','CORREGIDO')),
  fecha_correccion timestamptz,
  antes_escalamiento boolean NOT NULL DEFAULT false,
  id_colaborador_corrige bigint REFERENCES public.tb_compensacion_colaborador(id),
  nota text NOT NULL,
  id_usuario bigint NOT NULL REFERENCES public.tb_usuario(id),
  version integer NOT NULL DEFAULT 1,
  historial jsonb NOT NULL DEFAULT '[]',
  CHECK(estado<>'CORREGIDO' OR (fecha_correccion IS NOT NULL AND id_colaborador_corrige IS NOT NULL AND length(btrim(nota))>=5))
);
ALTER TABLE public.tb_compensacion_hallazgo_correccion ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tb_compensacion_hallazgo_correccion FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_calidad_diaria(p_fecha date)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; miembros jsonb; filas jsonb;
BEGIN
 ctx:=public.f_private_compensacion_contexto('BONO:META_SEDE_SAFETYPAY','CONSULTAR');
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) AND NOT EXISTS(
   SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=3
 ) THEN RAISE EXCEPTION 'Control exclusivo de Jefatura y Administracion'; END IF;
 IF p_fecha IS NULL THEN RAISE EXCEPTION 'Fecha obligatoria'; END IF;
 WITH personas AS (
   SELECT c.id,c.nombre_completo nombre,a.id_sucursal,s.nombre sede,
     CASE WHEN upper(s.nombre) LIKE '%LINCE%' THEN 300 WHEN upper(s.nombre) LIKE ANY(ARRAY['%NORTE%','%SUR%']) THEN 350 END meta_mensajes,
     CASE WHEN upper(s.nombre) LIKE '%LINCE%' THEN 150 WHEN upper(s.nombre) LIKE ANY(ARRAY['%NORTE%','%SUR%']) THEN 175 END meta_respuestas
   FROM public.tb_compensacion_colaborador c
   JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
   JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
   JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
   JOIN LATERAL (SELECT aa.* FROM public.tb_compensacion_asignacion aa JOIN public.tb_estado ea ON ea.id=aa.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
     WHERE aa.id_colaborador=c.id AND p_fecha BETWEEN aa.fecha_inicio AND coalesce(aa.fecha_fin,'infinity'::date)
     ORDER BY aa.fecha_inicio DESC,aa.id DESC LIMIT 1) a ON true
   JOIN public.tb_sucursal s ON s.id=a.id_sucursal
   JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
   WHERE p_fecha BETWEEN c.fecha_ingreso AND coalesce(c.fecha_cese,'infinity'::date)
     AND (coalesce((ctx->>'es_super_admin')::boolean,false) OR public.f_private_compensacion_equipo_visible(ctx,c.id,p_fecha,false))
 ) SELECT coalesce(jsonb_agg(to_jsonb(p) ORDER BY nombre),'[]') INTO miembros FROM personas p;
 SELECT coalesce(jsonb_agg(to_jsonb(d)-'historial' || jsonb_build_object('nombre',m->>'nombre','sede',m->>'sede',
   'cumple',CASE WHEN d.meta_mensajes IS NULL OR d.meta_respuestas IS NULL THEN NULL ELSE d.calidad_conforme AND d.mensajes>=d.meta_mensajes AND d.respuestas>=d.meta_respuestas END)
   ORDER BY m->>'nombre'),'[]') INTO filas
 FROM public.tb_compensacion_calidad_diaria d JOIN jsonb_array_elements(miembros) m ON (m->>'id')::bigint=d.id_colaborador
 WHERE d.fecha=p_fecha;
 RETURN jsonb_build_object('miembros',miembros,'items',filas,'fuente','CAPTURA_MANUAL_AUDITADA','margen_aplicado',0);
END $$;

CREATE OR REPLACE FUNCTION public.f_put_compensacion_calidad_diaria(p_colaborador bigint,p_fecha date,p_mensajes integer,p_respuestas integer,p_calidad boolean,p_notas text,p_version integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; catalogo jsonb; persona jsonb; anterior public.tb_compensacion_calidad_diaria%ROWTYPE; resultado public.tb_compensacion_calidad_diaria%ROWTYPE; cambio jsonb;
BEGIN
 catalogo:=public.f_get_compensacion_calidad_diaria(p_fecha);
 ctx:=public.f_private_compensacion_contexto('BONO:META_SEDE_SAFETYPAY','CONSULTAR');
 SELECT m INTO persona FROM jsonb_array_elements(catalogo->'miembros') m WHERE (m->>'id')::bigint=p_colaborador;
 IF persona IS NULL THEN RAISE EXCEPTION 'Colaborador fuera del equipo autorizado'; END IF;
 IF p_fecha>(now() AT TIME ZONE 'America/Lima')::date OR p_mensajes IS NULL OR p_respuestas IS NULL
   OR p_mensajes NOT BETWEEN 0 AND 100000 OR p_respuestas NOT BETWEEN 0 AND 100000 OR p_calidad IS NULL
   OR coalesce(length(btrim(p_notas)),0) NOT BETWEEN 5 AND 2000 THEN RAISE EXCEPTION 'Completa fecha, cantidades y sustento del control'; END IF;
 PERFORM public.f_private_compensacion_pagos_periodo_editable(p_colaborador,date_trunc('month',p_fecha)::date);
 PERFORM pg_advisory_xact_lock(hashtextextended('calidad:'||p_colaborador||':'||p_fecha,0));
 SELECT * INTO anterior FROM public.tb_compensacion_calidad_diaria WHERE id_colaborador=p_colaborador AND fecha=p_fecha FOR UPDATE;
 IF coalesce(anterior.version,0) IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'El control cambio; actualiza antes de guardar'; END IF;
 cambio:=jsonb_build_object('fecha',now(),'id_usuario',(ctx->>'id_usuario')::bigint,'anterior',to_jsonb(anterior)-'historial',
   'mensajes',p_mensajes,'respuestas',p_respuestas,'calidad',p_calidad,'notas',btrim(p_notas));
 INSERT INTO public.tb_compensacion_calidad_diaria(id_colaborador,id_sucursal,fecha,mensajes,respuestas,calidad_conforme,notas,meta_mensajes,meta_respuestas,id_usuario,historial)
 VALUES(p_colaborador,(persona->>'id_sucursal')::bigint,p_fecha,p_mensajes,p_respuestas,p_calidad,btrim(p_notas),(persona->>'meta_mensajes')::integer,(persona->>'meta_respuestas')::integer,(ctx->>'id_usuario')::bigint,jsonb_build_array(cambio))
 ON CONFLICT(id_colaborador,fecha) DO UPDATE SET mensajes=excluded.mensajes,respuestas=excluded.respuestas,calidad_conforme=excluded.calidad_conforme,notas=excluded.notas,
   id_usuario=excluded.id_usuario,actualizado_en=now(),version=anterior.version+1,historial=anterior.historial||jsonb_build_array(cambio)
 RETURNING * INTO resultado;
 RETURN to_jsonb(resultado)-'historial';
END $$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_expediente(p_id bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; elegido public.tb_compensacion_evento%ROWTYPE; origen public.tb_compensacion_evento%ROWTYPE;
 penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
 actor bigint; colaborador bigint; admin boolean; autor boolean; afectado boolean; cerrado boolean; id_origen bigint;
 consecuencias jsonb; historial jsonb; correccion jsonb; permite_descargo boolean;
BEGIN
 SELECT (u.id_rol=1 OR coalesce(u.flag_super_admin,false)) INTO admin FROM public.tb_usuario u
 JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE u.auth_user_id=auth.uid();
 IF coalesce(admin,false) THEN ctx:=public.f_private_compensacion_contexto('INCIDENCIAS','CONSULTAR');
 ELSE ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR'); END IF;
 actor:=(ctx->>'id_usuario')::bigint;colaborador:=nullif(ctx->>'id_colaborador','')::bigint;
 SELECT * INTO elegido FROM public.tb_compensacion_evento WHERE id=p_id;
 SELECT v.id_evento_origen INTO id_origen FROM public.tb_compensacion_caza_errores_vinculo v WHERE v.id_evento_consecuencia=p_id;
 SELECT * INTO origen FROM public.tb_compensacion_evento WHERE id=coalesce(id_origen,p_id);
 autor:=coalesce(origen.id_usuario_registra=actor,false);
 afectado:=coalesce(elegido.id_colaborador_responsable=colaborador,false);
 IF elegido.id IS NULL OR NOT coalesce(admin,false) AND NOT coalesce((
   elegido.id_colaborador_responsable=colaborador OR elegido.id_colaborador_beneficiario=colaborador OR (autor AND elegido.id=origen.id)
 ),false) THEN RAISE EXCEPTION 'Expediente fuera de tu alcance'; END IF;
 IF autor AND NOT coalesce(admin,false) AND origen.datos->>'flujo'='CAZA_ERRORES_V1' THEN
   PERFORM public.f_private_compensacion_incidencia_validar_alcance(origen.id,'CONSULTAR',false);
 END IF;
 cerrado:=EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=elegido.periodo_imputacion AND estado_periodo IN('APROBADO','CERRADO'))
   OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_liquidacion_detalle d ON d.id_liquidacion=l.id
     WHERE d.id_evento IN(elegido.id,origen.id) AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'));
 SELECT to_jsonb(c)-'historial' || jsonb_build_object('colaborador',(SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id=c.id_colaborador_corrige)) INTO correccion FROM public.tb_compensacion_hallazgo_correccion c WHERE id_evento=origen.id;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',e.id,'titulo',e.titulo,'estado',e.estado_evento,'importe',e.importe_aprobado,
   'tipo',CASE WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v WHERE v.id_evento_consecuencia=e.id AND v.tipo_consecuencia='COMISION_JEFE') OR e.id_penalidad_tipo IS NULL THEN 'Comision' ELSE 'Penalidad' END) ORDER BY e.id),'[]') INTO consecuencias
 FROM public.tb_compensacion_evento e WHERE (e.id=origen.id OR e.id IN(SELECT id_evento_consecuencia FROM public.tb_compensacion_caza_errores_vinculo WHERE id_evento_origen=origen.id))
   AND (coalesce(admin,false) OR CASE WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v WHERE v.id_evento_consecuencia=e.id AND v.tipo_consecuencia='COMISION_JEFE') OR e.id_penalidad_tipo IS NULL THEN e.id_colaborador_beneficiario=colaborador ELSE e.id_colaborador_responsable=colaborador END);
 SELECT coalesce(jsonb_agg(jsonb_build_object('fecha',r.fecha_revision,'etapa',r.etapa,'decision',r.decision,'comentario',r.comentario,
   'usuario',(SELECT u.nombre FROM public.tb_usuario u WHERE u.id=r.id_usuario_revisor)) ORDER BY r.fecha_revision,r.numero_paso),'[]') INTO historial
 FROM public.tb_compensacion_evento_revision r WHERE r.id_evento=elegido.id;
 penalidad:=public.f_private_compensacion_incidencia_penalidad_registrada(elegido.id);
 permite_descargo:=afectado AND elegido.estado_evento='PENDIENTE' AND NOT cerrado
   AND coalesce(penalidad.requiere_respuesta,false)
   AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v WHERE v.id_evento_consecuencia=elegido.id AND v.tipo_consecuencia='COMISION_JEFE')
   AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_revision r WHERE r.id_evento=elegido.id AND r.etapa='DESCARGO'
     AND r.numero_paso>coalesce((SELECT max(numero_paso) FROM public.tb_compensacion_evento_revision WHERE id_evento=elegido.id AND decision='ENVIADO'),0));
 RETURN jsonb_build_object('id',elegido.id,'id_origen',origen.id,'titulo',origen.titulo,'motivo',origen.descripcion,'fecha',origen.fecha_evento,'estado',elegido.estado_evento,
   'reportante',(SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id=origen.id_colaborador_beneficiario),
   'colaborador',(SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id=origen.id_colaborador_responsable),
   'es_hallazgo',coalesce(origen.datos->>'flujo'='CAZA_ERRORES_V1',false),'correccion',correccion,'consecuencias',consecuencias,'historial',historial,'puede_descargo',permite_descargo,
   'puede_corregir',autor AND origen.datos->>'flujo'='CAZA_ERRORES_V1' AND origen.estado_evento IN('BORRADOR','PENDIENTE') AND NOT cerrado,
   'id_responsable',origen.id_colaborador_responsable,'id_reportante',origen.id_colaborador_beneficiario);
END $$;

CREATE OR REPLACE FUNCTION public.f_put_compensacion_hallazgo_correccion(p_id bigint,p_estado text,p_fecha timestamptz,p_antes boolean,p_corrige bigint,p_nota text,p_version integer DEFAULT 0)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; e public.tb_compensacion_evento%ROWTYPE; previo public.tb_compensacion_hallazgo_correccion%ROWTYPE; salida public.tb_compensacion_hallazgo_correccion%ROWTYPE;
BEGIN
 ctx:=public.f_private_compensacion_incidencia_validar_alcance(p_id,'REGISTRAR',true);
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 IF e.id_usuario_registra IS DISTINCT FROM (ctx->>'id_usuario')::bigint OR e.datos->>'flujo' IS DISTINCT FROM 'CAZA_ERRORES_V1'
   OR e.estado_evento NOT IN('BORRADOR','PENDIENTE') THEN RAISE EXCEPTION 'Solo el autor puede actualizar la correccion pendiente'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v JOIN public.tb_compensacion_evento c ON c.id=v.id_evento_consecuencia WHERE v.id_evento_origen=p_id AND c.estado_evento IN('APROBADO','LIQUIDADO')) THEN RAISE EXCEPTION 'La consecuencia ya fue aprobada'; END IF;
 IF p_estado NOT IN('PENDIENTE','CORREGIDO') OR p_estado IS NULL OR coalesce(length(btrim(p_nota)),0) NOT BETWEEN 5 AND 2000 OR p_antes IS NULL THEN RAISE EXCEPTION 'Completa estado y detalle de correccion'; END IF;
 IF p_estado='CORREGIDO' AND (p_fecha IS NULL OR p_fecha<e.fecha_evento OR p_fecha>now() OR p_corrige IS NULL OR p_corrige NOT IN(e.id_colaborador_responsable,e.id_colaborador_beneficiario)) THEN RAISE EXCEPTION 'Indica quien corrigio y una fecha posterior al hallazgo, no futura'; END IF;
 SELECT * INTO previo FROM public.tb_compensacion_hallazgo_correccion WHERE id_evento=p_id FOR UPDATE;
 IF coalesce(previo.version,0) IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'La correccion cambio; actualiza antes de guardar'; END IF;
 INSERT INTO public.tb_compensacion_hallazgo_correccion(id_evento,estado,fecha_correccion,antes_escalamiento,id_colaborador_corrige,nota,id_usuario,historial)
 VALUES(p_id,p_estado,CASE WHEN p_estado='CORREGIDO' THEN p_fecha END,p_antes,CASE WHEN p_estado='CORREGIDO' THEN p_corrige END,btrim(p_nota),(ctx->>'id_usuario')::bigint,
   jsonb_build_array(jsonb_build_object('fecha',now(),'id_usuario',(ctx->>'id_usuario')::bigint,'anterior',to_jsonb(previo)-'historial','estado',p_estado,'nota',btrim(p_nota),'antes_escalamiento',p_antes,'fecha_correccion',p_fecha,'id_corrige',p_corrige)))
 ON CONFLICT(id_evento) DO UPDATE SET estado=excluded.estado,fecha_correccion=excluded.fecha_correccion,antes_escalamiento=excluded.antes_escalamiento,id_colaborador_corrige=excluded.id_colaborador_corrige,
   nota=excluded.nota,id_usuario=excluded.id_usuario,version=previo.version+1,historial=previo.historial||excluded.historial RETURNING * INTO salida;
 RETURN to_jsonb(salida)-'historial';
END $$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_calidad_diaria(date),public.f_put_compensacion_calidad_diaria(bigint,date,integer,integer,boolean,text,integer),public.f_get_compensacion_expediente(bigint),public.f_put_compensacion_hallazgo_correccion(bigint,text,timestamptz,boolean,bigint,text,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_calidad_diaria(date),public.f_put_compensacion_calidad_diaria(bigint,date,integer,integer,boolean,text,integer),public.f_get_compensacion_expediente(bigint),public.f_put_compensacion_hallazgo_correccion(bigint,text,timestamptz,boolean,bigint,text,integer) TO authenticated;

-- La penalidad ATC y la comision mantienen decisiones independientes.
CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_resolver(p_id bigint, p_decision character varying, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_id_actor bigint;
  v_id_colaborador_actor bigint;
  v_decision character varying := UPPER(TRIM(COALESCE(p_decision, '')));
  v_paso integer;
  v_snapshot jsonb;
  v_importe_descuento numeric;
  v_revision_admin boolean := false;
BEGIN
  IF v_decision NOT IN ('APROBADO', 'RECHAZADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO o RECHAZADO';
  END IF;

  v_contexto := public.f_private_compensacion_incidencia_validar_alcance(
    p_id,
    CASE WHEN v_decision = 'APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,
    true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;
  v_penalidad := public.f_private_compensacion_incidencia_penalidad_registrada(p_id);

  IF v_evento.estado_evento <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden resolver incidencias pendientes';
  END IF;

  IF v_id_actor = v_evento.id_usuario_registra
     OR v_id_colaborador_actor IN (
       v_evento.id_colaborador_beneficiario,
       v_evento.id_colaborador_responsable
     ) THEN
    RAISE EXCEPTION 'El reportante, el responsable o el registrador no pueden resolver la incidencia';
  END IF;

  IF coalesce(length(btrim(p_comentario)),0)<10 THEN RAISE EXCEPTION 'Explica el motivo de la decision (minimo diez caracteres)'; END IF;
  IF v_decision = 'RECHAZADO' AND NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el motivo del rechazo';
  END IF;


  IF v_decision='APROBADO' AND EXISTS(SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v WHERE v.id_evento_consecuencia=p_id AND v.tipo_consecuencia='COMISION_JEFE')
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v JOIN public.tb_compensacion_hallazgo_correccion c ON c.id_evento=v.id_evento_origen
      WHERE v.id_evento_consecuencia=p_id AND c.estado='CORREGIDO' AND c.antes_escalamiento)
  THEN RAISE EXCEPTION 'La comision requiere correccion documentada antes de escalar'; END IF;

  IF v_decision = 'APROBADO'
     AND v_penalidad.requiere_respuesta
     AND NOT EXISTS (
       SELECT 1 FROM public.tb_compensacion_evento_revision
       WHERE id_evento = p_id
         AND etapa = 'DESCARGO'
         AND numero_paso > COALESCE((
           SELECT MAX(enviado.numero_paso)
           FROM public.tb_compensacion_evento_revision enviado
           WHERE enviado.id_evento = p_id
             AND enviado.decision = 'ENVIADO'
         ), 0)
     ) THEN
    RAISE EXCEPTION 'La penalidad requiere el descargo previo del responsable';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo = v_evento.periodo_imputacion
      AND pe.estado_periodo = 'CERRADO'
  ) THEN
    RAISE EXCEPTION 'El periodo de imputacion ya esta cerrado';
  END IF;

  IF v_decision='APROBADO' AND NOT public.f_private_compensacion_caza_errores_sin_evidencia(p_id) AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(v_evento.evidencia) x WHERE x->>'url' ~ '^https://[^[:space:]]+$') THEN RAISE EXCEPTION 'Adjunta evidencia HTTPS verificable antes de aprobar'; END IF;
  IF v_decision = 'APROBADO' THEN
    -- Orden fijo: tipo (evidencia compartida), despues persona/mes
    -- (uniforme/indisciplina entre tipos o versiones). Antes de leer confirmados.
    PERFORM pg_advisory_xact_lock(hashtextextended(
      'compensacion:incidencia:tipo:'||v_evento.id_penalidad_tipo::text,0));
    PERFORM pg_advisory_xact_lock(hashtextextended(
      'compensacion:incidencia:persona:'||v_evento.id_colaborador_responsable::text
      ||':'||v_evento.periodo_imputacion::text,0));
  END IF;

  IF v_decision = 'APROBADO' AND EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento_referencia actual
    JOIN public.tb_compensacion_evento_referencia otra
      ON otra.id_evento <> actual.id_evento
     AND (
       (actual.id_operacion IS NOT NULL AND otra.id_operacion = actual.id_operacion)
       OR (
         actual.identificador_externo IS NOT NULL
         AND otra.tipo_referencia = actual.tipo_referencia
         AND otra.identificador_externo = actual.identificador_externo
       )
     )
    JOIN public.tb_compensacion_evento ev_otra ON ev_otra.id = otra.id_evento
    WHERE actual.id_evento = p_id
      AND ev_otra.id_penalidad_tipo = v_evento.id_penalidad_tipo
      AND ev_otra.estado_evento IN ('APROBADO', 'LIQUIDADO')
  ) THEN
    RAISE EXCEPTION 'La evidencia ya tiene una penalidad aprobada del mismo tipo';
  END IF;

  IF v_decision = 'APROBADO' THEN
    v_importe_descuento := v_penalidad.monto_referencia;
    IF v_penalidad.codigo IN ('JEFE_UNIFORME','JEFE_INDISCIPLINA') THEN
      v_importe_descuento := public.f_private_compensacion_jefatura_descuento_incidente(p_id);
    ELSIF v_penalidad.codigo = 'JEFE_ERROR_CUADRO' THEN
      SELECT EXISTS (SELECT 1 FROM public.tb_usuario u WHERE u.id=v_id_actor
        AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))) INTO v_revision_admin;
      IF NOT v_revision_admin OR NULLIF(TRIM(p_comentario),'') IS NULL THEN
        RAISE EXCEPTION 'El error de cuadro requiere confirmacion administrativa explicita y comentario';
      END IF;
      -- Confirma el hecho; el importe mensual depende de todas las comisiones.
      v_importe_descuento := 0;
    END IF;
    v_snapshot := jsonb_build_object(
      'id_penalidad_tipo', v_penalidad.id,
      'codigo_penalidad', v_penalidad.codigo,
      'id_plan_version', v_penalidad.id_plan_version,
      'id_concepto_descuento', v_penalidad.id_concepto_descuento,
      'importe_descuento', v_importe_descuento,
      'id_colaborador_responsable', v_evento.id_colaborador_responsable,
      'id_concepto_bono_reportante', v_penalidad.id_concepto_bono_reportante,
      'importe_bono_reportante', CASE WHEN v_evento.datos->>'rol_reportante_registro'='5'
        THEN 0 ELSE COALESCE(v_penalidad.monto_bono_reportante, 0) END,
      'id_colaborador_reportante', v_evento.id_colaborador_beneficiario,
      'categoria', v_tipo.categoria,
      'configuracion_penalidad', v_penalidad.configuracion,
      'fecha_decision', now()
    );
    IF v_penalidad.codigo IN ('JEFE_UNIFORME','JEFE_INDISCIPLINA') THEN
      v_snapshot := v_snapshot || jsonb_build_object(
        'politica_descuento','JEFE_CRONOLOGICO_V1','pierde_bono_puntualidad',true,
        'orden_hechos','fecha_evento,id','recalcular_en_preliquidacion',true);
    ELSIF v_penalidad.codigo = 'JEFE_ERROR_CUADRO' THEN
      v_snapshot := v_snapshot || jsonb_build_object('revision_admin_confirmada',true,
        'id_usuario_revision_admin',v_id_actor,'calculo_mensual','JEFE_ERROR_CUADRO');
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(CIERRE_INCOMPLETO|RETRASO_VOUCHER|DESCUADRE|ERROR_PAGO_CRITICO)$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL OR jsonb_array_length(v_evento.evidencia)=0 THEN
        RAISE EXCEPTION 'El control de Pagos requiere evidencia y revision administrativa independiente'; END IF;
      IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia ref JOIN public.tb_operacion_proceso o ON o.id=ref.id_operacion
        JOIN public.tb_compensacion_colaborador responsable ON responsable.id=v_evento.id_colaborador_responsable
        WHERE ref.id_evento=p_id AND ref.tipo_referencia='OPERACION' AND coalesce(o.id_usuario_gestor,o.id_usuario)=responsable.id_usuario) THEN
        RAISE EXCEPTION 'Vincula la operacion del gestor responsable'; END IF;
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(CIERRE_INCOMPLETO|RETRASO_VOUCHER)$' AND NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento_referencia ref JOIN public.tb_operacion_proceso o ON o.id=ref.id_operacion
      CROSS JOIN LATERAL public.f_private_compensacion_pagos_fuentes(v_evento.id_colaborador_responsable,(o.fecha_pagado AT TIME ZONE 'America/Lima')::date) f
      WHERE ref.id_evento=p_id AND (f->>'id')::bigint=o.id AND f->>'pagada'='true' AND v_evento.fecha_evento>(f->>'limite')::timestamptz
        AND CASE WHEN v_penalidad.codigo ~ '_CIERRE_INCOMPLETO$' THEN f->>'cierre_estado' IN('POR_REVISAR','FUERA_DE_PLAZO')
          ELSE f->>'entrega_tardia'='true' OR (f->>'entrega_id' IS NULL AND now()>(f->>'limite')::timestamptz) END) THEN
      RAISE EXCEPTION 'No se acredita incumplimiento del plazo de 48 horas'; END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$' THEN
      v_importe_descuento:=public.f_private_compensacion_pagos_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'politica_descuento','PAGOS_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_ERROR_CUADRO$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL THEN
        RAISE EXCEPTION 'Cuadro de Pagos requiere revision administrativa motivada'; END IF;
      v_importe_descuento:=0;
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',0,'revision_admin_confirmada',true,'id_usuario_revision_admin',v_id_actor,'calculo_mensual','PAGOS_ERROR_CUADRO');
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_ERROR_PAGO_CRITICO$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL
        OR coalesce(v_evento.datos->>'monto_perdido','') !~ '^[0-9]+(\.[0-9]{1,2})?$'
        OR (v_evento.datos->>'monto_perdido')::numeric<=0 THEN
        RAISE EXCEPTION 'Error critico requiere perdida monetaria sustentada y revision administrativa'; END IF;
      IF coalesce((v_evento.datos->>'cuotas')::integer,1)<>1 THEN
        RAISE EXCEPTION 'El fraccionamiento requiere plan de ajustes mensual autorizado, no un descuento total automatico'; END IF;
      v_importe_descuento:=greatest(v_penalidad.monto_referencia,(v_evento.datos->>'monto_perdido')::numeric);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'monto_perdido',(v_evento.datos->>'monto_perdido')::numeric,'base_calculo','MONTO_PERDIDO','revision_admin_confirmada',true);
    END IF;
    IF v_penalidad.codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA') THEN
      PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
      v_importe_descuento:=public.f_private_compensacion_marketing_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'politica_descuento','MARKETING_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;
    IF v_penalidad.codigo IN('ATC_ERROR_DATOS','ATC_ABANDONO_CHAT') AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x
      WHERE x.datos->>'flujo'='MARKETING_CAPTURA_V1' AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_colaborador_responsable=v_evento.id_colaborador_responsable
        AND x.datos#>>'{revision_marketing,codigo_penalidad}'=v_penalidad.codigo
        AND (x.fecha_evento AT TIME ZONE 'America/Lima')::date=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date
        AND lower(btrim(x.datos#>>'{captura,conversacion}'))=lower(btrim(coalesce(v_evento.datos->>'conversacion',v_evento.datos->>'pancake_conversacion_id',v_evento.datos#>>'{captura,conversacion}',v_evento.datos#>>'{operacion,conversacion}')))) THEN
      PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
    END IF;
    IF v_penalidad.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA') THEN
      v_importe_descuento:=public.f_private_compensacion_atc_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'politica_descuento','ATC_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;
    IF v_penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA') THEN
      v_importe_descuento:=public.f_private_compensacion_facturacion_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,
        'politica_descuento','FACTURACION_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'APROBADO',
        base_calculo = 1,
        cantidad = 1,
        tarifa_aplicada = v_importe_descuento,
        importe_aprobado = v_importe_descuento,
        criterios_validacion_snapshot = v_snapshot,
        fecha_actualizacion = now()
    WHERE id = p_id;
  ELSE
    v_snapshot := jsonb_build_object(
      'estado_anterior', 'PENDIENTE',
      'motivo', TRIM(p_comentario),
      'fecha_decision', now()
    );

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'RECHAZADO', fecha_actualizacion = now()
    WHERE id = p_id;
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'DECISION_SEDE', v_decision,
    NULLIF(TRIM(p_comentario), ''), v_id_actor, v_snapshot
  );

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', v_decision,
    'importe_descuento', CASE
      WHEN v_decision = 'APROBADO' THEN v_importe_descuento ELSE NULL
    END,
    'importe_bono_reportante', CASE
      WHEN v_decision = 'APROBADO' THEN COALESCE((v_snapshot->>'importe_bono_reportante')::numeric,0)
      ELSE NULL
    END,
    'mensaje', CASE
      WHEN v_decision = 'APROBADO' THEN 'Incidencia aprobada con efectos congelados'
      ELSE 'Incidencia rechazada'
    END
  );
END;
$function$
;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_incidencia_revision_admin(p_id bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; e public.tb_compensacion_evento%ROWTYPE; pt public.tb_compensacion_penalidad_tipo%ROWTYPE;
propio boolean; protegido boolean; especializado boolean; descargo boolean; disponible boolean; importe numeric; efecto text; motivo text:=''; fuentes jsonb; huella text; historial text; evidencia_valida boolean;
BEGIN
 ctx:=public.f_private_compensacion_contexto('INCIDENCIAS','CONSULTAR');
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN RAISE EXCEPTION 'Revision exclusiva de Administracion'; END IF;
 PERFORM public.f_private_compensacion_incidencia_validar_alcance(p_id,'CONSULTAR',false);
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 pt:=public.f_private_compensacion_incidencia_penalidad_registrada(p_id);
 propio:=e.id_usuario_registra=(ctx->>'id_usuario')::bigint OR (ctx->>'id_colaborador')::bigint IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable);
 propio:=coalesce(propio,false);
 protegido:=e.estado_evento='LIQUIDADO' OR EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=e.periodo_imputacion AND estado_periodo IN('APROBADO','CERRADO'))
 OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_liquidacion_detalle d ON d.id_liquidacion=l.id
 WHERE (d.id_evento=e.id OR l.id_colaborador IN(e.id_colaborador_responsable,e.id_colaborador_beneficiario) AND l.id_periodo IN(SELECT id FROM public.tb_compensacion_periodo WHERE periodo=e.periodo_imputacion)) AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'));
 especializado:=e.datos->>'flujo'='FACTURACION_AUDITORIA_V1';especializado:=coalesce(especializado,false);
 SELECT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_revision r WHERE r.id_evento=p_id AND r.etapa='DESCARGO' AND r.numero_paso>coalesce((SELECT max(numero_paso) FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id AND decision='ENVIADO'),0)) INTO descargo;
 evidencia_valida:=public.f_private_compensacion_caza_errores_sin_evidencia(p_id) OR EXISTS(SELECT 1 FROM jsonb_array_elements(e.evidencia) x WHERE x->>'url' ~ '^https://[^[:space:]]+$');
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v WHERE v.id_evento_consecuencia=p_id AND v.tipo_consecuencia='COMISION_JEFE') THEN
   evidencia_valida:=evidencia_valida AND EXISTS(SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v JOIN public.tb_compensacion_hallazgo_correccion c ON c.id_evento=v.id_evento_origen WHERE v.id_evento_consecuencia=p_id AND c.estado='CORREGIDO' AND c.antes_escalamiento);
 END IF;
 disponible:=NOT propio AND NOT protegido AND NOT especializado AND e.estado_evento='PENDIENTE';
 IF propio THEN motivo:='Requiere otro revisor: participas como autor, reportante o responsable';
 ELSIF protegido THEN motivo:='Periodo o sueldo consolidado; corresponde un ajuste auditado';
 ELSIF especializado THEN motivo:='Este reporte se revisa desde Auditoria de Pagos';
 ELSIF e.estado_evento<>'PENDIENTE' THEN motivo:='El expediente no esta pendiente de decision';
 ELSIF pt.requiere_respuesta AND NOT descargo THEN motivo:='Falta el descargo del responsable para aprobar';
 ELSIF NOT evidencia_valida THEN motivo:='Completa evidencia o correccion previa al escalamiento antes de aprobar'; END IF;
 importe:=pt.monto_referencia;
 BEGIN
 IF pt.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA') THEN importe:=public.f_private_compensacion_atc_descuento_incidente(p_id);
 ELSIF pt.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA') THEN importe:=public.f_private_compensacion_facturacion_descuento_incidente(p_id);
 ELSIF pt.codigo IN('JEFE_UNIFORME','JEFE_INDISCIPLINA') THEN importe:=public.f_private_compensacion_jefatura_descuento_incidente(p_id);
 ELSIF pt.codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA') THEN importe:=public.f_private_compensacion_marketing_descuento_incidente(p_id);
 ELSIF pt.codigo ~ '^PAG_.*_(UNIFORME|INDISCIPLINA)$' THEN importe:=public.f_private_compensacion_pagos_descuento_incidente(p_id);
 END IF;
 EXCEPTION WHEN raise_exception THEN importe:=NULL;motivo:=SQLERRM;disponible:=false; END;
 IF pt.codigo ~ '^PAG_.*_ERROR_PAGO_CRITICO$' THEN
   IF coalesce(e.datos->>'monto_perdido','') ~ '^[0-9]+(\.[0-9]{1,2})?$' AND (e.datos->>'monto_perdido')::numeric>0 THEN
     importe:=greatest(pt.monto_referencia,(e.datos->>'monto_perdido')::numeric);
   ELSE importe:=NULL;motivo:='Falta la perdida monetaria sustentada'; END IF;
 END IF;
 IF e.estado_evento IN('APROBADO','LIQUIDADO') THEN importe:=e.importe_aprobado; END IF;
 efecto:=CASE WHEN pt.codigo ~ '(UNIFORME|INDISCIPLINA)$' THEN CASE WHEN importe=0 THEN 'Afecta el bono de puntualidad; sin descuento adicional para este hecho' ELSE 'Descuento por hecho posterior a la perdida del bono; sujeto a confirmacion' END
 WHEN pt.codigo ~ 'ERROR_CUADRO$' THEN 'El importe se determina en el calculo mensual; confirmar el hecho no paga ni descuenta por si solo'
 ELSE 'Confirmar el hecho habilita su consecuencia; el pago se gestiona en Sueldos' END;
 SELECT coalesce(jsonb_agg(jsonb_build_object('tipo',r.tipo_referencia,'codigo',coalesce(o.codigo_operacion_deposito_cliente,r.identificador_externo,'Sin codigo'),'estado',coalesce(o.nombre_estado,'Referencia del expediente'),'monto',o.monto_deposito_cliente) ORDER BY r.id),'[]'),
 md5(coalesce(string_agg(to_jsonb(r)::text||coalesce(to_jsonb(o)::text,'')||coalesce(public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id)::text,''),'|' ORDER BY r.id),''))
 INTO fuentes,huella FROM public.tb_compensacion_evento_referencia r LEFT JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion WHERE r.id_evento=p_id;
 SELECT coalesce(string_agg(to_jsonb(r)::text,'|' ORDER BY numero_paso),'') INTO historial FROM public.tb_compensacion_evento_revision r WHERE id_evento=p_id;
 RETURN jsonb_build_object('id',p_id,'estado',e.estado_evento,'version',md5(to_jsonb(e)::text||huella||historial||coalesce(importe::text,'')||coalesce((SELECT to_jsonb(c)::text FROM public.tb_compensacion_hallazgo_correccion c WHERE c.id_evento IN(SELECT id_evento_origen FROM public.tb_compensacion_caza_errores_vinculo WHERE id_evento_consecuencia=p_id)),'')),'motivo',motivo,'bloqueado',NOT disponible,
 'puede_revisar',disponible,'puede_observar',disponible,'puede_aprobar',disponible AND evidencia_valida AND (NOT pt.requiere_respuesta OR descargo),'descuento_estimado',importe,'efecto',efecto,'requiere_descargo',pt.requiere_respuesta,'descargo_presentado',descargo,'fuentes',fuentes);
END; $$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_descargo(p_id bigint, p_comentario text, p_evidencia jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_id_actor bigint;
  v_id_colaborador_actor bigint;
  v_paso integer;
BEGIN
  IF NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'El comentario del descargo es obligatorio';
  END IF;

  IF EXISTS(SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v WHERE v.id_evento_consecuencia=p_id AND v.tipo_consecuencia='COMISION_JEFE') THEN
    RAISE EXCEPTION 'Una comision no admite descargo de penalidad';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia del descargo debe ser un arreglo JSON';
  END IF;

  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol IN(2,3,4,5,6) AND NOT coalesce(flag_super_admin,false)) THEN
    v_contexto:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
    IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=6) THEN
      PERFORM public.f_private_compensacion_marketing_perfil((v_contexto->>'id_colaborador')::bigint);
    ELSIF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=2) THEN PERFORM public.f_private_compensacion_pagos_perfil((v_contexto->>'id_colaborador')::bigint); END IF;
  ELSE v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR'); END IF;
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=p_id;
  IF v_evento.id IS NULL THEN RAISE EXCEPTION 'La incidencia no existe'; END IF;
  PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;

  IF v_evento.id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_tipo t
    WHERE t.id = v_evento.id_tipo_evento
      AND t.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
  ) THEN
    RAISE EXCEPTION 'La incidencia no existe';
  END IF;

  PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
  IF v_evento.estado_evento <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se puede responder una incidencia pendiente';
  END IF;

  IF v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_responsable THEN
    RAISE EXCEPTION 'Solo el colaborador responsable puede presentar su descargo';
  END IF;

  v_penalidad := public.f_private_compensacion_incidencia_penalidad_registrada(p_id);

  IF NOT v_penalidad.requiere_respuesta THEN
    RAISE EXCEPTION 'Este tipo de penalidad no requiere descargo';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_revision
    WHERE id_evento = p_id
      AND etapa = 'DESCARGO'
      AND numero_paso > COALESCE((
        SELECT MAX(enviado.numero_paso)
        FROM public.tb_compensacion_evento_revision enviado
        WHERE enviado.id_evento = p_id
          AND enviado.decision = 'ENVIADO'
      ), 0)
  ) THEN
    RAISE EXCEPTION 'La incidencia ya tiene un descargo para el envio vigente';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'DESCARGO', 'OBSERVADO', TRIM(p_comentario),
    v_id_actor, jsonb_build_object(
      'tipo', 'DESCARGO_RESPONSABLE',
      'evidencia', p_evidencia,
      'id_colaborador_responsable', v_evento.id_colaborador_responsable
    )
  );

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'PENDIENTE',
    'mensaje', 'Descargo registrado para revision de la sede'
  );
END;
$function$
;


-- Equipo operativo del seguimiento diario: ultima asignacion vigente por sede.
-- El calculo confirmado y los snapshots de sueldos conservan su contrato.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_liderazgo_equipo_seguimiento(p_mes date,p_id_jefe bigint,p_hasta date DEFAULT NULL)
RETURNS TABLE(id bigint,nombre_completo text,numero_documento text,fecha_desde date,fecha_hasta date,id_asignacion bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 WITH limite AS(SELECT date_trunc('month',p_mes)::date inicio,least(coalesce(p_hasta,(date_trunc('month',p_mes)+interval '1 month - 1 day')::date),(date_trunc('month',p_mes)+interval '1 month - 1 day')::date) corte),
 jefe AS(SELECT c.id,c.id_usuario,c.fecha_ingreso,c.fecha_cese,a.id_sucursal,a.fecha_inicio,a.fecha_fin
 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false)
 CROSS JOIN limite l JOIN LATERAL(SELECT aa.* FROM public.tb_compensacion_asignacion aa JOIN public.tb_estado e ON e.id=aa.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE aa.id_colaborador=c.id AND l.corte BETWEEN aa.fecha_inicio AND coalesce(aa.fecha_fin,'infinity'::date) ORDER BY aa.fecha_inicio DESC,aa.id DESC LIMIT 1) a ON true
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA' WHERE c.id=p_id_jefe)
 SELECT c.id,c.nombre_completo::text,c.numero_documento::text,greatest(l.inicio,j.fecha_ingreso,j.fecha_inicio,c.fecha_ingreso,a.fecha_inicio),least(j.fecha_cese,j.fecha_fin,c.fecha_cese,a.fecha_fin),a.id
 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
 CROSS JOIN limite l CROSS JOIN jefe j
 JOIN LATERAL(SELECT aa.* FROM public.tb_compensacion_asignacion aa JOIN public.tb_estado e ON e.id=aa.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE aa.id_colaborador=c.id AND l.corte BETWEEN aa.fecha_inicio AND coalesce(aa.fecha_fin,'infinity'::date) ORDER BY aa.fecha_inicio DESC,aa.id DESC LIMIT 1) a ON true
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
 WHERE public.f_private_compensacion_equipo_visible(jsonb_build_object('id_usuario',j.id_usuario,'id_colaborador',j.id,'id_sucursal_alcance',j.id_sucursal),c.id,l.corte,false)
 ORDER BY c.nombre_completo,c.id;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liderazgo_equipo_seguimiento(date,bigint,date) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_liderazgo_seguimiento(p_mes date,p_id_jefe bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth
AS $$
DECLARE mes date:=date_trunc('month',p_mes)::date;
  corte date:=least((mes+interval '1 month - 1 day')::date,(now() AT TIME ZONE 'America/Lima')::date);
  jefe public.tb_compensacion_asignacion%ROWTYPE; persona record; tarifa record; asignacion public.tb_compensacion_asignacion%ROWTYPE;
  puntualidad numeric; jornadas integer; evaluables integer; incompletas integer; incidentes_pendientes integer;
  causas jsonb; tardanzas jsonb; incidencias jsonb; miembros jsonb:='[]'; estado text; motivo text;
  n integer:=0; elegibles integer:=0; perdidos integer:=0; pendientes integer:=0; importe numeric;
BEGIN
  IF p_mes IS NULL OR p_id_jefe IS NULL THEN RAISE EXCEPTION 'Mes y jefe obligatorios'; END IF;
  SELECT a.* INTO jefe FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE a.id_colaborador=p_id_jefe AND a.fecha_inicio<=corte AND (a.fecha_fin IS NULL OR a.fecha_fin>=mes)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  IF jefe.id IS NULL THEN RETURN jsonb_build_object('estado','SIN_JEFE','mes_fuente',mes,'miembros',miembros,'bloqueos','[]'::jsonb,'provisional',true); END IF;
  SELECT r.* INTO tarifa FROM public.f_private_compensacion_reglas_fecha(jefe.id_plan,corte) r
    JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto AND co.codigo='BONO_LIDERAZGO'
    JOIN public.tb_estado e ON e.id=r.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE (r.id_cargo IS NULL OR r.id_cargo=jefe.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=jefe.id_sucursal)
    ORDER BY ((r.id_cargo IS NOT NULL)::int+(r.id_sucursal IS NOT NULL)::int) DESC,r.prioridad DESC,r.id DESC LIMIT 1;
  FOR persona IN SELECT * FROM public.f_private_compensacion_liderazgo_equipo_seguimiento(mes,p_id_jefe,corte)
    ORDER BY nombre_completo,id
  LOOP
    n:=n+1;
    SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE a.id=persona.id_asignacion
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
    puntualidad:=NULL;
    IF asignacion.id IS NOT NULL THEN
    SELECT least(r.monto,coalesce(r.tope_importe,r.monto)) INTO puntualidad
      FROM public.f_private_compensacion_reglas_colaborador_fecha(asignacion.id_plan,corte,persona.id) r
      JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto AND co.codigo='BONO_PUNTUALIDAD'
      JOIN public.tb_estado e ON e.id=r.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE r.tipo_calculo='FIJO' AND (r.id_cargo IS NULL OR r.id_cargo=asignacion.id_cargo)
        AND (r.id_sucursal IS NULL OR r.id_sucursal=asignacion.id_sucursal)
      ORDER BY ((r.id_cargo IS NOT NULL)::int+(r.id_sucursal IS NOT NULL)::int) DESC,r.prioridad DESC,r.id DESC LIMIT 1;
    END IF;
    SELECT count(*)::int,count(*) FILTER(WHERE j.entrada_programada IS NOT NULL AND j.entrada_real IS NOT NULL)::int,
      count(*) FILTER(WHERE j.estado_dia IN('PENDIENTE','FALTA_ENTRADA','FALTA_SALIDA')
        OR (j.estado_dia='COMPLETO' AND (j.entrada_real IS NULL OR j.salida_real IS NULL)))::int,
      coalesce(jsonb_agg(jsonb_build_object('tipo','TARDANZA','fecha',j.fecha,
        'detalle','Tardanza mayor a la tolerancia de 5 minutos',
        'minutos',public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5)) ORDER BY j.fecha)
        FILTER(WHERE public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5)>0),'[]'::jsonb)
      INTO jornadas,evaluables,incompletas,tardanzas
      FROM public.tb_asistencia_jornada j LEFT JOIN public.tb_asistencia_carga carga ON carga.id=j.id_carga
      WHERE j.id_colaborador=persona.id AND j.fecha BETWEEN persona.fecha_desde AND corte
        AND (j.id_carga IS NULL OR carga.estado_carga='CONFIRMADA');
    SELECT coalesce(jsonb_agg(jsonb_build_object(
        'tipo',CASE WHEN coalesce(ev.criterios_validacion_snapshot->>'codigo_penalidad',ev.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo) ~ 'UNIFORME$'
          THEN 'UNIFORME' ELSE 'INDISCIPLINA' END,
        'fecha',(ev.fecha_evento AT TIME ZONE 'America/Lima')::date,
        'detalle',coalesce(pt.nombre,'Incidencia confirmada')) ORDER BY ev.fecha_evento,ev.id)
        FILTER(WHERE ev.estado_evento IN('APROBADO','LIQUIDADO')),'[]'::jsonb),
      count(*) FILTER(WHERE ev.estado_evento='PENDIENTE')::int INTO incidencias,incidentes_pendientes
      FROM public.tb_compensacion_evento ev LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
      WHERE ev.id_colaborador_responsable=persona.id AND ev.periodo_imputacion=mes
        AND (ev.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN persona.fecha_desde AND corte
        AND ev.estado_evento IN('PENDIENTE','APROBADO','LIQUIDADO')
        AND coalesce(ev.criterios_validacion_snapshot->>'codigo_penalidad',ev.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo,'') ~ '(UNIFORME|INDISCIPLINA)$';
    causas:=tardanzas||incidencias;
    IF jsonb_array_length(causas)>0 THEN
      estado:='NO_ELEGIBLE'; motivo:='Pierde su aporte por incumplimiento de puntualidad o disciplina'; perdidos:=perdidos+1;
    ELSIF jornadas=0 OR evaluables=0 OR incompletas>0 OR incidentes_pendientes>0 OR puntualidad IS NULL OR puntualidad<=0 THEN
      estado:='PENDIENTE'; pendientes:=pendientes+1;
      motivo:=CASE WHEN incidentes_pendientes>0 THEN 'Incidencias pendientes de revision; no se confirma incumplimiento'
        WHEN puntualidad IS NULL OR puntualidad<=0 THEN 'Bono de puntualidad no configurado o no aplicable'
        WHEN jornadas=0 OR evaluables=0 THEN 'Sin asistencia confirmada evaluable'
        ELSE 'Marcaciones incompletas pendientes de revision' END;
    ELSE estado:='ELEGIBLE'; elegibles:=elegibles+1; motivo:='Conserva el bono con los registros confirmados hasta la fecha'; END IF;
    miembros:=miembros||jsonb_build_array(jsonb_build_object('id',persona.id,'nombre',persona.nombre_completo,'documento',persona.numero_documento,
      'estado',estado,'motivo',motivo,'causas',causas,'bono_puntualidad',CASE WHEN estado='ELEGIBLE' THEN puntualidad ELSE 0 END,
      'id_liquidacion_fuente',NULL,'fecha_desde',persona.fecha_desde,'fecha_hasta',persona.fecha_hasta,'jornadas',jornadas));
  END LOOP;
  importe:=CASE WHEN tarifa.id IS NOT NULL AND tarifa.tipo_calculo='POR_UNIDAD' AND tarifa.monto>=0 AND n>0
    THEN least(round(elegibles*tarifa.monto,2),coalesce(tarifa.tope_importe,round(elegibles*tarifa.monto,2))) END;
  RETURN jsonb_build_object('estado',CASE WHEN n=0 THEN 'SIN_EQUIPO' ELSE 'PROVISIONAL' END,
    'mes_fuente',mes,'fecha_corte',corte,'actualizado_en',now(),'provisional',true,
    'tarifa',tarifa.monto,'importe',importe,'total_equipo',n,'elegibles',elegibles,'perdidos',perdidos,'pendientes',pendientes,
    'miembros',miembros,'bloqueos',CASE WHEN n=0 THEN jsonb_build_array(jsonb_build_object('codigo','SIN_EQUIPO','mensaje','No hay ATC con asignacion vigente en la sede para la fecha evaluada'))
      WHEN tarifa.id IS NULL THEN jsonb_build_array(jsonb_build_object('codigo','SIN_TARIFA','mensaje','Configura la tarifa de liderazgo'))
      ELSE '[]'::jsonb END);
END;
$$;
-- Incluye casos rechazados/observados que no generan lineas economicas en el Dashboard.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_mis_expedientes(p_mes date,p_estado text DEFAULT NULL,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; col bigint; resultado jsonb;
BEGIN
 ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');col:=(ctx->>'id_colaborador')::bigint;
 IF col IS NULL OR NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=3 AND NOT coalesce(flag_super_admin,false)) THEN RAISE EXCEPTION 'Consulta personal exclusiva de Jefatura'; END IF;
 IF p_mes IS NULL OR p_pagina IS NULL OR p_tamano IS NULL OR p_pagina<1 OR p_tamano NOT IN(20,50,100)
   OR p_estado IS NOT NULL AND p_estado NOT IN('PENDIENTE','APROBADO','RECHAZADO','OBSERVADO','ANULADO','LIQUIDADO') THEN RAISE EXCEPTION 'Filtros de expediente invalidos'; END IF;
 WITH propios AS (
   SELECT e.id,e.titulo,e.descripcion motivo,e.fecha_evento fecha,e.estado_evento estado,e.importe_aprobado importe,
     coalesce(o.titulo,e.titulo) origen,CASE WHEN v.tipo_consecuencia='COMISION_JEFE' THEN coalesce((SELECT nombre FROM public.tb_compensacion_concepto WHERE id=pt.id_concepto_bono_reportante),co.nombre,'Comisión de Auditoría Activa') ELSE coalesce(pt.nombre,co.nombre,e.titulo) END concepto,
     CASE WHEN v.tipo_consecuencia='COMISION_JEFE' THEN 'Comisión' ELSE 'Penalidad' END tipo
   FROM public.tb_compensacion_evento e
   LEFT JOIN public.tb_compensacion_caza_errores_vinculo v ON v.id_evento_consecuencia=e.id
   LEFT JOIN public.tb_compensacion_evento o ON o.id=v.id_evento_origen
   LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=e.id_penalidad_tipo
   LEFT JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
   LEFT JOIN public.tb_compensacion_concepto co ON co.id=t.id_concepto
   WHERE e.periodo_imputacion=date_trunc('month',p_mes)::date AND e.estado_evento<>'BORRADOR'
    AND (p_estado IS NULL OR e.estado_evento=p_estado)
    AND CASE WHEN v.tipo_consecuencia='COMISION_JEFE' THEN e.id_colaborador_beneficiario=col ELSE e.id_penalidad_tipo IS NOT NULL AND e.id_colaborador_responsable=col END
 ), pagina AS(SELECT * FROM propios ORDER BY fecha DESC,id DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('total',(SELECT count(*) FROM propios),'items',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY fecha DESC,id DESC) FROM pagina p),'[]')) INTO resultado;
 RETURN resultado;
END $$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_mis_expedientes(date,text,integer,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_mis_expedientes(date,text,integer,integer) TO authenticated;

-- DROP informativo; no ejecutar el resultado al instalar.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_get_compensacion_calidad_diaria','f_put_compensacion_calidad_diaria','f_get_compensacion_expediente','f_put_compensacion_hallazgo_correccion','f_post_tb_compensacion_incidencia_resolver','f_private_compensacion_incidencia_revision_admin','f_post_tb_compensacion_incidencia_descargo','f_private_compensacion_liderazgo_equipo_seguimiento','f_private_compensacion_liderazgo_seguimiento','f_get_compensacion_mis_expedientes')
ORDER BY n.nspname,p.proname;
