-- ============================================================================
-- RECAUDACION: CORTES, DIAS HABILES Y ABONOS
-- ============================================================================
--
-- Objetivo:
--   Administrar reglas de abono por cuenta, agrupar operaciones retenidas en
--   lotes de corte y liberar retenciones vencidas por RPC/job controlado.

CREATE TABLE IF NOT EXISTS public.tb_calendario_habil (
  fecha date PRIMARY KEY,
  flag_habil boolean NOT NULL DEFAULT true,
  tipo_dia character varying NOT NULL DEFAULT 'HABIL',
  descripcion character varying,
  id_estado bigint NOT NULL DEFAULT 1,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.tb_recaudacion_regla_abono (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  ruta character varying NOT NULL,
  id_empresa bigint NOT NULL,
  id_empresa_cuenta_bancaria bigint NOT NULL,
  hora_corte time without time zone NOT NULL DEFAULT '00:00',
  dias_habiles_abono integer NOT NULL DEFAULT 1,
  hora_liberacion time without time zone NOT NULL DEFAULT '00:00',
  base_calculo_abono character varying NOT NULL DEFAULT 'DEPOSITO',
  flag_liberacion_automatica boolean NOT NULL DEFAULT false,
  id_estado bigint NOT NULL DEFAULT 1,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  fecha_actualizacion timestamp with time zone
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_tb_recaudacion_regla_abono_ruta_cuenta
  ON public.tb_recaudacion_regla_abono (lower(ruta), id_empresa_cuenta_bancaria);

-- ============================================================================
-- ALTER TABLE: agregar base_calculo_abono a tb_recaudacion_regla_abono
-- DEPOSITO = la base del abono es el dia del deposito (efectivizado a dia habil).
-- CORTE    = la base del abono es la fecha del corte (desplazada a dia habil,
--            acumulando lotes de fin de semana al lunes).
-- ============================================================================
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'tb_recaudacion_regla_abono' AND column_name = 'base_calculo_abono'
  ) THEN
    ALTER TABLE public.tb_recaudacion_regla_abono ADD COLUMN base_calculo_abono character varying NOT NULL DEFAULT 'DEPOSITO';
  END IF;
END;
$$;
-- Fin del script.
-- Migracion de compatibilidad:
-- Las retenciones ya no se gobiernan desde tb_empresa_cuenta_bancaria.
-- Si alguna cuenta venia marcada con el flujo anterior, se convierte en regla
-- activa de abono y luego se apagan los flags legados para evitar doble fuente.
-- La migracion solo corre si las columnas legacy aun existen (antes del DROP
-- COLUMN del archivo 02), para que este archivo siga siendo re-ejecutable.
DO $$
BEGIN
  IF to_regcolumn('public.tb_empresa_cuenta_bancaria', 'flag_retencion') IS NULL THEN
    RETURN;
  END IF;

  INSERT INTO public.tb_recaudacion_regla_abono (
    ruta,
    id_empresa,
    id_empresa_cuenta_bancaria,
    hora_corte,
    dias_habiles_abono,
    hora_liberacion,
    base_calculo_abono,
    flag_liberacion_automatica,
    id_estado,
    id_usuario
  )
  SELECT DISTINCT
    LOWER(roc.ruta),
    ecb.id_empresa,
    ecb.id,
    CASE
      WHEN LOWER(roc.ruta) IN ('scotiabank', 'banbif') THEN '21:00'::time
      ELSE '00:00'::time
    END,
    CASE
      WHEN LOWER(roc.ruta) = 'safetypay' THEN 2
      WHEN LOWER(roc.ruta) IN ('bcp', 'scotiabank') THEN 0
      ELSE 1
    END,
    CASE
      WHEN LOWER(roc.ruta) = 'safetypay' THEN '14:00'::time
      WHEN LOWER(roc.ruta) IN ('scotiabank', 'banbif') THEN '21:00'::time
      ELSE '00:00'::time
    END,
    CASE
      WHEN LOWER(roc.ruta) IN ('scotiabank', 'banbif') THEN 'CORTE'
      WHEN LOWER(roc.ruta) = 'bcp' THEN 'CORTE'
      ELSE 'DEPOSITO'
    END,
    false,
    1,
    ecb.id_usuario
  FROM public.tb_empresa_cuenta_bancaria ecb
  JOIN public.tb_ruta_operacion_caja roc
    ON roc.id_empresa = ecb.id_empresa
   AND roc.id_empresa_cuenta_bancaria = ecb.id
  WHERE COALESCE(ecb.flag_retencion, false) = true
     OR COALESCE(ecb.flag_retencion_parcial, false) = true
  ON CONFLICT ((LOWER(ruta)), id_empresa_cuenta_bancaria) DO UPDATE
  SET id_estado = 1,
      fecha_actualizacion = now();

  UPDATE public.tb_empresa_cuenta_bancaria
  SET flag_retencion = false,
      flag_retencion_parcial = false
  WHERE COALESCE(flag_retencion, false) = true
     OR COALESCE(flag_retencion_parcial, false) = true;
END;
$$;
-- Las reglas existentes son configurables desde la interfaz y no se
-- sobrescriben al volver a ejecutar este archivo.

/*
Funcion: f_get_tb_recaudacion_cuenta_flag_retenida
Objetivo:
  Indicar si la cuenta pertenece a una de las combinaciones hardcodeadas de
  retencion. La firma se conserva para compatibilidad con los consumidores.
*/
CREATE OR REPLACE FUNCTION public.f_get_tb_recaudacion_cuenta_flag_retenida(
  p_ruta character varying,
  p_id_empresa_cuenta_bancaria bigint
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
AS $$
BEGIN
  IF p_id_empresa_cuenta_bancaria IS NULL THEN
    RETURN false;
  END IF;

  RETURN EXISTS (
    SELECT 1
    FROM public.tb_empresa_cuenta_bancaria ecb
    WHERE ecb.id = p_id_empresa_cuenta_bancaria
      AND ecb.id_estado = 1
      AND (
        (ecb.id_empresa = 5 AND ecb.id = 33 AND ecb.id_banco = 3)
        OR (ecb.id_empresa = 7 AND ecb.id = 16 AND ecb.id_banco = 4)
        OR (ecb.id_empresa = 5 AND ecb.id = 39 AND ecb.id_banco = 4)
        OR (ecb.id_empresa = 8 AND ecb.id = 7 AND ecb.id_banco = 3)
        OR (ecb.id_empresa = 5 AND ecb.id = 4 AND ecb.id_banco = 2)
        OR (ecb.id_empresa = 6 AND ecb.id = 5 AND ecb.id_banco = 2)
        OR (ecb.id_empresa = 4 AND ecb.id = 3 AND ecb.id_banco = 2)
        OR (ecb.id_empresa = 11 AND ecb.id = 12 AND ecb.id_banco = 2)
        OR (ecb.id_empresa = 12 AND ecb.id = 14 AND ecb.id_banco = 2)
      )
  );
END;
$$;
CREATE TABLE IF NOT EXISTS public.tb_recaudacion_lote (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  ruta character varying NOT NULL,
  id_empresa bigint NOT NULL,
  id_empresa_cuenta_bancaria bigint NOT NULL,
  fecha_inicio timestamp with time zone NOT NULL,
  fecha_corte timestamp with time zone NOT NULL,
  fecha_estimada_abono date NOT NULL,
  fecha_liberacion timestamp with time zone NOT NULL,
  fecha_abono_real timestamp with time zone,
  estado character varying NOT NULL DEFAULT 'PENDIENTE_CORTE',
  total_operaciones integer NOT NULL DEFAULT 0,
  monto_total numeric NOT NULL DEFAULT 0,
  id_estado bigint NOT NULL DEFAULT 1,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  fecha_actualizacion timestamp with time zone
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_tb_recaudacion_lote_ruta_cuenta_corte
  ON public.tb_recaudacion_lote (lower(ruta), id_empresa_cuenta_bancaria, fecha_corte);

CREATE TABLE IF NOT EXISTS public.tb_recaudacion_lote_operacion (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_lote bigint NOT NULL REFERENCES public.tb_recaudacion_lote(id) ON DELETE CASCADE,
  id_operacion_proceso bigint NOT NULL REFERENCES public.tb_operacion_proceso(id) ON DELETE CASCADE,
  id_operacion_caja bigint,
  monto numeric NOT NULL DEFAULT 0,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_tb_recaudacion_lote_operacion_unique
  ON public.tb_recaudacion_lote_operacion (id_operacion_proceso);

/*
Funcion: f_get_tb_calendario_habil_sumar
Objetivo:
  Sumar dias habiles usando calendario administrado y fallback lunes-viernes.
*/
CREATE OR REPLACE FUNCTION public.f_get_tb_calendario_habil_sumar(
  p_fecha_base date,
  p_dias_habiles integer,
  p_ruta character varying DEFAULT NULL
)
RETURNS date
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
AS $$
DECLARE
  v_fecha date := p_fecha_base;
  v_restantes integer := GREATEST(COALESCE(p_dias_habiles, 0), 0);
  v_flag_habil boolean;
  v_tipo_dia character varying;
BEGIN
  IF p_fecha_base IS NULL THEN
    RETURN NULL;
  END IF;

  IF v_restantes = 0 THEN
    RETURN v_fecha;
  END IF;

  WHILE v_restantes > 0 LOOP
    v_fecha := v_fecha + 1;

    SELECT ch.flag_habil, ch.tipo_dia
    INTO v_flag_habil, v_tipo_dia
    FROM public.tb_calendario_habil ch
    WHERE ch.fecha = v_fecha
      AND COALESCE(ch.id_estado, 1) = 1;

    IF LOWER(COALESCE(p_ruta, '')) = 'bcp'
       AND EXTRACT(ISODOW FROM v_fecha) = 6
       AND UPPER(BTRIM(COALESCE(v_tipo_dia, ''))) = 'FIN_SEMANA' THEN
      v_flag_habil := true;
    END IF;

    IF COALESCE(
      v_flag_habil,
      CASE
      WHEN LOWER(COALESCE(p_ruta, '')) IN ('bcp', 'scotiabank')
        THEN EXTRACT(ISODOW FROM v_fecha) BETWEEN 1 AND 6
        ELSE EXTRACT(ISODOW FROM v_fecha) BETWEEN 1 AND 5
      END
    ) THEN
      v_restantes := v_restantes - 1;
    END IF;
  END LOOP;

  RETURN v_fecha;
END;
$$;

/*
Funcion: f_get_tb_calendario_es_habil
Objetivo:
  Indicar si una fecha es dia habil usando calendario administrado y fallback
  lunes-viernes. Reutilizada para efectivizar la base de abono y desplazar
  cortes de fin de semana/feriado.
*/
CREATE OR REPLACE FUNCTION public.f_get_tb_calendario_es_habil(
  p_fecha date,
  p_ruta character varying DEFAULT NULL
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
AS $$
DECLARE
  v_flag_habil boolean;
  v_tipo_dia character varying;
BEGIN
  IF p_fecha IS NULL THEN
    RETURN false;
  END IF;

  SELECT ch.flag_habil, ch.tipo_dia
  INTO v_flag_habil, v_tipo_dia
  FROM public.tb_calendario_habil ch
  WHERE ch.fecha = p_fecha
    AND COALESCE(ch.id_estado, 1) = 1;

  IF LOWER(COALESCE(p_ruta, '')) = 'bcp'
     AND EXTRACT(ISODOW FROM p_fecha) = 6
     AND UPPER(BTRIM(COALESCE(v_tipo_dia, ''))) = 'FIN_SEMANA' THEN
    v_flag_habil := true;
  END IF;

  RETURN COALESCE(
    v_flag_habil,
    CASE
      WHEN LOWER(COALESCE(p_ruta, '')) IN ('bcp', 'scotiabank')
        THEN EXTRACT(ISODOW FROM p_fecha) BETWEEN 1 AND 6
      ELSE EXTRACT(ISODOW FROM p_fecha) BETWEEN 1 AND 5
    END
  );
END;
$$;

/*
Funcion: f_get_tb_recaudacion_fecha_liberacion
Objetivo:
  Calcular informacion compatible de corte para las cuentas hardcodeadas.

Regla:
  - Solo se atienden las combinaciones de empresa, cuenta y banco definidas
    para retencion.
  - El corte informativo es fijo a las 21:00 hora Lima.
  - No se aplican dias habiles ni liberacion automatica.
  - La fecha original del deposito determina el ciclo; la fecha de carga no
    inicia un nuevo conteo.
*/
CREATE OR REPLACE FUNCTION public.f_get_tb_recaudacion_fecha_liberacion(
  p_id_empresa_cuenta_bancaria bigint,
  p_fecha_deposito timestamp with time zone,
  p_ruta character varying DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
AS $$
DECLARE
  v_id_empresa bigint;
  v_id_banco bigint;
  v_deposito_local timestamp without time zone;
  v_fecha_corte_local timestamp without time zone;
  v_base_abono date;
  v_fecha_estimada date;
  v_fecha_liberacion timestamp with time zone;
  v_ruta character varying;
  v_hora_corte time := '21:00:00'::time;
BEGIN
  IF p_id_empresa_cuenta_bancaria IS NULL OR p_fecha_deposito IS NULL THEN
    RETURN jsonb_build_object('error', 'Cuenta y fecha de deposito son requeridas.');
  END IF;

  SELECT ecb.id_empresa, ecb.id_banco
  INTO v_id_empresa, v_id_banco
  FROM public.tb_empresa_cuenta_bancaria ecb
  WHERE ecb.id = p_id_empresa_cuenta_bancaria
    AND ecb.id_estado = 1
  LIMIT 1;

  IF NOT (
    (v_id_empresa = 5 AND p_id_empresa_cuenta_bancaria = 33 AND v_id_banco = 3)
    OR (v_id_empresa = 7 AND p_id_empresa_cuenta_bancaria = 16 AND v_id_banco = 4)
    OR (v_id_empresa = 5 AND p_id_empresa_cuenta_bancaria = 39 AND v_id_banco = 4)
    OR (v_id_empresa = 8 AND p_id_empresa_cuenta_bancaria = 7 AND v_id_banco = 3)
    OR (v_id_empresa = 5 AND p_id_empresa_cuenta_bancaria = 4 AND v_id_banco = 2)
    OR (v_id_empresa = 6 AND p_id_empresa_cuenta_bancaria = 5 AND v_id_banco = 2)
    OR (v_id_empresa = 4 AND p_id_empresa_cuenta_bancaria = 3 AND v_id_banco = 2)
    OR (v_id_empresa = 11 AND p_id_empresa_cuenta_bancaria = 12 AND v_id_banco = 2)
    OR (v_id_empresa = 12 AND p_id_empresa_cuenta_bancaria = 14 AND v_id_banco = 2)
  ) THEN
    RETURN jsonb_build_object('error', 'La cuenta no pertenece a una retencion hardcodeada.');
  END IF;

  IF (v_id_empresa = 5 AND p_id_empresa_cuenta_bancaria = 4 AND v_id_banco = 2)
     OR (v_id_empresa = 6 AND p_id_empresa_cuenta_bancaria = 5 AND v_id_banco = 2)
     OR (v_id_empresa = 4 AND p_id_empresa_cuenta_bancaria = 3 AND v_id_banco = 2)
     OR (v_id_empresa = 11 AND p_id_empresa_cuenta_bancaria = 12 AND v_id_banco = 2)
     OR (v_id_empresa = 12 AND p_id_empresa_cuenta_bancaria = 14 AND v_id_banco = 2) THEN
    v_hora_corte := '00:00:00'::time;
  END IF;

  v_ruta := LOWER(COALESCE(p_ruta, CASE v_id_banco
    WHEN 2 THEN 'bcp'
    WHEN 3 THEN 'scotiabank'
    WHEN 4 THEN 'banbif'
  END));

  v_deposito_local := p_fecha_deposito AT TIME ZONE 'America/Lima';

  IF v_deposito_local::time < v_hora_corte THEN
    v_fecha_corte_local := v_deposito_local::date + v_hora_corte;
  ELSE
    v_fecha_corte_local := (v_deposito_local::date + 1) + v_hora_corte;
  END IF;

  v_base_abono := v_fecha_corte_local::date;
  v_fecha_estimada := v_base_abono;
  v_fecha_liberacion := (v_fecha_corte_local AT TIME ZONE 'America/Lima');

  RETURN jsonb_build_object(
    'id_regla_abono', NULL,
    'ruta', v_ruta,
    'id_empresa', v_id_empresa,
    'id_empresa_cuenta_bancaria', p_id_empresa_cuenta_bancaria,
    'hora_corte', to_char(v_hora_corte, 'HH24:MI'),
    'dias_habiles_abono', 0,
    'hora_liberacion', to_char(v_hora_corte, 'HH24:MI'),
    'base_calculo_abono', 'CORTE',
    'flag_liberacion_automatica', false,
    'fecha_corte', (v_fecha_corte_local AT TIME ZONE 'America/Lima'),
    'fecha_base_abono', v_base_abono,
    'fecha_estimada_abono', v_fecha_estimada,
    'fecha_liberacion', v_fecha_liberacion,
    'liberable', false
  );
END;
$$;

/*
Funcion: f_sync_tb_recaudacion_lotes
Objetivo:
  Agrupar operaciones retenidas abiertas en lotes de corte/abono.
*/
CREATE OR REPLACE FUNCTION public.f_sync_tb_recaudacion_lotes(
  p_ruta character varying DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_op record;
  v_info jsonb;
  v_lote_id bigint;
  v_lote_insertado boolean;
  v_creados integer := 0;
  v_relaciones integer := 0;
BEGIN
  FOR v_op IN
    SELECT op.*
    FROM public.tb_operacion_proceso op
    JOIN public.tb_recaudacion_regla_abono r
      ON r.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
     AND LOWER(r.ruta) = LOWER(COALESCE(op.ruta_destino, op.ruta_origen))
     AND COALESCE(r.id_estado, 1) = 1
    WHERE COALESCE(op.flag_retenido, false) = true
      AND op.id_caja_cierre IS NULL
      AND op.fecha_deposito_cliente IS NOT NULL
      AND (p_ruta IS NULL OR LOWER(COALESCE(op.ruta_destino, op.ruta_origen)) = LOWER(p_ruta))
      AND (p_id_empresa_cuenta_bancaria IS NULL OR op.id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria)
  LOOP
    v_info := public.f_get_tb_recaudacion_fecha_liberacion(
      v_op.id_empresa_cuenta_ingreso,
      v_op.fecha_deposito_cliente,
      COALESCE(v_op.ruta_destino, v_op.ruta_origen)
    );

    IF v_info ? 'error' THEN
      CONTINUE;
    END IF;

    SELECT l.id
    INTO v_lote_id
    FROM public.tb_recaudacion_lote l
    WHERE LOWER(l.ruta) = LOWER(COALESCE(v_op.ruta_destino, v_op.ruta_origen))
      AND l.id_empresa_cuenta_bancaria = v_op.id_empresa_cuenta_ingreso
      AND (
        (
          LOWER(COALESCE(v_op.ruta_destino, v_op.ruta_origen)) IN ('bcp', 'scotiabank')
          AND l.fecha_estimada_abono = (v_info->>'fecha_estimada_abono')::date
          AND l.fecha_liberacion = (v_info->>'fecha_liberacion')::timestamp with time zone
        )
        OR (
          LOWER(COALESCE(v_op.ruta_destino, v_op.ruta_origen)) NOT IN ('bcp', 'scotiabank')
          AND l.fecha_corte = (v_info->>'fecha_corte')::timestamp with time zone
        )
      )
    LIMIT 1;

    INSERT INTO public.tb_recaudacion_lote (
      ruta,
      id_empresa,
      id_empresa_cuenta_bancaria,
      fecha_inicio,
      fecha_corte,
      fecha_estimada_abono,
      fecha_liberacion,
      estado,
      id_usuario
    )
    VALUES (
      LOWER(COALESCE(v_op.ruta_destino, v_op.ruta_origen)),
      v_op.id_empresa_ingreso,
      v_op.id_empresa_cuenta_ingreso,
      ((v_info->>'fecha_corte')::timestamp with time zone - interval '1 day'),
      (v_info->>'fecha_corte')::timestamp with time zone,
      (v_info->>'fecha_estimada_abono')::date,
      (v_info->>'fecha_liberacion')::timestamp with time zone,
      CASE
        WHEN now() < (v_info->>'fecha_corte')::timestamp with time zone THEN 'PENDIENTE_CORTE'
        ELSE 'PENDIENTE_ABONO'
      END,
      p_id_usuario
    )
    ON CONFLICT ((lower(ruta)), id_empresa_cuenta_bancaria, fecha_corte)
    DO UPDATE SET fecha_actualizacion = now()
    RETURNING id, (xmax = 0) INTO v_lote_id, v_lote_insertado;

    IF v_lote_insertado THEN
      v_creados := v_creados + 1;
    END IF;

    INSERT INTO public.tb_recaudacion_lote_operacion (
      id_lote,
      id_operacion_proceso,
      id_operacion_caja,
      monto
    )
    SELECT
      v_lote_id,
      v_op.id,
      oc.id,
      COALESCE(v_op.monto_deposito_cliente, 0)
    FROM public.tb_operacion_caja oc
    WHERE oc.id_operacion_proceso = v_op.id
      AND UPPER(COALESCE(oc.tipo_movimiento, '')) = 'INGRESO'
    ORDER BY oc.id
    LIMIT 1
    ON CONFLICT (id_operacion_proceso) DO UPDATE
      SET id_lote = EXCLUDED.id_lote,
          id_operacion_caja = EXCLUDED.id_operacion_caja,
          monto = EXCLUDED.monto;

    v_relaciones := v_relaciones + 1;
  END LOOP;

  UPDATE public.tb_recaudacion_lote l
  SET total_operaciones = COALESCE(x.total_operaciones, 0),
      monto_total = COALESCE(x.monto_total, 0),
      estado = CASE
        WHEN COALESCE(x.total_retenidas, 0) = 0 AND COALESCE(x.total_operaciones, 0) > 0 THEN 'ABONADO'
        WHEN now() < l.fecha_corte THEN 'PENDIENTE_CORTE'
        ELSE 'PENDIENTE_ABONO'
      END,
      fecha_abono_real = CASE
        WHEN COALESCE(x.total_retenidas, 0) = 0 AND COALESCE(x.total_operaciones, 0) > 0 THEN COALESCE(l.fecha_abono_real, now())
        ELSE l.fecha_abono_real
      END,
      fecha_actualizacion = now()
  FROM (
    SELECT
      lo.id_lote,
      COUNT(*)::integer AS total_operaciones,
      SUM(COALESCE(lo.monto, 0)) AS monto_total,
      COUNT(*) FILTER (WHERE COALESCE(op.flag_retenido, false) = true)::integer AS total_retenidas
    FROM public.tb_recaudacion_lote_operacion lo
    JOIN public.tb_operacion_proceso op ON op.id = lo.id_operacion_proceso
    GROUP BY lo.id_lote
  ) x
  WHERE x.id_lote = l.id
    AND (p_ruta IS NULL OR LOWER(l.ruta) = LOWER(p_ruta))
    AND (p_id_empresa_cuenta_bancaria IS NULL OR l.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria);

  -- Re-sincronizacion informativa de fechas de lotes pendientes.
  -- Las cuentas hardcodeadas usan la hora fija de 21:00; si una cuenta
  -- historica ya no pertenece a ese grupo, se conserva su fecha anterior.
  -- Solo aplica a lotes sin abono real confirmado.
  -- Nota: el recalculo usa subconsultas correlacionadas en el SET, porque
  -- PostgreSQL no permite referenciar la tabla destino en subconsultas del
  -- FROM del UPDATE (error 42P10 con LATERAL).
  UPDATE public.tb_recaudacion_lote l
  SET fecha_estimada_abono = COALESCE((
        SELECT (cal.info->>'fecha_estimada_abono')::date
        FROM public.tb_recaudacion_regla_abono r
        CROSS JOIN LATERAL (
          SELECT public.f_get_tb_recaudacion_fecha_liberacion(
            r.id_empresa_cuenta_bancaria,
            (l.fecha_corte::date - 1 + '12:00'::time) AT TIME ZONE 'America/Lima',
            r.ruta
          ) AS info
        ) cal
        WHERE l.id_empresa_cuenta_bancaria = r.id_empresa_cuenta_bancaria
          AND LOWER(l.ruta) = LOWER(r.ruta)
          AND COALESCE(r.id_estado, 1) = 1
          AND NOT (cal.info ? 'error')
        LIMIT 1
      ), l.fecha_estimada_abono),
      fecha_liberacion = COALESCE((
        SELECT (cal.info->>'fecha_liberacion')::timestamp with time zone
        FROM public.tb_recaudacion_regla_abono r
        CROSS JOIN LATERAL (
          SELECT public.f_get_tb_recaudacion_fecha_liberacion(
            r.id_empresa_cuenta_bancaria,
            (l.fecha_corte::date - 1 + '12:00'::time) AT TIME ZONE 'America/Lima',
            r.ruta
          ) AS info
        ) cal
        WHERE l.id_empresa_cuenta_bancaria = r.id_empresa_cuenta_bancaria
          AND LOWER(l.ruta) = LOWER(r.ruta)
          AND COALESCE(r.id_estado, 1) = 1
          AND NOT (cal.info ? 'error')
        LIMIT 1
      ), l.fecha_liberacion),
      estado = CASE
        WHEN now() < l.fecha_corte THEN 'PENDIENTE_CORTE'
        ELSE 'PENDIENTE_ABONO'
      END,
      fecha_actualizacion = now()
  WHERE l.fecha_abono_real IS NULL
    AND (p_ruta IS NULL OR LOWER(l.ruta) = LOWER(p_ruta))
    AND (p_id_empresa_cuenta_bancaria IS NULL OR l.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
    AND EXISTS (
      SELECT 1
      FROM public.tb_recaudacion_regla_abono r
      WHERE l.id_empresa_cuenta_bancaria = r.id_empresa_cuenta_bancaria
        AND LOWER(l.ruta) = LOWER(r.ruta)
        AND COALESCE(r.id_estado, 1) = 1
    );

  RETURN jsonb_build_object(
    'lotes_creados', v_creados,
    'operaciones_sincronizadas', v_relaciones
  );
END;
$$;

/*
Funcion: f_run_tb_recaudacion_liberar_retenciones
Objetivo:
  Mantener una respuesta segura sin liberar retenciones. La funcion se conserva
  para compatibilidad con los jobs existentes.
*/
CREATE OR REPLACE FUNCTION public.f_run_tb_recaudacion_liberar_retenciones(
  p_ruta character varying DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_op record;
  v_info jsonb;
  v_usuario character varying := 'Sistema';
  v_result jsonb;
  v_liberadas integer := 0;
  v_omitidas integer := 0;
  v_errores integer := 0;
  v_detalle jsonb := '[]'::jsonb;
BEGIN
  -- Las retenciones son informativas. El cron puede seguir invocando esta
  -- funcion durante la transicion, pero ya no puede liberar fondos.
  RETURN jsonb_build_object(
    'operaciones_liberadas', 0,
    'operaciones_omitidas', 0,
    'operaciones_error', 0,
    'motivo', 'RETENCIONES_INFORMATIVAS',
    'detalle', 'La liberacion automatica esta desactivada.'
  );

  IF p_id_usuario IS NOT NULL THEN
    SELECT COALESCE(u.nombre, 'Sistema')
    INTO v_usuario
    FROM public.tb_usuario u
    WHERE u.id = p_id_usuario
    LIMIT 1;
  END IF;

  PERFORM public.f_sync_tb_recaudacion_lotes(p_ruta, p_id_empresa_cuenta_bancaria, p_id_usuario);

  FOR v_op IN
    SELECT op.*
    FROM public.tb_operacion_proceso op
    JOIN public.tb_recaudacion_regla_abono r
      ON r.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
     AND LOWER(r.ruta) = LOWER(COALESCE(op.ruta_destino, op.ruta_origen))
     AND COALESCE(r.id_estado, 1) = 1
    WHERE COALESCE(op.flag_retenido, false) = true
      AND op.id_caja_cierre IS NULL
      AND COALESCE(r.flag_liberacion_automatica, false) = true
      AND (p_ruta IS NULL OR LOWER(COALESCE(op.ruta_destino, op.ruta_origen)) = LOWER(p_ruta))
      AND (p_id_empresa_cuenta_bancaria IS NULL OR op.id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria)
  LOOP
    v_info := public.f_get_tb_recaudacion_fecha_liberacion(
      v_op.id_empresa_cuenta_ingreso,
      v_op.fecha_deposito_cliente,
      COALESCE(v_op.ruta_destino, v_op.ruta_origen)
    );

    IF v_info ? 'error' OR COALESCE((v_info->>'liberable')::boolean, false) = false THEN
      v_omitidas := v_omitidas + 1;
      CONTINUE;
    END IF;

    v_result := public.f_patch_tb_operacion_proceso_confirmar_retencion(v_op.id, p_id_usuario, v_usuario);

    IF v_result ? 'error' THEN
      v_errores := v_errores + 1;
      v_detalle := v_detalle || jsonb_build_object('id_operacion', v_op.id, 'estado', 'ERROR', 'motivo', v_result->>'error');
    ELSE
      v_liberadas := v_liberadas + 1;
      v_detalle := v_detalle || jsonb_build_object('id_operacion', v_op.id, 'estado', 'LIBERADO');
    END IF;
  END LOOP;

  PERFORM public.f_sync_tb_recaudacion_lotes(p_ruta, p_id_empresa_cuenta_bancaria, p_id_usuario);

  RETURN jsonb_build_object(
    'operaciones_liberadas', v_liberadas,
    'operaciones_omitidas', v_omitidas,
    'operaciones_error', v_errores,
    'detalle', v_detalle
  );
END;
$$;

/*
Funcion: f_patch_tb_recaudacion_confirmar_si_vencida
Objetivo:
  Conservar la compatibilidad de la carga tardia sin liberar retenciones.
*/
CREATE OR REPLACE FUNCTION public.f_patch_tb_recaudacion_confirmar_si_vencida(
  p_id_operacion_proceso bigint,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_op public.tb_operacion_proceso%ROWTYPE;
  v_info jsonb;
  v_result jsonb;
BEGIN
  RETURN jsonb_build_object(
    'confirmado', false,
    'motivo', 'RETENCIONES_INFORMATIVAS'
  );

  SELECT *
  INTO v_op
  FROM public.tb_operacion_proceso
  WHERE id = p_id_operacion_proceso;

  IF v_op.id IS NULL OR COALESCE(v_op.flag_retenido, false) = false THEN
    RETURN jsonb_build_object('confirmado', false);
  END IF;

  v_info := public.f_get_tb_recaudacion_fecha_liberacion(
    v_op.id_empresa_cuenta_ingreso,
    v_op.fecha_deposito_cliente,
    COALESCE(v_op.ruta_destino, v_op.ruta_origen)
  );

  IF v_info ? 'error' THEN
    RETURN jsonb_build_object('confirmado', false, 'motivo', v_info->>'error');
  END IF;

  PERFORM public.f_sync_tb_recaudacion_lotes(COALESCE(v_op.ruta_destino, v_op.ruta_origen), v_op.id_empresa_cuenta_ingreso, p_id_usuario);

  IF COALESCE((v_info->>'liberable')::boolean, false) = false THEN
    RETURN jsonb_build_object('confirmado', false);
  END IF;

  v_result := public.f_patch_tb_operacion_proceso_confirmar_retencion(
    v_op.id,
    p_id_usuario,
    COALESCE(p_nombre_usuario, 'Sistema')
  );

  PERFORM public.f_sync_tb_recaudacion_lotes(COALESCE(v_op.ruta_destino, v_op.ruta_origen), v_op.id_empresa_cuenta_ingreso, p_id_usuario);

  IF v_result ? 'error' THEN
    RETURN jsonb_build_object('confirmado', false, 'motivo', v_result->>'error');
  END IF;

  RETURN jsonb_build_object('confirmado', true, 'id_operacion', v_op.id);
END;
$$;

/*
Funcion: f_get_tb_recaudacion_regla_abono
Objetivo:
  Listar reglas de abono para configuracion operativa.
*/
CREATE OR REPLACE FUNCTION public.f_get_tb_recaudacion_regla_abono(
  p_ruta character varying DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL
)
RETURNS SETOF jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT to_jsonb(r) || jsonb_build_object(
    'empresa', e.nombre,
    'banco', b.nombre,
    'estado', es.nombre
  )
  FROM public.tb_recaudacion_regla_abono r
  LEFT JOIN public.tb_empresa e ON e.id = r.id_empresa
  LEFT JOIN public.tb_empresa_cuenta_bancaria cb ON cb.id = r.id_empresa_cuenta_bancaria
  LEFT JOIN public.tb_banco b ON b.id = cb.id_banco
  LEFT JOIN public.tb_estado es ON es.id = r.id_estado
  WHERE (p_ruta IS NULL OR LOWER(r.ruta) = LOWER(p_ruta))
    AND (p_id_empresa_cuenta_bancaria IS NULL OR r.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
    AND (p_id_estado IS NULL OR r.id_estado = p_id_estado)
  ORDER BY r.ruta, e.nombre, b.nombre;
$$;

/*
Funcion: f_patch_tb_recaudacion_regla_abono
Objetivo:
  Crear o actualizar regla de abono por ruta/cuenta.
*/
CREATE OR REPLACE FUNCTION public.f_patch_tb_recaudacion_regla_abono(
  p_ruta character varying,
  p_id_empresa bigint,
  p_id_empresa_cuenta_bancaria bigint,
  p_hora_corte time without time zone,
  p_dias_habiles_abono integer,
  p_hora_liberacion time without time zone DEFAULT '00:00',
  p_base_calculo_abono character varying DEFAULT 'DEPOSITO',
  p_flag_liberacion_automatica boolean DEFAULT false,
  p_id_estado bigint DEFAULT 1,
  p_id_usuario bigint DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_id bigint;
  v_base_calculo character varying;
  v_row jsonb;
BEGIN
  IF p_ruta IS NULL OR BTRIM(p_ruta) = '' THEN
    RETURN jsonb_build_object('error', 'La ruta es requerida.');
  END IF;

  IF p_id_empresa IS NULL OR p_id_empresa_cuenta_bancaria IS NULL THEN
    RETURN jsonb_build_object('error', 'La empresa y cuenta son requeridas.');
  END IF;

  IF p_hora_corte IS NULL OR p_hora_liberacion IS NULL THEN
    RETURN jsonb_build_object('error', 'La hora de corte y la hora de liberacion son obligatorias.');
  END IF;

  IF p_dias_habiles_abono IS NULL OR p_dias_habiles_abono < 0 THEN
    RETURN jsonb_build_object('error', 'Los dias habiles de abono deben ser cero o mayores.');
  END IF;

  v_base_calculo := UPPER(BTRIM(COALESCE(p_base_calculo_abono, '')));
  IF v_base_calculo = '' THEN
    RETURN jsonb_build_object('error', 'La base de calculo del abono es obligatoria.');
  END IF;

  IF v_base_calculo NOT IN ('DEPOSITO', 'CORTE') THEN
    RETURN jsonb_build_object('error', 'base_calculo_abono debe ser DEPOSITO o CORTE.');
  END IF;

  IF COALESCE(p_id_estado, 0) NOT IN (1, 2) THEN
    RETURN jsonb_build_object('error', 'El estado de la regla no es valido.');
  END IF;

  INSERT INTO public.tb_recaudacion_regla_abono (
    ruta,
    id_empresa,
    id_empresa_cuenta_bancaria,
    hora_corte,
    dias_habiles_abono,
    hora_liberacion,
    base_calculo_abono,
    flag_liberacion_automatica,
    id_estado,
    id_usuario,
    fecha_actualizacion
  )
  VALUES (
    LOWER(BTRIM(p_ruta)),
    p_id_empresa,
    p_id_empresa_cuenta_bancaria,
    p_hora_corte,
    p_dias_habiles_abono,
    p_hora_liberacion,
    v_base_calculo,
    COALESCE(p_flag_liberacion_automatica, false),
    COALESCE(p_id_estado, 1),
    p_id_usuario,
    now()
  )
  ON CONFLICT ((lower(ruta)), id_empresa_cuenta_bancaria)
  DO UPDATE SET
    id_empresa = EXCLUDED.id_empresa,
    hora_corte = EXCLUDED.hora_corte,
    dias_habiles_abono = EXCLUDED.dias_habiles_abono,
    hora_liberacion = EXCLUDED.hora_liberacion,
    base_calculo_abono = EXCLUDED.base_calculo_abono,
    flag_liberacion_automatica = EXCLUDED.flag_liberacion_automatica,
    id_estado = EXCLUDED.id_estado,
    id_usuario = EXCLUDED.id_usuario,
    fecha_actualizacion = now()
  RETURNING id INTO v_id;

  SELECT x
  INTO v_row
  FROM public.f_get_tb_recaudacion_regla_abono(
    p_ruta := p_ruta,
    p_id_empresa_cuenta_bancaria := p_id_empresa_cuenta_bancaria
  ) AS x
  LIMIT 1;

  PERFORM public.f_sync_tb_recaudacion_lotes(p_ruta, p_id_empresa_cuenta_bancaria, p_id_usuario);

  RETURN COALESCE(v_row, jsonb_build_object('id', v_id));
END;
$$;

/*
Funcion: f_get_tb_recaudacion_operacion_info
Objetivo:
  Consultar informacion de corte/abono para operaciones retenidas visibles.
*/
CREATE OR REPLACE FUNCTION public.f_get_tb_recaudacion_operacion_info(
  p_ids_operacion bigint[],
  p_ruta character varying,
  p_id_empresa_cuenta_bancaria bigint
)
RETURNS SETOF jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
AS $$
BEGIN
  IF p_ids_operacion IS NULL OR array_length(p_ids_operacion, 1) IS NULL THEN
    RETURN;
  END IF;

  IF array_length(p_ids_operacion, 1) > 200 THEN
    RAISE EXCEPTION 'Solo se pueden consultar hasta 200 operaciones por llamada.';
  END IF;

  IF p_ruta IS NULL OR p_id_empresa_cuenta_bancaria IS NULL THEN
    RAISE EXCEPTION 'Ruta y cuenta son requeridas.';
  END IF;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id_operacion', op.id,
    'fecha_corte_recaudacion', COALESCE((calc.info->>'fecha_corte')::timestamp with time zone, rl.fecha_corte),
    'fecha_estimada_abono', COALESCE((calc.info->>'fecha_estimada_abono')::date, rl.fecha_estimada_abono),
    'fecha_liberacion_abono', COALESCE((calc.info->>'fecha_liberacion')::timestamp with time zone, rl.fecha_liberacion),
    'flag_liberable_abono', false,
    'estado_lote_abono', rl.estado
  )
  FROM public.tb_operacion_proceso op
  LEFT JOIN public.tb_recaudacion_lote_operacion rlo ON rlo.id_operacion_proceso = op.id
  LEFT JOIN public.tb_recaudacion_lote rl ON rl.id = rlo.id_lote
  CROSS JOIN LATERAL (
    SELECT public.f_get_tb_recaudacion_fecha_liberacion(
      op.id_empresa_cuenta_ingreso,
      op.fecha_deposito_cliente,
      COALESCE(op.ruta_destino, op.ruta_origen)
    ) AS info
  ) calc
  WHERE op.id = ANY(p_ids_operacion)
    AND LOWER(COALESCE(op.ruta_destino, op.ruta_origen)) = LOWER(p_ruta)
    AND op.id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria
    AND COALESCE(op.flag_retenido, false) = true
    AND NOT (calc.info ? 'error')
  ORDER BY op.id DESC;
END;
$$;

/*
Funcion: f_job_cerrar_cajas_operativas_2230
Objetivo:
  Ejecutar el cierre nocturno de las cajas operativas configuradas para el
  job diario de las 22:30 en America/Lima.

  El cron usa 03:30 UTC porque pg_cron opera por defecto en UTC y Peru no
  aplica horario de verano. Las cajas se obtienen dinamicamente desde la
  configuracion activa de rutas, empresas y cuentas bancarias.
*/
CREATE OR REPLACE FUNCTION public.f_job_cerrar_cajas_operativas_2230()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_item record;
  v_cierre jsonb;
  v_detalle jsonb := '[]'::jsonb;
  v_procesadas integer := 0;
  v_idempotentes integer := 0;
  v_errores integer := 0;
BEGIN
  FOR v_item IN
    SELECT *
    FROM (
      SELECT DISTINCT
        c.id AS id_caja,
        c.id_empresa
      FROM public.tb_caja_operativa c
      JOIN public.tb_empresa e
        ON e.id = c.id_empresa
       AND e.id_estado = 1
      JOIN public.tb_empresa_cuenta_bancaria ecb
        ON ecb.id = c.id_empresa_cuenta_bancaria
       AND ecb.id_empresa = c.id_empresa
       AND ecb.id_estado = 1
      JOIN public.tb_ruta_operacion_caja rc
        ON rc.id_empresa = c.id_empresa
       AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
       AND rc.id_estado = 1
      WHERE c.id_estado = 1
        AND LOWER(BTRIM(rc.ruta)) IN (
          'bcp',
          'bbva',
          'scotiabank',
          'banbif',
          'interbank',
          'safetypay'
        )
    ) AS cajas
    ORDER BY id_caja
  LOOP
    IF NOT EXISTS (
      SELECT 1
      FROM public.tb_caja_operativa c
      WHERE c.id = v_item.id_caja
        AND c.id_empresa = v_item.id_empresa
        AND c.id_estado = 1
    ) THEN
      v_errores := v_errores + 1;
      v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
        'id_caja', v_item.id_caja,
        'id_empresa', v_item.id_empresa,
        'estado', 'ERROR',
        'motivo', 'La caja no existe, no pertenece a la empresa indicada o no esta activa.'
      ));
      CONTINUE;
    END IF;

    v_cierre := public.f_post_tb_caja_operativa_cierre(
      p_id_caja := v_item.id_caja,
      p_id_usuario := NULL,
      p_kpi_snapshot := NULL
    );

    IF v_cierre ? 'error' THEN
      v_errores := v_errores + 1;
      v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
        'id_caja', v_item.id_caja,
        'id_empresa', v_item.id_empresa,
        'estado', 'ERROR',
        'motivo', v_cierre->>'error'
      ));
      CONTINUE;
    END IF;

    v_procesadas := v_procesadas + 1;
    IF COALESCE((v_cierre->>'idempotente')::boolean, false) THEN
      v_idempotentes := v_idempotentes + 1;
    END IF;

    v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
      'id_caja', v_item.id_caja,
      'id_empresa', v_item.id_empresa,
      'estado', CASE
        WHEN COALESCE((v_cierre->>'idempotente')::boolean, false) THEN 'IDEMPOTENTE'
        ELSE 'CERRADA'
      END,
      'resultado', v_cierre
    ));
  END LOOP;

  RETURN jsonb_build_object(
    'hora_programada', '22:30 America/Lima',
    'cajas_procesadas', v_procesadas,
    'cajas_idempotentes', v_idempotentes,
    'cajas_error', v_errores,
    'detalle', v_detalle
  );
END;
$$;

/*
  pg_cron usa UTC por defecto: 03:30 UTC = 22:30 America/Lima.
  Se reemplaza el job por nombre para que el script sea re-ejecutable.
*/
DO $schedule$
DECLARE
  v_job_id bigint;
BEGIN
  IF to_regclass('cron.job') IS NULL THEN
    RAISE EXCEPTION 'La extension pg_cron no esta disponible. Habilitala antes de programar el cierre nocturno.';
  END IF;

  SELECT jobid
  INTO v_job_id
  FROM cron.job
  WHERE jobname = 'cerrar-cajas-operativas-2230-lima'
  LIMIT 1;

  IF v_job_id IS NOT NULL THEN
    PERFORM cron.unschedule(v_job_id);
  END IF;

  PERFORM cron.schedule(
    'cerrar-cajas-operativas-2230-lima',
    '30 3 * * *',
    'SELECT public.f_job_cerrar_cajas_operativas_2230();'
  );
END;
$schedule$;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN (
  'f_get_tb_recaudacion_cuenta_flag_retenida',
  'f_get_tb_recaudacion_fecha_liberacion'
)
ORDER BY n.nspname, p.proname;

