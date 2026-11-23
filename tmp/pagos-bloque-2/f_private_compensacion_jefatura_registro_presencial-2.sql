CREATE OR REPLACE FUNCTION public.f_private_compensacion_jefatura_registro_presencial(p_id_periodo bigint, p_colaborador bigint)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT jsonb_build_object('id_concepto',co.id,'concepto_codigo',co.codigo,'concepto_nombre',co.nombre,
   'categoria',co.categoria,'naturaleza',co.naturaleza,'tipo_origen','EVENTO','clave_origen','REGISTRO_PRESENCIAL_AUTO:'||ev.id,
   'id_evento',ev.id,'id_regla',r.id,'id_plan_version',r.id_plan_version,'id_asignacion',a.id,
   'base_calculo',1,'cantidad',1,'tarifa',r.monto,'importe',least(r.monto,coalesce(r.tope_importe,r.monto)),
   'regla_snapshot',to_jsonb(r),'formula_snapshot','Una atencion presencial calificada aprobada; tarifa efectiva del cargo',
   'datos_origen',jsonb_build_object('tipo_evento','REGISTRO_PRESENCIAL','calificacion_origen',ev.id))
 FROM public.tb_compensacion_periodo pe JOIN public.tb_compensacion_evento ev ON ev.periodo_imputacion=pe.periodo AND ev.estado_evento='APROBADO'
 JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento AND t.codigo='CALIFICACION_PRESENCIAL'
 CROSS JOIN LATERAL (
   SELECT a.* FROM public.tb_compensacion_asignacion a
   JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
   WHERE a.id_colaborador=p_colaborador AND a.fecha_inicio<=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date
     AND (a.fecha_fin IS NULL OR a.fecha_fin>=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date)
   ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
 ) a
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
 JOIN public.tb_compensacion_concepto co ON co.codigo='BONO_REGISTRO_PRESENCIAL'
 CROSS JOIN LATERAL(
   SELECT r.* FROM public.f_private_compensacion_reglas_colaborador_fecha(a.id_plan,
     (ev.fecha_evento AT TIME ZONE 'America/Lima')::date,p_colaborador) r
   JOIN public.tb_estado e ON e.id=r.id_estado AND upper(btrim(e.nombre))='ACTIVO'
   WHERE r.id_concepto=co.id
     AND (r.id_cargo IS NULL OR r.id_cargo=a.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=a.id_sucursal)
     AND r.tipo_calculo IN('FIJO','POR_UNIDAD') AND r.monto>0
   ORDER BY ((r.id_cargo IS NOT NULL)::int+(r.id_sucursal IS NOT NULL)::int) DESC,r.prioridad DESC,r.id DESC LIMIT 1
 ) r
 WHERE pe.id=p_id_periodo AND ev.id_colaborador_beneficiario=p_colaborador
   AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento previo JOIN public.tb_compensacion_evento_tipo pt ON pt.id=previo.id_tipo_evento AND pt.codigo='REGISTRO_PRESENCIAL'
     WHERE previo.id_colaborador_beneficiario=p_colaborador AND previo.estado_evento IN('APROBADO','LIQUIDADO')
       AND previo.datos->>'cliente_documento'=ev.datos->>'cliente_documento'
       AND (previo.fecha_evento AT TIME ZONE 'America/Lima')::date=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date);
$function$
