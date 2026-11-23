-- Homologacion puntual del hotfix 3fbcd30. NO ejecutar el archivo 05 completo.
-- Solo para las definiciones de desarrollo auditadas (proyecto ouehhtlrcvcixurgonrb).
-- El ejecutor debe verificar el destino antes de conectar. Las huellas siguientes
-- rechazan versiones distintas; no son una credencial ni una identificacion del proyecto.
-- Es idempotente, no hace DROP, no cambia firmas, ACL, formulas ni datos de negocio.
-- El bloque DO es atomico. El ejecutor lo incluye ademas en una transaccion con pruebas.
DO $homologar$
DECLARE
  v_expected record;
  v_oid oid;
  v_before text;
  v_after text;
  v_anchor text;
  v_gate text := $gate$  -- HOTFIX 2026-10-20: coordinacion transaccional sin espera, compartida por ambos KPI.
  -- Si hay conflicto se aborta; nunca se omite la sincronizacion contable.
  IF NOT pg_catalog.pg_try_advisory_xact_lock(
    1096043344, pg_catalog.hashtext(pg_catalog.lower(pg_catalog.btrim(p_ruta)))
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '55P03',
      MESSAGE = 'Otra operacion esta actualizando las cajas de esta ruta. Reintenta en unos segundos.';
  END IF;

$gate$;
  v_prelock text := $prelock$  -- HOTFIX 2026-10-20: reservar las cajas que el UPDATE siguiente ya modifica.
  -- Orden estable + NOWAIT: no esperar otra caja conservando bloqueos previos.
  PERFORM c.id
  FROM public.tb_caja_operativa c
  WHERE c.id_estado = v_estado_activo_id
    AND EXISTS (
      SELECT 1
      FROM public.tb_ruta_operacion_caja rc
      WHERE rc.ruta = p_ruta
        AND rc.id_estado = v_estado_activo_id
        AND rc.id_empresa = c.id_empresa
        AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
    )
  ORDER BY c.id
  FOR UPDATE OF c NOWAIT;

$prelock$;
BEGIN
  PERFORM set_config('check_function_bodies', 'on', true);
  FOR v_expected IN
    SELECT * FROM (VALUES
      ('f_apply_tb_operacion_caja_delta', 10, '444cc8e8e2d513565780756146a6485b', '47909751a8b2a4bd40ea1e4df4fd7c36'),
      ('f_post_tb_operacion_caja', 24, '6842635b23c573a63577039e2533dee1', 'dcf69597be4e91377570a9d774cbfc56'),
      ('f_sync_tb_ruta_operacion_kpi_caja', 2, 'b435bf9e3b8ab4bb52ab5efbfac65adb', '5fa703dd257b4e9738eeeb221e8d0c81'),
      ('f_sync_tb_ruta_operacion_kpi_operacion', 2, '487038f2875cb81ee61b0bb4909fce64', 'b93e635895ae1ef5d89c1b88909cf92c'),
      ('f_sync_tb_ruta_operacion_kpi_operacion', 3, 'bf3463800cb05b57c6169fe8f67267a9', '4fac5839b8f3d901f03ebb0f7fd49acf')
    ) AS expected(name, nargs, before_hash, after_hash)
  LOOP
    SELECT p.oid, replace(pg_get_functiondef(p.oid), E'\r\n', E'\n')
    INTO STRICT v_oid, v_before
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = v_expected.name
      AND p.pronargs = v_expected.nargs;

    IF md5(v_before) = v_expected.after_hash THEN
      CONTINUE;
    END IF;
    IF md5(v_before) <> v_expected.before_hash THEN
      RAISE EXCEPTION 'Definicion inesperada de %(%) argumentos. Reauditar antes de homologar.',
        v_expected.name, v_expected.nargs;
    END IF;

    IF v_expected.name IN ('f_post_tb_operacion_caja', 'f_apply_tb_operacion_caja_delta') THEN
      v_anchor := E'  WHERE c.id = p_id_caja\n  LIMIT 1\n  FOR UPDATE;';
      v_after := replace(v_before, v_anchor,
        E'  WHERE c.id = p_id_caja\n  LIMIT 1\n  FOR UPDATE OF c NOWAIT;');
    ELSE
      v_anchor := E'  SELECT id\n  INTO v_estado_activo_id\n  FROM public.tb_estado';
      v_after := replace(v_before, v_anchor, v_gate || v_anchor);
      IF v_expected.name = 'f_sync_tb_ruta_operacion_kpi_caja' THEN
        v_anchor := '  INSERT INTO public.tb_ruta_operacion_kpi (';
        v_after := replace(v_after, v_anchor, v_prelock || v_anchor);
      END IF;
    END IF;

    IF md5(v_after) <> v_expected.after_hash THEN
      RAISE EXCEPTION 'Parche distinto del hotfix esperado para %', v_expected.name;
    END IF;
    EXECUTE v_after;
    IF md5(replace(pg_get_functiondef(v_oid), E'\r\n', E'\n')) <> v_expected.after_hash THEN
      RAISE EXCEPTION 'No se pudo verificar la homologacion de %', v_expected.name;
    END IF;
  END LOOP;
END;
$homologar$;

-- Solo solicita recarga de cache; no ejecuta ninguna RPC financiera.
NOTIFY pgrst, 'reload schema';

-- Generador informativo, NO ejecutar DROP para aplicar este hotfix.
SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN (
  'f_post_tb_operacion_caja',
  'f_apply_tb_operacion_caja_delta',
  'f_sync_tb_ruta_operacion_kpi_caja',
  'f_sync_tb_ruta_operacion_kpi_operacion'
)
ORDER BY n.nspname, p.proname;
