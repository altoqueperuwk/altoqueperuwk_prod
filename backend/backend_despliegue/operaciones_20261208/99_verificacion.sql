-- 99. Verificacion posterior. SOLO LECTURA.
-- Esperado: 8 funciones y 2 tablas. anon_ejecuta = false en todas.
-- authenticated_ejecuta = false solo en las dos f_private_pago_deuda_reversion_*.
SELECT p.proname AS funcion,
       has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_ejecuta,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_ejecuta
FROM pg_proc p
WHERE p.pronamespace = 'public'::regnamespace
  AND p.proname IN (
    'f_get_tb_operacion_carga_observada', 'f_post_tb_operacion_carga_observada',
    'f_post_tb_operacion_carga_observada_estado', 'f_private_pago_deuda_reversion_usuario',
    'f_private_pago_deuda_reversion_analisis', 'f_get_tb_pago_deuda_reversion',
    'f_patch_tb_pago_deuda_reiniciar_devolucion', 'f_patch_tb_pago_deuda_eliminar_comision')
ORDER BY 1;

SELECT c.relname AS tabla,
       c.relrowsecurity AS rls,
       has_table_privilege('authenticated', c.oid, 'SELECT') AS authenticated_lee
FROM pg_class c
WHERE c.relnamespace = 'public'::regnamespace
  AND c.relname IN ('tb_operacion_carga_observada', 'tb_pago_deuda_reversion')
ORDER BY 1;
