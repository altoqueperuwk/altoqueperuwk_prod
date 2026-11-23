CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_recordatorio_bandeja(p_vista character varying DEFAULT 'PENDIENTES'::character varying, p_nivel_alerta smallint DEFAULT NULL::smallint, p_servicio character varying DEFAULT NULL::character varying, p_busqueda character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_actor bigint := public.f_private_operacion_recordatorio_actor();
  v_vista character varying := UPPER(BTRIM(COALESCE(p_vista, 'PENDIENTES')));
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_tamano integer := LEAST(GREATEST(COALESCE(p_tamano_pagina, 20), 1), 100);
  v_total bigint;
  v_items jsonb;
BEGIN
  IF v_vista NOT IN ('PENDIENTES', 'HISTORIAL') THEN
    RAISE EXCEPTION 'La vista debe ser PENDIENTES o HISTORIAL';
  END IF;

  PERFORM public.f_private_operacion_recordatorio_reconciliar(v_actor);

  WITH base AS (
    SELECT
      r.*,
      COALESCE(s.nombre, 'Sin sede') AS sucursal,
      COALESCE(em.nombre, 'Sin usuario') AS emisor,
      COALESCE(op.nombre_estado, 'Sin estado') AS estado_operacion
    FROM public.tb_operacion_recordatorio r
    LEFT JOIN public.tb_sucursal s ON s.id = r.id_sucursal
    LEFT JOIN public.tb_usuario em ON em.id = r.id_usuario_ultimo_emisor
    LEFT JOIN public.tb_operacion_proceso op ON op.id = r.id_operacion_proceso
    WHERE r.id_usuario_destinatario = v_actor
      AND (
        (v_vista = 'PENDIENTES' AND r.estado = 'PENDIENTE')
        OR (v_vista = 'HISTORIAL' AND r.estado IN ('CERRADO', 'ANULADO'))
      )
      AND (p_nivel_alerta IS NULL OR r.nivel_alerta = p_nivel_alerta)
      AND (p_servicio IS NULL OR r.servicio = UPPER(BTRIM(p_servicio)))
      AND (
        p_busqueda IS NULL OR BTRIM(p_busqueda) = ''
        OR r.codigo_operacion_snapshot ILIKE '%' || BTRIM(p_busqueda) || '%'
        OR r.dni_snapshot ILIKE '%' || BTRIM(p_busqueda) || '%'
        OR r.cliente_snapshot ILIKE '%' || BTRIM(p_busqueda) || '%'
        OR r.mensaje_snapshot ILIKE '%' || BTRIM(p_busqueda) || '%'
      )
  ), pagina AS (
    SELECT *
    FROM base
    ORDER BY nivel_alerta DESC, fecha_ultimo_envio DESC, id DESC
    LIMIT v_tamano OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT
    (SELECT COUNT(*) FROM base),
    COALESCE(jsonb_agg(jsonb_build_object(
      'id', p.id,
      'id_operacion', p.id_operacion_proceso,
      'nivel_alerta', p.nivel_alerta,
      'codigo_mensaje', p.codigo_mensaje,
      'comentario', p.mensaje_snapshot,
      'servicio', p.servicio,
      'codigo_operacion', p.codigo_operacion_snapshot,
      'fecha_operacion', p.fecha_operacion_snapshot,
      'dni', p.dni_snapshot,
      'cliente', p.cliente_snapshot,
      'sucursal', p.sucursal,
      'entidad', p.entidad_snapshot,
      'monto', p.monto_snapshot,
      'estado_operacion', p.estado_operacion,
      'estado_recordatorio', p.estado,
      'emisor', p.emisor,
      'fecha_ultimo_envio', p.fecha_ultimo_envio,
      'cantidad_envios', p.cantidad_envios,
      'leido', p.fecha_primera_lectura IS NOT NULL,
      'fecha_cierre', p.fecha_cierre,
      'ruta_operativa', p.ruta_operativa
    ) ORDER BY p.nivel_alerta DESC, p.fecha_ultimo_envio DESC, p.id DESC), '[]'::jsonb)
  INTO v_total, v_items
  FROM pagina p;

  RETURN jsonb_build_object(
    'items', COALESCE(v_items, '[]'::jsonb),
    'total', COALESCE(v_total, 0),
    'pagina', v_pagina,
    'tamano_pagina', v_tamano,
    'total_paginas', CASE WHEN COALESCE(v_total, 0) = 0 THEN 0
      ELSE CEIL(v_total::numeric / v_tamano)::integer END
  );
END;
$function$
