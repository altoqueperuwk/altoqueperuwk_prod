/*
Funcion: f_get_tb_operacion_aviso_solicitudes
Objetivo:
  Consulta ligera para el aviso en tiempo real de la pantalla de bancos: solicitudes
  POS y Pago Deuda del ciclo de caja abierto, para la empresa y cuenta seleccionadas.

Reglas:
  - solo lectura; no modifica funciones ni tablas existentes;
  - exige usuario autenticado y activo;
  - devuelve tambien las ya atendidas (pendiente = false) para que un reinicio no
    se confunda con una solicitud nueva;
  - Pago Deuda usa la fila BANCO (Pendiente o Solicitado); POS solo Solicitado;
  - excluye eliminadas y retenidas.
*/
CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_aviso_solicitudes(
  p_rutas text[],
  p_id_empresa bigint,
  p_id_empresa_cuenta bigint DEFAULT NULL
)
RETURNS TABLE (
  id bigint,
  tipo text,
  dni_cliente text,
  monto numeric,
  pendiente boolean
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  PERFORM public.f_private_conciliacion_usuario();

  RETURN QUERY
  SELECT
    op.id::bigint,
    CASE WHEN LOWER(COALESCE(op.ruta_origen, '')) = 'pos' THEN 'POS' ELSE 'Pago Deuda' END,
    op.dni_cliente::text,
    COALESCE(op.monto_transferencia_cliente, op.monto_deposito_cliente)::numeric,
    CASE
      WHEN LOWER(COALESCE(op.ruta_origen, '')) = 'pos' THEN op.id_estado = 7
      ELSE op.id_estado IN (3, 7)
    END
  FROM public.tb_operacion_proceso op
  WHERE op.ruta_destino = ANY (p_rutas)
    AND op.id_empresa_salida = p_id_empresa
    AND (p_id_empresa_cuenta IS NULL OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta)
    AND op.id_caja_cierre IS NULL
    AND op.id_estado <> 10
    AND COALESCE(op.flag_retenido, false) = false
    AND (
      UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'BANCO'
      OR LOWER(COALESCE(op.ruta_origen, '')) = 'pos'
    )
  ORDER BY op.id;
END;
$$;

REVOKE ALL ON FUNCTION public.f_get_tb_operacion_aviso_solicitudes(text[], bigint, bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_operacion_aviso_solicitudes(text[], bigint, bigint) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';

-- Consulta generadora de DROP FUNCTION (solo funciones de este archivo):
-- SELECT 'DROP FUNCTION IF EXISTS ' || oid::regprocedure || ';'
-- FROM pg_proc
-- WHERE pronamespace = 'public'::regnamespace
--   AND proname IN ('f_get_tb_operacion_aviso_solicitudes');
