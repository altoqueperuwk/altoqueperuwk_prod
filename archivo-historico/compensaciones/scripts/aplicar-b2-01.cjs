const fs=require('node:fs');const path=require('node:path');
const {root,connection,artifactDir,hash}=require('./db-development.cjs');
const tests=require('./pruebas-b2-01.cjs');const client=connection(process.argv[2]);
const apply=process.argv.includes('--apply-development');
const name='f_get_tb_compensacion_colaborador_ficha';
const signature='bigint, character varying, bigint, bigint, bigint, date, integer, integer';
const file='21.compensaciones_asignaciones_cuentas_funciones.sql';
const source=fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8');
const start=source.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`);const as=source.indexOf('AS $$',start);const end=source.indexOf('$$;',as+5);
if(start<0||as<start||end<as)throw new Error('Fachada faltante');const definition=source.slice(start,end+3);
const body=s=>s.match(/\bAS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/\s+/g,' ').trim();
async function run(){const dir=artifactDir('B2-01');const report={block:'B2-01',environment:'development',applied:false,checks:[],artifacts:path.relative(root,dir)};let tx=false;
try{await client.connect();await client.query('BEGIN');tx=true;await client.query("SET LOCAL lock_timeout='5s'");await client.query('SET LOCAL jit=off');
const old=(await client.query("SELECT pg_get_functiondef(oid) AS definition,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name])).rows;
// Unicamente admite la primera entrega B2-01 conocida o la definicion propuesta.
if(old.length>1||old.length&&body(old[0].definition)!==body(definition)
  && hash(body(old[0].definition))!=='cbb09e78e6a235e3ac37e2dedba95b4db9827a4008cbeccc32a269209227db5e')throw new Error('Fachada ya existe con diferencias');
fs.writeFileSync(path.join(dir,'baseline.json'),JSON.stringify(old,null,2));
fs.writeFileSync(path.join(dir,'rollback.sql'),'BEGIN;\n'+(old.length?old[0].definition:`DROP FUNCTION IF EXISTS public.${name}(${signature});`)+'\nCOMMIT;\n');
await client.query(definition);await client.query(`REVOKE ALL ON FUNCTION public.${name}(${signature}) FROM PUBLIC,anon`);await client.query(`GRANT EXECUTE ON FUNCTION public.${name}(${signature}) TO authenticated`);
for(const [role,expected]of [['anon',false],['authenticated',true]]){const actual=(await client.query("SELECT has_function_privilege($1,oid,'EXECUTE') AS v FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$2",[role,name])).rows[0].v;if(actual!==expected)throw new Error('ACL incorrecta: '+role);report.checks.push({name:'acl_'+role,actual});}
report.checks.push(...await tests(client));
const n=Number((await client.query("SELECT count(*) AS n FROM f_private_compensacion_validacion_hallazgos(NULL,false) WHERE nivel='ERROR'")).rows[0].n);if(n)throw new Error('Hallazgos ERROR: '+n);report.checks.push({name:'integridad',actual:0});
report.change={file,name,sha256:hash(definition)};
fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'validated_pending_finish'},null,2));await client.query(apply?'COMMIT':'ROLLBACK');tx=false;
report.applied=apply;report.status=apply?'committed':'validated_rolled_back';fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({status:report.status,checks:report.checks.length,artifacts:report.artifacts},null,2));
}catch(e){if(tx)await client.query('ROLLBACK').catch(()=>{});fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'failed_rolled_back',error:{code:e.code,message:e.message}},null,2));console.error(JSON.stringify({status:'failed_rolled_back',message:e.message,artifacts:report.artifacts}));process.exitCode=1;}finally{await client.end();}}
run();
