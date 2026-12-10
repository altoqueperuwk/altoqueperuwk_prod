-- Debe devolver 1 fila: anon = false, authenticated = true.
SELECT oid::regprocedure::text AS funcion,
  has_function_privilege('anon', oid, 'execute') AS anon,
  has_function_privilege('authenticated', oid, 'execute') AS authenticated
FROM pg_proc
WHERE pronamespace = 'public'::regnamespace
  AND proname = 'f_get_tb_operacion_aviso_solicitudes';
