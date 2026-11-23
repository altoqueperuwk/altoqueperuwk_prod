const fs=require('node:fs');
const defs=JSON.parse(fs.readFileSync('tmp/dashboard-catalogos-antes.json','utf8'));
const functions=defs.map(({definicion})=>definicion.replaceAll("'Registro Nuevo y Efectivización'","'Registro Nuevo'").replaceAll("'Atención Presencial Calificada'","'Atención Calificada'").trim()+';').join('\n\n');
fs.writeFileSync('backend/backend_implementacion/101.compensaciones_nombres_conceptos.sql',`-- Nombres transversales: menu, Dashboard y catalogo de conceptos existentes.
-- Instalar despues de SQL100. No modifica codigos, reglas, tarifas ni snapshots consolidados.
BEGIN;

UPDATE public.tb_compensacion_concepto SET nombre='Registro Nuevo'
WHERE codigo='COMISION_REGISTRO_EFECTIVIZACION' AND nombre IS DISTINCT FROM 'Registro Nuevo';
UPDATE public.tb_compensacion_concepto SET nombre='Atención Calificada'
WHERE codigo='COMISION_CALIFICACION_PRESENCIAL' AND nombre IS DISTINCT FROM 'Atención Calificada';

${functions}

REVOKE ALL ON FUNCTION public.f_private_compensacion_mis_bonos_catalogo() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_mis_bonos_catalogo(bigint) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_mis_bonos_catalogo')
ORDER BY n.nspname,p.proname;
`);
