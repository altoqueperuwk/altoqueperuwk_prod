CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_safetypay_filas(p_mes date)
 RETURNS TABLE(id bigint, cliente text, documento text, codigo_cliente text, tarjeta text, banco text, codigo text, monto numeric, operacion text, colaborador text, fecha timestamp with time zone, estado text, duplicado boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; asignacion public.tb_compensacion_asignacion%ROWTYPE;
  inicio date:=date_trunc('month',p_mes)::date; fin date:=(date_trunc('month',p_mes)+interval '1 month')::date;
BEGIN
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  ctx:=public.f_private_compensacion_safetypay_panel_contexto();
  SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE a.id_colaborador=(ctx->>'id_colaborador')::bigint AND (ctx->>'alcance'<>'SEDE' OR a.id_sucursal=(ctx->>'id_sucursal_alcance')::bigint) AND a.fecha_inicio<fin
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=fin-1)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  IF ctx->>'alcance'<>'GLOBAL' AND asignacion.id IS NULL THEN RETURN; END IF;
  RETURN QUERY WITH base AS (
    SELECT public.f_private_compensacion_equipo_visible(ctx,c.id,(coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date) visible_equipo,
      op.id,op.nombre_cliente::text cliente,op.dni_cliente::text documento,
      nullif(a.operacion_snapshot#>>'{safetypay,codigo_cliente}','') codigo_cliente,
      -- Solo last4 se propaga al CTE: busqueda, orden y JSON nunca usan el PAN.
      nullif(right(regexp_replace(coalesce(op.numero_tarjeta,''),'[^0-9]','','g'),4),'')::text tarjeta,
      coalesce(nullif(a.operacion_snapshot#>>'{safetypay,banco}',''),nullif(op.nombre_banco_cliente,''),'Sin banco') banco,
      coalesce(op.nombre_comunidad,'Sin codigo')::text codigo,op.monto_deposito_cliente monto,
      op.codigo_operacion_deposito_cliente::text operacion,
      coalesce(c.nombre_completo,op.nombre_usuario,'Sin colaborador')::text colaborador,
      coalesce(op.fecha_deposito_cliente,op.fecha_registro) fecha,
      coalesce(op.nombre_estado,'Pendiente')::text estado
    FROM public.tb_operacion_proceso op
    JOIN public.tb_compensacion_colaborador c ON c.id_usuario=op.id_usuario
    JOIN LATERAL (
      SELECT ax.id_sucursal,ax.id_plan FROM public.tb_compensacion_asignacion ax
      JOIN public.tb_estado ex ON ex.id=ax.id_estado AND upper(btrim(ex.nombre))='ACTIVO'
      WHERE ax.id_colaborador=c.id
        AND ax.fecha_inicio<=(coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date
        AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=(coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date)
      ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1
    ) sede ON (ctx->>'alcance'='GLOBAL' OR sede.id_sucursal=asignacion.id_sucursal)
    LEFT JOIN LATERAL (SELECT atn.operacion_snapshot FROM public.tb_compensacion_atencion atn
      WHERE atn.id_operacion_raiz=op.id ORDER BY (atn.estado='VIGENTE') DESC,atn.id DESC LIMIT 1) a ON true
    WHERE (ctx->>'alcance'<>'PROPIO' OR op.id_usuario=(ctx->>'id_usuario')::bigint)
      AND op.id_operacion_padre IS NULL AND lower(btrim(coalesce(op.ruta_origen,'')))='safetypay'
      AND upper(btrim(coalesce(op.tipo_servicio,'')))='EFECTIVIZACION'
      AND (coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date>=inicio
      AND (coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date<fin
      AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id)
  ) SELECT b.id,b.cliente,b.documento,b.codigo_cliente,b.tarjeta,b.banco,b.codigo,b.monto,b.operacion,b.colaborador,b.fecha,b.estado,b.duplicado
  FROM (SELECT base.*,base.codigo_cliente IS NOT NULL AND count(*) OVER(PARTITION BY base.banco,base.codigo_cliente)>1 duplicado FROM base) b
  WHERE b.visible_equipo;
END;
$function$
