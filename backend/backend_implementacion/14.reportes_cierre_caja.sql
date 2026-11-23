/*
  Reportes globales de cierre de caja.
  Este archivo no modifica las RPC operativas existentes. Expone únicamente el
  catálogo necesario para seleccionar cuentas/cierres y reutilizar el reporte
  completo mediante f_get_reporte_cierre.
*/

CREATE OR REPLACE FUNCTION public.f_get_tb_reporte_cierre_caja_fechas()
RETURNS TABLE (
  fecha_cierre date
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT DISTINCT
    (ch.fecha_cierre AT TIME ZONE 'America/Lima')::date AS fecha_cierre
  FROM public.tb_caja_operativa_cierre ch
  JOIN public.tb_empresa e
    ON e.id = ch.id_empresa
   AND e.id_estado = 1
  JOIN public.tb_empresa_cuenta_bancaria ecb
    ON ecb.id = ch.id_empresa_cuenta_bancaria
   AND ecb.id_estado = 1
  WHERE ch.fecha_cierre IS NOT NULL
  ORDER BY fecha_cierre DESC;
$$;

DROP FUNCTION IF EXISTS public.f_get_tb_reporte_cierre_caja_bandeja(bigint, bigint, date);

CREATE OR REPLACE FUNCTION public.f_get_tb_reporte_cierre_caja_bandeja(
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_fecha_cierre date DEFAULT NULL
)
RETURNS TABLE (
  id bigint,
  id_empresa bigint,
  nombre_empresa character varying,
  id_empresa_cuenta_bancaria bigint,
  id_banco bigint,
  nombre_banco character varying,
  ruta character varying,
  id_caja bigint,
  id_caja_cierre bigint,
  fecha_cierre timestamp with time zone,
  tiene_cierre boolean
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    COALESCE(cierre.id, ecb.id) AS id,
    e.id AS id_empresa,
    e.nombre AS nombre_empresa,
    ecb.id AS id_empresa_cuenta_bancaria,
    ecb.id_banco,
    b.nombre AS nombre_banco,
    ruta.ruta,
    COALESCE(caja.id, cierre.id_caja) AS id_caja,
    cierre.id AS id_caja_cierre,
    cierre.fecha_cierre,
    CASE
      WHEN p_fecha_cierre IS NULL THEN caja.id IS NOT NULL
      ELSE cierre.id IS NOT NULL
    END AS tiene_cierre
  FROM public.tb_empresa_cuenta_bancaria ecb
  JOIN public.tb_empresa e
    ON e.id = ecb.id_empresa
   AND e.id_estado = 1
  JOIN public.tb_banco b
    ON b.id = ecb.id_banco
  LEFT JOIN LATERAL (
    SELECT rc.ruta
    FROM public.tb_ruta_operacion_caja rc
    WHERE rc.id_empresa = ecb.id_empresa
      AND rc.id_empresa_cuenta_bancaria = ecb.id
    ORDER BY rc.id DESC
    LIMIT 1
  ) ruta ON true
  LEFT JOIN LATERAL (
    SELECT c.id
    FROM public.tb_caja_operativa c
    WHERE c.id_empresa = ecb.id_empresa
      AND c.id_empresa_cuenta_bancaria = ecb.id
      AND c.id_estado = 1
    ORDER BY c.id DESC
    LIMIT 1
  ) caja ON true
  LEFT JOIN LATERAL (
    SELECT ch.id, ch.id_caja, ch.fecha_cierre
    FROM public.tb_caja_operativa_cierre ch
    WHERE ch.id_empresa = ecb.id_empresa
      AND ch.id_empresa_cuenta_bancaria = ecb.id
      AND p_fecha_cierre IS NOT NULL
      AND (ch.fecha_cierre AT TIME ZONE 'America/Lima')::date = p_fecha_cierre
    ORDER BY ch.fecha_cierre DESC, ch.id DESC
  ) cierre ON true
  WHERE ecb.id_estado = 1
    AND (p_id_empresa IS NULL OR ecb.id_empresa = p_id_empresa)
    AND (p_id_empresa_cuenta_bancaria IS NULL OR ecb.id = p_id_empresa_cuenta_bancaria)
  ORDER BY e.nombre, b.nombre, ecb.id;
$$;

-- Conciliación de recaudaciones SafetyPay para un cierre de ingreso exacto.
CREATE OR REPLACE FUNCTION public.f_get_tb_reporte_conciliacion_cierre(
  p_id_caja_cierre bigint
)
RETURNS TABLE (
  id_operacion bigint,
  codigo_operacion text,
  dni text,
  fecha_deposito timestamptz,
  monto_bruto text,
  comision text,
  transferencia text,
  id_caja_cierre bigint,
  fecha_cierre timestamptz,
  id_empresa bigint,
  id_empresa_cuenta_bancaria bigint
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.f_private_sistema_es_admin_actual() THEN
    RAISE EXCEPTION 'La conciliación requiere un perfil de administración activo.'
      USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_caja_operativa_cierre ch
    WHERE ch.id = p_id_caja_cierre
      AND EXISTS (
        SELECT 1
        FROM public.tb_ruta_operacion_caja rc
        WHERE rc.id_empresa = ch.id_empresa
          AND rc.id_empresa_cuenta_bancaria = ch.id_empresa_cuenta_bancaria
          AND lower(btrim(rc.ruta)) = 'safetypay'
      )
  ) THEN
    RAISE EXCEPTION 'Selecciona un cierre de SafetyPay válido.'
      USING ERRCODE = '22023';
  END IF;

  RETURN QUERY
  SELECT op.id,
         op.codigo_operacion_deposito_cliente::text,
         op.dni_cliente::text,
         op.fecha_deposito_cliente,
         op.monto_deposito_cliente::text,
         op.resultado_comision_servicio::text,
         op.monto_transferencia_cliente::text,
         ch.id,
         ch.fecha_cierre,
         ch.id_empresa,
         ch.id_empresa_cuenta_bancaria
  FROM public.tb_caja_operativa_cierre ch
  JOIN public.tb_operacion_proceso op
    ON op.id_empresa_ingreso = ch.id_empresa
   AND op.id_empresa_cuenta_ingreso = ch.id_empresa_cuenta_bancaria
  JOIN public.tb_codigo_servicio cs ON cs.id = op.id_codigo_servicio
  WHERE ch.id = p_id_caja_cierre
    AND lower(btrim(cs.nombre)) = 'safetypay'
    AND upper(btrim(op.tipo_servicio)) = 'EFECTIVIZACION'
    AND upper(btrim(op.nombre_estado)) = 'PAGADO'
    AND op.id_estado IS DISTINCT FROM 10
    AND (
      op.id_caja_cierre_ingreso = ch.id
      OR (
        op.id_caja_cierre_ingreso IS NULL
        AND op.id_caja_cierre_salida IS NULL
        AND op.id_caja_cierre = ch.id
      )
    )
  ORDER BY op.fecha_deposito_cliente NULLS LAST, op.id;
END;
$$;

REVOKE ALL ON FUNCTION public.f_get_tb_reporte_conciliacion_cierre(bigint)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.f_get_tb_reporte_conciliacion_cierre(bigint)
  TO authenticated;

CREATE TABLE IF NOT EXISTS public.tb_reporte_conciliacion_revision (
  id_caja_cierre bigint NOT NULL REFERENCES public.tb_caja_operativa_cierre(id) ON DELETE CASCADE,
  huella_archivo text NOT NULL CHECK (huella_archivo ~ '^[0-9a-f]{64}$'),
  clave_fila text NOT NULL CHECK (clave_fila ~ '^(cierre|archivo):[1-9][0-9]{0,18}$'),
  revisado_por uuid NOT NULL,
  fecha_revision timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (id_caja_cierre, huella_archivo, clave_fila)
);

ALTER TABLE public.tb_reporte_conciliacion_revision ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.tb_reporte_conciliacion_revision FROM PUBLIC, anon, authenticated, service_role;

-- Con clave guarda la primera revisión de una fila. Sin clave lista las revisiones del archivo.
CREATE OR REPLACE FUNCTION public.f_reporte_conciliacion_revisiones(
  p_id_caja_cierre bigint,
  p_huella_archivo text,
  p_clave_fila text DEFAULT NULL
)
RETURNS TABLE (clave_fila text, fecha_revision timestamptz)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
DECLARE
  v_actor uuid := auth.uid();
BEGIN
  IF v_actor IS NULL OR NOT public.f_private_sistema_es_admin_actual() THEN
    RAISE EXCEPTION 'La revisión requiere un perfil de administración activo.' USING ERRCODE = '42501';
  END IF;

  IF p_huella_archivo IS NULL OR p_huella_archivo !~ '^[0-9a-f]{64}$'
     OR (p_clave_fila IS NOT NULL AND p_clave_fila !~ '^(cierre|archivo):[1-9][0-9]{0,18}$')
     OR NOT EXISTS (
       SELECT 1
       FROM public.tb_caja_operativa_cierre ch
       JOIN public.tb_ruta_operacion_caja rc USING (id_empresa, id_empresa_cuenta_bancaria)
       WHERE ch.id = p_id_caja_cierre AND lower(btrim(rc.ruta)) = 'safetypay'
     ) THEN
    RAISE EXCEPTION 'La referencia de revisión no es válida.' USING ERRCODE = '22023';
  END IF;

  IF p_clave_fila LIKE 'cierre:%' AND NOT EXISTS (
    SELECT 1 FROM public.f_get_tb_reporte_conciliacion_cierre(p_id_caja_cierre) op
    WHERE op.id_operacion::text = split_part(p_clave_fila, ':', 2)
  ) THEN
    RAISE EXCEPTION 'La operación no pertenece al cierre seleccionado.' USING ERRCODE = '22023';
  END IF;

  IF p_clave_fila IS NOT NULL THEN
    INSERT INTO public.tb_reporte_conciliacion_revision (id_caja_cierre, huella_archivo, clave_fila, revisado_por)
    VALUES (p_id_caja_cierre, p_huella_archivo, p_clave_fila, v_actor)
    ON CONFLICT ON CONSTRAINT tb_reporte_conciliacion_revision_pkey DO NOTHING;
  END IF;

  RETURN QUERY
  SELECT r.clave_fila, r.fecha_revision
  FROM public.tb_reporte_conciliacion_revision r
  WHERE r.id_caja_cierre = p_id_caja_cierre AND r.huella_archivo = p_huella_archivo
    AND (p_clave_fila IS NULL OR r.clave_fila = p_clave_fila);
END;
$$;

REVOKE ALL ON FUNCTION public.f_reporte_conciliacion_revisiones(bigint, text, text)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.f_reporte_conciliacion_revisiones(bigint, text, text) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_reporte_conciliacion_revisiones')
ORDER BY n.nspname, p.proname;
