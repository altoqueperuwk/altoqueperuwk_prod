-- 138. Dashboard de Compensaciones: una sola consulta para totales, avisos y lista plana de registros.
-- Antes el Dashboard llamaba f_get_compensacion_mis_bonos_descuentos (totales) y f_get_compensacion_mis_registros (SQL137);
-- ambas ejecutan el mismo motor (f_private_compensacion_mis_bonos_datos / liquidación simulada), así que el trabajo se duplicaba.
-- Esta función calcula el motor UNA vez y devuelve: items/total/total_paginas (registros Bono/Penalidad paginados en servidor),
-- kpis, conceptos, aviso y advertencias. No cambia importes, estados, alcance ni permisos; reutiliza el catálogo por rol y
-- f_private_compensacion_dashboard_filtrar. Las funciones anteriores se conservan para Mis Bonos y Penalidades.
-- p_tipo: BONO (bonos y comisiones) o PENALIDAD (descuentos). Las claves de tipo del servidor no se modifican.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_mis_dashboard(
  p_mes date,
  p_vista text DEFAULT 'SEGUIMIENTO',
  p_tipo text DEFAULT NULL,
  p_concepto text DEFAULT NULL,
  p_pagina integer DEFAULT 1,
  p_tamano integer DEFAULT 20,
  p_estado text DEFAULT NULL,
  p_desde date DEFAULT NULL,
  p_hasta date DEFAULT NULL,
  p_criterio text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE datos jsonb; resultado jsonb; disponible boolean;
BEGIN
  IF p_pagina IS NULL OR p_pagina < 1 OR p_tamano IS NULL OR p_tamano NOT IN (20, 50, 100)
     OR p_vista IS NULL OR p_vista NOT IN ('SEGUIMIENTO', 'LIQUIDADO')
     OR (p_tipo IS NOT NULL AND p_tipo NOT IN ('BONO', 'PENALIDAD')) THEN
    RAISE EXCEPTION 'Filtro o paginacion invalida';
  END IF;
  datos := public.f_private_compensacion_dashboard_filtrar(
    public.f_private_compensacion_mis_bonos_datos(p_mes, p_vista), p_mes, p_estado, p_desde, p_hasta, p_criterio);
  disponible := (datos->>'periodo_disponible')::boolean AND (p_vista = 'SEGUIMIENTO' OR (datos->>'liquidacion_disponible')::boolean);
  IF p_concepto IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint) WHERE codigo = p_concepto
  ) THEN RAISE EXCEPTION 'Concepto invalido'; END IF;

  WITH filas AS (
    SELECT r || jsonb_build_object(
             'id', r->>'clave',
             'concepto_codigo', ca.codigo,
             'concepto_nombre', ca.concepto,
             'tipo_servidor', ca.tipo,
             'tipo', CASE WHEN ca.tipo = 'DESCUENTO' THEN 'PENALIDAD' ELSE 'BONO' END
           ) AS r
    FROM jsonb_array_elements(datos->'registros') r
    JOIN public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint) ca ON ca.codigo = r->>'codigo'
    WHERE disponible
      AND (p_concepto IS NULL OR ca.codigo = p_concepto)
      AND (p_tipo IS NULL OR (p_tipo = 'PENALIDAD' AND ca.tipo = 'DESCUENTO') OR (p_tipo = 'BONO' AND ca.tipo IN ('BONO', 'COMISION')))
  ), pagina AS (
    SELECT r FROM filas ORDER BY r->>'fecha' DESC, r->>'clave' LIMIT p_tamano OFFSET (p_pagina::bigint - 1) * p_tamano
  ), por_concepto AS (
    -- Mismo agregado por concepto que f_get_compensacion_mis_bonos_descuentos, con el filtro de tipo Bono/Penalidad.
    SELECT ca.tipo,
           count(*) FILTER (WHERE (r->>'pendiente')::boolean) AS pendientes,
           CASE WHEN disponible THEN
             CASE WHEN count(*) FILTER (WHERE (r->>'pendiente')::boolean) > 0 AND count(*) FILTER (WHERE NOT (r->>'pendiente')::boolean) = 0 THEN NULL
                  ELSE coalesce(sum((r->>'importe')::numeric) FILTER (WHERE NOT (r->>'pendiente')::boolean), 0) END
           END AS importe
    FROM public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint) ca
    LEFT JOIN jsonb_array_elements(datos->'registros') r ON r->>'codigo' = ca.codigo
    WHERE (p_tipo IS NULL OR (p_tipo = 'PENALIDAD' AND ca.tipo = 'DESCUENTO') OR (p_tipo = 'BONO' AND ca.tipo IN ('BONO', 'COMISION')))
      AND (p_concepto IS NULL OR ca.codigo = p_concepto)
      AND (p_criterio IS NULL OR ca.codigo = 'BONO_COLABORADOR_MES')
      AND ((p_estado IS NULL AND p_desde IS NULL AND p_hasta IS NULL AND p_criterio IS NULL) OR r IS NOT NULL)
    GROUP BY ca.codigo, ca.tipo
  )
  SELECT jsonb_build_object(
    'items', coalesce((SELECT jsonb_agg(r ORDER BY r->>'fecha' DESC, r->>'clave') FROM pagina), '[]'::jsonb),
    'total', (SELECT count(*) FROM filas),
    'pagina', p_pagina,
    'tamano_pagina', p_tamano,
    'total_paginas', ceil((SELECT count(*) FROM filas)::numeric / p_tamano),
    'disponible', disponible,
    'conceptos', (SELECT jsonb_agg(jsonb_build_object('codigo', codigo, 'concepto', concepto, 'tipo', tipo) ORDER BY concepto)
                  FROM public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint)),
    'kpis', (SELECT jsonb_build_object(
               'bonos', CASE WHEN disponible THEN coalesce(sum(importe) FILTER (WHERE tipo = 'BONO'), 0) END,
               'comisiones', CASE WHEN disponible THEN coalesce(sum(importe) FILTER (WHERE tipo = 'COMISION'), 0) END,
               'descuentos', CASE WHEN disponible THEN coalesce(sum(importe) FILTER (WHERE tipo = 'DESCUENTO'), 0) END,
               'neto', CASE WHEN disponible THEN coalesce(sum(CASE WHEN tipo = 'DESCUENTO' THEN -importe ELSE importe END), 0) END,
               'pendientes', coalesce(sum(pendientes), 0))
             FROM por_concepto),
    'aviso', CASE
      WHEN NOT (datos->>'periodo_disponible')::boolean THEN 'No existe un periodo configurado para este mes.'
      WHEN p_vista = 'LIQUIDADO' AND NOT (datos->>'liquidacion_disponible')::boolean THEN 'Aún no existe una liquidación vigente aprobada para este periodo.'
      WHEN p_vista = 'SEGUIMIENTO' AND coalesce((datos->>'seguimiento_consolidado')::boolean, false) THEN
        'Periodo consolidado: se conservan los importes aprobados. Cambios posteriores requieren revision y ajuste autorizado; no se recalcula el pago.'
      WHEN p_vista = 'SEGUIMIENTO' THEN
        'Importes provisionales del motor de preliquidación. Los registros pendientes no generan importes; esta vista no acredita un pago.'
        || CASE WHEN jsonb_array_length(coalesce(datos->'advertencias', '[]')) > 0
                THEN ' El motor tiene observaciones: ' || (SELECT string_agg(b->>'mensaje', '; ') FROM jsonb_array_elements(datos->'advertencias') b)
                ELSE '' END
    END
  ) INTO resultado;
  RETURN (datos - ARRAY['registros', 'perfil_rol']) || resultado;
END;
$function$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_mis_dashboard(date, text, text, text, integer, integer, text, date, date, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_mis_dashboard(date, text, text, text, integer, integer, text, date, date, text) TO authenticated, service_role;
NOTIFY pgrst, 'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_get_compensacion_mis_dashboard')
ORDER BY n.nspname, p.proname;
