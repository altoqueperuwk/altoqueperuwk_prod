CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_detalles(p_periodo bigint, p_colaborador bigint)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT jsonb_build_object('id_asignacion',j->'id_asignacion','id_plan_version',j->'id_plan_version',
   'fecha_inicio_tramo',pe.fecha_inicio,'fecha_fin_tramo',pe.fecha_fin,
   'id_concepto',co.id,'id_regla',j->'id_regla','tipo_origen','OPERACION',
   'clave_origen','CAPTACION:'||(j->>'id')||':'||p_colaborador,
   'id_evento',NULL,'id_jornada',NULL,'id_operacion',j->'id_operacion','id_excepcion',NULL,
   'concepto_codigo',co.codigo,'concepto_nombre',co.nombre,'categoria',co.categoria,'naturaleza',co.naturaleza,
   'regla_snapshot',j->'regla_snapshot','formula_snapshot','primera operación final pagada en 168 horas desde el registro TikTok',
   'base_calculo',j->'monto','cantidad',1,'tarifa',j->'ganancia','importe',j->'ganancia',
   'datos_origen',j||jsonb_build_object('fuente_operacion','TIKTOK_CLIENTE_NUEVO_7_DIAS'))
 FROM public.tb_compensacion_periodo pe CROSS JOIN LATERAL public.f_private_compensacion_tiktok_clientes(p_colaborador) j
 JOIN public.tb_compensacion_concepto co ON co.id=(j->>'id_concepto')::bigint
 WHERE pe.id=p_periodo AND j->>'estado'='BONO_HABILITADO' AND (j->>'ganancia')::numeric IS NOT NULL
   AND ((j->>'fecha_efectiva')::timestamptz AT TIME ZONE pe.zona_horaria)::date BETWEEN pe.fecha_inicio AND pe.fecha_fin;
$function$
