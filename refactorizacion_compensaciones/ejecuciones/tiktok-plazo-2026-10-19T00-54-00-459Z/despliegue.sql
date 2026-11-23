BEGIN;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_validar(p_id_evento bigint)
RETURNS void
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_cliente public.tb_cliente%ROWTYPE;
  v_operacion public.tb_operacion_proceso%ROWTYPE;
  v_dias integer;
BEGIN
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id=v_evento.id_tipo_evento;
  IF v_evento.id IS NULL OR v_tipo.codigo<>'TIKTOK_LIVE' THEN RETURN; END IF;

  IF (SELECT count(*) FROM public.tb_compensacion_evento_referencia
      WHERE id_evento=p_id_evento AND tipo_referencia='CLIENTE' AND id_cliente IS NOT NULL)<>1
     OR (SELECT count(*) FROM public.tb_compensacion_evento_referencia
      WHERE id_evento=p_id_evento AND tipo_referencia='OPERACION' AND id_operacion IS NOT NULL)<>1 THEN
    RAISE EXCEPTION 'TikTok Live requiere vincular exactamente un cliente y una operación';
  END IF;

  SELECT c.* INTO v_cliente
  FROM public.tb_cliente c
  JOIN public.tb_compensacion_evento_referencia r ON r.id_cliente=c.id
  WHERE r.id_evento=p_id_evento AND r.tipo_referencia='CLIENTE';
  SELECT op.* INTO v_operacion
  FROM public.tb_operacion_proceso op
  JOIN public.tb_compensacion_evento_referencia r ON r.id_operacion=op.id
  WHERE r.id_evento=p_id_evento AND r.tipo_referencia='OPERACION';
  IF v_cliente.id IS NULL OR v_operacion.id IS NULL OR v_operacion.id_cliente IS DISTINCT FROM v_cliente.id THEN
    RAISE EXCEPTION 'La operación debe pertenecer al cliente vinculado';
  END IF;
  IF upper(btrim(coalesce(v_operacion.nombre_estado,'')))<>'PAGADO' THEN
    RAISE EXCEPTION 'La operación de TikTok Live debe estar pagada';
  END IF;
  IF v_operacion.fecha_deposito_cliente IS NULL THEN
    RAISE EXCEPTION 'La operación no tiene fecha de depósito para comprobar el plazo';
  END IF;
  IF EXISTS (SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=v_operacion.id) THEN
    RAISE EXCEPTION 'La operación de TikTok Live fue eliminada';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM jsonb_array_elements(v_evento.evidencia) AS evidencia(item)
    JOIN storage.objects objeto
      ON objeto.bucket_id=evidencia.item->>'bucket'
     AND objeto.name=evidencia.item->>'path'
    WHERE evidencia.item->>'tipo'='IMAGEN_TIKTOK'
      AND objeto.bucket_id='compensaciones-tiktok-live'
  ) THEN
    RAISE EXCEPTION 'Adjunta una imagen de evidencia de TikTok Live antes de enviar';
  END IF;

  v_dias:=COALESCE(NULLIF(v_tipo.configuracion->>'dias_maximos_operacion','')::integer,7);
  IF v_dias<0 THEN RAISE EXCEPTION 'La configuración del plazo de TikTok Live no es válida'; END IF;
  IF v_cliente.fecha_registro IS NULL
     OR v_operacion.fecha_deposito_cliente<v_cliente.fecha_registro
     OR v_operacion.fecha_deposito_cliente>v_cliente.fecha_registro+make_interval(days=>v_dias) THEN
    RAISE EXCEPTION 'La operación debe pagarse dentro de los % días posteriores al registro del cliente',v_dias;
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_tiktok_operaciones(p_codigo text,p_dni text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_items jsonb;
  v_dias integer;
  v_codigo text:=nullif(btrim(p_codigo),'');
  v_dni text:=nullif(btrim(p_dni),'');
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','CONSULTAR');
  IF v_codigo IS NULL OR length(v_codigo)<3 OR length(v_codigo)>100 THEN
    RAISE EXCEPTION 'Ingresa un código de operación válido';
  END IF;
  IF v_dni IS NULL OR v_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  SELECT COALESCE(NULLIF(configuracion->>'dias_maximos_operacion','')::integer,7)
  INTO v_dias FROM public.tb_compensacion_evento_tipo WHERE codigo='TIKTOK_LIVE';
  IF v_dias IS NULL OR v_dias<0 THEN RAISE EXCEPTION 'La configuración del plazo de TikTok Live no es válida'; END IF;

  SELECT COALESCE(jsonb_agg(q.item ORDER BY q.fecha_deposito DESC,q.id DESC),'[]'::jsonb)
  INTO v_items
  FROM (
    SELECT op.id,op.fecha_deposito_cliente AS fecha_deposito,
      jsonb_build_object(
        'id',op.id,'codigo',op.codigo_operacion_deposito_cliente,'id_cliente',c.id,
        'dni',c.numero_documento,'cliente',c.nombre,
        'fecha_cliente',c.fecha_registro,'fecha_deposito',op.fecha_deposito_cliente,
        'estado',op.nombre_estado,
        'elegible',upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
          AND op.fecha_deposito_cliente IS NOT NULL
          AND op.fecha_deposito_cliente>=c.fecha_registro
          AND op.fecha_deposito_cliente<=c.fecha_registro+make_interval(days=>v_dias)
          AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id)
          AND NOT EXISTS(
            SELECT 1 FROM public.tb_compensacion_evento_referencia er
            JOIN public.tb_compensacion_evento ev ON ev.id=er.id_evento
            JOIN public.tb_compensacion_evento_tipo et ON et.id=ev.id_tipo_evento
            WHERE er.id_operacion=op.id AND et.codigo='TIKTOK_LIVE'
              AND ev.estado_evento NOT IN ('RECHAZADO','ANULADO')
          ),
        'dias_maximos',v_dias,
        'motivo',CASE
          WHEN upper(btrim(coalesce(op.nombre_estado,'')))<>'PAGADO' THEN 'La operación todavía no está pagada'
          WHEN op.fecha_deposito_cliente IS NULL THEN 'La operación no tiene fecha de depósito'
          WHEN op.fecha_deposito_cliente<c.fecha_registro OR op.fecha_deposito_cliente>c.fecha_registro+make_interval(days=>v_dias) THEN format('La operación está fuera del plazo de %s días',v_dias)
          WHEN EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id) THEN 'La operación fue eliminada'
          WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento ev ON ev.id=er.id_evento JOIN public.tb_compensacion_evento_tipo et ON et.id=ev.id_tipo_evento WHERE er.id_operacion=op.id AND et.codigo='TIKTOK_LIVE' AND ev.estado_evento NOT IN ('RECHAZADO','ANULADO')) THEN 'La operación ya está vinculada a otro registro TikTok'
          ELSE NULL END
      ) AS item
    FROM public.tb_operacion_proceso op
    JOIN public.tb_cliente c ON c.id=op.id_cliente
    WHERE c.numero_documento=v_dni
      AND (op.dni_cliente IS NULL OR op.dni_cliente=v_dni)
      AND btrim(coalesce(op.codigo_operacion_deposito_cliente,''))=v_codigo
    ORDER BY op.fecha_deposito_cliente DESC NULLS LAST,op.id DESC
    LIMIT 10
  ) q;
  RETURN jsonb_build_object('items',v_items);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_enviar(
  p_id bigint,
  p_comentario text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_id_actor bigint;
  v_paso integer;
BEGIN
  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id, 'REGISTRAR', true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;

  IF v_evento.estado_evento <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se pueden enviar eventos en borrador';
  END IF;

  IF v_tipo.requiere_beneficiario AND v_evento.id_colaborador_beneficiario IS NULL THEN
    RAISE EXCEPTION 'Falta el colaborador beneficiario';
  END IF;

  IF v_tipo.requiere_responsable AND v_evento.id_colaborador_responsable IS NULL THEN
    RAISE EXCEPTION 'Falta el colaborador responsable';
  END IF;

  IF v_tipo.requiere_cliente AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_referencia
    WHERE id_evento = p_id AND tipo_referencia = 'CLIENTE'
      AND (id_cliente IS NOT NULL OR (
        v_tipo.codigo IN ('LLAMADA_CONTACTO', 'SEGURIDAD_TARJETA')
        AND identificador_externo ~ '^[0-9]{8}$'
        AND length(btrim(COALESCE(datos_snapshot->>'nombre',''))) > 0
      ))
  ) THEN
    RAISE EXCEPTION 'El evento requiere una referencia de cliente';
  END IF;

  -- En REFERIDO la operacion aun no existe necesariamente al registrar; el
  -- resolver especializado la exige y la vincula antes de aprobar.
  IF v_tipo.requiere_operacion
     AND v_tipo.categoria <> 'REFERIDO'
     AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_referencia
    WHERE id_evento = p_id AND id_operacion IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'El evento requiere una referencia de operacion';
  END IF;

  PERFORM public.f_private_compensacion_tiktok_validar(p_id);

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_concepto c
    WHERE c.id = v_tipo.id_concepto
      AND c.requiere_evidencia
      AND jsonb_array_length(v_evento.evidencia) = 0
  ) THEN
    RAISE EXCEPTION 'El concepto requiere evidencia antes de enviar';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision
  WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'REGISTRO', 'ENVIADO', NULLIF(TRIM(p_comentario), ''),
    v_id_actor, jsonb_build_object('estado_anterior', 'BORRADOR')
  );

  UPDATE public.tb_compensacion_evento
  SET estado_evento = 'PENDIENTE',
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'PENDIENTE',
    'mensaje', 'Evento enviado a revision'
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_resolver(
  p_id bigint,
  p_decision character varying,
  p_comentario text DEFAULT NULL,
  p_base_calculo numeric DEFAULT NULL,
  p_cantidad numeric DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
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

  IF v_decision = 'RECHAZADO' AND NULLIF(TRIM(p_comentario), '') IS NULL THEN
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

  IF v_decision = 'APROBADO' THEN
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
        COALESCE((v_meta->>'porcentaje')::numeric,0)<COALESCE((v_regla.configuracion->>'umbral_porcentaje')::numeric,100) THEN
        RAISE EXCEPTION 'La sede no alcanzo la meta requerida para jefatura';
      END IF;
      IF jsonb_array_length(v_evento.evidencia)=0 OR NULLIF(btrim(p_comentario),'') IS NULL OR
        v_evento.criterios_validacion_snapshot#>>'{revision_meta_jefatura,id_usuario}' IS DISTINCT FROM v_id_actor::text OR
        v_evento.criterios_validacion_snapshot#>'{revision_meta_jefatura,cuotas_cumplidas}' IS DISTINCT FROM 'true'::jsonb OR
        v_evento.criterios_validacion_snapshot#>'{revision_meta_jefatura,calidad_cumplida}' IS DISTINCT FROM 'true'::jsonb OR
        v_evento.criterios_validacion_snapshot#>'{revision_meta_jefatura,sin_chats_descuidados}' IS DISTINCT FROM 'true'::jsonb THEN
        RAISE EXCEPTION 'Confirma cuotas, calidad y chats con evidencia y comentario';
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
      'motivo', TRIM(p_comentario)
    );

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'RECHAZADO',
        fecha_actualizacion = now()
    WHERE id = p_id;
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
$$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_validar(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_tiktok_operaciones(text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tiktok_operaciones(text,text) TO authenticated;

-- ============================================================================
-- COMPENSACIONES - EVIDENCIA DE TIKTOK LIVE EN STORAGE PRIVADO
-- ============================================================================
-- Los bytes de la imagen viven en Supabase Storage; el evento solo conserva
-- bucket, ruta y metadatos. El acceso se ata a la ruta TIKTOK_LIVE y al perfil
-- autorizado. No se publican capturas ni se guardan binarios en PostgreSQL.

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'compensaciones-tiktok-live',
  'compensaciones-tiktok-live',
  false,
  5242880,
  ARRAY['image/jpeg','image/png','image/webp']::text[]
)
ON CONFLICT (id) DO UPDATE
SET public = false,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_storage(
  p_accion character varying,
  p_ruta text
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth, storage
AS $$
DECLARE
  v_contexto jsonb;
  v_usuario uuid := auth.uid();
  v_id_usuario bigint;
  v_id_colaborador bigint;
  v_sucursal bigint;
  v_alcance text;
BEGIN
  IF v_usuario IS NULL OR p_ruta IS NULL OR btrim(p_ruta) = '' THEN RETURN false; END IF;

  IF p_accion IN ('SUBIR','ELIMINAR_HUERFANO') THEN
    BEGIN
      PERFORM public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','REGISTRAR');
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    IF split_part(p_ruta,'/',1) <> v_usuario::text
       OR array_length(string_to_array(p_ruta,'/'),1) <> 2
       OR split_part(p_ruta,'/',2) !~* '^[0-9a-f-]{36}\.(jpg|jpeg|png|webp)$' THEN
      RETURN false;
    END IF;
    IF p_accion='SUBIR' THEN RETURN true; END IF;
    RETURN NOT EXISTS (
      SELECT 1
      FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_tipo tipo ON tipo.id=ev.id_tipo_evento
      CROSS JOIN LATERAL jsonb_array_elements(
        CASE WHEN jsonb_typeof(ev.evidencia)='array' THEN ev.evidencia ELSE '[]'::jsonb END
      ) evidencia(item)
      WHERE tipo.codigo='TIKTOK_LIVE'
        AND evidencia.item->>'bucket'='compensaciones-tiktok-live'
        AND evidencia.item->>'path'=p_ruta
    );
  END IF;

  IF p_accion <> 'LEER' THEN RETURN false; END IF;
  BEGIN
    v_contexto:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','CONSULTAR');
  EXCEPTION WHEN OTHERS THEN
    RETURN false;
  END;
  v_id_usuario:=(v_contexto->>'id_usuario')::bigint;
  v_id_colaborador:=NULLIF(v_contexto->>'id_colaborador','')::bigint;
  v_sucursal:=NULLIF(v_contexto->>'id_sucursal_alcance','')::bigint;
  v_alcance:=v_contexto->>'alcance';

  RETURN EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo tipo ON tipo.id=ev.id_tipo_evento
    CROSS JOIN LATERAL jsonb_array_elements(
      CASE WHEN jsonb_typeof(ev.evidencia)='array' THEN ev.evidencia ELSE '[]'::jsonb END
    ) evidencia(item)
    WHERE tipo.codigo='TIKTOK_LIVE'
      AND evidencia.item->>'bucket'='compensaciones-tiktok-live'
      AND evidencia.item->>'path'=p_ruta
      AND (
        COALESCE((v_contexto->>'es_super_admin')::boolean,false)
        OR ev.id_usuario_registra=v_id_usuario
        OR ev.id_colaborador_beneficiario=v_id_colaborador
        OR ev.id_colaborador_responsable=v_id_colaborador
        OR (v_alcance='SEDE' AND (
          ev.id_sucursal_origen=v_sucursal
          OR ev.id_sucursal_responsable=v_sucursal
          OR EXISTS (
            SELECT 1 FROM public.tb_compensacion_colaborador colaborador
            JOIN public.tb_usuario usuario ON usuario.id=colaborador.id_usuario
            WHERE colaborador.id=ev.id_colaborador_beneficiario
              AND usuario.id_sucursal=v_sucursal
          )
        ))
      )
  );
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_storage(character varying,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_private_compensacion_tiktok_storage(character varying,text) TO authenticated;

DROP POLICY IF EXISTS compensaciones_tiktok_insert ON storage.objects;
CREATE POLICY compensaciones_tiktok_insert ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id='compensaciones-tiktok-live'
  AND public.f_private_compensacion_tiktok_storage('SUBIR',name)
);

DROP POLICY IF EXISTS compensaciones_tiktok_select ON storage.objects;
CREATE POLICY compensaciones_tiktok_select ON storage.objects
FOR SELECT TO authenticated
USING (
  bucket_id='compensaciones-tiktok-live'
  AND public.f_private_compensacion_tiktok_storage('LEER',name)
);

DROP POLICY IF EXISTS compensaciones_tiktok_delete_orphan ON storage.objects;
CREATE POLICY compensaciones_tiktok_delete_orphan ON storage.objects
FOR DELETE TO authenticated
USING (
  bucket_id='compensaciones-tiktok-live'
  AND public.f_private_compensacion_tiktok_storage('ELIMINAR_HUERFANO',name)
);

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_tiktok_storage')
ORDER BY n.nspname, p.proname;


NOTIFY pgrst,'reload schema';
COMMIT;
