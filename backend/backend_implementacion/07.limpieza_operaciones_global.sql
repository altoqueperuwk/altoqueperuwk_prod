/*
REINICIO GLOBAL DE PRUEBAS — EXCLUSIVAMENTE DESARROLLO

Elimina TODOS los registros operativos, sin fecha de corte:
  - Operaciones, Excel, movimientos, cierres de caja, recaudacion, matches
    y recordatorios.
  - Compensaciones: asistencia, eventos/incidencias/evidencias, referidos,
    atenciones, enlaces/respuestas QR, revisiones/notas, seguimiento, campanas,
    entregas de Pagos, importaciones/conversaciones, premios, periodos,
    liquidaciones, aprobaciones, pagos, ajustes, cierres y exportaciones.

Conserva TODOS los clientes y su historial previo. En los clientes cuyo usuario
registrador tiene ficha en Compensaciones, pone tb_cliente.id_usuario en NULL
para reiniciar su atribucion y vaciar Registro Nuevo. No cambia documentos,
nombres, fechas de alta ni otros datos; los clientes de usuarios sin ficha
conservan su atribucion. El trigger habitual agrega el snapshot de desvinculacion
al historial, sin borrar snapshots anteriores.
Conserva usuarios, permisos, colaboradores y TODO su historial/configuracion:
  cargos, jornadas/vigencias, asignaciones, importes, cuentas de pago, equipos,
  planes/versiones, reglas, conceptos, metas, excepciones y accesos.
Conserva catalogos, empresas, bancos, cuentas, POS, cajas y asignaciones.
Las cajas y KPI quedan en cero. Conserva paginas/identidades de Pancake, pero
retira su certificacion mensual porque las conversaciones se eliminan.

Candado: system_identifier del servidor de desarrollo consultado el 07/11/2026
en el proyecto ouehhtlrcvcixurgonrb, base postgres. No depende de una variable
de sesion que declare manualmente que el entorno es desarrollo. Otro servidor,
restauracion con identificador diferente o falta de permisos: abortar.
No sustituir el identificador para habilitar produccion.

Ejecutar el archivo COMPLETO como administrador de base, en mantenimiento.
La transaccion comprueba configuraciones antes/despues y revierte ante errores.
TRUNCATE RESTART IDENTITY RESTRICT: sin CASCADE ni deshabilitar triggers/FK.
Los archivos fisicos de Storage NO se borran; no manipular storage.objects.
No crea/modifica funciones, tablas persistentes, permisos ni esquemas.
*/

BEGIN;
SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';

DO $reinicio_global$
DECLARE
  v_servidor text;
  v_tabla record;
  v_lista text;
  v_dependencias text;
  v_conteo bigint;
  v_snapshot jsonb;
  v_desvinculados bigint;
  v_operativas constant text[] := ARRAY[
    'tb_operacion_carga_excel', 'tb_operacion_proceso',
    'tb_operacion_proceso_eliminada', 'tb_operacion_caja',
    'tb_caja_operativa_cierre', 'tb_pago_deuda_match_distribucion',
    'tb_recaudacion_lote', 'tb_recaudacion_lote_operacion',
    'tb_operacion_recordatorio', 'tb_operacion_recordatorio_envio',
    'tb_alerta_caja_saldo_inicial_envio',
    'tb_asistencia_carga', 'tb_asistencia_carga_his',
    'tb_asistencia_marcacion', 'tb_asistencia_marcacion_his',
    'tb_asistencia_jornada', 'tb_asistencia_jornada_his',
    'tb_asistencia_solicitud', 'tb_asistencia_solicitud_his',
    'tb_compensacion_evento', 'tb_compensacion_evento_his',
    'tb_compensacion_evento_revision', 'tb_compensacion_evento_referencia',
    'tb_compensacion_referido', 'tb_compensacion_referido_his',
    'tb_compensacion_referido_operacion', 'tb_compensacion_atencion',
    'tb_compensacion_calificacion_enlace', 'tb_compensacion_calificacion_envio',
    'tb_compensacion_captacion_revision', 'tb_compensacion_captacion_nota',
    'tb_compensacion_seguimiento_invalidacion', 'tb_compensacion_seguimiento_cola',
    'tb_compensacion_seguimiento_resultado', 'tb_compensacion_seguimiento_historial',
    'tb_compensacion_marketing_campana', 'tb_compensacion_pagos_entrega',
    'tb_compensacion_pancake_importacion', 'tb_compensacion_pancake_conversacion',
    'tb_compensacion_mes_adjudicacion', 'tb_compensacion_mes_premio',
    'tb_compensacion_periodo', 'tb_compensacion_periodo_his',
    'tb_compensacion_liquidacion', 'tb_compensacion_liquidacion_his',
    'tb_compensacion_liquidacion_tramo', 'tb_compensacion_liquidacion_detalle',
    'tb_compensacion_cierre', 'tb_compensacion_cierre_his',
    'tb_compensacion_cierre_liquidacion', 'tb_compensacion_aprobacion',
    'tb_compensacion_pago', 'tb_compensacion_ajuste', 'tb_compensacion_ajuste_his',
    'tb_compensacion_exportacion',
    'tb_compensacion_calidad_diaria', 'tb_compensacion_hallazgo_correccion'
  ];
  v_configuracion constant text[] := ARRAY[
    'tb_compensacion_cargo', 'tb_compensacion_cargo_his',
    'tb_compensacion_jornada', 'tb_compensacion_jornada_his',
    'tb_compensacion_jornada_vigencia',
    'tb_compensacion_colaborador', 'tb_compensacion_colaborador_his',
    'tb_compensacion_colaborador_importe', 'tb_compensacion_colaborador_importe_his',
    'tb_compensacion_equipo_liderazgo', 'tb_compensacion_equipo_liderazgo_his',
    'tb_compensacion_plan', 'tb_compensacion_plan_his',
    'tb_compensacion_plan_version', 'tb_compensacion_plan_version_his',
    'tb_compensacion_concepto', 'tb_compensacion_concepto_his',
    'tb_compensacion_regla', 'tb_compensacion_regla_his',
    'tb_compensacion_meta_sede', 'tb_compensacion_meta_sede_his',
    'tb_compensacion_asignacion', 'tb_compensacion_asignacion_his',
    'tb_compensacion_cuenta_pago', 'tb_compensacion_cuenta_pago_his',
    'tb_compensacion_excepcion', 'tb_compensacion_excepcion_his',
    'tb_compensacion_acceso', 'tb_compensacion_acceso_his',
    'tb_compensacion_penalidad_tipo', 'tb_compensacion_penalidad_tipo_his',
    'tb_compensacion_configuracion_efectiva',
    'tb_compensacion_evento_tipo', 'tb_compensacion_evento_tipo_his',
    'tb_compensacion_pancake_mes', 'tb_compensacion_pancake_identidad'
  ];
BEGIN
  /* Primera accion: comprobar identidad real ANTES de locks o mutaciones. */
  SELECT system_identifier::text INTO v_servidor FROM pg_control_system();
  IF v_servidor IS DISTINCT FROM '7666007964130682852'
     OR current_database() <> 'postgres' THEN
    RAISE EXCEPTION 'Reinicio bloqueado: el servidor/base no es el desarrollo autorizado.';
  END IF;

  /* No incorporar automaticamente tablas futuras solo por su prefijo. */
  SELECT string_agg(c.relname, ', ' ORDER BY c.relname) INTO v_dependencias
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p')
    AND (starts_with(c.relname, 'tb_compensacion_') OR starts_with(c.relname, 'tb_asistencia_'))
    AND NOT (c.relname = ANY(v_operativas || v_configuracion));
  IF v_dependencias IS NOT NULL THEN
    RAISE EXCEPTION 'Revisar tablas nuevas antes del reinicio: %', v_dependencias;
  END IF;
  IF to_regclass('public.tb_operacion_proceso') IS NULL
     OR to_regclass('public.tb_compensacion_colaborador') IS NULL THEN
    RAISE EXCEPTION 'Faltan tablas base; no se ejecuta una limpieza parcial.';
  END IF;

  CREATE TEMP TABLE tmp_reinicio_global_tablas ON COMMIT DROP AS
  SELECT c.oid, c.relname::text AS nombre, c.relname = ANY(v_operativas) AS eliminar,
    CASE c.relname
      WHEN 'tb_caja_operativa' THEN ARRAY['saldo_inicial','saldo_total','saldo_actual',
        'total_recaudado','ingresos','ingresos_retenido','gastos','ganancia',
        'ganancia_retenido','salida','operaciones','fuera_horario','fecha_apertura']
      WHEN 'tb_ruta_operacion_kpi' THEN ARRAY['caja_inicial','caja_actual','total_recaudado',
        'ingresos','salidas','gastos_operacionales','ganancias','ingresos_retenidos',
        'fuera_horario','pendiente_depositar','total_efectivizacion','total_pago_deuda']
      WHEN 'tb_compensacion_pancake_mes' THEN ARRAY['certificacion','revision']
      ELSE ARRAY[]::text[] END AS columnas_reiniciadas
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'public' AND c.relkind IN ('r', 'p');

  /* No seguir referencias hacia datos no autorizados para borrar. */
  SELECT string_agg(format('%s -> %s', fk.conrelid::regclass, fk.confrelid::regclass), ', ')
  INTO v_dependencias
  FROM pg_constraint fk
  JOIN tmp_reinicio_global_tablas padre ON padre.oid = fk.confrelid AND padre.eliminar
  WHERE fk.contype = 'f' AND NOT EXISTS (
    SELECT 1 FROM tmp_reinicio_global_tablas hijo WHERE hijo.oid = fk.conrelid AND hijo.eliminar
  );
  IF v_dependencias IS NOT NULL THEN
    RAISE EXCEPTION 'Dependencias fuera del alcance; no se borrara por cascada: %', v_dependencias;
  END IF;

  /* Bloquear escrituras mientras se comprueba y ejecuta el reinicio. */
  FOR v_tabla IN SELECT * FROM tmp_reinicio_global_tablas ORDER BY nombre LOOP
    EXECUTE format('LOCK TABLE public.%I IN %s MODE', v_tabla.nombre,
      CASE WHEN v_tabla.eliminar THEN 'ACCESS EXCLUSIVE' ELSE 'SHARE ROW EXCLUSIVE' END);
  END LOOP;

  /* Capturar el alcance antes de desvincular clientes y vaciar operaciones. */
  CREATE TEMP TABLE tmp_reinicio_global_clientes ON COMMIT DROP AS
  SELECT c.id, c.id_usuario
  FROM public.tb_cliente c
  WHERE EXISTS (
    SELECT 1 FROM public.tb_compensacion_colaborador col
    WHERE col.id_usuario = c.id_usuario
  );

  CREATE TEMP TABLE tmp_reinicio_global_resumen (
    tabla text PRIMARY KEY, antes bigint NOT NULL, despues bigint
  ) ON COMMIT DROP;
  CREATE TEMP TABLE tmp_reinicio_global_protegidas (
    tabla text PRIMARY KEY, contenido jsonb NOT NULL
  ) ON COMMIT DROP;
  FOR v_tabla IN SELECT * FROM tmp_reinicio_global_tablas ORDER BY nombre LOOP
    EXECUTE format('SELECT count(*) FROM public.%I', v_tabla.nombre) INTO v_conteo;
    INSERT INTO tmp_reinicio_global_resumen VALUES (v_tabla.nombre, v_conteo, NULL);
    IF NOT v_tabla.eliminar THEN
      IF v_tabla.nombre = 'tb_cliente' THEN
        /* Resultado esperado: solo cambia el usuario de los clientes capturados. */
        SELECT coalesce(jsonb_agg(j ORDER BY j::text), '[]'::jsonb)
        INTO v_snapshot
        FROM (
          SELECT to_jsonb(c) || CASE WHEN alcance.id IS NOT NULL
            THEN jsonb_build_object('id_usuario', NULL) ELSE '{}'::jsonb END AS j
          FROM public.tb_cliente c
          LEFT JOIN tmp_reinicio_global_clientes alcance ON alcance.id = c.id
        ) s;
      ELSIF v_tabla.nombre = 'tb_cliente_his' THEN
        /* Historial anterior intacto, mas un snapshot por desvinculacion. */
        SELECT coalesce(jsonb_agg(j ORDER BY j::text), '[]'::jsonb)
        INTO v_snapshot
        FROM (
          SELECT to_jsonb(h) AS j FROM public.tb_cliente_his h
          UNION ALL
          SELECT to_jsonb(c) || jsonb_build_object('id_usuario', NULL)
          FROM public.tb_cliente c
          JOIN tmp_reinicio_global_clientes alcance ON alcance.id = c.id
        ) s;
      ELSE
        EXECUTE format($sql$
          SELECT coalesce(jsonb_agg(j ORDER BY j::text), '[]'::jsonb)
          FROM (SELECT to_jsonb(t) - %L::text[] AS j FROM public.%I t) s
        $sql$, v_tabla.columnas_reiniciadas, v_tabla.nombre) INTO v_snapshot;
      END IF;
      INSERT INTO tmp_reinicio_global_protegidas VALUES (v_tabla.nombre, v_snapshot);
    END IF;
  END LOOP;

  /* Mantener el catalogo; retirar exclusivamente la atribucion a Compensaciones. */
  UPDATE public.tb_cliente c
  SET id_usuario = NULL
  FROM tmp_reinicio_global_clientes alcance
  WHERE c.id = alcance.id AND c.id_usuario = alcance.id_usuario;
  GET DIAGNOSTICS v_desvinculados = ROW_COUNT;
  IF v_desvinculados <> (SELECT count(*) FROM tmp_reinicio_global_clientes)
     OR EXISTS (
       SELECT 1 FROM public.tb_cliente c
       JOIN public.tb_compensacion_colaborador col ON col.id_usuario = c.id_usuario
     ) THEN
    RAISE EXCEPTION 'Registro Nuevo conserva atribuciones; se revierte el reinicio.';
  END IF;
  RAISE NOTICE 'Clientes conservados y desvinculados de su registrador: %', v_desvinculados;

  /* El UPDATE de clientes dispara seguimiento. Vaciar DESPUES para incluir
     esas invalidaciones y reiniciar sus identidades sin deshabilitar triggers. */
  SELECT string_agg(format('public.%I', nombre), ', ' ORDER BY nombre)
  INTO v_lista FROM tmp_reinicio_global_tablas WHERE eliminar;
  EXECUTE 'TRUNCATE TABLE ' || v_lista || ' RESTART IDENTITY RESTRICT';

  /* Mantener cajas/identificadores, vaciar solo saldos y acumulados. */
  UPDATE public.tb_caja_operativa
  SET saldo_inicial = 0, saldo_total = 0, saldo_actual = 0, total_recaudado = 0,
      ingresos = 0, ingresos_retenido = 0, gastos = 0, ganancia = 0,
      ganancia_retenido = 0, salida = 0, operaciones = 0, fuera_horario = 0,
      fecha_apertura = now();
  UPDATE public.tb_ruta_operacion_kpi
  SET caja_inicial = 0, caja_actual = 0, total_recaudado = 0, ingresos = 0,
      salidas = 0, gastos_operacionales = 0, ganancias = 0, ingresos_retenidos = 0,
      fuera_horario = 0, pendiente_depositar = 0, total_efectivizacion = 0, total_pago_deuda = 0;
  IF to_regclass('public.tb_compensacion_pancake_mes') IS NOT NULL THEN
    UPDATE public.tb_compensacion_pancake_mes
    SET certificacion = NULL, revision = revision + 1 WHERE certificacion IS NOT NULL;
    IF EXISTS (SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE certificacion IS NOT NULL) THEN
      RAISE EXCEPTION 'Pancake conserva certificaciones sin datos; se revierte.';
    END IF;
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.tb_caja_operativa
    WHERE ARRAY[saldo_inicial,saldo_total,saldo_actual,total_recaudado,ingresos,
      ingresos_retenido,gastos,ganancia,ganancia_retenido,salida,operaciones,fuera_horario]
      IS DISTINCT FROM array_fill(0::numeric, ARRAY[12])
  ) OR EXISTS (
    SELECT 1 FROM public.tb_ruta_operacion_kpi
    WHERE ARRAY[caja_inicial,caja_actual,total_recaudado,ingresos,salidas,
      gastos_operacionales,ganancias,ingresos_retenidos,fuera_horario,
      pendiente_depositar,total_efectivizacion,total_pago_deuda]
      IS DISTINCT FROM array_fill(0::numeric, ARRAY[12])
  ) THEN
    RAISE EXCEPTION 'Cajas o KPI no quedaron en cero; se revierte.';
  END IF;

  /* Comprobar tambien los UPDATE: ningun trigger debe recrear datos operativos. */
  FOR v_tabla IN SELECT * FROM tmp_reinicio_global_tablas ORDER BY nombre LOOP
    EXECUTE format('SELECT count(*) FROM public.%I', v_tabla.nombre) INTO v_conteo;
    UPDATE tmp_reinicio_global_resumen SET despues = v_conteo WHERE tabla = v_tabla.nombre;
    IF v_tabla.eliminar AND v_conteo <> 0 THEN
      RAISE EXCEPTION 'La tabla % no quedo vacia; se revierte el reinicio.', v_tabla.nombre;
    END IF;
    IF NOT v_tabla.eliminar THEN
      EXECUTE format($sql$
        SELECT coalesce(jsonb_agg(j ORDER BY j::text), '[]'::jsonb)
        FROM (SELECT to_jsonb(t) - %L::text[] AS j FROM public.%I t) s
      $sql$, v_tabla.columnas_reiniciadas, v_tabla.nombre) INTO v_snapshot;
      IF v_snapshot IS DISTINCT FROM (
        SELECT contenido FROM tmp_reinicio_global_protegidas WHERE tabla = v_tabla.nombre
      ) THEN
        RAISE EXCEPTION 'Cambio inesperado en tabla protegida %; se revierte.', v_tabla.nombre;
      END IF;
    END IF;
    RAISE NOTICE '%: % -> % (%)', v_tabla.nombre,
      (SELECT antes FROM tmp_reinicio_global_resumen WHERE tabla = v_tabla.nombre),
      v_conteo, CASE WHEN v_tabla.eliminar THEN 'vaciada'
        WHEN v_tabla.nombre = 'tb_cliente' THEN 'clientes conservados, atribucion reiniciada'
        WHEN v_tabla.nombre = 'tb_cliente_his' THEN 'historial conservado con desvinculaciones'
        ELSE 'conservada' END;
  END LOOP;
  RAISE NOTICE 'Reinicio global de desarrollo verificado. Configuracion y colaboradores conservados.';
END;
$reinicio_global$;

/* Resultado revisable antes de COMMIT, incluye tablas preservadas. */
SELECT tabla, antes, despues FROM tmp_reinicio_global_resumen ORDER BY tabla;
COMMIT;

-- Sin generador DROP FUNCTION: este archivo contiene un bloque DO, no funciones.
