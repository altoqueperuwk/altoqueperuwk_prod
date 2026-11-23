const fs=require('fs'),path=require('path'),os=require('os');const {connection}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{let privateSql=(await c.query("select pg_get_functiondef(oid) def from pg_proc where pronamespace='public'::regnamespace and proname='f_private_compensacion_atc_trazabilidad_validar'")).rows[0].def;
const old="IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e";
if(!privateSql.includes(old))throw Error('No se encontro el control de evidencia esperado');
privateSql=privateSql.replace(old,"IF tipo.categoria='TARJETA_TERCERO' AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e").trim()+';';
fs.writeFileSync('backend/backend_implementacion/102.compensaciones_llamadas_sin_evidencia_obligatoria.sql',`-- Retira evidencia obligatoria solo de Llamadas. Mantiene revision independiente y tarifas.
-- Requiere 101. Conserva adjuntos antiguos y la evidencia obligatoria de Tarjetas.
BEGIN;
CREATE OR REPLACE FUNCTION public.f_post_compensacion_llamada_trazable(
 p_dni varchar,p_nombre varchar,p_clave uuid,p_celular text,p_id_colaborador bigint,p_evidencia text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $function$
DECLARE resultado jsonb;
BEGIN
 resultado:=public.f_post_compensacion_llamada_contacto(p_dni,p_nombre,p_clave,p_celular,p_id_colaborador);
 -- Compatibilidad con clientes antiguos que aun envian un enlace voluntariamente.
 IF nullif(btrim(p_evidencia),'') IS NOT NULL THEN
  PERFORM public.f_post_compensacion_atc_sustento((resultado->>'id')::bigint,p_evidencia,NULL);
 END IF;
 RETURN resultado;
END; $function$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_llamada_trazable(varchar,varchar,uuid,text,bigint,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_llamada_trazable(varchar,varchar,uuid,text,bigint,text) TO authenticated;

${privateSql}
REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_trazabilidad_validar(bigint) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_post_compensacion_llamada_trazable','f_private_compensacion_atc_trazabilidad_validar')
ORDER BY n.nspname,p.proname;
`);console.log('SQL102 generado con la validacion vigente');}finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1});
