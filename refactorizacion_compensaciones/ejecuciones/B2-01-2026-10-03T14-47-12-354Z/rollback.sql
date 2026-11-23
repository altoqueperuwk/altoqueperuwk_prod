BEGIN;
CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_colaborador_ficha(p_id bigint DEFAULT NULL::bigint, p_busqueda character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_id_cargo bigint DEFAULT NULL::bigint, p_fecha_referencia date DEFAULT CURRENT_DATE, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_base jsonb;
  v_items jsonb;
  v_fecha date := COALESCE(p_fecha_referencia, CURRENT_DATE);
  v_admin boolean;
  v_editar boolean;
  v_crear boolean;
  v_financiero jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('COLABORADORES', 'CONSULTAR');
  v_admin := COALESCE((v_contexto ->> 'es_super_admin')::boolean, false);
  SELECT v_admin OR COALESCE(bool_or(ac.puede_editar), false),
         v_admin OR COALESCE(bool_or(ac.puede_registrar), false)
  INTO v_editar, v_crear
  FROM public.tb_compensacion_acceso ac
  JOIN public.tb_estado e ON e.id = ac.id_estado AND UPPER(e.nombre) = 'ACTIVO'
  WHERE ac.id_usuario = (v_contexto ->> 'id_usuario')::bigint
    AND ac.recurso = 'COLABORADORES';

  IF v_admin THEN
    v_financiero := jsonb_build_object('alcance', 'GLOBAL');
  ELSE
    SELECT jsonb_build_object('alcance', ac.alcance, 'id_sucursal', ac.id_sucursal)
    INTO v_financiero
    FROM public.tb_compensacion_acceso ac
    JOIN public.tb_estado e ON e.id = ac.id_estado AND UPPER(e.nombre) = 'ACTIVO'
    WHERE ac.id_usuario = (v_contexto ->> 'id_usuario')::bigint
      AND ac.recurso = 'LIQUIDACIONES' AND ac.puede_consultar;
  END IF;

  -- Reutiliza filtros, paginacion y alcance del contrato existente, sin ampliarlos.
  v_base := public.f_get_tb_compensacion_colaborador(p_id, p_busqueda, p_id_estado,
    p_id_sucursal, p_id_cargo, v_fecha, p_pagina, p_tamano_pagina);

  SELECT COALESCE(jsonb_agg(x.item || jsonb_build_object(
    'jornada', CASE WHEN j.id IS NULL THEN NULL ELSE jsonb_build_object(
      'id', j.id, 'codigo', j.codigo, 'nombre', j.nombre, 'modalidad', j.modalidad,
      'hora_entrada', j.hora_entrada, 'hora_salida', j.hora_salida,
      'minutos_tolerancia', j.minutos_tolerancia, 'minutos_descanso', j.minutos_descanso,
      'dias_semana', j.dias_semana, 'cruza_medianoche', j.cruza_medianoche) END,
    'compensacion', CASE WHEN NOT permisos.monetario THEN jsonb_build_object(
      'estado', 'DATOS_RESTRINGIDOS', 'es_importe_liquidado', false,
      'sueldo_mensual_referencia', NULL, 'sueldo_regla', NULL,
      'reglas_referencia', '[]'::jsonb) ELSE jsonb_build_object(
      'estado', CASE WHEN a.id IS NULL THEN 'SIN_ASIGNACION'
        WHEN UPPER(ea.nombre) <> 'ACTIVO' THEN 'ASIGNACION_INACTIVA'
        WHEN pv.id IS NULL THEN 'SIN_MATRIZ_PUBLICADA'
        WHEN sueldo.regla IS NULL THEN 'SIN_REGLA_SUELDO' ELSE 'REFERENCIA_MATRIZ' END,
      'es_importe_liquidado', false,
      'id_plan_version', pv.id, 'numero_version', pv.numero_version,
      'fecha_inicio_version', pv.fecha_inicio, 'fecha_fin_version', pv.fecha_fin,
      'sueldo_regla', sueldo.regla,
      'sueldo_mensual_referencia', CASE WHEN sueldo.regla ->> 'tipo_calculo' = 'FIJO'
        THEN (sueldo.regla ->> 'monto')::numeric ELSE NULL END,
      'reglas_referencia', COALESCE(reglas.items, '[]'::jsonb)) END,
    'cuentas_deposito', jsonb_build_object(
      'datos_enmascarados', true, 'total', COALESCE(cuentas.total, 0),
      'items', COALESCE(cuentas.items, '[]'::jsonb), 'principal', principal.cuenta),
    'permisos_accion', jsonb_build_object(
      'puede_ver_ficha', true,
      'puede_ver_compensacion', permisos.monetario,
      'puede_editar_ficha', v_editar AND (v_contexto ->> 'alcance' = 'GLOBAL'
        OR (v_contexto ->> 'alcance' = 'SEDE' AND EXISTS (
          SELECT 1 FROM public.tb_compensacion_asignacion ax
          WHERE ax.id_colaborador = (x.item ->> 'id')::bigint
            AND ax.id_sucursal = (v_contexto ->> 'id_sucursal_alcance')::bigint
            AND ax.fecha_inicio <= CURRENT_DATE
            AND (ax.fecha_fin IS NULL OR ax.fecha_fin >= CURRENT_DATE)))),
      'puede_ver_cuentas_completas', false)
  ) ORDER BY x.orden), '[]'::jsonb)
  INTO v_items
  FROM jsonb_array_elements(v_base -> 'items') WITH ORDINALITY x(item, orden)
  LEFT JOIN public.tb_compensacion_asignacion a ON a.id = (x.item #>> '{asignacion,id}')::bigint
  LEFT JOIN public.tb_estado ea ON ea.id = a.id_estado
  LEFT JOIN public.tb_compensacion_jornada j ON j.id = a.id_jornada
  CROSS JOIN LATERAL (
    SELECT COALESCE(v_financiero ->> 'alcance' = 'GLOBAL'
      OR (v_financiero ->> 'alcance' = 'SEDE'
        AND a.id_sucursal = (v_financiero ->> 'id_sucursal')::bigint)
      OR (v_financiero ->> 'alcance' = 'PROPIO'
        AND (x.item ->> 'id')::bigint = (v_contexto ->> 'id_colaborador')::bigint), false) AS monetario
  ) permisos
  LEFT JOIN LATERAL (
    SELECT vx.* FROM public.tb_compensacion_plan_version vx
    WHERE vx.id_plan = a.id_plan AND vx.estado_version = 'PUBLICADA'
      AND UPPER(ea.nombre) = 'ACTIVO' AND permisos.monetario
      AND vx.fecha_inicio <= v_fecha AND (vx.fecha_fin IS NULL OR vx.fecha_fin >= v_fecha)
    ORDER BY vx.fecha_inicio DESC, vx.numero_version DESC, vx.id DESC LIMIT 1
  ) pv ON true
  LEFT JOIN LATERAL (
    SELECT jsonb_agg(jsonb_build_object('id_regla', r.id, 'codigo', co.codigo,
      'nombre', co.nombre, 'categoria', co.categoria, 'naturaleza', co.naturaleza,
      'unidad', co.unidad, 'tipo_calculo', r.tipo_calculo, 'monto', r.monto,
      'porcentaje', r.porcentaje, 'configuracion', r.configuracion)
      ORDER BY co.orden, co.id) AS items
    FROM (
      SELECT DISTINCT ON (rx.id_concepto) rx.*
      FROM public.tb_compensacion_regla rx
      JOIN public.tb_estado er ON er.id = rx.id_estado AND UPPER(er.nombre) = 'ACTIVO'
      WHERE rx.id_plan_version = pv.id
        AND (rx.id_cargo IS NULL OR rx.id_cargo = a.id_cargo)
        AND (rx.id_sucursal IS NULL OR rx.id_sucursal = a.id_sucursal)
      ORDER BY rx.id_concepto,
        ((rx.id_cargo IS NOT NULL)::integer + (rx.id_sucursal IS NOT NULL)::integer) DESC,
        rx.prioridad DESC, rx.id DESC
    ) r
    JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
    JOIN public.tb_estado ec ON ec.id = co.id_estado AND UPPER(ec.nombre) = 'ACTIVO'
  ) reglas ON true
  LEFT JOIN LATERAL (
    SELECT value AS regla FROM jsonb_array_elements(COALESCE(reglas.items, '[]'::jsonb))
    WHERE value ->> 'categoria' = 'SUELDO'
    ORDER BY CASE WHEN value ->> 'codigo' = 'SUELDO_BASE' THEN 0 ELSE 1 END LIMIT 1
  ) sueldo ON true
  LEFT JOIN LATERAL (
    SELECT COUNT(*) AS total,
      jsonb_agg(jsonb_build_object('id', cp.id, 'id_banco', cp.id_banco,
        'banco_nombre', b.nombre, 'tipo_cuenta', cp.tipo_cuenta, 'moneda', cp.moneda,
        'numero_cuenta', repeat('*', GREATEST(length(cp.numero_cuenta)-4, 0)) || right(cp.numero_cuenta, 4),
        'numero_cci', CASE WHEN cp.numero_cci IS NULL THEN NULL ELSE
          repeat('*', GREATEST(length(cp.numero_cci)-4, 0)) || right(cp.numero_cci, 4) END,
        'es_principal', cp.es_principal, 'fecha_inicio', cp.fecha_inicio, 'fecha_fin', cp.fecha_fin)
        ORDER BY cp.es_principal DESC, cp.fecha_inicio DESC, cp.id DESC) AS items
    FROM public.tb_compensacion_cuenta_pago cp
    JOIN public.tb_banco b ON b.id = cp.id_banco
    JOIN public.tb_estado ep ON ep.id = cp.id_estado AND UPPER(ep.nombre) = 'ACTIVO'
    WHERE cp.id_colaborador = (x.item ->> 'id')::bigint
      AND cp.fecha_inicio <= v_fecha AND (cp.fecha_fin IS NULL OR cp.fecha_fin >= v_fecha)
  ) cuentas ON true
  LEFT JOIN LATERAL (
    SELECT value AS cuenta FROM jsonb_array_elements(COALESCE(cuentas.items, '[]'::jsonb))
    WHERE (value ->> 'es_principal')::boolean LIMIT 1
  ) principal ON true;

  RETURN v_base || jsonb_build_object('items', v_items,
    'version_contrato', 'B2_01', 'fecha_referencia', v_fecha,
    'permisos_accion', jsonb_build_object('puede_crear', v_crear AND v_contexto ->> 'alcance' <> 'PROPIO',
      'datos_bancarios_enmascarados', true));
END;
$function$

COMMIT;
