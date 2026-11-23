const fs = require('node:fs');
const path = require('node:path');
const {root,connection,artifactDir,hash} = require('./db-development.cjs');
const tests = require('./pruebas-b04.cjs');
const client = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const name = 'f_private_compensacion_liquidacion_simular';
const file = '30.compensaciones_preliquidacion_funciones.sql';
const source = fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8');
const start = source.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`);
const as = source.indexOf('AS $$',start);
const end = source.indexOf('$$;',as+5);
if(start<0 || as<start || end<as) throw new Error('Funcion no encontrada');
const definition = source.slice(start,end+3);
const added = /  UNION ALL\r?\n  SELECT jsonb_build_object\(\r?\n    'codigo', 'ASISTENCIA_MARCACION_INCOMPLETA',[\s\S]*?    AND aj\.estado_dia IN \('FALTA_ENTRADA', 'FALTA_SALIDA', 'PENDIENTE'\)\r?\n\r?\n/g;
if ([...definition.matchAll(added)].length!==1) throw new Error('Bloque B04 ambiguo');
const body = s=>s.match(/\bAS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/\s+/g,' ').trim();
async function run() {
  const dir = artifactDir('B04');
  const report = {block:'B04',environment:'development',applied:false,checks:[],artifacts:path.relative(root,dir)};
  let tx=false;
  try {
    await client.connect(); await client.query('BEGIN'); tx=true;
    await client.query("SET LOCAL lock_timeout='5s'");
    // Solo para esta transaccion de pruebas: evita compilacion JIT repetida de fixtures.
    await client.query('SET LOCAL jit=off');
    const before=(await client.query(`SELECT pg_get_functiondef(oid) AS definition,
      pg_get_function_identity_arguments(oid) AS signature,prosecdef,proconfig,proacl::text AS acl
      FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1`,[name])).rows;
    if(before.length!==1)throw new Error('Firma ausente o ambigua');
    if(body(before[0].definition)!==body(definition.replace(added,'')) && body(before[0].definition)!==body(definition))
      throw new Error('Destino tiene diferencias ajenas a B04');
    fs.writeFileSync(path.join(dir,'baseline.json'),JSON.stringify(before[0],null,2));
    fs.writeFileSync(path.join(dir,'rollback.sql'),'BEGIN;\n'+before[0].definition+'\nCOMMIT;\n');
    await client.query(definition);
    report.checks.push(...await tests(client));
    const after=(await client.query(`SELECT pg_get_function_identity_arguments(oid) AS signature,
      prosecdef,proconfig,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1`,[name])).rows[0];
    for (const key of ['signature','prosecdef','proconfig','acl']) {
      if(JSON.stringify(before[0][key])!==JSON.stringify(after[key])) throw new Error('Contrato alterado: '+key);
      report.checks.push({name:'contrato_'+key,actual:'conservado'});
    }
    const errors=Number((await client.query("SELECT count(*) AS n FROM f_private_compensacion_validacion_hallazgos(NULL,false) WHERE nivel='ERROR'")).rows[0].n);
    if(errors) throw new Error('Integridad bloquea COMMIT: '+errors);
    report.checks.push({name:'integridad',actual:0});
    report.change={file,name,sha256:hash(definition)};
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'validated_pending_finish'},null,2));
    await client.query(apply?'COMMIT':'ROLLBACK'); tx=false;
    report.applied=apply; report.status=apply?'committed':'validated_rolled_back';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    console.log(JSON.stringify({status:report.status,checks:report.checks.length,artifacts:report.artifacts},null,2));
  } catch(e) {
    if(tx) await client.query('ROLLBACK').catch(()=>{});
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'failed_rolled_back',error:{code:e.code,message:e.message}},null,2));
    console.error(JSON.stringify({status:'failed_rolled_back',message:e.message,artifacts:report.artifacts})); process.exitCode=1;
  } finally {await client.end();}
}
run();
