const fs=require('node:fs');const path=require('node:path');
const {root,connection,artifactDir,hash}=require('./db-development.cjs');
const tests=require('./pruebas-b2-02.cjs');const client=connection(process.argv[2]);
const apply=process.argv.includes('--apply-development');
const file='25.compensaciones_asistencia_importacion_funciones.sql';
const targets=[['f_private_asistencia_estados_visualizacion','timestamptz,timestamptz,timestamptz,timestamptz,integer,character varying,boolean',false],
 ['f_get_tb_asistencia_panel','date,date,bigint,bigint,character varying,character varying,integer,integer',true]];
const source=fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8');
const extract=name=>{const i=source.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`);const a=source.indexOf('AS $$',i);const e=source.indexOf('$$;',a+5);if(i<0||a<i||e<a)throw new Error('Funcion faltante');return source.slice(i,e+3);};
const body=s=>s.match(/\bAS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/\s+/g,' ').trim();
async function run(){const dir=artifactDir('B2-02');const report={block:'B2-02',environment:'development',applied:false,checks:[],changes:[],artifacts:path.relative(root,dir)};let tx=false;
try{await client.connect();await client.query('BEGIN');tx=true;await client.query("SET LOCAL lock_timeout='5s'");await client.query('SET LOCAL jit=off');
const baseline=(await client.query("SELECT proname,pg_get_functiondef(oid) AS definition,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[targets.map(t=>t[0])])).rows;
fs.writeFileSync(path.join(dir,'baseline.json'),JSON.stringify(baseline,null,2));
fs.writeFileSync(path.join(dir,'rollback.sql'),'BEGIN;\n'+[...targets].reverse().map(([name,sig])=>{const old=baseline.find(b=>b.proname===name);return old?old.definition:`DROP FUNCTION IF EXISTS public.${name}(${sig});`;}).join('\n')+'\nCOMMIT;\n');
for(const [name,sig,exposed]of targets){const ddl=extract(name);const old=baseline.filter(b=>b.proname===name);if(old.length>1||old.length&&body(old[0].definition)!==body(ddl))throw new Error('Destino difiere: '+name);
 await client.query(ddl);await client.query(`REVOKE ALL ON FUNCTION public.${name}(${sig}) FROM PUBLIC,anon,authenticated`);if(exposed)await client.query(`GRANT EXECUTE ON FUNCTION public.${name}(${sig}) TO authenticated`);
 for(const role of ['anon','authenticated']){const actual=(await client.query("SELECT has_function_privilege($1,oid,'EXECUTE') AS v FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$2",[role,name])).rows[0].v;if(actual!==(role==='authenticated'&&exposed))throw new Error('ACL incorrecta: '+name);report.checks.push({name:'acl_'+name+'_'+role,actual});}
 report.changes.push({file,name,sha256:hash(ddl)});
}
report.checks.push(...await tests(client));const errors=Number((await client.query("SELECT count(*) AS n FROM f_private_compensacion_validacion_hallazgos(NULL,false) WHERE nivel='ERROR'")).rows[0].n);if(errors)throw new Error('Integridad bloquea: '+errors);report.checks.push({name:'integridad',actual:0});
fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'validated_pending_finish'},null,2));await client.query(apply?'COMMIT':'ROLLBACK');tx=false;report.applied=apply;report.status=apply?'committed':'validated_rolled_back';fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({status:report.status,checks:report.checks.length,artifacts:report.artifacts},null,2));
}catch(e){if(tx)await client.query('ROLLBACK').catch(()=>{});fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'failed_rolled_back',error:{code:e.code,message:e.message}},null,2));console.error(JSON.stringify({status:'failed_rolled_back',message:e.message,artifacts:report.artifacts}));process.exitCode=1;}finally{await client.end();}}
run();
