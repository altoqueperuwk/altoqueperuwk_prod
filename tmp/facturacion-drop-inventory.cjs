const fs=require('node:fs');
const names={20:['f_private_compensacion_contexto','f_private_compensacion_evento_contexto'],29:['f_private_compensacion_incidencia_validar_alcance','f_get_tb_compensacion_incidencia_catalogo','f_post_tb_compensacion_incidencia','f_post_tb_compensacion_incidencia_resolver','f_get_tb_compensacion_incidencia'],30:['f_private_compensacion_liquidacion_simular']};
for(const [prefix,list] of Object.entries(names)){
 const dir='backend/backend_implementacion/';const p=dir+fs.readdirSync(dir).find(x=>x.startsWith(prefix+'.'));let s=fs.readFileSync(p,'utf8');
 s+='\n-- Firmas afectadas por Facturacion; consulta informativa, no ejecuta DROP.\nSELECT \'DROP FUNCTION IF EXISTS \' || n.nspname || \'.\' || p.proname || \'(\' ||\n       pg_get_function_identity_arguments(p.oid) || \');\' AS drop_statement\nFROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace\nWHERE p.proname IN ('+list.map(x=>"'"+x+"'").join(',')+')\nORDER BY n.nspname,p.proname;\n';fs.writeFileSync(p,s);
}
