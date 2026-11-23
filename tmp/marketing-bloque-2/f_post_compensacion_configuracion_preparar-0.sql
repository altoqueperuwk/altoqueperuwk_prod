CREATE OR REPLACE FUNCTION public.f_post_compensacion_configuracion_preparar()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_contexto jsonb; v_plan bigint; v_origen bigint; v_destino bigint; v_actor bigint;
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('CONFIGURACION','CONFIGURAR');
  v_actor:=(v_contexto->>'id_usuario')::bigint;
  SELECT p.id INTO v_plan FROM public.tb_compensacion_plan p
  JOIN public.tb_estado e ON e.id=p.id_estado AND upper(e.nombre)='ACTIVO'
  WHERE p.codigo='PLAN_COMPENSACIONES_GENERAL' FOR UPDATE OF p;
  IF v_plan IS NULL THEN RAISE EXCEPTION 'No hay configuracion general disponible'; END IF;
  SELECT id INTO v_destino FROM public.tb_compensacion_plan_version
  WHERE id_plan=v_plan AND estado_version='BORRADOR' ORDER BY numero_version DESC,id DESC LIMIT 1;
  IF v_destino IS NOT NULL THEN RETURN jsonb_build_object('id_configuracion',v_destino,'creada',false); END IF;
  SELECT ce.id_plan_version_origen INTO v_origen FROM public.tb_compensacion_configuracion_efectiva ce
  WHERE ce.id_plan=v_plan ORDER BY ce.fecha_desde DESC,ce.id DESC LIMIT 1;
  IF v_origen IS NULL THEN
    SELECT id INTO v_origen FROM public.tb_compensacion_plan_version
    WHERE id_plan=v_plan AND estado_version='PUBLICADA'
      AND fecha_inicio<=(statement_timestamp() AT TIME ZONE 'America/Lima')::date
      AND (fecha_fin IS NULL OR fecha_fin>=(statement_timestamp() AT TIME ZONE 'America/Lima')::date)
    ORDER BY numero_version DESC,id DESC LIMIT 1;
  END IF;
  IF v_origen IS NULL THEN RAISE EXCEPTION 'Falta una configuracion inicial para copiar'; END IF;
  INSERT INTO public.tb_compensacion_plan_version(id_plan,numero_version,nombre,fecha_inicio,estado_version,observacion,id_usuario)
  SELECT v_plan,COALESCE(max(numero_version),0)+1,'Parametros de la empresa',
    (statement_timestamp() AT TIME ZONE 'America/Lima')::date,'BORRADOR','Catalogo interno de configuracion simple',v_actor
  FROM public.tb_compensacion_plan_version WHERE id_plan=v_plan RETURNING id INTO v_destino;
  INSERT INTO public.tb_compensacion_regla(id_plan_version,id_concepto,id_cargo,id_sucursal,tipo_calculo,monto,porcentaje,valor_minimo,valor_maximo,tope_importe,prioridad,configuracion,id_estado,id_usuario)
  SELECT v_destino,id_concepto,id_cargo,id_sucursal,tipo_calculo,monto,porcentaje,valor_minimo,valor_maximo,tope_importe,prioridad,configuracion,id_estado,v_actor
  FROM public.tb_compensacion_regla WHERE id_plan_version=v_origen;
  INSERT INTO public.tb_compensacion_penalidad_tipo(id_plan_version,codigo,nombre,descripcion,id_cargo,id_concepto_descuento,id_concepto_bono_reportante,monto_referencia,monto_bono_reportante,requiere_respuesta,configuracion,id_estado,id_usuario)
  SELECT v_destino,codigo,nombre,descripcion,id_cargo,id_concepto_descuento,id_concepto_bono_reportante,monto_referencia,monto_bono_reportante,requiere_respuesta,configuracion,id_estado,v_actor
  FROM public.tb_compensacion_penalidad_tipo WHERE id_plan_version=v_origen;
  INSERT INTO public.tb_compensacion_meta_sede(id_plan_version,id_sucursal,codigo_indicador,periodo,valor_meta,unidad,configuracion,id_estado,id_usuario)
  SELECT v_destino,id_sucursal,codigo_indicador,periodo,valor_meta,unidad,configuracion,id_estado,v_actor
  FROM public.tb_compensacion_meta_sede WHERE id_plan_version=v_origen;
  RETURN jsonb_build_object('id_configuracion',v_destino,'creada',true);
END;
$function$
