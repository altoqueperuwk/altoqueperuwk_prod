-- 01. Filas observadas de la carga masiva
-- Copia de backend_implementacion/38.operaciones_carga_observada.sql. Todo o nada: si algo falla, no se instala nada.
BEGIN;
SET LOCAL lock_timeout = '5s';

-- ============================================================================
-- 38. FILAS OBSERVADAS DE LA CARGA MASIVA
-- Informativo: guarda las filas que no se registraron y quien las resolvio.
-- Solo lee tb_operacion_proceso; no cambia la funcion de carga.
-- Requiere el 37 (f_private_conciliacion_usuario y f_private_conciliacion_codigo).
-- ============================================================================

-- Clave: ruta + cuenta + huella de la linea + repeticion de esa linea en el envio.
CREATE TABLE IF NOT EXISTS public.tb_operacion_carga_observada (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  clave text NOT NULL UNIQUE,
  ruta character varying NOT NULL,
  id_empresa_cuenta bigint NOT NULL,
  nombre_archivo character varying NOT NULL,
  numero_fila integer,
  linea text NOT NULL,
  motivo text NOT NULL,
  dni character varying,
  codigo_operacion character varying,
  monto character varying,
  importe numeric(18,2),
  estado character varying NOT NULL DEFAULT 'PENDIENTE',
  forma_resolucion character varying,
  -- Una fila reabierta por un usuario ya no se resuelve sola.
  reabierta boolean NOT NULL DEFAULT false,
  id_usuario bigint NOT NULL,
  nombre_usuario character varying NOT NULL,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  id_usuario_resuelve bigint,
  nombre_usuario_resuelve character varying,
  fecha_resolucion timestamp with time zone,
  CONSTRAINT tb_operacion_carga_observada_estado_check CHECK (estado IN ('PENDIENTE', 'RESUELTA')),
  CONSTRAINT tb_operacion_carga_observada_forma_check CHECK (forma_resolucion IN ('CHECK', 'AUTOMATICA'))
);

-- Fecha de deposito leida, para precargar el registro manual.
ALTER TABLE public.tb_operacion_carga_observada
  ADD COLUMN IF NOT EXISTS fecha_deposito date;

-- ERROR: no se registro. ADVERTENCIA: se registro con un dato dudoso.
ALTER TABLE public.tb_operacion_carga_observada
  ADD COLUMN IF NOT EXISTS tipo character varying NOT NULL DEFAULT 'ERROR'
  CHECK (tipo IN ('ERROR', 'ADVERTENCIA'));

CREATE INDEX IF NOT EXISTS tb_operacion_carga_observada_cuenta_idx
  ON public.tb_operacion_carga_observada (id_empresa_cuenta, ruta, estado);

-- Solo se accede por las funciones.
ALTER TABLE public.tb_operacion_carga_observada ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.tb_operacion_carga_observada FROM PUBLIC, anon, authenticated;

-- Pendientes de la cuenta y las ultimas 50 resueltas.
CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_carga_observada(
  p_ruta character varying,
  p_id_empresa_cuenta bigint
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_ruta text := LOWER(BTRIM(COALESCE(p_ruta, '')));
BEGIN
  PERFORM public.f_private_conciliacion_usuario();

  RETURN (
    WITH filas AS (
      SELECT o.estado, o.fecha_resolucion, o.fecha_registro, o.numero_fila,
        jsonb_build_object(
          'id', o.id,
          'tipo', o.tipo,
          'archivo', o.nombre_archivo,
          'numero', o.numero_fila,
          'original', o.linea,
          'motivo', o.motivo,
          'dni', COALESCE(o.dni, ''),
          'codigo', COALESCE(o.codigo_operacion, ''),
          'monto', COALESCE(o.monto, ''),
          'fecha', COALESCE(o.fecha_deposito::text, ''),
          'fecha_registro', o.fecha_registro,
          'forma_resolucion', o.forma_resolucion,
          'resuelta_por', o.nombre_usuario_resuelve,
          'fecha_resolucion', o.fecha_resolucion
        ) AS fila
      FROM public.tb_operacion_carga_observada o
      WHERE o.ruta = v_ruta
        AND o.id_empresa_cuenta = p_id_empresa_cuenta
    )
    SELECT jsonb_build_object(
      'pendientes', COALESCE((
        SELECT jsonb_agg(f.fila ORDER BY f.fecha_registro, f.numero_fila)
        FROM filas f
        WHERE f.estado = 'PENDIENTE'
      ), '[]'::jsonb),
      'resueltas', COALESCE((
        SELECT jsonb_agg(r.fila ORDER BY r.fecha_resolucion DESC, r.numero_fila)
        FROM (
          SELECT * FROM filas f WHERE f.estado = 'RESUELTA' ORDER BY f.fecha_resolucion DESC LIMIT 50
        ) r
      ), '[]'::jsonb)
    )
  );
END;
$$;

-- Con p_guardar = false solo informa cuales filas ya se conocen (al cargar el archivo).
-- Con p_guardar = true las registra (al procesar). `filas` responde en el orden recibido.
CREATE OR REPLACE FUNCTION public.f_post_tb_operacion_carga_observada(
  p_ruta character varying,
  p_id_empresa_cuenta bigint,
  p_filas jsonb,
  p_guardar boolean DEFAULT true
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_ruta text := LOWER(BTRIM(COALESCE(p_ruta, '')));
  v_safetypay boolean;
  v_servicio bigint;
  v_banco text;
  v_usuario record;
  v_filas jsonb;
  v_respuesta jsonb;
BEGIN
  SELECT u.id, u.username
  INTO v_usuario
  FROM public.tb_usuario u
  WHERE u.id = public.f_private_conciliacion_usuario();

  IF v_ruta NOT IN ('bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay') THEN
    RAISE EXCEPTION 'Banco no admitido';
  END IF;
  v_safetypay := v_ruta = 'safetypay';

  SELECT cs.id INTO v_servicio
  FROM public.tb_codigo_servicio cs
  WHERE LOWER(BTRIM(cs.nombre)) = v_ruta
  LIMIT 1;

  SELECT LOWER(b.nombre) INTO v_banco
  FROM public.tb_empresa_cuenta_bancaria ecb
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  WHERE ecb.id = p_id_empresa_cuenta;

  IF v_servicio IS NULL OR v_banco IS NULL THEN
    RAISE EXCEPTION 'No se encontro la cuenta o el servicio del banco';
  END IF;

  IF NOT v_safetypay AND v_banco <> v_ruta THEN
    RAISE EXCEPTION 'La cuenta no corresponde al banco seleccionado';
  END IF;

  IF jsonb_typeof(p_filas) IS DISTINCT FROM 'array' OR jsonb_array_length(p_filas) > 5000 THEN
    RAISE EXCEPTION 'Se admiten hasta 5000 filas observadas';
  END IF;

  -- Las filas sin linea (archivo danado, error de toda la carga) no tienen clave.
  SELECT COALESCE(jsonb_agg(
    t.f || jsonb_build_object('clave', CASE WHEN COALESCE(t.f ->> 'original', '') <> '' THEN
      CONCAT_WS('|', v_ruta, p_id_empresa_cuenta, md5(t.f ->> 'original'), t.repeticion) END)
    ORDER BY t.orden), '[]'::jsonb)
  INTO v_filas
  FROM (
    SELECT x.f, x.orden,
      ROW_NUMBER() OVER (PARTITION BY x.f ->> 'original' ORDER BY x.orden) AS repeticion
    FROM jsonb_array_elements(p_filas) WITH ORDINALITY AS x(f, orden)
  ) t;

  IF COALESCE(p_guardar, true) THEN
    INSERT INTO public.tb_operacion_carga_observada (
      clave, ruta, id_empresa_cuenta, nombre_archivo, numero_fila, linea, motivo,
      dni, codigo_operacion, monto, importe, fecha_deposito, tipo, id_usuario, nombre_usuario
    )
    SELECT
      f ->> 'clave', v_ruta, p_id_empresa_cuenta, COALESCE(NULLIF(f ->> 'archivo', ''), 'Archivo sin nombre'),
      (f ->> 'numero')::integer, f ->> 'original', COALESCE(NULLIF(f ->> 'motivo', ''), 'No se pudo registrar'),
      NULLIF(f ->> 'dni', ''), NULLIF(BTRIM(f ->> 'codigo'), ''), NULLIF(f ->> 'monto', ''),
      ROUND((f ->> 'importe')::numeric, 2),
      CASE WHEN f ->> 'fecha' ~ '^\d{4}-\d{2}-\d{2}$' THEN (f ->> 'fecha')::date END,
      CASE WHEN f ->> 'tipo' = 'ADVERTENCIA' THEN 'ADVERTENCIA' ELSE 'ERROR' END,
      v_usuario.id, v_usuario.username
    FROM jsonb_array_elements(v_filas) f
    WHERE f ->> 'clave' IS NOT NULL
    ON CONFLICT (clave) DO UPDATE SET
      nombre_archivo = EXCLUDED.nombre_archivo,
      numero_fila = EXCLUDED.numero_fila,
      motivo = EXCLUDED.motivo,
      dni = EXCLUDED.dni,
      codigo_operacion = EXCLUDED.codigo_operacion,
      monto = EXCLUDED.monto,
      importe = EXCLUDED.importe,
      fecha_deposito = EXCLUDED.fecha_deposito,
      tipo = EXCLUDED.tipo;

    -- Si la operacion ya existe (la registraron aparte), la fila se resuelve sola.
    UPDATE public.tb_operacion_carga_observada p
    SET estado = 'RESUELTA',
        forma_resolucion = 'AUTOMATICA',
        id_usuario_resuelve = v_usuario.id,
        nombre_usuario_resuelve = v_usuario.username,
        fecha_resolucion = now()
    WHERE p.ruta = v_ruta
      AND p.id_empresa_cuenta = p_id_empresa_cuenta
      AND p.estado = 'PENDIENTE'
      -- Una advertencia ya tiene su operacion: la revisa una persona.
      AND p.tipo = 'ERROR'
      AND NOT p.reabierta
      AND p.codigo_operacion IS NOT NULL
      AND p.importe > 0
      AND EXISTS (
        SELECT 1
        FROM public.tb_operacion_proceso o
        LEFT JOIN public.tb_operacion_carga_excel c ON c.id = o.id_carga_excel
        WHERE o.id_codigo_servicio = v_servicio
          AND ROUND(COALESCE(o.monto_deposito_cliente, 0), 2) = p.importe
          AND o.id_estado IS DISTINCT FROM 10
          -- Mismo rango de 7 dias con el que la carga descarta duplicados.
          AND o.fecha_registro >= p.fecha_registro - INTERVAL '7 days'
          AND public.f_private_conciliacion_codigo(o.codigo_operacion_deposito_cliente, v_safetypay)
            = public.f_private_conciliacion_codigo(p.codigo_operacion, v_safetypay)
          AND COALESCE(c.id_empresa_cuenta_ingreso, o.id_empresa_cuenta_ingreso) = p_id_empresa_cuenta
      );
  END IF;

  v_respuesta := public.f_get_tb_operacion_carga_observada(v_ruta, p_id_empresa_cuenta);

  -- Estado actual de cada fila enviada, en el mismo orden.
  RETURN v_respuesta || jsonb_build_object('filas', COALESCE((
    SELECT jsonb_agg(
      jsonb_build_object('id', o.id, 'resuelta', COALESCE(o.estado = 'RESUELTA', false))
      ORDER BY t.orden)
    FROM jsonb_array_elements(v_filas) WITH ORDINALITY AS t(f, orden)
    LEFT JOIN public.tb_operacion_carga_observada o ON o.clave = t.f ->> 'clave'
  ), '[]'::jsonb));
END;
$$;

-- Marca como resuelta o reabre una fila.
CREATE OR REPLACE FUNCTION public.f_post_tb_operacion_carga_observada_estado(
  p_id bigint,
  p_resuelta boolean
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_usuario record;
  v_fila record;
BEGIN
  SELECT u.id, u.username
  INTO v_usuario
  FROM public.tb_usuario u
  WHERE u.id = public.f_private_conciliacion_usuario();

  UPDATE public.tb_operacion_carga_observada
  SET estado = CASE WHEN p_resuelta THEN 'RESUELTA' ELSE 'PENDIENTE' END,
      forma_resolucion = CASE WHEN p_resuelta THEN 'CHECK' END,
      reabierta = NOT p_resuelta,
      id_usuario_resuelve = CASE WHEN p_resuelta THEN v_usuario.id END,
      nombre_usuario_resuelve = CASE WHEN p_resuelta THEN v_usuario.username END,
      fecha_resolucion = CASE WHEN p_resuelta THEN now() END
  WHERE id = p_id
  RETURNING ruta, id_empresa_cuenta INTO v_fila;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No se encontro la fila observada';
  END IF;

  RETURN public.f_get_tb_operacion_carga_observada(v_fila.ruta, v_fila.id_empresa_cuenta);
END;
$$;

REVOKE ALL ON FUNCTION public.f_get_tb_operacion_carga_observada(character varying, bigint) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.f_post_tb_operacion_carga_observada(character varying, bigint, jsonb, boolean) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.f_post_tb_operacion_carga_observada_estado(bigint, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_operacion_carga_observada(character varying, bigint) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.f_post_tb_operacion_carga_observada(character varying, bigint, jsonb, boolean) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.f_post_tb_operacion_carga_observada_estado(bigint, boolean) TO authenticated, service_role;

-- Consulta generadora de DROP FUNCTION (solo funciones de este archivo):
-- SELECT 'DROP FUNCTION IF EXISTS ' || oid::regprocedure || ';'
-- FROM pg_proc
-- WHERE pronamespace = 'public'::regnamespace
--   AND proname IN ('f_get_tb_operacion_carga_observada', 'f_post_tb_operacion_carga_observada',
--     'f_post_tb_operacion_carga_observada_estado');

NOTIFY pgrst, 'reload schema';
COMMIT;
