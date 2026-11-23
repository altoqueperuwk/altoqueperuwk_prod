-- Plan 74: decisiones directas; sin cambios de tablas, permisos, tarifas ni fuentes.
-- Requiere 102. Nota opcional solo en conceptos objetivo; auditoria conserva actor/decision/fecha.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_resolver(p_id bigint, p_decision character varying, p_comentario text DEFAULT NULL::text, p_base_calculo numeric DEFAULT NULL::numeric, p_cantidad numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_regla public.tb_compensacion_regla%ROWTYPE;
  v_id_actor bigint;
  v_decision character varying := UPPER(TRIM(COALESCE(p_decision, '')));
  v_id_asignacion bigint;
  v_id_plan_version bigint;
  v_id_cargo bigint;
  v_id_sucursal bigint;
  v_base numeric(16, 4);
  v_cantidad numeric(16, 4);
  v_valor_rango numeric(16, 4);
  v_tarifa numeric(16, 6);
  v_importe numeric(14, 2);
  v_paso integer;
  v_snapshot jsonb;
  v_meta jsonb;
  v_meta_plan bigint;
  v_tope_jefatura numeric;
  v_acumulado_jefatura numeric;
  v_economia_innovacion jsonb;
  v_chats_meta jsonb;
BEGIN
  IF v_decision NOT IN ('APROBADO', 'RECHAZADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO o RECHAZADO';
  END IF;

  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id,
    CASE WHEN v_decision = 'APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,
    true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;

  IF v_evento.estado_evento <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden resolver eventos pendientes';
  END IF;

  IF v_id_actor = v_evento.id_usuario_registra THEN
    RAISE EXCEPTION 'El usuario que registro el evento no puede resolverlo';
  END IF;

  IF v_decision = 'RECHAZADO' AND NULLIF(TRIM(p_comentario), '') IS NULL
     AND NOT (v_tipo.categoria IN('LLAMADA','CALIFICACION','REFERIDO','TARJETA_TERCERO')
       OR v_tipo.codigo IN('TIKTOK_LIVE','PROPUESTA_INNOVACION')) THEN
    RAISE EXCEPTION 'Debe indicar el motivo del rechazo';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo = v_evento.periodo_imputacion
      AND pe.estado_periodo = 'CERRADO'
  ) THEN
    RAISE EXCEPTION 'El periodo de imputacion ya se encuentra cerrado';
  END IF;

  IF v_tipo.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') THEN
    PERFORM public.f_private_compensacion_marketing_revisor(p_id,'REVISAR');
    IF coalesce(length(btrim(p_comentario)),0)<10 THEN RAISE EXCEPTION 'Requiere revision independiente con motivo'; END IF;
    IF coalesce(p_cantidad,1)<>1 OR coalesce(p_base_calculo,0)<>0 THEN RAISE EXCEPTION 'El caso reconoce una sola unidad'; END IF;
    PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_beneficiario,v_evento.periodo_imputacion);
    IF v_decision='APROBADO' THEN
      PERFORM public.f_private_compensacion_marketing_validar(p_id);
      IF v_tipo.codigo='VIDEO_VIRAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x WHERE x.id<>p_id AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_tipo_evento=v_tipo.id
        AND public.f_private_compensacion_marketing_publicacion(x.datos#>>'{captura,publicacion}')=public.f_private_compensacion_marketing_publicacion(v_evento.datos#>>'{captura,publicacion}')) THEN RAISE EXCEPTION 'La publicacion ya obtuvo este bono'; END IF;
      IF v_tipo.codigo='ALERTA_TEMPRANA' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x WHERE x.id<>p_id AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_tipo_evento=v_tipo.id
        AND x.id_colaborador_responsable=v_evento.id_colaborador_responsable AND (x.fecha_evento AT TIME ZONE 'America/Lima')::date=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date
        AND lower(btrim(x.datos#>>'{captura,conversacion}'))=lower(btrim(v_evento.datos#>>'{captura,conversacion}'))) THEN RAISE EXCEPTION 'La conversacion ya tiene una alerta reconocida para ese asesor y dia'; END IF;
      IF v_evento.id_colaborador_responsable IS NOT NULL THEN PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion); END IF;
    END IF;
  END IF;
  IF v_tipo.codigo='PROPUESTA_INNOVACION' AND v_decision='APROBADO' THEN
    IF NOT public.f_private_compensacion_innovacion_comprobada(p_id) THEN
      -- El CHECK vigente exige un importe: cero conserva la aprobacion sin abono.
      UPDATE public.tb_compensacion_evento SET estado_evento='APROBADO', importe_aprobado=0,
        criterios_validacion_snapshot=criterios_validacion_snapshot || jsonb_build_object('innovacion_aprobacion',
          jsonb_build_object('id_usuario',v_id_actor,'fecha',clock_timestamp(),'motivo',btrim(p_comentario))),
        fecha_actualizacion=clock_timestamp() WHERE id=p_id;
      INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
        SELECT p_id,COALESCE(MAX(numero_paso),0)+1,'APROBACION_PROPUESTA','APROBADO',btrim(p_comentario),v_id_actor,
          jsonb_build_object('implementacion_pendiente',true) FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
      RETURN jsonb_build_object('id',p_id,'estado_evento','APROBADO','importe_aprobado',0,
        'mensaje','Propuesta aprobada; comision pendiente de implementacion comprobada');
    END IF;
    PERFORM public.f_private_compensacion_innovacion_distinta(p_id);
    IF COALESCE(p_cantidad,1)<>1 OR COALESCE(p_base_calculo,0)<>0 THEN
      RAISE EXCEPTION 'La innovacion reconoce una sola propuesta';
    END IF;
  END IF;

  IF v_evento.datos->>'flujo'='PAGOS_DETECCION_V1' THEN
    IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR (v_tipo.categoria<>'TARJETA_TERCERO' AND nullif(btrim(p_comentario),'') IS NULL) THEN
      RAISE EXCEPTION 'La deteccion requiere revision independiente de Administracion y motivo'; END IF;
    IF coalesce(p_cantidad,1)<>1 OR coalesce(p_base_calculo,0)<>0 THEN
      RAISE EXCEPTION 'Un hecho acredita como maximo una unidad'; END IF;
    IF v_decision='APROBADO' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
      JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
      WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION'
        AND btrim(o.dni_cliente)=v_evento.datos#>>'{operacion,dni}'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id)) THEN
      RAISE EXCEPTION 'La fuente operativa fue retirada o cambio de cliente'; END IF;
  END IF;
  IF v_tipo.codigo='REGISTRO_PRESENCIAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
    JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=v_evento.id_colaborador_beneficiario AND u.id_rol=2)
    AND v_decision='APROBADO' THEN
    IF NOT public.f_private_compensacion_calificacion_valida(v_evento.datos,v_evento.descripcion,v_evento.id_colaborador_beneficiario,
       v_evento.criterios_validacion_snapshot->'validez_calificacion') OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento_referencia r
      CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(r.id_operacion) d
      WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION' AND d->>'dni'=v_evento.datos->>'cliente_documento') THEN
      RAISE EXCEPTION 'La atencion requiere calificacion valida y operacion final pagada del cliente'; END IF;
  END IF;
  IF v_tipo.codigo='CUADRE_PERFECTO' AND v_decision='APROBADO' THEN
    IF v_evento.datos->>'flujo' IS DISTINCT FROM 'PAGOS_CUADRE_V1'
      OR v_evento.datos#>>'{revision_bancaria,id_usuario}' IS DISTINCT FROM v_id_actor::text
      OR v_evento.datos#>>'{revision_bancaria,huella}' IS DISTINCT FROM public.f_private_compensacion_pagos_cuadre_fuente(v_evento.id_colaborador_beneficiario,v_evento.periodo_imputacion)->>'huella'
      OR coalesce(p_cantidad,1)<>1 OR coalesce(p_base_calculo,0)<>0 THEN
      RAISE EXCEPTION 'Cuadre Perfecto requiere conciliacion bancaria especializada vigente y una sola unidad'; END IF;
  END IF;
  IF v_decision = 'APROBADO' THEN
    IF v_tipo.codigo='CALIFICACION_PRESENCIAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
      JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=v_evento.id_colaborador_beneficiario AND u.id_rol=3) AND NOT EXISTS(
        SELECT 1 FROM public.tb_compensacion_evento_referencia ref
        CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(ref.id_operacion) d
        JOIN public.tb_operacion_proceso op ON op.id=(d->>'id')::bigint
        WHERE ref.id_evento=v_evento.id AND ref.tipo_referencia='OPERACION' AND d->>'dni'=v_evento.datos->>'cliente_documento'
          AND (d->>'servicio'='Pago Deuda' OR (op.comision_servicio IN(1,2) AND coalesce(op.comision_minima_servicio,0)=0))) THEN
      RAISE EXCEPTION 'La calificacion de Jefatura requiere Pago Deuda final o efectivizacion general de 1%% o 2%%, sin tasa fija/preferencial';
    END IF;
    IF v_tipo.categoria='CALIFICACION' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
      CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(r.id_operacion) d
      WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION' AND d->>'dni'=v_evento.datos->>'cliente_documento') THEN
      RAISE EXCEPTION 'Vincula Efectivizacion pagada o Pago Deuda final con comision cobrada del mismo cliente'; END IF;
    PERFORM public.f_private_compensacion_atc_trazabilidad_validar(p_id);
    PERFORM public.f_private_compensacion_tiktok_validar(p_id);
    IF v_tipo.categoria='REFERIDO' THEN
      PERFORM public.f_private_compensacion_referido_validar(p_id,p_base_calculo,p_cantidad);
    END IF;
    IF v_tipo.codigo = 'CALIFICACION_PRESENCIAL' AND NOT public.f_private_compensacion_calificacion_valida(
      v_evento.datos, v_evento.descripcion, v_evento.id_colaborador_beneficiario,
      v_evento.criterios_validacion_snapshot->'validez_calificacion'
    ) THEN
      RAISE EXCEPTION 'La calificación no cumple los requisitos de validez (4 o 5 estrellas y campos requeridos)';
    END IF;
    IF v_evento.id_colaborador_beneficiario IS NULL THEN
      RAISE EXCEPTION 'No se puede aprobar un evento sin beneficiario';
    END IF;

    IF v_tipo.id_concepto IS NULL THEN
      RAISE EXCEPTION 'El tipo de evento no tiene un concepto de compensacion configurado';
    END IF;

    IF EXISTS (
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
        AND ev_otra.id_tipo_evento = v_evento.id_tipo_evento
        AND ev_otra.estado_evento IN ('APROBADO', 'LIQUIDADO')
    ) THEN
      RAISE EXCEPTION 'La evidencia ya fue aprobada para este tipo de evento';
    END IF;

    IF v_evento.criterios_validacion_snapshot ->> 'politica_tarifa' = 'REGISTRO_V1' THEN
      IF (v_evento.criterios_validacion_snapshot ->> 'id_tipo_evento_registro')::bigint IS DISTINCT FROM v_tipo.id
         OR (v_evento.criterios_validacion_snapshot ->> 'id_beneficiario_registro')::bigint IS DISTINCT FROM v_evento.id_colaborador_beneficiario THEN
        RAISE EXCEPTION 'La tarifa registrada no corresponde a esta evidencia';
      END IF;
      SELECT * INTO v_regla FROM jsonb_populate_record(
        NULL::public.tb_compensacion_regla, v_evento.criterios_validacion_snapshot -> 'regla_registro'
      );
      IF v_regla.id_concepto IS DISTINCT FROM v_tipo.id_concepto THEN
        RAISE EXCEPTION 'El concepto cambio desde el registro. Revise la evidencia';
      END IF;
      v_id_asignacion := (v_evento.criterios_validacion_snapshot ->> 'id_asignacion_registro')::bigint;
      v_id_plan_version := v_regla.id_plan_version;
    ELSE
      -- Compatibilidad explicita: no inventar snapshots de registros antiguos.
      SELECT a.id, a.id_cargo, a.id_sucursal, pv.id
      INTO v_id_asignacion, v_id_cargo, v_id_sucursal, v_id_plan_version
      FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_plan_version pv
        ON pv.id_plan = a.id_plan
       AND pv.estado_version = 'PUBLICADA'
       AND pv.fecha_inicio <= v_evento.fecha_evento::date
       AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= v_evento.fecha_evento::date)
      WHERE a.id_colaborador = v_evento.id_colaborador_beneficiario
        AND a.fecha_inicio <= v_evento.fecha_evento::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_evento.fecha_evento::date)
      ORDER BY a.fecha_inicio DESC, pv.numero_version DESC, a.id DESC
      LIMIT 1;

      IF v_id_asignacion IS NULL THEN
        RAISE EXCEPTION 'El beneficiario no tiene asignacion y matriz publicada para la fecha del evento';
      END IF;

      SELECT r.* INTO v_regla
      FROM public.tb_compensacion_regla r
      JOIN public.tb_estado es ON es.id = r.id_estado
      WHERE r.id_plan_version = v_id_plan_version
        AND r.id_concepto = v_tipo.id_concepto
        AND (r.id_cargo IS NULL OR r.id_cargo = v_id_cargo)
        AND (r.id_sucursal IS NULL OR r.id_sucursal = v_id_sucursal)
        AND UPPER(es.nombre) = 'ACTIVO'
      ORDER BY
        ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
        r.prioridad DESC,
        r.id DESC
      LIMIT 1;
    END IF;

    IF v_regla.id IS NULL THEN
      RAISE EXCEPTION 'No existe una regla activa aplicable al evento';
    END IF;

    IF v_tipo.codigo='PROPUESTA_INNOVACION' AND
      (v_regla.tipo_calculo NOT IN ('FIJO','POR_UNIDAD') OR v_regla.monto IS DISTINCT FROM 50::numeric) THEN
      RAISE EXCEPTION 'La regla de innovacion debe reconocer S/50 por propuesta implementada';
    END IF;

    IF v_tipo.codigo='META_AREA' THEN
      RAISE EXCEPTION 'La bolsa de sede se calcula automaticamente en Liquidaciones';
    END IF;
    IF v_tipo.codigo='META_SEDE_SAFETYPAY' THEN
      -- Eventos distintos del mismo beneficiario/mes comparten un lock transaccional.
      -- La consulta de duplicados se ejecuta despues de esperar al primer revisor.
      PERFORM pg_advisory_xact_lock(hashtextextended(
        'compensacion:jefatura:'||v_evento.id_colaborador_beneficiario::text||':'||
        v_evento.periodo_imputacion::text||':'||v_tipo.id_concepto::text,0));
      SELECT a.id_plan,a.id_sucursal,a.id_cargo INTO v_meta_plan,v_id_sucursal,v_id_cargo
      FROM public.tb_compensacion_asignacion a WHERE a.id=v_id_asignacion;
      IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_cargo WHERE id=v_id_cargo AND codigo='JEFE_TIENDA') THEN
        RAISE EXCEPTION 'El bono de jefatura requiere cargo Jefe de Tienda';
      END IF;
      IF v_regla.tipo_calculo<>'FIJO' OR COALESCE(p_cantidad,1)<>1 THEN
        RAISE EXCEPTION 'El bono de jefatura es un importe mensual fijo';
      END IF;
      v_meta:=public.f_private_compensacion_meta_evaluar(v_meta_plan,v_id_sucursal,v_evento.periodo_imputacion);
      IF COALESCE((v_meta->>'valor_meta')::numeric,0)<=0 OR
        COALESCE((v_meta->>'porcentaje')::numeric,0)<100 THEN
        RAISE EXCEPTION 'La sede no alcanzo la meta requerida para jefatura';
      END IF;
      v_chats_meta:=public.f_private_compensacion_meta_sede_chats(v_id_sucursal,v_evento.periodo_imputacion);
      IF (v_chats_meta->>'confirmados')::bigint>0 THEN
        RAISE EXCEPTION 'El bono no aplica: existe descuido de chats confirmado en la sede y mes';
      END IF;
      IF (v_chats_meta->>'pendientes')::bigint>0 THEN
        RAISE EXCEPTION 'El bono sigue en revision: hay reportes de chats pendientes; no esta anulado';
      END IF;
      IF jsonb_array_length(v_evento.evidencia)=0 OR NULLIF(btrim(p_comentario),'') IS NULL OR
        v_evento.criterios_validacion_snapshot#>>'{revision_meta_jefatura,id_usuario}' IS DISTINCT FROM v_id_actor::text OR
        v_evento.criterios_validacion_snapshot#>>'{revision_meta_jefatura,politica}' IS DISTINCT FROM 'META_100_CHATS_V2' OR
        v_evento.criterios_validacion_snapshot#>'{revision_meta_jefatura,sin_chats_descuidados}' IS DISTINCT FROM 'true'::jsonb THEN
        RAISE EXCEPTION 'Confirma ausencia de descuido de chats con evidencia y comentario';
      END IF;
      IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
        WHERE ev.id<>p_id AND ev.id_colaborador_beneficiario=v_evento.id_colaborador_beneficiario
          AND ev.periodo_imputacion=v_evento.periodo_imputacion AND t.id_concepto=v_tipo.id_concepto
          AND ev.estado_evento IN('APROBADO','LIQUIDADO')) THEN
        RAISE EXCEPTION 'El bono de jefatura ya fue aprobado para este mes';
      END IF;
    END IF;

    v_base := COALESCE(p_base_calculo, 0);
    v_cantidad := COALESCE(p_cantidad, 1);

    IF v_regla.tipo_calculo = 'PORCENTAJE' AND p_base_calculo IS NULL THEN
      RAISE EXCEPTION 'La regla porcentual requiere una base de calculo explicita';
    END IF;

    IF v_base < 0 OR v_cantidad < 0 THEN
      RAISE EXCEPTION 'La base y la cantidad no pueden ser negativas';
    END IF;

    v_valor_rango := CASE
      WHEN v_regla.tipo_calculo = 'PORCENTAJE' THEN v_base
      ELSE v_cantidad
    END;

    IF v_regla.valor_minimo IS NOT NULL
       AND v_valor_rango < v_regla.valor_minimo THEN
      RAISE EXCEPTION 'El valor de calculo no alcanza el minimo de la regla';
    END IF;

    IF v_regla.valor_maximo IS NOT NULL
       AND v_valor_rango > v_regla.valor_maximo THEN
      RAISE EXCEPTION 'El valor de calculo supera el maximo de la regla';
    END IF;

    CASE v_regla.tipo_calculo
      WHEN 'FIJO' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_regla.monto, 2);
      WHEN 'PORCENTAJE' THEN
        v_tarifa := v_regla.porcentaje;
        v_importe := ROUND(v_base * v_regla.porcentaje / 100, 2);
      WHEN 'POR_MINUTO' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_HORA' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_DIA' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_UNIDAD' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      ELSE
        RAISE EXCEPTION 'Las reglas FORMULA requieren un calculador especializado';
    END CASE;

    IF v_regla.tope_importe IS NOT NULL THEN
      v_importe := LEAST(v_importe, v_regla.tope_importe);
    END IF;
    IF v_tipo.codigo='PROPUESTA_INNOVACION' THEN
      -- La tarifa procede de la regla validada; el importe puede quedar limitado.
      v_economia_innovacion := jsonb_build_object('tarifa_regla',v_tarifa,
        'importe_antes_tope_jefatura',v_importe,'tope_regla',v_regla.tope_importe);
    END IF;
    IF v_tipo.codigo IN('PROPUESTA_INNOVACION','META_SEDE_SAFETYPAY') AND EXISTS(
      SELECT 1 FROM public.tb_compensacion_cargo WHERE id=(SELECT id_cargo FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion) AND codigo='JEFE_TIENDA') THEN
      PERFORM pg_advisory_xact_lock(hashtextextended('jefatura:meta-innovacion:'||v_evento.id_colaborador_beneficiario||':'||v_evento.periodo_imputacion,0));
      SELECT coalesce((v_regla.configuracion->>'acumulado_maximo_con_meta')::numeric,
        (SELECT (r.configuracion->>'acumulado_maximo_con_meta')::numeric
           FROM public.f_private_compensacion_reglas_colaborador_fecha(
             (SELECT id_plan FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion),
             (v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date,v_evento.id_colaborador_beneficiario) r
          JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto AND co.codigo='BONO_INNOVACION'
          WHERE r.id_plan_version=v_id_plan_version AND r.id_cargo=(SELECT id_cargo FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion)
            AND (r.id_sucursal IS NULL OR r.id_sucursal=(SELECT id_sucursal FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion))
          ORDER BY r.prioridad DESC,r.id DESC LIMIT 1)) INTO v_tope_jefatura;
      SELECT coalesce(sum(e.importe_aprobado),0) INTO v_acumulado_jefatura FROM public.tb_compensacion_evento e
        JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
        WHERE e.id<>v_evento.id AND e.id_colaborador_beneficiario=v_evento.id_colaborador_beneficiario
          AND e.periodo_imputacion=v_evento.periodo_imputacion AND t.codigo IN('PROPUESTA_INNOVACION','META_SEDE_SAFETYPAY')
          AND e.estado_evento IN('APROBADO','LIQUIDADO');
      IF v_tipo.codigo='PROPUESTA_INNOVACION' AND v_tope_jefatura IS NOT NULL THEN
        -- Comprobar una implementacion real no depende del margen economico.
        -- El mismo lock serializa meta e innovaciones del beneficiario/mes.
        v_importe := LEAST(v_importe,GREATEST(0,v_tope_jefatura-v_acumulado_jefatura));
        v_economia_innovacion := v_economia_innovacion || jsonb_build_object(
          'tope_jefatura',v_tope_jefatura,'acumulado_previo',v_acumulado_jefatura,
          'margen_disponible',GREATEST(0,v_tope_jefatura-v_acumulado_jefatura));
      ELSIF v_tope_jefatura IS NOT NULL AND v_importe+v_acumulado_jefatura>v_tope_jefatura THEN
        RAISE EXCEPTION 'La suma de meta e innovacion supera el tope mensual configurado de %',v_tope_jefatura;
      END IF;
    END IF;

    v_snapshot := v_evento.criterios_validacion_snapshot || jsonb_build_object(
      'id_tipo_evento', v_tipo.id,
      'tipo_codigo', v_tipo.codigo,
      'configuracion_tipo', v_tipo.configuracion,
      'id_asignacion', v_id_asignacion,
      'id_plan_version', v_id_plan_version,
      'id_regla', v_regla.id,
      'tipo_calculo', v_regla.tipo_calculo,
      'configuracion_regla', v_regla.configuracion,
      'tope_importe', v_regla.tope_importe,
      'meta_sede_aprobacion',v_meta,
      'fecha_calculo', now()
    );
    IF v_tipo.codigo='PROPUESTA_INNOVACION' THEN
      v_snapshot := v_snapshot || jsonb_build_object('innovacion_economia',v_economia_innovacion ||
        jsonb_build_object('importe_habilitado',v_importe,'estado',CASE WHEN v_importe=0 THEN 'SIN_MARGEN'
          WHEN v_importe<v_tarifa THEN 'LIMITADO_POR_TOPE' ELSE 'HABILITADO' END));
    END IF;

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'APROBADO',
        id_regla_aplicada = v_regla.id,
        base_calculo = v_base,
        cantidad = v_cantidad,
        tarifa_aplicada = v_tarifa,
        importe_aprobado = v_importe,
        criterios_validacion_snapshot = v_snapshot,
        fecha_actualizacion = now()
    WHERE id = p_id;
  ELSE
    v_snapshot := jsonb_build_object(
      'estado_anterior', 'PENDIENTE',
      'motivo', NULLIF(TRIM(p_comentario), ''),
      'origen_decision', 'REVISION_DIRECTA_PLAN_74',
      'nota_humana_opcional', v_tipo.categoria IN('LLAMADA','CALIFICACION','REFERIDO','TARJETA_TERCERO')
        OR v_tipo.codigo IN('TIKTOK_LIVE','PROPUESTA_INNOVACION')
    );

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'RECHAZADO',
        fecha_actualizacion = now()
    WHERE id = p_id;
  END IF;

  IF v_tipo.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') AND v_decision='APROBADO' THEN
    PERFORM public.f_private_compensacion_marketing_confirmar(p_id);
  END IF;
  IF v_tipo.categoria='REFERIDO' THEN
    PERFORM public.f_private_compensacion_referido_confirmar(p_id);
  END IF;
  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision
  WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'REVISION', v_decision, NULLIF(TRIM(p_comentario), ''),
    v_id_actor, COALESCE(v_snapshot, '{}'::jsonb)
  );

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', v_decision,
    'importe_aprobado', CASE WHEN v_decision = 'APROBADO' THEN v_importe ELSE NULL END,
    'mensaje', CASE
      WHEN v_decision = 'APROBADO' THEN 'Evento aprobado y valorizado'
      ELSE 'Evento rechazado'
    END
  );
END;
$function$
;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_administracion_revision(p_id bigint,p_version text,p_accion text,p_motivo text,p_base numeric DEFAULT NULL,p_cantidad numeric DEFAULT NULL,p_chats_revisados boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE antes jsonb; actual jsonb; v_periodo date; tipo text; accion text:=upper(btrim(p_accion));
BEGIN
 antes:=public.f_private_compensacion_administracion_revision(p_id);
 SELECT periodo_imputacion INTO v_periodo FROM public.tb_compensacion_evento WHERE id=p_id;
 PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=v_periodo ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
 -- Mantener estable la fuente operativa mientras se registra la decision.
 PERFORM r.id FROM public.tb_compensacion_evento_referencia r WHERE r.id_evento=p_id ORDER BY r.id FOR SHARE;
 PERFORM o.id FROM public.tb_operacion_proceso o WHERE coalesce(o.id_operacion_padre,o.id) IN(
  SELECT coalesce(s.id_operacion_padre,s.id) FROM public.tb_compensacion_evento_referencia r JOIN public.tb_operacion_proceso s ON s.id=r.id_operacion WHERE r.id_evento=p_id)
 ORDER BY o.id FOR SHARE;
 PERFORM c.id FROM public.tb_operacion_caja c WHERE c.id_operacion_proceso IN(
  SELECT coalesce(s.id_operacion_padre,s.id) FROM public.tb_compensacion_evento_referencia r JOIN public.tb_operacion_proceso s ON s.id=r.id_operacion WHERE r.id_evento=p_id)
 ORDER BY c.id FOR SHARE;
 actual:=public.f_private_compensacion_administracion_revision(p_id);
 IF p_version IS NULL OR actual->>'version' IS DISTINCT FROM p_version OR actual->>'version' IS DISTINCT FROM antes->>'version' THEN RAISE EXCEPTION 'El expediente o su operacion cambiaron; actualiza el detalle antes de decidir'; END IF;
 IF (accion='APROBADO' AND NOT(actual->>'puede_aprobar')::boolean) OR
  (accion='RECHAZADO' AND NOT(actual->>'puede_revisar')::boolean) OR
  (accion='OBSERVADO' AND NOT(actual->>'puede_observar')::boolean) OR
  (accion='ANULADO' AND NOT(actual->>'puede_anular')::boolean) THEN
  RAISE EXCEPTION '%',coalesce(nullif(actual->>'motivo',''),'El expediente no admite esta decision'); END IF;
 SELECT t.codigo INTO tipo FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE e.id=p_id;
 -- Solo las decisiones de las rutas del plan 74 admiten nota humana opcional.
 IF NOT (accion IN('APROBADO','RECHAZADO') AND EXISTS(
  SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
  WHERE e.id=p_id AND (t.categoria IN('LLAMADA','CALIFICACION','REFERIDO','TARJETA_TERCERO')
   OR t.codigo IN('TIKTOK_LIVE','PROPUESTA_INNOVACION'))))
  AND length(btrim(coalesce(p_motivo,'')))<10 THEN
  RAISE EXCEPTION 'Explica el motivo de la decision (minimo diez caracteres)'; END IF;
 IF accion='APROBADO' AND actual->>'estado'<>'PENDIENTE' THEN RAISE EXCEPTION 'La propuesta ya fue aprobada; comprueba su implementacion por el flujo especifico'; END IF;
 IF accion='APROBADO' AND tipo='META_SEDE_SAFETYPAY' THEN RETURN public.f_post_compensacion_meta_jefatura_resolver(p_id,p_motivo,NULL,NULL,p_chats_revisados); END IF;
 IF accion IN('APROBADO','RECHAZADO') THEN RETURN public.f_post_tb_compensacion_evento_resolver(p_id,accion::varchar,p_motivo,p_base,p_cantidad); END IF;
 IF accion='OBSERVADO' THEN RETURN public.f_post_tb_compensacion_evento_observar(p_id,p_motivo); END IF;
 IF accion='ANULADO' THEN RETURN public.f_post_tb_compensacion_evento_anular(p_id,p_motivo); END IF;
 RAISE EXCEPTION 'Decision no valida';
END; $$;

CREATE OR REPLACE FUNCTION public.f_patch_compensacion_calificacion_administrar(
  p_id bigint, p_accion text, p_version timestamptz, p_motivo text,
  p_estrellas integer DEFAULT NULL, p_dni text DEFAULT NULL, p_comentario text DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE
  v_ctx jsonb; v_evento public.tb_compensacion_evento%ROWTYPE;
  v_accion text:=upper(btrim(p_accion)); v_actor bigint; v_paso integer;
  v_estado text; v_datos jsonb; v_descripcion text;
BEGIN
  v_ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'APROBAR',true);
  IF NOT coalesce((v_ctx->>'es_super_admin')::boolean,false) THEN
    RAISE EXCEPTION 'Solo el administrador puede modificar calificaciones';
  END IF;
  v_actor:=(v_ctx->>'id_usuario')::bigint;
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=p_id;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo
    WHERE id=v_evento.id_tipo_evento AND codigo='CALIFICACION_PRESENCIAL') THEN
    RAISE EXCEPTION 'El registro no es una calificación presencial';
  END IF;
  IF p_version IS NULL OR p_version IS DISTINCT FROM v_evento.fecha_actualizacion THEN
    RAISE EXCEPTION 'La calificación cambió. Actualice la lista antes de continuar';
  END IF;
  IF v_accion IS NULL OR v_accion NOT IN('EDITAR','PENDIENTE','RECHAZADO') THEN
    RAISE EXCEPTION 'Acción de calificación no válida';
  END IF;
  IF v_evento.estado_evento NOT IN('PENDIENTE','APROBADO','RECHAZADO') THEN
    RAISE EXCEPTION 'La calificación no admite modificaciones en su estado actual';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo
    WHERE periodo=v_evento.periodo_imputacion AND estado_periodo IN('APROBADO','CERRADO')) THEN
    RAISE EXCEPTION 'El periodo está aprobado o cerrado';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion_detalle d
    JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion
    WHERE d.id_evento=p_id AND l.estado_liquidacion NOT IN('REEMPLAZADA','ANULADA')) THEN
    RAISE EXCEPTION 'La calificación está incluida en una liquidación vigente';
  END IF;
  IF v_accion<>'RECHAZADO' AND nullif(btrim(p_motivo),'') IS NULL THEN RAISE EXCEPTION 'Indique el motivo del cambio'; END IF;
  IF v_accion<>'EDITAR' AND v_actor=v_evento.id_usuario_registra THEN
    RAISE EXCEPTION 'El usuario que registró la calificación no puede resolverla';
  END IF;
  IF (v_accion='PENDIENTE' AND v_evento.estado_evento='PENDIENTE')
    OR (v_accion='RECHAZADO' AND v_evento.estado_evento='RECHAZADO') THEN
    RAISE EXCEPTION 'La calificación ya tiene ese estado';
  END IF;
  v_datos:=v_evento.datos; v_descripcion:=v_evento.descripcion;
  IF v_accion='EDITAR' THEN
    IF p_estrellas IS NULL OR p_estrellas NOT BETWEEN 1 AND 5 THEN RAISE EXCEPTION 'Estrellas entre 1 y 5'; END IF;
    IF nullif(btrim(p_dni),'') IS NOT NULL AND btrim(p_dni)!~'^[0-9]{8}$' THEN RAISE EXCEPTION 'El DNI debe tener 8 dígitos'; END IF;
    IF length(coalesce(p_comentario,''))>2000 THEN RAISE EXCEPTION 'Comentario máximo de 2000 caracteres'; END IF;
    v_datos:=v_datos||jsonb_build_object('estrellas',p_estrellas,'cliente_documento',nullif(btrim(p_dni),''));
    v_descripcion:=nullif(btrim(p_comentario),'');
  END IF;
  v_estado:=CASE WHEN v_accion='RECHAZADO' THEN 'RECHAZADO' ELSE 'PENDIENTE' END;
  SELECT coalesce(max(numero_paso),0)+1 INTO v_paso FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
  INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
  VALUES(p_id,v_paso,'ADMIN_CALIFICACION',CASE WHEN v_estado='RECHAZADO' THEN 'RECHAZADO' ELSE 'ENVIADO' END,
    nullif(btrim(p_motivo),''),v_actor,jsonb_build_object('accion',v_accion,'anterior',to_jsonb(v_evento),
      'origen_decision','REVISION_DIRECTA_PLAN_74','nota_humana_opcional',v_accion='RECHAZADO',
      'nuevo',jsonb_build_object('datos',v_datos,'descripcion',v_descripcion,'estado_evento',v_estado)));
  UPDATE public.tb_compensacion_evento SET datos=v_datos,descripcion=v_descripcion,estado_evento=v_estado,
    id_regla_aplicada=NULL,base_calculo=NULL,cantidad=NULL,tarifa_aplicada=NULL,importe_aprobado=NULL,
    fecha_actualizacion=clock_timestamp() WHERE id=p_id;
  -- El snapshot de tarifa/validez de registro se conserva: no se recalcula con reglas actuales.
  RETURN jsonb_build_object('id',p_id,'estado_evento',v_estado);
END;
$$;

REVOKE ALL ON FUNCTION public.f_post_tb_compensacion_evento_resolver(bigint,varchar,text,numeric,numeric), public.f_post_compensacion_administracion_revision(bigint,text,text,text,numeric,numeric,boolean), public.f_patch_compensacion_calificacion_administrar(bigint,text,timestamptz,text,integer,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_tb_compensacion_evento_resolver(bigint,varchar,text,numeric,numeric), public.f_post_compensacion_administracion_revision(bigint,text,text,text,numeric,numeric,boolean), public.f_patch_compensacion_calificacion_administrar(bigint,text,timestamptz,text,integer,text,text) TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_post_tb_compensacion_evento_resolver', 'f_post_compensacion_administracion_revision', 'f_patch_compensacion_calificacion_administrar')
ORDER BY n.nspname, p.proname;
