CREATE OR REPLACE FUNCTION public.f_private_compensacion_meta_area_calcular(p_id_periodo bigint, p_id_colaborador bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE pe public.tb_compensacion_periodo%ROWTYPE; a public.tb_compensacion_asignacion%ROWTYPE;
  r public.tb_compensacion_regla%ROWTYPE; m jsonb; v_poblacion jsonb; v_n integer; v_rango integer;
  v_pendiente boolean; v_importe numeric; v_dias integer; v_umbral numeric;
BEGIN
  SELECT * INTO pe FROM public.tb_compensacion_periodo WHERE id=p_id_periodo;
  SELECT ax.* INTO a FROM public.tb_compensacion_asignacion ax
  JOIN public.tb_estado e ON e.id=ax.id_estado AND upper(e.nombre)='ACTIVO'
  WHERE ax.id_colaborador=p_id_colaborador AND ax.fecha_inicio<=pe.fecha_fin
    AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=pe.fecha_fin)
  ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1;
  IF a.id IS NULL OR a.modalidad<>'PRESENCIAL'
    OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_cargo WHERE id=a.id_cargo AND codigo='ATENCION_CLIENTE') THEN
    RETURN jsonb_build_object('detalles','[]'::jsonb,'bloqueos','[]'::jsonb);
  END IF;
  SELECT rx.* INTO r FROM public.f_private_compensacion_reglas_fecha(a.id_plan,pe.fecha_fin) rx
  JOIN public.tb_compensacion_concepto co ON co.id=rx.id_concepto AND co.codigo='BONO_META_AREA'
  JOIN public.tb_estado ec ON ec.id=co.id_estado AND upper(ec.nombre)='ACTIVO'
  JOIN public.tb_estado e ON e.id=rx.id_estado AND upper(e.nombre)='ACTIVO'
  WHERE (rx.id_cargo IS NULL OR rx.id_cargo=a.id_cargo) AND (rx.id_sucursal IS NULL OR rx.id_sucursal=a.id_sucursal)
  ORDER BY ((rx.id_cargo IS NOT NULL)::int+(rx.id_sucursal IS NOT NULL)::int) DESC,rx.prioridad DESC,rx.id DESC LIMIT 1;
  IF r.id IS NULL THEN RETURN jsonb_build_object('detalles','[]'::jsonb,'bloqueos','[]'::jsonb); END IF;
  IF r.tipo_calculo<>'FIJO' OR r.monto IS NULL OR r.monto<0 THEN RAISE EXCEPTION 'La bolsa de meta requiere un importe fijo no negativo'; END IF;
  IF r.tope_importe IS NOT NULL THEN r.monto:=LEAST(r.monto,r.tope_importe); END IF;
  v_umbral:=COALESCE((r.configuracion->>'umbral_porcentaje')::numeric,80);
  IF v_umbral<=0 OR v_umbral>100 THEN RAISE EXCEPTION 'El umbral de meta debe estar entre 0 y 100'; END IF;
  m:=public.f_private_compensacion_meta_evaluar(a.id_plan,a.id_sucursal,pe.periodo);
  IF (m->>'valor_meta')::numeric IS NULL OR (m->>'valor_meta')::numeric<=0 THEN
    RETURN jsonb_build_object('detalles','[]'::jsonb,'bloqueos',jsonb_build_array(jsonb_build_object(
      'codigo','META_SEDE_PENDIENTE','mensaje','Falta una meta SafetyPay positiva para la sede','id_sucursal',a.id_sucursal)),'meta',m);
  END IF;
  IF (m->>'porcentaje')::numeric<v_umbral OR r.monto=0 THEN
    RETURN jsonb_build_object('detalles','[]'::jsonb,'bloqueos','[]'::jsonb,'meta',m);
  END IF;
  WITH finales AS (
    SELECT DISTINCT ON(ax.id_colaborador) ax.*,c.fecha_ingreso,c.fecha_cese
    FROM public.tb_compensacion_asignacion ax
    JOIN public.tb_compensacion_colaborador c ON c.id=ax.id_colaborador
    JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(ec.nombre)='ACTIVO'
    JOIN public.tb_estado ea ON ea.id=ax.id_estado AND upper(ea.nombre)='ACTIVO'
    WHERE ax.fecha_inicio<=pe.fecha_fin AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=pe.fecha_fin)
      AND c.fecha_ingreso<=pe.fecha_fin AND (c.fecha_cese IS NULL OR c.fecha_cese>=pe.fecha_fin)
    ORDER BY ax.id_colaborador,ax.fecha_inicio DESC,ax.id DESC
  ), candidatos AS (
    SELECT f.* FROM finales f JOIN public.tb_compensacion_cargo ca ON ca.id=f.id_cargo
    WHERE f.id_plan=a.id_plan AND f.id_sucursal=a.id_sucursal AND f.modalidad='PRESENCIAL' AND ca.codigo='ATENCION_CLIENTE'
      AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev
        LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
        WHERE ev.id_colaborador_responsable=f.id_colaborador AND ev.periodo_imputacion=pe.periodo
          AND ev.estado_evento IN('APROBADO','LIQUIDADO')
          AND COALESCE(ev.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo)='ATC_FRAUDE_DIGITAL')
  ), dias AS (
    SELECT f.id_colaborador,count(*) FILTER(WHERE aj.estado_dia IN('COMPLETO','JUSTIFICADO','VACACIONES','LICENCIA'))::int AS pagables,
      bool_or(aj.id IS NULL OR aj.estado_dia IN('PENDIENTE','FALTA_ENTRADA','FALTA_SALIDA')) AS pendiente
    FROM candidatos f
    CROSS JOIN LATERAL generate_series(GREATEST(pe.fecha_inicio,f.fecha_ingreso)::timestamp,pe.fecha_fin::timestamp,interval '1 day') d
    JOIN LATERAL (
      SELECT ax.* FROM public.tb_compensacion_asignacion ax
      JOIN public.tb_estado e ON e.id=ax.id_estado AND upper(e.nombre)='ACTIVO'
      WHERE ax.id_colaborador=f.id_colaborador AND ax.fecha_inicio<=d::date AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=d::date)
      ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1
    ) ax ON ax.id_plan=a.id_plan AND ax.id_sucursal=a.id_sucursal
    CROSS JOIN LATERAL public.f_private_compensacion_horario_asignacion(ax.id,d::date) j
    LEFT JOIN public.tb_asistencia_jornada aj ON aj.id_colaborador=f.id_colaborador AND aj.fecha=d::date AND aj.id_asignacion=ax.id
    WHERE extract(isodow FROM d)::smallint=ANY(j.dias_semana)
      AND NOT(d::date=ANY(public.f_private_compensacion_calendario_asignacion(ax.id,d::date)))
    GROUP BY f.id_colaborador
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object('id_colaborador',id_colaborador,'dias_pagables',pagables,'pendiente',pendiente) ORDER BY id_colaborador),'[]'::jsonb),COALESCE(bool_or(pendiente),false)
  INTO v_poblacion,v_pendiente FROM dias;
  IF v_pendiente THEN RETURN jsonb_build_object('detalles','[]'::jsonb,'meta',m,'poblacion',v_poblacion,
    'bloqueos',jsonb_build_array(jsonb_build_object('codigo','META_POBLACION_PENDIENTE','mensaje','Completa la asistencia de la sede antes de repartir el bono'))); END IF;
  SELECT COALESCE(jsonb_agg(x ORDER BY (x->>'id_colaborador')::bigint),'[]'::jsonb) INTO v_poblacion
  FROM jsonb_array_elements(v_poblacion) x WHERE (x->>'dias_pagables')::int>=15;
  v_n:=jsonb_array_length(v_poblacion);
  SELECT pos::int,(x->>'dias_pagables')::int INTO v_rango,v_dias FROM jsonb_array_elements(v_poblacion) WITH ORDINALITY q(x,pos)
  WHERE (x->>'id_colaborador')::bigint=p_id_colaborador;
  IF v_rango IS NULL THEN RETURN jsonb_build_object('detalles','[]'::jsonb,'bloqueos','[]'::jsonb,'meta',m,'poblacion',v_poblacion); END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
    WHERE ev.id_colaborador_beneficiario=p_id_colaborador AND ev.periodo_imputacion=pe.periodo
      AND ev.estado_evento IN('APROBADO','LIQUIDADO') AND te.id_concepto=r.id_concepto) THEN
    RETURN jsonb_build_object('detalles','[]'::jsonb,'meta',m,'bloqueos',jsonb_build_array(jsonb_build_object(
      'codigo','META_BONO_MANUAL_DUPLICADO','mensaje','Revisa el bono de meta manual antes del reparto automatico')));
  END IF;
  -- Centavos sobrantes por orden de id: suma exacta de la bolsa, sin inflarla.
  v_importe:=public.f_private_compensacion_meta_repartir_bolsa(r.monto,v_n,v_rango);
  RETURN jsonb_build_object('bloqueos','[]'::jsonb,'meta',m,'poblacion',v_poblacion,'detalles',jsonb_build_array(jsonb_build_object(
    'id_asignacion',NULL,'id_plan_version',r.id_plan_version,'fecha_inicio_tramo',NULL,'fecha_fin_tramo',NULL,
    'id_concepto',r.id_concepto,'id_regla',r.id,'tipo_origen','ASIGNACION',
    'clave_origen','META_AREA:'||a.id_plan||':'||a.id_sucursal||':'||pe.periodo||':'||p_id_colaborador,
    'id_evento',NULL,'id_jornada',NULL,'id_operacion',NULL,'id_excepcion',NULL,
    'concepto_codigo','BONO_META_AREA','concepto_nombre','Bono compartido de sede','categoria','BONO','naturaleza','INGRESO',
    'regla_snapshot',to_jsonb(r),'formula_snapshot','bolsa / asesores elegibles; resto de centavos por id',
    'base_calculo',(m->>'acumulado')::numeric,'cantidad',1,'tarifa',v_importe,'importe',v_importe,
    'datos_origen',jsonb_build_object('meta',m,'poblacion',v_poblacion,'bolsa',r.monto,'umbral',v_umbral,'dias_pagables',v_dias))));
END;
$function$
