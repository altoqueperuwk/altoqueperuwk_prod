-- 137. Dashboard de Compensaciones: lista plana de registros (Bono / Penalidad) con paginación en servidor.
-- Reemplaza las N consultas de detalle por concepto. Reutiliza el motor vigente (f_private_compensacion_mis_bonos_datos,
-- f_private_compensacion_dashboard_filtrar y el catálogo por rol); no cambia importes, estados, alcance ni permisos.
-- p_tipo: BONO (bonos y comisiones) o PENALIDAD (descuentos). Las claves de tipo del servidor no se modifican.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_mis_registros(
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
  )
  SELECT jsonb_build_object(
    'items', coalesce((SELECT jsonb_agg(r ORDER BY r->>'fecha' DESC, r->>'clave') FROM pagina), '[]'::jsonb),
    'total', (SELECT count(*) FROM filas),
    'pagina', p_pagina,
    'tamano_pagina', p_tamano,
    'total_paginas', ceil((SELECT count(*) FROM filas)::numeric / p_tamano),
    'disponible', disponible
  ) INTO resultado;
  RETURN (datos - ARRAY['registros', 'perfil_rol']) || resultado;
END;
$function$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_mis_registros(date, text, text, text, integer, integer, text, date, date, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_mis_registros(date, text, text, text, integer, integer, text, date, date, text) TO authenticated, service_role;
NOTIFY pgrst, 'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_get_compensacion_mis_registros')
ORDER BY n.nspname, p.proname;
