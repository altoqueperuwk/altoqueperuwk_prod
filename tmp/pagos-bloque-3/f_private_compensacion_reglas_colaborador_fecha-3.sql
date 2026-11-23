CREATE OR REPLACE FUNCTION public.f_private_compensacion_reglas_colaborador_fecha(p_id_plan bigint, p_fecha date, p_id_colaborador bigint)
 RETURNS SETOF tb_compensacion_regla
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v public.tb_compensacion_colaborador_importe%ROWTYPE; r public.tb_compensacion_regla%ROWTYPE; codigo text; monto numeric;
BEGIN
  SELECT * INTO v FROM public.tb_compensacion_colaborador_importe
  WHERE id_colaborador=p_id_colaborador AND fecha_desde<=p_fecha ORDER BY fecha_desde DESC LIMIT 1;
  FOR r IN SELECT * FROM public.f_private_compensacion_reglas_fecha(p_id_plan,p_fecha) LOOP
    SELECT co.codigo INTO codigo FROM public.tb_compensacion_concepto co WHERE co.id=r.id_concepto;
    monto:=CASE codigo WHEN 'SUELDO_BASE' THEN v.sueldo_mensual
      WHEN 'PENALIDAD_TARDANZA' THEN v.penalidad_minuto WHEN 'BONO_PUNTUALIDAD' THEN v.bono_puntualidad END;
    IF monto IS NOT NULL THEN
      r.monto:=monto;
      r.tipo_calculo:=CASE WHEN codigo='PENALIDAD_TARDANZA' THEN 'POR_MINUTO' ELSE 'FIJO' END;
      r.configuracion:=COALESCE(r.configuracion,'{}')||jsonb_build_object('id_importe_individual',v.id,'fecha_importe_individual',v.fecha_desde,'origen_importe','COLABORADOR');
    END IF;
    RETURN NEXT r;
  END LOOP;
END;
$function$
