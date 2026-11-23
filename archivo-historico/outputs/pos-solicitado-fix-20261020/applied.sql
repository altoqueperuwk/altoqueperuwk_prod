CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_asistida_bandeja(p_ruta character varying, p_fecha_registro_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_registro_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone, p_nombre_estado character varying DEFAULT NULL::character varying, p_dni_cliente character varying DEFAULT NULL::character varying, p_codigo_operacion character varying DEFAULT NULL::character varying, p_id_banco_cliente bigint DEFAULT NULL::bigint, p_id_usuario_solicitud bigint DEFAULT NULL::bigint, p_id_usuario_consulta bigint DEFAULT NULL::bigint, p_numero_tarjeta character varying DEFAULT NULL::character varying, p_monto_deposito_cliente numeric DEFAULT NULL::numeric)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  SELECT to_jsonb(op)
  FROM public.tb_operacion_proceso op
  LEFT JOIN public.tb_usuario consulta_usuario ON consulta_usuario.id = p_id_usuario_consulta
  LEFT JOIN public.tb_rol consulta_rol ON consulta_rol.id = consulta_usuario.id_rol
  WHERE LOWER(COALESCE(p_ruta, '')) IN ('pos', 'linkpago')
    AND LOWER(COALESCE(op.ruta_origen, '')) = LOWER(p_ruta)
    AND (
      (
        p_id_usuario_consulta IS NULL
        AND (p_id_usuario_solicitud IS NULL OR op.id_usuario_solicitud = p_id_usuario_solicitud)
      )
      OR (
        p_id_usuario_consulta IS NOT NULL
        AND (
          COALESCE(consulta_usuario.flag_super_admin, false)
          OR consulta_usuario.id_rol = 1
          OR UPPER(BTRIM(COALESCE(consulta_rol.nombre, ''))) = 'ADMINISTRADOR'
          OR consulta_usuario.id_rol = 3
          OR UPPER(BTRIM(COALESCE(consulta_rol.nombre, ''))) = 'JEFE DE TIENDA'
          OR op.id_usuario_solicitud = p_id_usuario_consulta
        )
        AND (p_id_usuario_solicitud IS NULL OR op.id_usuario_solicitud = p_id_usuario_solicitud)
      )
    )
    AND (
      op.id_estado IN (3, 4, 7)
      OR (
        UPPER(BTRIM(COALESCE(p_nombre_estado, ''))) = 'ELIMINADO'
        AND op.id_estado = 10
      )
    )
    AND (
      (p_fecha_registro_desde IS NULL AND p_fecha_registro_hasta IS NULL)
      OR (
        (p_fecha_registro_desde IS NULL OR op.fecha_registro >= p_fecha_registro_desde)
        AND (p_fecha_registro_hasta IS NULL OR op.fecha_registro <= p_fecha_registro_hasta)
      )
    )
    AND (
      p_nombre_estado IS NULL
      OR CASE UPPER(BTRIM(p_nombre_estado))
        WHEN 'PENDIENTE' THEN op.id_estado = 3
        WHEN 'SOLICITADO' THEN op.id_estado = 7
        WHEN 'PAGADO' THEN op.id_estado = 4
        WHEN 'ELIMINADO' THEN op.id_estado = 10
        ELSE false
      END
    )
    AND (p_dni_cliente IS NULL OR COALESCE(op.dni_cliente, '') ILIKE '%' || p_dni_cliente || '%')
    AND (
      NULLIF(BTRIM(COALESCE(p_codigo_operacion, '')), '') IS NULL
      OR COALESCE(op.codigo_operacion_deposito_cliente, '') ILIKE '%' || BTRIM(p_codigo_operacion) || '%'
    )
    AND (p_id_banco_cliente IS NULL OR op.id_banco_cliente = p_id_banco_cliente)
    AND (
      NULLIF(BTRIM(COALESCE(p_numero_tarjeta, '')), '') IS NULL
      OR COALESCE(op.numero_tarjeta, '') ILIKE '%' || BTRIM(p_numero_tarjeta) || '%'
    )
    AND (p_monto_deposito_cliente IS NULL OR op.monto_deposito_cliente = p_monto_deposito_cliente)
  ORDER BY op.fecha_registro DESC, op.id DESC;
$function$
