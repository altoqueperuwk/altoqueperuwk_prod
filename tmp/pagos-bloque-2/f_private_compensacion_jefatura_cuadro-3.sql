CREATE OR REPLACE FUNCTION public.f_private_compensacion_jefatura_cuadro(p_id_periodo bigint, p_colaborador bigint, p_base_comisiones numeric)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  mes date;
  ev public.tb_compensacion_evento%ROWTYPE;
  pt public.tb_compensacion_penalidad_tipo%ROWTYPE;
  co public.tb_compensacion_concepto%ROWTYPE;
  cfg jsonb;
  errores bigint;
  ultimo_evento bigint;
  porcentaje numeric;
  coincidencias integer;
  base numeric:=greatest(coalesce(p_base_comisiones,0),0);
  bruto numeric;
  manual numeric;
  ajustes jsonb;
  clave text;
BEGIN
  SELECT periodo INTO mes FROM public.tb_compensacion_periodo WHERE id=p_id_periodo;
  IF mes IS NULL OR p_colaborador IS NULL THEN RETURN; END IF;
  -- APROBADO/LIQUIDADO expresa el hecho confirmado por un humano; requiere
  -- ademas evidencia de revision administrativa, nunca inferencia desde ATC.
  SELECT count(*), (array_agg(e.id ORDER BY e.fecha_evento DESC,e.id DESC))[1]
    INTO errores,ultimo_evento
  FROM public.tb_compensacion_evento e
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
  LEFT JOIN public.tb_compensacion_penalidad_tipo p ON p.id=e.id_penalidad_tipo
  WHERE e.id_colaborador_responsable=p_colaborador AND e.periodo_imputacion=mes
    AND e.fecha_evento>=mes::timestamp AT TIME ZONE 'America/Lima'
    AND e.fecha_evento<(mes+interval '1 month')::timestamp AT TIME ZONE 'America/Lima'
    AND e.estado_evento IN ('APROBADO','LIQUIDADO')
    AND t.categoria IN ('PENALIDAD','AUDITORIA_PAGO')
    AND coalesce(e.criterios_validacion_snapshot->>'codigo_penalidad',
      e.datos#>>'{penalidad_tipo_snapshot,codigo}',p.codigo)='JEFE_ERROR_CUADRO'
    AND (e.criterios_validacion_snapshot->>'revision_admin_confirmada'='true' OR EXISTS (
      SELECT 1 FROM public.tb_compensacion_evento_revision r
      JOIN public.tb_usuario u ON u.id=r.id_usuario_revisor
      WHERE r.id_evento=e.id AND r.decision='APROBADO' AND r.etapa='DECISION_SEDE'
        AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))
    ));
  IF errores=0 THEN RETURN; END IF;
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=ultimo_evento;
  pt:=public.f_private_compensacion_incidencia_penalidad_registrada(ev.id);
  cfg:=coalesce(ev.criterios_validacion_snapshot->'configuracion_penalidad',pt.configuracion);
  IF cfg->>'base_calculo' IS DISTINCT FROM 'COMISIONES_MES'
     OR jsonb_typeof(cfg->'tramos') IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'JEFE_ERROR_CUADRO requiere tramos y base COMISIONES_MES configurados';
  END IF;
  -- No se fijan porcentajes: 30/60/90 son valores de SQL17. Ante un hueco,
  -- solapamiento o porcentaje invalido se bloquea el calculo, sin inventar tarifa.
  SELECT count(*),max((tr->>'porcentaje')::numeric) INTO coincidencias,porcentaje
  FROM jsonb_array_elements(cfg->'tramos') tr
  WHERE errores>=(tr->>'errores_desde')::bigint
    AND (tr->>'errores_hasta' IS NULL OR errores<=(tr->>'errores_hasta')::bigint);
  IF coincidencias<>1 OR porcentaje IS NULL OR porcentaje<0 OR porcentaje>100 THEN
    RAISE EXCEPTION 'Tramos de JEFE_ERROR_CUADRO ambiguos o incompletos para % errores',errores;
  END IF;
  SELECT * INTO co FROM public.tb_compensacion_concepto
    WHERE id=coalesce((ev.criterios_validacion_snapshot->>'id_concepto_descuento')::bigint,
      pt.id_concepto_descuento);
  IF co.id IS NULL OR co.naturaleza<>'DESCUENTO' THEN
    RAISE EXCEPTION 'Falta concepto de descuento de JEFE_ERROR_CUADRO';
  END IF;
  clave:='JEFE_CUADRO:'||mes::text||':'||p_colaborador::text;
  bruto:=round(base*porcentaje/100,2);
  -- Un concepto generico NO identifica cuadro. Solo ID exacto, codigo+version,
  -- detalle de origen identificado, o motivo canonico completo. No LIKE/ILIKE.
  SELECT coalesce(sum(a.monto),0),coalesce(jsonb_agg(a.id ORDER BY a.id),'[]'::jsonb)
    INTO manual,ajustes
  FROM public.tb_compensacion_ajuste a
  LEFT JOIN public.tb_compensacion_liquidacion_detalle d ON d.id=a.id_detalle_origen
  WHERE a.id_periodo_destino=p_id_periodo AND a.id_colaborador=p_colaborador
    AND a.id_concepto=co.id AND a.naturaleza='DESCUENTO'
    -- SQL30 solo incorpora APROBADO. APLICADO pertenece a un ciclo oficial
    -- anterior y no se resta de una preliquidacion que no contiene esa linea.
    AND a.estado_ajuste='APROBADO'
    AND (
      a.evidencia @> jsonb_build_array(jsonb_build_object('id_penalidad_tipo',pt.id))
      OR a.evidencia @> jsonb_build_array(jsonb_build_object(
        'codigo_penalidad','JEFE_ERROR_CUADRO','id_plan_version',pt.id_plan_version))
      OR (d.id_concepto=co.id AND (
        d.datos_origen_snapshot->>'id_penalidad_tipo'=pt.id::text
        OR (d.regla_snapshot->>'codigo_penalidad'='JEFE_ERROR_CUADRO'
          AND d.regla_snapshot->>'id_plan_version'=pt.id_plan_version::text)))
      OR btrim(a.motivo) IN ('JEFE_ERROR_CUADRO','JEFE_ERROR_CUADRO:'||pt.id::text,clave)
    );
  IF bruto<=manual THEN RETURN; END IF;
  RETURN NEXT jsonb_build_object(
    'id_asignacion',NULL,'id_plan_version',pt.id_plan_version,
    'fecha_inicio_tramo',mes,'fecha_fin_tramo',(mes+interval '1 month - 1 day')::date,
    'id_concepto',co.id,'id_regla',NULL,'tipo_origen','EVENTO','clave_origen',clave,
    'id_evento',ev.id,'id_jornada',NULL,'id_operacion',NULL,'id_excepcion',NULL,
    'concepto_codigo',co.codigo,'concepto_nombre',co.nombre,'categoria',co.categoria,
    'naturaleza','DESCUENTO','base_calculo',base,'cantidad',errores,'tarifa',porcentaje,
    'importe',bruto-manual,
    'regla_snapshot',jsonb_build_object('codigo_penalidad','JEFE_ERROR_CUADRO',
      'id_penalidad_tipo',pt.id,'id_plan_version',pt.id_plan_version,
      'configuracion_penalidad',cfg,'revision_admin_confirmada',true),
    'formula_snapshot','Comisiones del mes * porcentaje del tramo / 100 - ajustes explicitos de cuadro',
    'datos_origen',jsonb_build_object('id_penalidad_tipo',pt.id,'codigo_penalidad','JEFE_ERROR_CUADRO',
      'id_evento_representativo',ev.id,'errores_confirmados',errores,'base_comisiones',base,
      'porcentaje',porcentaje,'importe_bruto',bruto,'ajustes_manuales',ajustes,
      'importe_manual_identificado',manual,'exceso_manual',greatest(manual-bruto,0),
      'criterio_configuracion','ULTIMO_HECHO_CONFIRMADO'));
END;
$function$
