-- Enlace automatico de nuevas operaciones SafetyPay registradas por ATC.
-- Dependencias: 01, 03 y 44. Aplicar dentro de una transaccion de despliegue.
-- No modifica RPC de Operaciones, permisos, datos historicos ni reglas de pago.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_atencion_safetypay_insertar()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
BEGIN
  -- En /operaciones/interbank, la pestana SafetyPay usa ruta_origen=safetypay.
  -- Solo la raiz original acredita al creador, nunca una derivada o su gestor.
  IF NEW.id_operacion_padre IS NOT NULL
     OR upper(btrim(coalesce(NEW.tipo_servicio, ''))) <> 'EFECTIVIZACION'
     OR lower(btrim(coalesce(NEW.ruta_origen, ''))) <> 'safetypay' THEN
    RETURN NEW;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id = u.id_estado
    WHERE u.id = NEW.id_usuario
      AND u.auth_user_id = auth.uid()
      AND u.id_rol = 4
      AND upper(btrim(e.nombre)) = 'ACTIVO'
  ) THEN
    RETURN NEW;
  END IF;

  IF NEW.fecha_deposito_cliente IS NULL THEN
    RAISE EXCEPTION 'La operacion SafetyPay de ATC requiere fecha_deposito_cliente para registrar su atencion'
      USING ERRCODE = '23502';
  END IF;

  INSERT INTO public.tb_compensacion_atencion (
    id_operacion_raiz, id_operacion_pagada, id_usuario_asesor,
    fecha_atencion, operacion_snapshot
  ) VALUES (
    -- El pago actualiza esta misma operacion. El ID identifica la fila aunque
    -- todavia este pendiente; la validez se consulta en vivo con el helper de 44.
    NEW.id, NEW.id, NEW.id_usuario, NEW.fecha_deposito_cliente,
    jsonb_build_object(
      'id', NEW.id, 'raiz', NEW.id, 'asesor', NEW.id_usuario,
      'codigo', NEW.codigo_operacion_deposito_cliente,
      'cliente', NEW.nombre_cliente, 'dni', NEW.dni_cliente,
      'servicio', NEW.tipo_servicio, 'monto', NEW.monto_deposito_cliente,
      'fecha', NEW.fecha_deposito_cliente,
      'fuente_fecha', 'FECHA_DEPOSITO_CLIENTE_V1',
      'fuente_vinculo', 'SAFETYPAY_AUTOMATICO_V1',
      'pagada', upper(btrim(coalesce(NEW.nombre_estado, ''))) = 'PAGADO'
    )
  ) ON CONFLICT (id_operacion_raiz) WHERE estado = 'VIGENTE' DO NOTHING;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_atencion_safetypay_insertar()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_compensacion_atencion_safetypay_insertar ON public.tb_operacion_proceso;
CREATE TRIGGER trg_compensacion_atencion_safetypay_insertar
AFTER INSERT ON public.tb_operacion_proceso
FOR EACH ROW
EXECUTE FUNCTION public.f_private_compensacion_atencion_safetypay_insertar();

-- Inventario informativo de la unica funcion nueva; no ejecuta DROP FUNCTION.
SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_atencion_safetypay_insertar')
ORDER BY n.nspname, p.proname;
