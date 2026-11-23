-- 112. Caza de Errores sin Evidencia obligatoria. Aplicar despues de SQL111.
-- Conserva permisos, revision independiente, descargos, importes e historial.
-- Alta basada en SQL111; envio/resolucion/revision administrativa en SQL97.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_caza_errores_sin_evidencia(p_id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento e
    WHERE e.id=p_id AND e.datos->>'flujo'='CAZA_ERRORES_V1'
      AND EXISTS (
        SELECT 1 FROM public.tb_compensacion_evento o
        WHERE o.datos->>'flujo'='CAZA_ERRORES_V1'
          AND o.datos->>'ruta_captura' IN (
            '/compensaciones/auditoria-activa/mal-flujo-safetypay',
            '/compensaciones/auditoria-activa/conversacion-proceso',
            '/compensaciones/auditoria-activa/error-registro'
          ) AND (o.id=e.id OR EXISTS (
            SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v
            WHERE v.id_evento_origen=o.id AND v.id_evento_consecuencia=e.id
          ))
      )
  );
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_caza_errores_sin_evidencia(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_caza_errores(
  p_ruta text,
  p_id_tipo_evento bigint,
  p_id_penalidad_tipo bigint,
  p_id_colaborador_responsable bigint,
  p_fecha_evento timestamptz,
  p_motivo text,
  p_titulo text,
  p_evidencia jsonb,
  p_referencias jsonb,
  p_clave_origen text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,auth
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_usuario bigint;
  v_id_colaborador bigint;
  v_codigo text;
  v_codigos text[];
  v_id_cliente bigint;
  v_documento text;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_resultado jsonb;
  v_id_evento bigint;
  v_id_comision bigint;
  v_numero_paso integer;
BEGIN
  IF p_ruta NOT IN(
    '/compensaciones/auditoria-activa/mal-flujo-safetypay',
    '/compensaciones/auditoria-activa/conversacion-proceso',
    '/compensaciones/auditoria-activa/error-registro'
  ) THEN RAISE EXCEPTION 'La opcion de Caza de Errores no es valida'; END IF;

  v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');
  IF (v_contexto->>'alcance')<>'SEDE' THEN RAISE EXCEPTION 'Solo Jefatura puede registrar Caza de Errores'; END IF;
  v_id_usuario:=(v_contexto->>'id_usuario')::bigint;
  v_id_colaborador:=(v_contexto->>'id_colaborador')::bigint;
  IF NOT EXISTS(
    SELECT 1 FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_id_usuario AND pm.ruta=p_ruta
  ) THEN RAISE EXCEPTION 'No tiene permiso para esta opcion de registro'; END IF;

  v_codigos:=CASE p_ruta
    WHEN '/compensaciones/auditoria-activa/mal-flujo-safetypay' THEN ARRAY['ATC_MAL_FLUJO']::text[]
    WHEN '/compensaciones/auditoria-activa/conversacion-proceso' THEN ARRAY['ATC_ABANDONO_CHAT','ATC_PROCESO_AIRE']::text[]
    WHEN '/compensaciones/auditoria-activa/error-registro' THEN ARRAY['ATC_ERROR_DATOS','ATC_ERROR_REGISTRO']::text[]
  END;
  SELECT pt.codigo INTO v_codigo
  FROM public.tb_compensacion_penalidad_tipo pt
  JOIN public.tb_estado ep ON ep.id=pt.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
  WHERE pt.id=p_id_penalidad_tipo AND pt.codigo=ANY(v_codigos) AND pt.monto_bono_reportante IS NOT NULL;
  IF v_codigo IS NULL THEN RAISE EXCEPTION 'El concepto no corresponde a la opcion o fecha seleccionada'; END IF;

  SELECT t.* INTO v_tipo FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado et ON et.id=t.id_estado AND upper(btrim(et.nombre))='ACTIVO'
  WHERE t.id=p_id_tipo_evento AND t.codigo='AUDITORIA_ACTIVA';
  IF v_tipo.id IS NULL THEN RAISE EXCEPTION 'El reporte debe ser de Auditoria Activa'; END IF;

  IF jsonb_typeof(p_referencias)<>'array' THEN RAISE EXCEPTION 'Debe incluir la referencia validada del cliente'; END IF;
  SELECT nullif(r->>'id_cliente','')::bigint, nullif(btrim(r->>'identificador_externo'),'')
    INTO v_id_cliente,v_documento
  FROM jsonb_array_elements(p_referencias) r
  WHERE r->>'tipo_referencia'='CLIENTE' LIMIT 1;
  IF v_id_cliente IS NULL OR v_documento !~ '^[0-9]{8}$' OR NOT EXISTS(
    SELECT 1 FROM public.tb_cliente c JOIN public.tb_estado ec ON ec.id=c.id_estado
    WHERE c.id=v_id_cliente AND c.numero_documento=v_documento AND upper(btrim(ec.nombre))='ACTIVO'
  ) THEN RAISE EXCEPTION 'El DNI debe pertenecer a un cliente registrado y activo'; END IF;
  IF p_fecha_evento IS NULL OR coalesce(length(btrim(p_motivo)),0)<5
     OR coalesce(length(btrim(p_titulo)),0)=0 OR coalesce(length(btrim(p_clave_origen)),0)=0 THEN
    RAISE EXCEPTION 'Completa observaciones, fecha y clave del reporte';
  END IF;
  -- Concepto, observaciones y Notas sustentan la captura; adjuntos opcionales.
  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia)<>'array' THEN
    RAISE EXCEPTION 'La evidencia debe ser un arreglo JSON';
  END IF;
  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,p_id_colaborador_responsable,(p_fecha_evento AT TIME ZONE 'America/Lima')::date,false)
     OR p_id_colaborador_responsable=v_id_colaborador THEN
    RAISE EXCEPTION 'Selecciona un colaborador ATC vigente de tu sede';
  END IF;

  SELECT * INTO v_penalidad FROM public.tb_compensacion_penalidad_tipo WHERE id=p_id_penalidad_tipo;
  v_resultado:=public.f_post_tb_compensacion_incidencia(
    p_id_tipo_evento,p_id_penalidad_tipo,p_id_colaborador_responsable,p_fecha_evento,p_motivo,
    v_id_colaborador,p_titulo::varchar,p_evidencia,p_referencias,p_clave_origen::varchar,'MANUAL'
  );
  v_id_evento:=(v_resultado->>'id')::bigint;
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=v_id_evento FOR UPDATE;
  UPDATE public.tb_compensacion_evento
  SET datos=datos||jsonb_build_object(
    'flujo','CAZA_ERRORES_V1','ruta_captura',p_ruta,'codigo_concepto',v_codigo,
    'penalidad_tipo_snapshot',coalesce(datos->'penalidad_tipo_snapshot','{}'::jsonb)||jsonb_build_object('monto_bono_reportante',0)
  )
  WHERE id=v_id_evento;

  -- La comisión es una decisión administrativa y un evento económico independiente.
  IF coalesce(v_penalidad.monto_bono_reportante,0)>0 AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v
    WHERE v.id_evento_origen=v_id_evento AND v.tipo_consecuencia='COMISION_JEFE'
  ) THEN
    INSERT INTO public.tb_compensacion_evento(
      id_tipo_evento,id_colaborador_beneficiario,id_colaborador_responsable,
      id_sucursal_origen,id_sucursal_responsable,id_penalidad_tipo,
      fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,
      estado_evento,id_usuario_registra
    ) VALUES(
      v_evento.id_tipo_evento,v_id_colaborador,v_id_colaborador,
      v_evento.id_sucursal_origen,v_evento.id_sucursal_responsable,v_penalidad.id,
      v_evento.fecha_evento,v_evento.periodo_imputacion,'MANUAL','CAZA_COMISION:'||v_id_evento::text,
      'Comisión de Auditoría Activa','Comisión prevista por el hallazgo '||v_id_evento::text,
      jsonb_build_object('flujo','CAZA_ERRORES_V1','consecuencia','COMISION_JEFE','id_evento_origen',v_id_evento,
        'penalidad_tipo_snapshot',to_jsonb(v_penalidad)||jsonb_build_object(
          'codigo','COMISION_AUDITORIA_ACTIVA','nombre','Comisión de Auditoría Activa',
          'monto_referencia',0,'monto_bono_reportante',v_penalidad.monto_bono_reportante,'requiere_respuesta',false)),
      v_evento.evidencia,'BORRADOR',v_id_usuario
    ) RETURNING id INTO v_id_comision;
    INSERT INTO public.tb_compensacion_caza_errores_vinculo(
      id_evento_origen,id_evento_consecuencia,tipo_consecuencia,id_usuario_registra
    ) VALUES(v_id_evento,v_id_comision,'COMISION_JEFE',v_id_usuario);
    SELECT coalesce(max(numero_paso),0)+1 INTO v_numero_paso
      FROM public.tb_compensacion_evento_revision WHERE id_evento=v_id_comision;
    INSERT INTO public.tb_compensacion_evento_revision(
      id_evento,numero_paso,etapa,decision,id_usuario_revisor,datos_decision
    ) VALUES(v_id_comision,v_numero_paso,'REPORTE','BORRADOR',v_id_usuario,
      jsonb_build_object('id_evento_origen',v_id_evento,'tipo_consecuencia','COMISION_JEFE'));
  END IF;
  RETURN v_resultado;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_enviar(p_id bigint, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_id_actor bigint;
  v_paso integer;
BEGIN
  v_contexto := public.f_private_compensacion_incidencia_validar_alcance(
    p_id, 'REGISTRAR', true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;

  IF v_evento.estado_evento='PENDIENTE' AND v_evento.id_usuario_registra=v_id_actor THEN RETURN jsonb_build_object('id',p_id,'estado_evento','PENDIENTE'); END IF;
  IF v_evento.estado_evento <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se pueden enviar incidencias en borrador';
  END IF;

  IF jsonb_array_length(v_evento.evidencia) = 0
     AND NOT public.f_private_compensacion_caza_errores_sin_evidencia(p_id) THEN
    RAISE EXCEPTION 'La incidencia requiere evidencia antes de enviarse';
  END IF;

  IF v_tipo.requiere_cliente AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_referencia
    WHERE id_evento = p_id AND id_cliente IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'La incidencia requiere una referencia de cliente';
  END IF;

  IF v_tipo.requiere_operacion AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_referencia
    WHERE id_evento = p_id AND id_operacion IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'La incidencia requiere una referencia de operacion';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'REPORTE', 'ENVIADO', NULLIF(TRIM(p_comentario), ''),
    v_id_actor, jsonb_build_object(
      'id_sucursal_origen', v_evento.id_sucursal_origen,
      'id_sucursal_responsable', v_evento.id_sucursal_responsable
    )
  );

  UPDATE public.tb_compensacion_evento
  SET estado_evento = 'PENDIENTE', fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'PENDIENTE',
    'mensaje', 'Incidencia enviada a la sede responsable'
  );
END;
$function$
;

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
 disponible:=NOT propio AND NOT protegido AND NOT especializado AND e.estado_evento='PENDIENTE';
 IF propio THEN motivo:='Requiere otro revisor: participas como autor, reportante o responsable';
 ELSIF protegido THEN motivo:='Periodo o sueldo consolidado; corresponde un ajuste auditado';
 ELSIF especializado THEN motivo:='Este reporte se revisa desde Auditoria de Pagos';
 ELSIF e.estado_evento<>'PENDIENTE' THEN motivo:='El expediente no esta pendiente de decision';
 ELSIF pt.requiere_respuesta AND NOT descargo THEN motivo:='Falta el descargo del responsable para aprobar';
 ELSIF NOT evidencia_valida THEN motivo:='Adjunta evidencia HTTPS verificable antes de aprobar'; END IF;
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
 RETURN jsonb_build_object('id',p_id,'estado',e.estado_evento,'version',md5(to_jsonb(e)::text||huella||historial||coalesce(importe::text,'')),'motivo',motivo,'bloqueado',NOT disponible,
 'puede_revisar',disponible,'puede_observar',disponible,'puede_aprobar',disponible AND evidencia_valida AND (NOT pt.requiere_respuesta OR descargo),'descuento_estimado',importe,'efecto',efecto,'requiere_descargo',pt.requiere_respuesta,'descargo_presentado',descargo,'fuentes',fuentes);
END; $$;

COMMIT;

NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_caza_errores_sin_evidencia','f_post_compensacion_caza_errores','f_post_tb_compensacion_incidencia_enviar','f_post_tb_compensacion_incidencia_resolver','f_private_compensacion_incidencia_revision_admin')
ORDER BY n.nspname,p.proname;
