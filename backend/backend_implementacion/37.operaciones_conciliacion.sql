-- ============================================================================
-- 37. CONCILIACION DE ARCHIVOS BANCARIOS CONTRA OPERACIONES
-- Informativo: solo lee tb_operacion_proceso; no crea, modifica ni paga nada.
-- ============================================================================

-- Cada archivo subido, con la foto de su resultado (historial).
CREATE TABLE IF NOT EXISTS public.tb_operacion_conciliacion (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  ruta character varying NOT NULL,
  id_empresa_cuenta bigint NOT NULL,
  id_empresa bigint NOT NULL,
  nombre_empresa character varying NOT NULL,
  id_banco bigint NOT NULL,
  nombre_banco character varying NOT NULL,
  nombre_archivo character varying NOT NULL,
  controles jsonb NOT NULL DEFAULT '[]'::jsonb,
  resumen jsonb NOT NULL DEFAULT '{}'::jsonb,
  filas jsonb NOT NULL DEFAULT '[]'::jsonb,
  sistema jsonb NOT NULL DEFAULT '[]'::jsonb,
  id_usuario bigint NOT NULL,
  nombre_usuario character varying NOT NULL,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now()
);

-- Archivos de un ZIP que no se pudieron leer.
ALTER TABLE public.tb_operacion_conciliacion
  ADD COLUMN IF NOT EXISTS avisos jsonb NOT NULL DEFAULT '[]'::jsonb;

CREATE INDEX IF NOT EXISTS tb_operacion_conciliacion_cuenta_idx
  ON public.tb_operacion_conciliacion (id_empresa_cuenta, fecha_registro DESC);

-- Una fila unica por trama: volver a subir el archivo actualiza, no duplica.
-- id_operacion no lleva FK a proposito: el rollback de una carga Excel borra
-- operaciones y la conciliacion no debe impedirlo.
CREATE TABLE IF NOT EXISTS public.tb_operacion_conciliacion_fila (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  clave text NOT NULL,
  id_conciliacion bigint NOT NULL REFERENCES public.tb_operacion_conciliacion(id),
  id_empresa_cuenta bigint NOT NULL,
  fecha_deposito date NOT NULL,
  codigo_operacion character varying NOT NULL,
  monto numeric(18,2) NOT NULL,
  repeticion integer NOT NULL,
  dni character varying,
  nombre_archivo character varying NOT NULL,
  numero_fila integer NOT NULL,
  trama text NOT NULL,
  resultado character varying NOT NULL,
  motivo text,
  id_operacion bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  fecha_actualizacion timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_operacion_conciliacion_fila_clave_uk UNIQUE (clave),
  CONSTRAINT tb_operacion_conciliacion_fila_resultado_check
    CHECK (resultado IN ('VALIDADA', 'REVISAR', 'NO_ENCONTRADA'))
);

-- Cada operacion valida una sola fila.
CREATE UNIQUE INDEX IF NOT EXISTS tb_operacion_conciliacion_fila_operacion_uidx
  ON public.tb_operacion_conciliacion_fila (id_operacion)
  WHERE resultado = 'VALIDADA';

-- Filas que un usuario confirmo como resueltas (error de lectura o no registrada).
-- La clave es cuenta + trama + repeticion de esa trama; asi, al volver a cargar el
-- mismo archivo, la fila ya sale validada sin tocar la trama.
CREATE TABLE IF NOT EXISTS public.tb_operacion_conciliacion_confirmacion (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  clave text NOT NULL UNIQUE,
  id_empresa_cuenta bigint NOT NULL,
  id_usuario bigint NOT NULL,
  nombre_usuario character varying NOT NULL,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now()
);
ALTER TABLE public.tb_operacion_conciliacion_confirmacion ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.tb_operacion_conciliacion_confirmacion FROM PUBLIC, anon, authenticated;

-- Solo se accede por las funciones.
ALTER TABLE public.tb_operacion_conciliacion ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tb_operacion_conciliacion_fila ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.tb_operacion_conciliacion FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.tb_operacion_conciliacion_fila FROM PUBLIC, anon, authenticated;

-- Misma comparacion de codigo que la carga: SafetyPay ignora ceros a la izquierda.
CREATE OR REPLACE FUNCTION public.f_private_conciliacion_codigo(p_codigo text, p_safetypay boolean)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$
  SELECT CASE
    WHEN p_safetypay AND BTRIM(COALESCE(p_codigo, '')) ~ '^[0-9]+$'
      THEN COALESCE(NULLIF(LTRIM(BTRIM(p_codigo), '0'), ''), '0')
    ELSE UPPER(BTRIM(COALESCE(p_codigo, '')))
  END;
$$;

-- Dia de deposito: hora de Lima. Si el archivo traia la hora junto a la fecha,
-- la carga la guarda tal cual (UTC), asi que ese dia tambien es valido.
CREATE OR REPLACE FUNCTION public.f_private_conciliacion_mismo_dia(
  p_deposito timestamp with time zone,
  p_fecha date,
  p_con_hora boolean
)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$
  SELECT COALESCE(
    (p_deposito AT TIME ZONE 'America/Lima')::date = p_fecha
      OR (p_con_hora AND (p_deposito AT TIME ZONE 'UTC')::date = p_fecha),
    false
  );
$$;

CREATE OR REPLACE FUNCTION public.f_private_conciliacion_usuario()
RETURNS bigint
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_id bigint;
BEGIN
  SELECT u.id
  INTO v_id
  FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id = u.id_estado
  WHERE UPPER(BTRIM(e.nombre)) = 'ACTIVO'
    AND (
      u.auth_user_id = auth.uid()
      OR (u.auth_user_id IS NULL AND LOWER(u.email) = LOWER(auth.jwt() ->> 'email'))
    )
  ORDER BY (u.auth_user_id = auth.uid()) DESC NULLS LAST, u.id
  LIMIT 1;

  IF v_id IS NULL THEN
    RAISE EXCEPTION 'No se pudo validar el usuario autenticado';
  END IF;

  RETURN v_id;
END;
$$;

-- La firma anterior no recibia los avisos.
DROP FUNCTION IF EXISTS public.f_post_tb_operacion_conciliacion(character varying, bigint, character varying, jsonb, jsonb);

CREATE OR REPLACE FUNCTION public.f_post_tb_operacion_conciliacion(
  p_ruta character varying,
  p_id_empresa_cuenta bigint,
  p_nombre_archivo character varying,
  p_filas jsonb,
  p_controles jsonb DEFAULT '[]'::jsonb,
  p_avisos jsonb DEFAULT '[]'::jsonb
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
  v_usuario record;
  v_cuenta record;
  v_filas jsonb;
  v_fila jsonb;
  v_indice integer;
  v_operacion record;
  v_usadas bigint[] := '{}';
  v_claves text[];
  v_conciliacion bigint;
  v_sistema jsonb;
  v_resumen jsonb;
BEGIN
  SELECT u.id, u.username
  INTO v_usuario
  FROM public.tb_usuario u
  WHERE u.id = public.f_private_conciliacion_usuario();

  IF v_ruta NOT IN ('bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay') THEN
    RAISE EXCEPTION 'Banco no admitido para conciliar';
  END IF;
  v_safetypay := v_ruta = 'safetypay';

  SELECT cs.id INTO v_servicio
  FROM public.tb_codigo_servicio cs
  WHERE LOWER(BTRIM(cs.nombre)) = v_ruta
  LIMIT 1;

  SELECT ecb.id, ecb.id_empresa, e.nombre AS empresa, ecb.id_banco, b.nombre AS banco
  INTO v_cuenta
  FROM public.tb_empresa_cuenta_bancaria ecb
  JOIN public.tb_empresa e ON e.id = ecb.id_empresa
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  WHERE ecb.id = p_id_empresa_cuenta;

  IF v_servicio IS NULL OR v_cuenta.id IS NULL THEN
    RAISE EXCEPTION 'No se encontro la cuenta o el servicio del banco';
  END IF;

  IF NOT v_safetypay AND LOWER(v_cuenta.banco) <> v_ruta THEN
    RAISE EXCEPTION 'La cuenta no corresponde al banco seleccionado';
  END IF;

  IF jsonb_typeof(p_filas) IS DISTINCT FROM 'array'
     OR jsonb_array_length(p_filas) NOT BETWEEN 1 AND 20000 THEN
    RAISE EXCEPTION 'El archivo debe tener entre 1 y 20000 filas';
  END IF;

  -- Dos usuarios conciliando la misma cuenta no deben repartirse una operacion.
  PERFORM pg_advisory_xact_lock(hashtextextended('conciliacion|' || v_cuenta.id::text, 0));

  -- Normaliza las filas y asigna la clave: cuenta, dia, codigo, monto y repeticion.
  WITH entrada AS (
    SELECT
      t.orden,
      t.f ->> 'archivo' AS archivo,
      (t.f ->> 'numero')::integer AS numero,
      COALESCE(t.f ->> 'original', '') AS original,
      NULLIF(t.f ->> 'dni', '') AS dni,
      public.f_private_conciliacion_codigo(t.f ->> 'codigo', v_safetypay) AS codigo,
      ROUND((t.f ->> 'monto')::numeric, 2) AS monto,
      (t.f ->> 'fecha')::date AS fecha,
      COALESCE((t.f ->> 'conHora')::boolean, false) AS con_hora,
      t.f ->> 'motivo' AS motivo,
      COALESCE(t.f ->> 'estado', '') = 'LEIDA'
        AND BTRIM(COALESCE(t.f ->> 'codigo', '')) <> ''
        AND (t.f ->> 'monto') IS NOT NULL
        AND (t.f ->> 'fecha') IS NOT NULL AS leida
    FROM jsonb_array_elements(p_filas) WITH ORDINALITY AS t(f, orden)
  ), numerada AS (
    SELECT x.*,
      ROW_NUMBER() OVER (PARTITION BY x.leida, x.fecha, x.codigo, x.monto ORDER BY x.orden) AS repeticion
    FROM entrada x
  )
  SELECT jsonb_agg(jsonb_build_object(
      'archivo', n.archivo,
      'numero', n.numero,
      'original', n.original,
      'dni', n.dni,
      'codigo', NULLIF(n.codigo, ''),
      'monto', n.monto,
      'fecha', n.fecha,
      'con_hora', n.con_hora,
      'repeticion', n.repeticion,
      'clave', CASE WHEN n.leida THEN CONCAT_WS('|', v_cuenta.id, n.fecha, n.codigo, n.monto, n.repeticion) END,
      'resultado', CASE WHEN n.leida THEN NULL ELSE 'NO_LEIDA' END,
      'motivo', CASE WHEN n.leida THEN NULL ELSE COALESCE(n.motivo, 'Datos incompletos') END,
      'id_operacion', NULL
    ) ORDER BY n.orden)
  INTO v_filas
  FROM numerada n;

  SELECT COALESCE(array_agg(f ->> 'clave'), '{}')
  INTO v_claves
  FROM jsonb_array_elements(v_filas) f
  WHERE f ->> 'clave' IS NOT NULL;

  -- Operaciones que ya validan filas de otros archivos.
  SELECT COALESCE(array_agg(cf.id_operacion), '{}')
  INTO v_usadas
  FROM public.tb_operacion_conciliacion_fila cf
  WHERE cf.resultado = 'VALIDADA'
    AND cf.id_operacion IS NOT NULL
    AND cf.clave <> ALL (v_claves);

  -- Primero las marcas que ya existian, despues las coincidencias nuevas.
  FOR v_indice IN 0 .. jsonb_array_length(v_filas) - 1 LOOP
    v_fila := v_filas -> v_indice;
    CONTINUE WHEN v_fila ->> 'clave' IS NULL;

    SELECT o.id INTO v_operacion
    FROM public.tb_operacion_conciliacion_fila cf
    JOIN public.tb_operacion_proceso o ON o.id = cf.id_operacion
    LEFT JOIN public.tb_operacion_carga_excel c ON c.id = o.id_carga_excel
    WHERE cf.clave = v_fila ->> 'clave'
      AND cf.resultado = 'VALIDADA'
      AND o.id_codigo_servicio = v_servicio
      AND COALESCE(c.id_empresa_cuenta_ingreso, o.id_empresa_cuenta_ingreso) = v_cuenta.id
      AND public.f_private_conciliacion_codigo(o.codigo_operacion_deposito_cliente, v_safetypay) = v_fila ->> 'codigo'
      AND ROUND(COALESCE(o.monto_deposito_cliente, 0), 2) = (v_fila ->> 'monto')::numeric
      AND public.f_private_conciliacion_mismo_dia(
        o.fecha_deposito_cliente, (v_fila ->> 'fecha')::date, (v_fila ->> 'con_hora')::boolean)
      AND o.id <> ALL (v_usadas);

    IF FOUND THEN
      v_usadas := v_usadas || v_operacion.id;
      v_filas := jsonb_set(v_filas, ARRAY[v_indice::text], v_fila || jsonb_build_object(
        'resultado', 'VALIDADA', 'id_operacion', v_operacion.id));
    END IF;
  END LOOP;

  FOR v_indice IN 0 .. jsonb_array_length(v_filas) - 1 LOOP
    v_fila := v_filas -> v_indice;
    CONTINUE WHEN v_fila ->> 'clave' IS NULL OR v_fila ->> 'resultado' IS NOT NULL;

    SELECT o.id INTO v_operacion
    FROM public.tb_operacion_proceso o
    LEFT JOIN public.tb_operacion_carga_excel c ON c.id = o.id_carga_excel
    WHERE o.id_codigo_servicio = v_servicio
      AND ROUND(COALESCE(o.monto_deposito_cliente, 0), 2) = (v_fila ->> 'monto')::numeric
      AND o.fecha_deposito_cliente >= (v_fila ->> 'fecha')::date - 1
      AND o.fecha_deposito_cliente < (v_fila ->> 'fecha')::date + 2
      AND public.f_private_conciliacion_codigo(o.codigo_operacion_deposito_cliente, v_safetypay) = v_fila ->> 'codigo'
      AND public.f_private_conciliacion_mismo_dia(
        o.fecha_deposito_cliente, (v_fila ->> 'fecha')::date, (v_fila ->> 'con_hora')::boolean)
      AND COALESCE(c.id_empresa_cuenta_ingreso, o.id_empresa_cuenta_ingreso) = v_cuenta.id
      AND o.id <> ALL (v_usadas)
    ORDER BY (o.id_estado = 10) NULLS FIRST, o.id
    LIMIT 1;

    IF FOUND THEN
      v_usadas := v_usadas || v_operacion.id;
      v_filas := jsonb_set(v_filas, ARRAY[v_indice::text], v_fila || jsonb_build_object(
        'resultado', 'VALIDADA', 'id_operacion', v_operacion.id));
    END IF;
  END LOOP;

  -- Lo que no valida: otra fecha u otra cuenta (revisar), o no esta en el sistema.
  FOR v_indice IN 0 .. jsonb_array_length(v_filas) - 1 LOOP
    v_fila := v_filas -> v_indice;
    CONTINUE WHEN v_fila ->> 'clave' IS NULL OR v_fila ->> 'resultado' IS NOT NULL;

    SELECT
      o.id,
      o.id = ANY (v_usadas) AS usada,
      COALESCE(c.id_empresa_cuenta_ingreso, o.id_empresa_cuenta_ingreso) = v_cuenta.id AS misma_cuenta,
      public.f_private_conciliacion_mismo_dia(
        o.fecha_deposito_cliente, (v_fila ->> 'fecha')::date, (v_fila ->> 'con_hora')::boolean) AS mismo_dia,
      TO_CHAR(o.fecha_deposito_cliente AT TIME ZONE 'America/Lima', 'DD/MM/YYYY') AS dia,
      COALESCE(c.nombre_empresa_ingreso, o.nombre_empresa_ingreso, 'sin empresa') AS empresa
    INTO v_operacion
    FROM public.tb_operacion_proceso o
    LEFT JOIN public.tb_operacion_carga_excel c ON c.id = o.id_carga_excel
    WHERE o.id_codigo_servicio = v_servicio
      AND ROUND(COALESCE(o.monto_deposito_cliente, 0), 2) = (v_fila ->> 'monto')::numeric
      -- Mismo rango de 7 dias con el que la carga descarta duplicados.
      AND o.fecha_deposito_cliente >= (v_fila ->> 'fecha')::date - 7
      AND o.fecha_deposito_cliente < (v_fila ->> 'fecha')::date + 8
      AND public.f_private_conciliacion_codigo(o.codigo_operacion_deposito_cliente, v_safetypay) = v_fila ->> 'codigo'
    -- Primero las que aun no validan otra fila; despues la mas cercana.
    ORDER BY 2, 4 DESC, 3 DESC,
      ABS((o.fecha_deposito_cliente AT TIME ZONE 'America/Lima')::date - (v_fila ->> 'fecha')::date),
      o.id
    LIMIT 1;

    IF NOT FOUND THEN
      v_fila := v_fila || jsonb_build_object('resultado', 'NO_ENCONTRADA',
        'motivo', 'Sin operación');
    ELSIF v_operacion.usada THEN
      v_fila := v_fila || jsonb_build_object('resultado', 'NO_ENCONTRADA',
        'motivo', 'Depósito repetido',
        'id_operacion', v_operacion.id);
    ELSE
      v_fila := v_fila || jsonb_build_object('resultado', 'REVISAR',
        'motivo', CASE
          WHEN v_operacion.misma_cuenta THEN 'Otra fecha: ' || v_operacion.dia
          ELSE 'Otra cuenta: ' || v_operacion.empresa
        END,
        'id_operacion', v_operacion.id);
    END IF;
    v_filas := jsonb_set(v_filas, ARRAY[v_indice::text], v_fila);
  END LOOP;

  -- Filas que un usuario ya confirmo como resueltas en una carga anterior.
  SELECT jsonb_agg(
    CASE WHEN t.f ->> 'resultado' IN ('NO_ENCONTRADA', 'NO_LEIDA') AND cc.id IS NOT NULL
      THEN t.f || jsonb_build_object(
        'resultado', 'VALIDADA',
        'motivo', 'Confirmado por ' || cc.nombre_usuario,
        'id_operacion', NULL,
        'confirmada', true)
      ELSE t.f END
    ORDER BY t.orden)
  INTO v_filas
  FROM (
    SELECT x.f, x.orden,
      CASE WHEN COALESCE(x.f ->> 'original', '') <> '' THEN
        CONCAT_WS('|', v_cuenta.id, md5(x.f ->> 'original'),
          ROW_NUMBER() OVER (PARTITION BY x.f ->> 'original' ORDER BY x.orden))
      END AS ck
    FROM jsonb_array_elements(v_filas) WITH ORDINALITY AS x(f, orden)
  ) t
  LEFT JOIN public.tb_operacion_conciliacion_confirmacion cc ON cc.clave = t.ck;

  -- Datos de la operacion enlazada, tal como esta hoy.
  SELECT jsonb_agg(
    t.f || jsonb_build_object('operacion', CASE WHEN o.id IS NULL THEN NULL ELSE jsonb_build_object(
      'id', o.id,
      'flujo', CASE
        WHEN o.flag_derivado THEN 'Derivado'
        WHEN LOWER(o.ruta_origen) = 'pos' OR UPPER(o.tipo_servicio) = 'POS' THEN 'POS'
        WHEN UPPER(o.tipo_servicio) = 'PAGO DEUDA' THEN 'Pago Deuda'
        ELSE 'Efectivizacion'
      END,
      'estado', o.nombre_estado,
      'fecha_deposito', o.fecha_deposito_cliente,
      'empresa', COALESCE(c.nombre_empresa_ingreso, o.nombre_empresa_ingreso),
      'cliente', o.nombre_cliente,
      'dni', o.dni_cliente,
      'eliminada', COALESCE(o.id_estado = 10, false),
      'directo_caja', COALESCE(o.tipo_flujo_pago_deuda = 'DIRECTO_CAJA', false),
      'derivada', COALESCE(o.flag_derivado, false)
    ) END)
    ORDER BY t.orden)
  INTO v_filas
  FROM jsonb_array_elements(v_filas) WITH ORDINALITY AS t(f, orden)
  LEFT JOIN public.tb_operacion_proceso o ON o.id = (t.f ->> 'id_operacion')::bigint
  LEFT JOIN public.tb_operacion_carga_excel c ON c.id = o.id_carga_excel;

  SELECT jsonb_build_object(
    'total', COUNT(*),
    'validadas', COUNT(*) FILTER (WHERE f ->> 'resultado' = 'VALIDADA'),
    'revisar', COUNT(*) FILTER (WHERE f ->> 'resultado' = 'REVISAR'),
    'no_encontradas', COUNT(*) FILTER (WHERE f ->> 'resultado' = 'NO_ENCONTRADA'),
    'no_leidas', COUNT(*) FILTER (WHERE f ->> 'resultado' = 'NO_LEIDA')
  )
  INTO v_resumen
  FROM jsonb_array_elements(v_filas) f;

  INSERT INTO public.tb_operacion_conciliacion (
    ruta, id_empresa_cuenta, id_empresa, nombre_empresa, id_banco, nombre_banco,
    nombre_archivo, controles, avisos, resumen, id_usuario, nombre_usuario
  )
  VALUES (
    v_ruta, v_cuenta.id, v_cuenta.id_empresa, v_cuenta.empresa, v_cuenta.id_banco, v_cuenta.banco,
    COALESCE(NULLIF(BTRIM(p_nombre_archivo), ''), 'Archivo sin nombre'),
    COALESCE(p_controles, '[]'::jsonb), COALESCE(p_avisos, '[]'::jsonb), v_resumen, v_usuario.id, v_usuario.username
  )
  RETURNING id INTO v_conciliacion;

  -- Libera las marcas de estas claves antes de reescribirlas (indice unico).
  UPDATE public.tb_operacion_conciliacion_fila
  SET resultado = 'NO_ENCONTRADA', id_operacion = NULL
  WHERE clave = ANY (v_claves);

  INSERT INTO public.tb_operacion_conciliacion_fila (
    clave, id_conciliacion, id_empresa_cuenta, fecha_deposito, codigo_operacion, monto,
    repeticion, dni, nombre_archivo, numero_fila, trama, resultado, motivo, id_operacion
  )
  SELECT
    f ->> 'clave', v_conciliacion, v_cuenta.id, (f ->> 'fecha')::date, f ->> 'codigo', (f ->> 'monto')::numeric,
    (f ->> 'repeticion')::integer, f ->> 'dni', COALESCE(f ->> 'archivo', ''), (f ->> 'numero')::integer,
    f ->> 'original', f ->> 'resultado', f ->> 'motivo', (f ->> 'id_operacion')::bigint
  FROM jsonb_array_elements(v_filas) f
  WHERE f ->> 'clave' IS NOT NULL
  ON CONFLICT (clave) DO UPDATE SET
    id_conciliacion = EXCLUDED.id_conciliacion,
    dni = EXCLUDED.dni,
    nombre_archivo = EXCLUDED.nombre_archivo,
    numero_fila = EXCLUDED.numero_fila,
    trama = EXCLUDED.trama,
    resultado = EXCLUDED.resultado,
    motivo = EXCLUDED.motivo,
    id_operacion = EXCLUDED.id_operacion,
    fecha_actualizacion = now();

  -- Sentido inverso: operaciones de la cuenta en las fechas del archivo.
  WITH fechas AS (
    SELECT DISTINCT (f ->> 'fecha')::date AS fecha, (f ->> 'con_hora')::boolean AS con_hora
    FROM jsonb_array_elements(v_filas) f
    WHERE f ->> 'clave' IS NOT NULL
  ), operaciones AS (
    SELECT o.*
    FROM public.tb_operacion_proceso o
    LEFT JOIN public.tb_operacion_carga_excel c ON c.id = o.id_carga_excel
    WHERE o.id_codigo_servicio = v_servicio
      AND COALESCE(c.id_empresa_cuenta_ingreso, o.id_empresa_cuenta_ingreso) = v_cuenta.id
      AND EXISTS (
        SELECT 1 FROM fechas d
        WHERE public.f_private_conciliacion_mismo_dia(o.fecha_deposito_cliente, d.fecha, d.con_hora)
      )
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
      'id', o.id,
      'flujo', CASE
        WHEN o.flag_derivado THEN 'Derivado'
        WHEN LOWER(o.ruta_origen) = 'pos' OR UPPER(o.tipo_servicio) = 'POS' THEN 'POS'
        WHEN UPPER(o.tipo_servicio) = 'PAGO DEUDA' THEN 'Pago Deuda'
        ELSE 'Efectivizacion'
      END,
      'fecha_deposito', o.fecha_deposito_cliente,
      'codigo', o.codigo_operacion_deposito_cliente,
      'monto', o.monto_deposito_cliente,
      'dni', o.dni_cliente,
      'cliente', o.nombre_cliente,
      'estado', o.nombre_estado,
      'eliminada', COALESCE(o.id_estado = 10, false),
      'directo_caja', COALESCE(o.tipo_flujo_pago_deuda = 'DIRECTO_CAJA', false),
      'derivada', COALESCE(o.flag_derivado, false),
      'validacion', CASE WHEN cf.id IS NULL THEN NULL
        ELSE jsonb_build_object('archivo', cf.nombre_archivo, 'fila', cf.numero_fila) END
    ) ORDER BY o.fecha_deposito_cliente, o.id), '[]'::jsonb)
  INTO v_sistema
  FROM operaciones o
  LEFT JOIN public.tb_operacion_conciliacion_fila cf
    ON cf.id_operacion = o.id AND cf.resultado = 'VALIDADA';

  UPDATE public.tb_operacion_conciliacion
  SET filas = v_filas, sistema = v_sistema
  WHERE id = v_conciliacion;

  RETURN jsonb_build_object(
    'id', v_conciliacion,
    'fecha_registro', now(),
    'resumen', v_resumen,
    'filas', v_filas,
    'sistema', v_sistema
  );
END;
$$;

-- Ultimas conciliaciones de una cuenta, sin el detalle.
CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_conciliacion_historial(
  p_ruta character varying,
  p_id_empresa_cuenta bigint
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
BEGIN
  PERFORM public.f_private_conciliacion_usuario();

  RETURN (
    SELECT COALESCE(jsonb_agg(to_jsonb(h) ORDER BY h.id DESC), '[]'::jsonb)
    FROM (
      SELECT c.id, c.nombre_archivo, c.nombre_usuario, c.fecha_registro, c.resumen
      FROM public.tb_operacion_conciliacion c
      WHERE c.ruta = LOWER(BTRIM(p_ruta))
        AND c.id_empresa_cuenta = p_id_empresa_cuenta
      ORDER BY c.id DESC
      LIMIT 50
    ) h
  );
END;
$$;

-- Foto guardada de una conciliacion.
CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_conciliacion(p_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_resultado jsonb;
BEGIN
  PERFORM public.f_private_conciliacion_usuario();

  SELECT jsonb_build_object(
    'id', c.id,
    'resumen', c.resumen,
    'filas', c.filas,
    'sistema', c.sistema,
    'controles', c.controles,
    'avisos', c.avisos,
    'nombre_archivo', c.nombre_archivo,
    'nombre_usuario', c.nombre_usuario,
    'fecha_registro', c.fecha_registro
  )
  INTO v_resultado
  FROM public.tb_operacion_conciliacion c
  WHERE c.id = p_id;

  IF v_resultado IS NULL THEN
    RAISE EXCEPTION 'No se encontro la conciliacion';
  END IF;

  RETURN v_resultado;
END;
$$;

-- Confirma que una fila (no registrada o con error de lectura) ya se resolvio.
-- No cambia la trama: guarda la marca para que la proxima carga la valide.
CREATE OR REPLACE FUNCTION public.f_post_tb_operacion_conciliacion_confirmar(
  p_id bigint,
  p_numero integer
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_usuario record;
  v_conciliacion record;
  v_filas jsonb;
  v_fila jsonb;
  v_indice integer;
  v_posicion integer;
  v_repeticion integer;
  v_clave text;
  v_resumen jsonb;
BEGIN
  SELECT u.id, u.username
  INTO v_usuario
  FROM public.tb_usuario u
  WHERE u.id = public.f_private_conciliacion_usuario();

  SELECT c.id, c.id_empresa_cuenta, c.filas
  INTO v_conciliacion
  FROM public.tb_operacion_conciliacion c
  WHERE c.id = p_id
  FOR UPDATE;

  IF v_conciliacion.id IS NULL THEN
    RAISE EXCEPTION 'No se encontro la conciliacion';
  END IF;

  v_filas := v_conciliacion.filas;

  FOR v_indice IN 0 .. jsonb_array_length(v_filas) - 1 LOOP
    IF (v_filas -> v_indice ->> 'numero')::integer = p_numero THEN
      v_posicion := v_indice;
      EXIT;
    END IF;
  END LOOP;

  IF v_posicion IS NULL THEN
    RAISE EXCEPTION 'No se encontro la fila del archivo';
  END IF;

  v_fila := v_filas -> v_posicion;

  IF v_fila ->> 'resultado' NOT IN ('NO_ENCONTRADA', 'NO_LEIDA') THEN
    RAISE EXCEPTION 'Solo se confirman filas no registradas o con error de lectura';
  END IF;

  IF COALESCE(v_fila ->> 'original', '') = '' THEN
    RAISE EXCEPTION 'La fila no tiene trama para confirmar';
  END IF;

  -- Repeticion de la misma trama dentro del archivo (igual que al cargar).
  SELECT COUNT(*) INTO v_repeticion
  FROM jsonb_array_elements(v_filas) WITH ORDINALITY AS t(f, orden)
  WHERE t.f ->> 'original' = v_fila ->> 'original'
    AND t.orden <= v_posicion + 1;

  v_clave := CONCAT_WS('|', v_conciliacion.id_empresa_cuenta, md5(v_fila ->> 'original'), v_repeticion);

  INSERT INTO public.tb_operacion_conciliacion_confirmacion (clave, id_empresa_cuenta, id_usuario, nombre_usuario)
  VALUES (v_clave, v_conciliacion.id_empresa_cuenta, v_usuario.id, v_usuario.username)
  ON CONFLICT (clave) DO NOTHING;

  v_fila := v_fila || jsonb_build_object(
    'resultado', 'VALIDADA',
    'motivo', 'Confirmado por ' || v_usuario.username,
    'id_operacion', NULL,
    'operacion', NULL,
    'confirmada', true);
  v_filas := jsonb_set(v_filas, ARRAY[v_posicion::text], v_fila);

  SELECT jsonb_build_object(
    'total', COUNT(*),
    'validadas', COUNT(*) FILTER (WHERE f ->> 'resultado' = 'VALIDADA'),
    'revisar', COUNT(*) FILTER (WHERE f ->> 'resultado' = 'REVISAR'),
    'no_encontradas', COUNT(*) FILTER (WHERE f ->> 'resultado' = 'NO_ENCONTRADA'),
    'no_leidas', COUNT(*) FILTER (WHERE f ->> 'resultado' = 'NO_LEIDA')
  )
  INTO v_resumen
  FROM jsonb_array_elements(v_filas) f;

  UPDATE public.tb_operacion_conciliacion
  SET filas = v_filas, resumen = v_resumen
  WHERE id = p_id;

  -- La marca por clave tambien queda validada, sin operacion.
  IF v_fila ->> 'clave' IS NOT NULL THEN
    UPDATE public.tb_operacion_conciliacion_fila
    SET resultado = 'VALIDADA', motivo = v_fila ->> 'motivo', id_operacion = NULL, fecha_actualizacion = now()
    WHERE clave = v_fila ->> 'clave';
  END IF;

  RETURN public.f_get_tb_operacion_conciliacion(p_id);
END;
$$;

REVOKE ALL ON FUNCTION public.f_private_conciliacion_usuario() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.f_get_tb_operacion_conciliacion_historial(character varying, bigint) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.f_get_tb_operacion_conciliacion(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_operacion_conciliacion_historial(character varying, bigint) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.f_get_tb_operacion_conciliacion(bigint) TO authenticated, service_role;
REVOKE ALL ON FUNCTION public.f_post_tb_operacion_conciliacion_confirmar(bigint, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_post_tb_operacion_conciliacion_confirmar(bigint, integer) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.f_private_conciliacion_codigo(text, boolean) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.f_private_conciliacion_mismo_dia(timestamp with time zone, date, boolean) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.f_post_tb_operacion_conciliacion(character varying, bigint, character varying, jsonb, jsonb, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_post_tb_operacion_conciliacion(character varying, bigint, character varying, jsonb, jsonb, jsonb) TO authenticated, service_role;

-- Consulta generadora de DROP FUNCTION (solo funciones de este archivo):
-- SELECT 'DROP FUNCTION IF EXISTS ' || oid::regprocedure || ';'
-- FROM pg_proc
-- WHERE pronamespace = 'public'::regnamespace
--   AND proname IN ('f_post_tb_operacion_conciliacion', 'f_get_tb_operacion_conciliacion', 'f_get_tb_operacion_conciliacion_historial',
--     'f_post_tb_operacion_conciliacion_confirmar', 'f_private_conciliacion_usuario', 'f_private_conciliacion_codigo', 'f_private_conciliacion_mismo_dia');
