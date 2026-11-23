CREATE OR REPLACE FUNCTION public.f_private_compensacion_meta_evaluar(p_id_plan bigint, p_id_sucursal bigint, p_periodo date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_meta public.tb_compensacion_meta_sede%ROWTYPE;
  v_fin date := (date_trunc('month',p_periodo)+interval '1 month - 1 day')::date;
  v_inicio date := date_trunc('month',p_periodo)::date; v_monto numeric; v_ops bigint;
BEGIN
  SELECT m.* INTO v_meta FROM public.tb_compensacion_meta_sede m
  JOIN public.tb_compensacion_plan_version pv ON pv.id=m.id_plan_version
  JOIN public.tb_estado e ON e.id=m.id_estado AND upper(e.nombre)='ACTIVO'
  WHERE pv.id_plan=p_id_plan AND pv.estado_version IN('BORRADOR','PUBLICADA')
    AND m.id_sucursal=p_id_sucursal AND m.codigo_indicador='SAFETYPAY_MONTO'
    AND m.periodo<=v_inicio AND m.unidad='MONTO'
  ORDER BY m.periodo DESC,(pv.estado_version='BORRADOR') DESC,pv.numero_version DESC,m.id DESC LIMIT 1;

  WITH pagadas AS (
    SELECT DISTINCT ON (COALESCE(op.id_operacion_padre,op.id)) op.*,
      COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) AS fecha_efectiva
    FROM public.tb_operacion_proceso op
    WHERE upper(btrim(COALESCE(op.nombre_estado,'')))='PAGADO'
      AND upper(btrim(COALESCE(op.tipo_servicio,'')))='EFECTIVIZACION'
      AND lower(btrim(COALESCE(NULLIF(btrim(op.ruta_destino),''),op.ruta_origen,'')))='safetypay'
      AND (COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date BETWEEN v_inicio AND v_fin
      AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id)
    ORDER BY COALESCE(op.id_operacion_padre,op.id),(op.id_operacion_padre IS NOT NULL) DESC,
      COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) DESC,op.id DESC
  )
  SELECT COALESCE(sum(GREATEST(COALESCE(op.monto_deposito_cliente,0),0)),0),count(*) INTO v_monto,v_ops
  FROM pagadas op
  -- La meta de sede sigue al creador de la operación (ATC); el gestor que la
  -- paga puede pertenecer a Pagos y no debe cambiar la sede atribuida.
  JOIN public.tb_compensacion_colaborador c ON c.id_usuario=op.id_usuario
  JOIN LATERAL (
    SELECT a.* FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(e.nombre)='ACTIVO'
    WHERE a.id_colaborador=c.id AND a.fecha_inicio<=(op.fecha_efectiva AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(op.fecha_efectiva AT TIME ZONE 'America/Lima')::date)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
  ) a ON a.id_plan=p_id_plan AND a.id_sucursal=p_id_sucursal;
  RETURN jsonb_build_object('id_meta',v_meta.id,'meta_snapshot',to_jsonb(v_meta),
    'periodo',v_inicio,'periodo_origen',v_meta.periodo,'meta_heredada',v_meta.periodo<v_inicio,
    'valor_meta',v_meta.valor_meta,'acumulado',v_monto,'operaciones',v_ops,
    'porcentaje',CASE WHEN v_meta.valor_meta>0 THEN v_monto*100/v_meta.valor_meta ELSE NULL END,
    'fuente','OPERACIONES_PAGADAS_SAFETYPAY_V1','zona_horaria','America/Lima');
END;
$function$
