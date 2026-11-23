-- SQL121. Bono Liderazgo del Jefe sobre el mes actual (decisiones 8 y 9, plan 01 Paquete C).
-- Antes: SQL29 pagaba S/ 30 por subordinado que hubiera ganado el bono de puntualidad en el sueldo CONFIRMADO del mes anterior
-- y bloqueaba todo el calculo si faltaba la liquidacion de uno solo.
-- Ahora el bono se evalua en el MISMO mes del periodo, con el criterio del seguimiento diario
-- (f_private_compensacion_liderazgo_seguimiento): cada ATC del equipo es ELEGIBLE mientras conserve su bono de puntualidad y
-- disciplina (sin tardanza mayor a la tolerancia de su cargo ni incidencia de uniforme o indisciplina aprobada),
-- NO_ELEGIBLE si lo pierde (sale del calculo y los demas siguen sumando) o PENDIENTE si aun no hay datos para decidir.
-- Mes en curso: la linea se emite de forma provisional con los elegibles a la fecha y crece o decrece dia a dia.
-- Mes cerrado: el monto es el de los elegibles al cierre. Los integrantes PENDIENTES (sin datos para decidir o con una incidencia
-- por resolver) NO bloquean ni suman: se informan en 'pendientes' y en los datos de origen. Decision del usuario del 13/11/2026.
-- No es retroactivo: las liquidaciones ya calculadas conservan sus lineas hasta que se recalculen.
-- Sin ALTER TABLE. Reemplaza solo f_private_compensacion_liderazgo_mes; mantiene sus claves de salida y agrega
-- pendientes, perdidos, provisional y fecha_corte. El estado EN_CURSO identifica un mes todavia abierto.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_liderazgo_mes(p_mes date,p_id_jefe bigint)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  mes date:=date_trunc('month',p_mes)::date;
  fin date:=(date_trunc('month',p_mes)+interval '1 month - 1 day')::date;
  cerrado boolean:=(date_trunc('month',p_mes)+interval '1 month - 1 day')::date<(now() AT TIME ZONE 'America/Lima')::date;
  a public.tb_compensacion_asignacion%ROWTYPE;
  r record; seg jsonb;
  total numeric:=0;
  elegibles integer:=0; perdidos integer:=0; pendientes integer:=0; n integer:=0;
  miembros jsonb:='[]'; bloques jsonb:='[]'; lineas jsonb:='[]';
BEGIN
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  SELECT ax.* INTO a FROM public.tb_compensacion_asignacion ax
  JOIN public.tb_compensacion_cargo ca ON ca.id=ax.id_cargo AND ca.codigo='JEFE_TIENDA'
  JOIN public.tb_estado e ON e.id=ax.id_estado AND upper(e.nombre)='ACTIVO'
  WHERE ax.id_colaborador=p_id_jefe AND ax.fecha_inicio<=fin AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=mes)
  ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1;
  IF a.id IS NULL THEN RETURN jsonb_build_object('estado','NO_APLICA','mes',mes,'mes_fuente',mes,'detalles',lineas,'bloqueos',bloques,'miembros',miembros); END IF;
  SELECT rx.*,co.nombre concepto_nombre INTO r FROM public.f_private_compensacion_reglas_fecha(a.id_plan,least(fin,coalesce(a.fecha_fin,fin))) rx
  JOIN public.tb_compensacion_concepto co ON co.id=rx.id_concepto AND co.codigo='BONO_LIDERAZGO'
  JOIN public.tb_estado e ON e.id=rx.id_estado AND upper(e.nombre)='ACTIVO'
  WHERE (rx.id_cargo IS NULL OR rx.id_cargo=a.id_cargo) AND (rx.id_sucursal IS NULL OR rx.id_sucursal=a.id_sucursal)
  ORDER BY ((rx.id_cargo IS NOT NULL)::int+(rx.id_sucursal IS NOT NULL)::int) DESC,rx.prioridad DESC,rx.id DESC LIMIT 1;
  IF r.id IS NULL OR r.tipo_calculo<>'POR_UNIDAD' OR r.monto IS NULL OR r.monto<0 THEN
    bloques:=bloques||jsonb_build_array(jsonb_build_object('codigo','LIDERAZGO_SIN_TARIFA','mensaje','Configura la tarifa por subordinado del bono de liderazgo'));
  END IF;
  -- Misma evaluacion que ve el Jefe en su seguimiento diario: una sola fuente para lo que ve y lo que se liquida.
  seg:=public.f_private_compensacion_liderazgo_seguimiento(mes,p_id_jefe);
  IF seg->>'estado' IS DISTINCT FROM 'SIN_JEFE' THEN
    n:=coalesce((seg->>'total_equipo')::integer,0);
    elegibles:=coalesce((seg->>'elegibles')::integer,0);
    perdidos:=coalesce((seg->>'perdidos')::integer,0);
    pendientes:=coalesce((seg->>'pendientes')::integer,0);
    miembros:=coalesce(seg->'miembros','[]'::jsonb);
  END IF;
  IF n=0 THEN bloques:=bloques||jsonb_build_array(jsonb_build_object('codigo','LIDERAZGO_SIN_EQUIPO','mensaje','No hay ATC asignados a la sede del jefe en el mes evaluado')); END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
    WHERE t.codigo='LIDERAZGO_SUBORDINADO' AND ev.id_colaborador_beneficiario=p_id_jefe AND ev.periodo_imputacion=mes
      AND ev.estado_evento IN('BORRADOR','PENDIENTE','APROBADO','LIQUIDADO')) THEN
    bloques:=bloques||jsonb_build_array(jsonb_build_object('codigo','LIDERAZGO_MANUAL_PREVIO','mensaje','Revisa los registros manuales previos antes del calculo automatico para evitar duplicados'));
  END IF;
  IF jsonb_array_length(bloques)=0 THEN
    total:=round(elegibles*r.monto,2);
    IF r.tope_importe IS NOT NULL THEN total:=least(total,r.tope_importe); END IF;
    IF total>0 THEN lineas:=jsonb_build_array(jsonb_build_object(
      'id_asignacion',a.id,'id_plan_version',r.id_plan_version,'fecha_inicio_tramo',greatest(mes,a.fecha_inicio),'fecha_fin_tramo',least(fin,coalesce(a.fecha_fin,fin)),
      'id_concepto',r.id_concepto,'id_regla',r.id,'tipo_origen','ASIGNACION','clave_origen','LIDERAZGO:'||mes||':'||p_id_jefe,
      'concepto_codigo','BONO_LIDERAZGO','concepto_nombre',r.concepto_nombre,'categoria','BONO','naturaleza','INGRESO',
      'regla_snapshot',to_jsonb(r),'formula_snapshot','Subordinados que conservan el bono de puntualidad del mes evaluado x tarifa vigente',
      'base_calculo',elegibles,'cantidad',elegibles,'tarifa',r.monto,'importe',total,
      'datos_origen',jsonb_build_object('criterio','MES_ACTUAL_V1','mes_fuente',mes,'provisional',NOT cerrado,'fecha_corte',seg->'fecha_corte',
        'elegibles',elegibles,'perdidos',perdidos,'pendientes',pendientes,'miembros',miembros))); END IF;
  END IF;
  RETURN jsonb_build_object('estado',CASE WHEN n=0 THEN 'SIN_EQUIPO' WHEN jsonb_array_length(bloques)>0 THEN 'PENDIENTE' WHEN NOT cerrado THEN 'EN_CURSO' ELSE 'CALCULADO' END,
    'mes',mes,'mes_fuente',mes,'id_jefe',p_id_jefe,'tarifa',r.monto,'total_equipo',n,'elegibles',elegibles,'perdidos',perdidos,'pendientes',pendientes,
    'provisional',NOT cerrado,'fecha_corte',seg->'fecha_corte',
    'importe',CASE WHEN jsonb_array_length(bloques)=0 THEN total ELSE NULL END,'miembros',miembros,'detalles',lineas,'bloqueos',bloques);
END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liderazgo_mes(date,bigint) FROM PUBLIC, anon, authenticated;

-- DROP informativo; no ejecutar el resultado al instalar.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_liderazgo_mes')
ORDER BY n.nspname,p.proname;
