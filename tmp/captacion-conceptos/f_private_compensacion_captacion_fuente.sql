CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_fuente(p_cliente bigint, p_colaborador bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE usuario bigint; es_pagos boolean:=false; resultado jsonb;
BEGIN
 SELECT id_usuario INTO usuario FROM public.tb_compensacion_colaborador WHERE id=p_colaborador;
 WITH live AS MATERIALIZED (
    SELECT j FROM public.tb_compensacion_colaborador col
      CROSS JOIN LATERAL public.f_private_compensacion_tiktok_clientes(col.id) j
      WHERE col.id=p_colaborador
  ), clientes AS MATERIALIZED (
    SELECT c.id,p_colaborador id_colaborador,c.nombre,c.numero_documento documento,c.tipo_documento,c.celular,c.id_comunidad,c.fecha_registro,
      (SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id_usuario=c.id_usuario LIMIT 1) registrado_por,
      c.id_usuario=usuario propio,
      c.id_usuario=usuario AND now()<=c.fecha_registro+interval '168 hours' AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id_cliente=c.id OR regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g')=c.numero_documento) puede_editar,
      c.fecha_registro+interval '168 hours' vence,
      CASE WHEN canal.es_live AND live.j IS NULL THEN 'EN_REVISION'
        WHEN live.j IS NOT NULL THEN live.j->>'estado'
        WHEN pagada.id IS NOT NULL AND bono.id_regla IS NULL THEN 'EN_REVISION'
        WHEN pagada.id IS NOT NULL THEN 'BONO_HABILITADO'
        WHEN EXISTS(SELECT 1 FROM public.tb_operacion_proceso x
          WHERE x.id_cliente=c.id AND x.fecha_pagado IS NULL AND upper(btrim(x.nombre_estado))='PAGADO'
            AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(x.id)->>'es_final')::boolean) THEN 'EN_REVISION'
        WHEN now()>c.fecha_registro+interval '168 hours' THEN 'BLOQUEADO'
        WHEN pendiente.id IS NOT NULL THEN 'OPERACION_PENDIENTE' ELSE 'ESPERANDO_OPERACION' END estado,
      coalesce(pagada.codigo_operacion_deposito_cliente,pendiente.codigo_operacion_deposito_cliente) operacion,
      coalesce(pagada.id,pendiente.id) id_operacion,
      coalesce(pagada.tipo_servicio,pendiente.tipo_servicio) servicio,
      coalesce(pagada.monto_deposito_cliente,pendiente.monto_deposito_cliente) monto,
      coalesce(pagada.estado_operacion,pendiente.estado_operacion,'Sin operación') estado_operacion,
      pagada.fecha_efectiva,
      CASE WHEN live.j IS NOT NULL THEN (live.j->>'ganancia')::numeric
        WHEN canal.es_live THEN NULL WHEN pagada.id IS NULL THEN 0::numeric ELSE bono.ganancia END ganancia,
      CASE WHEN canal.es_live THEN 'TIKTOK_LIVE' ELSE 'GENERAL' END canal,
      CASE WHEN canal.es_live THEN (live.j->>'id_regla')::bigint ELSE bono.id_regla END id_regla
    FROM public.tb_cliente c
    LEFT JOIN live ON (live.j->>'id')::bigint=c.id
    CROSS JOIN LATERAL (SELECT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=ev.id AND ref.id_cliente=c.id
      JOIN public.tb_compensacion_colaborador col ON col.id=ev.id_colaborador_beneficiario AND col.id_usuario=c.id_usuario
      WHERE ev.fuente='CLIENTE' AND ev.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS'
    ) es_live) canal
    LEFT JOIN LATERAL (
      SELECT op.*,(public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz fecha_efectiva,
        public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'estado' estado_operacion
      FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
        AND upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
      ORDER BY (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz,op.id LIMIT 1
    ) pagada ON true
    LEFT JOIN LATERAL (
      SELECT op.*,public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'estado' estado_operacion
      FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'es_final')::boolean
        AND NOT (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
        AND op.fecha_registro BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
      ORDER BY op.fecha_registro,op.id LIMIT 1
    ) pendiente ON true
    LEFT JOIN LATERAL (
      SELECT r.id id_regla,round(least(
        CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100
          ELSE coalesce(r.monto,0) END,
        coalesce(r.tope_importe,CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100
          ELSE coalesce(r.monto,0) END)),2) ganancia
      FROM public.tb_compensacion_colaborador col
      JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=col.id
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      CROSS JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(a.id_plan,(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date,col.id) r
      JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto
      JOIN public.tb_estado er ON er.id=r.id_estado AND upper(btrim(er.nombre))='ACTIVO'
      WHERE pagada.id IS NOT NULL AND col.id_usuario=CASE WHEN es_pagos THEN usuario ELSE c.id_usuario END
        AND a.fecha_inicio<=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date)
        AND (co.codigo='COMISION_REGISTRO_EFECTIVIZACION' OR (es_pagos AND co.codigo='COMISION_AUDITAR_NUEVOS'))
        AND ((NOT es_pagos AND r.configuracion->>'fuente_operacion'='CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS') OR
         (es_pagos AND r.configuracion->>'fuente_operacion'='OPERACION_PAGADA_GESTOR' AND coalesce(pagada.id_usuario_gestor,pagada.id_usuario)=usuario))
        AND (r.id_cargo IS NULL OR r.id_cargo=a.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=a.id_sucursal)
        AND r.tipo_calculo IN('FIJO','POR_UNIDAD','PORCENTAJE')
        AND (r.valor_minimo IS NULL OR greatest(coalesce(pagada.monto_deposito_cliente,0),0)>=r.valor_minimo)
        AND (r.valor_maximo IS NULL OR greatest(coalesce(pagada.monto_deposito_cliente,0),0)<=r.valor_maximo)
      ORDER BY ((r.id_cargo IS NOT NULL)::integer+(r.id_sucursal IS NOT NULL)::integer) DESC,r.prioridad DESC,r.id DESC
      LIMIT 1
    ) bono ON true
    WHERE c.id=p_cliente AND c.id_usuario=usuario
  ) SELECT to_jsonb(c) INTO resultado FROM clientes c;
 RETURN resultado;
END; $function$
