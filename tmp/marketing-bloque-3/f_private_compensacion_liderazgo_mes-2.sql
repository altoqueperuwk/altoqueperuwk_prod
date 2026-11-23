CREATE OR REPLACE FUNCTION public.f_private_compensacion_liderazgo_mes(p_mes date, p_id_jefe bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  mes date:=date_trunc('month',p_mes)::date;
  fuente date:=(date_trunc('month',p_mes)-interval '1 month')::date;
  fin date:=(date_trunc('month',p_mes)+interval '1 month - 1 day')::date;
  a public.tb_compensacion_asignacion%ROWTYPE;
  r record; persona record; liq record; bono numeric; total numeric:=0;
  elegibles integer:=0; pendientes integer:=0; n integer:=0;
  miembros jsonb:='[]'; bloques jsonb:='[]'; lineas jsonb:='[]'; motivo text; estado text;
BEGIN
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  SELECT ax.* INTO a FROM public.tb_compensacion_asignacion ax
  JOIN public.tb_compensacion_cargo ca ON ca.id=ax.id_cargo AND ca.codigo='JEFE_TIENDA'
  JOIN public.tb_estado e ON e.id=ax.id_estado AND upper(e.nombre)='ACTIVO'
  WHERE ax.id_colaborador=p_id_jefe AND ax.fecha_inicio<=fin AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=mes)
  ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1;
  IF a.id IS NULL THEN RETURN jsonb_build_object('estado','NO_APLICA','mes',mes,'mes_fuente',fuente,'detalles',lineas,'bloqueos',bloques,'miembros',miembros); END IF;
  SELECT rx.*,co.nombre concepto_nombre INTO r FROM public.f_private_compensacion_reglas_fecha(a.id_plan,least(fin,coalesce(a.fecha_fin,fin))) rx
  JOIN public.tb_compensacion_concepto co ON co.id=rx.id_concepto AND co.codigo='BONO_LIDERAZGO'
  JOIN public.tb_estado e ON e.id=rx.id_estado AND upper(e.nombre)='ACTIVO'
  WHERE (rx.id_cargo IS NULL OR rx.id_cargo=a.id_cargo) AND (rx.id_sucursal IS NULL OR rx.id_sucursal=a.id_sucursal)
  ORDER BY ((rx.id_cargo IS NOT NULL)::int+(rx.id_sucursal IS NOT NULL)::int) DESC,rx.prioridad DESC,rx.id DESC LIMIT 1;
  IF r.id IS NULL OR r.tipo_calculo<>'POR_UNIDAD' OR r.monto IS NULL OR r.monto<0 THEN
    bloques:=bloques||jsonb_build_array(jsonb_build_object('codigo','LIDERAZGO_SIN_TARIFA','mensaje','Configura la tarifa por subordinado del bono de liderazgo'));
  END IF;
  FOR persona IN SELECT * FROM public.f_private_compensacion_liderazgo_equipo(fuente,p_id_jefe)
    ORDER BY nombre_completo,id
  LOOP
    n:=n+1; bono:=0;
    SELECT l.id,l.estado_liquidacion INTO liq FROM public.tb_compensacion_liquidacion l
      JOIN public.tb_compensacion_periodo p ON p.id=l.id_periodo AND p.periodo=fuente
      WHERE l.id_colaborador=persona.id AND l.estado_liquidacion IN ('APROBADA','PAGO_PARCIAL','PAGADA')
      ORDER BY l.numero_calculo DESC,l.id DESC LIMIT 1;
    IF liq.id IS NULL THEN
      estado:='PENDIENTE'; motivo:='Falta confirmar el sueldo del mes anterior'; pendientes:=pendientes+1;
    ELSE
      SELECT coalesce(sum(d.importe),0) INTO bono FROM public.tb_compensacion_liquidacion_detalle d
      WHERE d.id_liquidacion=liq.id AND d.concepto_codigo_snapshot='BONO_PUNTUALIDAD' AND d.naturaleza_snapshot='INGRESO';
      estado:=CASE WHEN bono>0 THEN 'ELEGIBLE' ELSE 'NO_ELEGIBLE' END;
      motivo:=CASE WHEN bono>0 THEN 'Puntualidad y disciplina confirmadas en el sueldo anterior' ELSE 'No obtuvo el bono de puntualidad y disciplina del mes anterior' END;
      IF bono>0 THEN elegibles:=elegibles+1; END IF;
    END IF;
    miembros:=miembros||jsonb_build_array(jsonb_build_object('id',persona.id,'nombre',persona.nombre_completo,'documento',persona.numero_documento,
      'id_asignacion_equipo',persona.id_asignacion,'fecha_desde',persona.fecha_desde,'fecha_hasta',persona.fecha_hasta,'id_liquidacion_fuente',liq.id,'bono_puntualidad',bono,'estado',estado,'motivo',motivo));
  END LOOP;
  IF n=0 THEN bloques:=bloques||jsonb_build_array(jsonb_build_object('codigo','LIDERAZGO_SIN_EQUIPO','mensaje','No hay ATC asignados a la sede del jefe al cierre del mes evaluado')); END IF;
  IF pendientes>0 THEN bloques:=bloques||jsonb_build_array(jsonb_build_object('codigo','LIDERAZGO_FUENTE_PENDIENTE','mensaje','Falta confirmar el sueldo anterior de integrantes del equipo')); END IF;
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
      'regla_snapshot',to_jsonb(r),'formula_snapshot','Subordinados con bono confirmado del mes anterior x tarifa vigente',
      'base_calculo',elegibles,'cantidad',elegibles,'tarifa',r.monto,'importe',total,
      'datos_origen',jsonb_build_object('mes_fuente',fuente,'miembros',miembros))); END IF;
  END IF;
  RETURN jsonb_build_object('estado',CASE WHEN n=0 THEN 'SIN_EQUIPO' WHEN jsonb_array_length(bloques)>0 THEN 'PENDIENTE' ELSE 'CALCULADO' END,
    'mes',mes,'mes_fuente',fuente,'id_jefe',p_id_jefe,'tarifa',r.monto,'total_equipo',n,'elegibles',elegibles,
    'importe',CASE WHEN jsonb_array_length(bloques)=0 THEN total ELSE NULL END,'miembros',miembros,'detalles',lineas,'bloqueos',bloques);
END;
$function$
