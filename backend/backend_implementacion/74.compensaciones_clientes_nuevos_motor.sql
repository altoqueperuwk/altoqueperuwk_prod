-- Adaptacion exclusiva de captacion del bloque 55-58. Instalar DESPUES de 30/58.
-- No ejecuta calculos, no modifica liquidaciones ni periodos existentes.
-- No copiar/reemplazar el motor completo: comprobar su contrato antes de editarlo.
DO $patch$
DECLARE
  funcion regprocedure := to_regprocedure('public.f_private_compensacion_liquidacion_simular(bigint,bigint)');
  definicion text;
  anterior text := 'JOIN public.tb_cliente cli ON cli.id_usuario = c.id_usuario';
  nueva text := $fragmento$JOIN public.tb_cliente cli ON cli.id_usuario = c.id_usuario
    -- ATC_R09_R15_CAPTACION: LIVE reserva el aporte aun si falta evidencia/regla.
    AND NOT EXISTS (
      SELECT 1 FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=ev.id AND ref.id_cliente=cli.id
      WHERE ev.id_colaborador_beneficiario=c.id AND ev.fuente='CLIENTE'
        AND ev.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS'
    )$fragmento$;
BEGIN
  IF funcion IS NULL THEN RAISE EXCEPTION 'Instala primero el motor 30; no se adapto captacion'; END IF;
  definicion := pg_get_functiondef(funcion);
  IF strpos(definicion,'ATC_R09_R15_CAPTACION')>0 THEN
    IF strpos(definicion,'''CAPTACION:''')=0 OR strpos(definicion,'INTERVAL ''168 hours''')=0 THEN
      RAISE EXCEPTION 'Adaptacion ATC incompleta: revisar el motor';
    END IF;
    RETURN;
  END IF;
  IF (length(definicion)-length(replace(definicion,anterior,'')))/length(anterior)<>1
    OR strpos(definicion,'''CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS''')=0 THEN
    RAISE EXCEPTION 'Contrato del motor distinto: revisar adaptador ATC antes de instalar';
  END IF;
  -- La clave de captacion no cambia al variar operacion, concepto o version.
  anterior := 'cli.fecha_registro + INTERVAL ''7 days''';
  IF (length(definicion)-length(replace(definicion,anterior,'')))/length(anterior)<>1 THEN
    RAISE EXCEPTION 'Ventana del motor no reconocida';
  END IF;
  definicion := replace(definicion,anterior,'cli.fecha_registro + INTERVAL ''168 hours''');
  anterior := 'JOIN public.tb_cliente cli ON cli.id_usuario = c.id_usuario';
  definicion := replace(definicion,anterior,nueva);
  anterior := '''clave_origen'', ''OPERACION:'' || ro.id_operacion || '':REGLA:'' || ro.id_regla';
  IF (length(definicion)-length(replace(definicion,anterior,'')))/length(anterior)<>1 THEN
    RAISE EXCEPTION 'Clave del motor no reconocida';
  END IF;
  definicion := replace(definicion,anterior,$clave$'clave_origen', CASE WHEN ro.fuente_operacion='CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'
      THEN 'CAPTACION:' || ro.id_cliente || ':' || p_id_colaborador
      ELSE 'OPERACION:' || ro.id_operacion || ':REGLA:' || ro.id_regla END$clave$);
  EXECUTE definicion;
END;
$patch$;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_liquidacion_simular')
ORDER BY n.nspname, p.proname;
