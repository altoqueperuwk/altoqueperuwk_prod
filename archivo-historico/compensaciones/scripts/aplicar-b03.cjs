const fs=require('node:fs');const path=require('node:path');
const {root,connection,artifactDir,hash}=require('./db-development.cjs');
const tests=require('./pruebas-b03.cjs');const client=connection(process.argv[2]);
const apply=process.argv.includes('--apply-development');
const targets=[
 ['22.compensaciones_matriz_funciones.sql','f_private_compensacion_fechas_no_laborables'],
 ['22.compensaciones_matriz_funciones.sql','f_private_compensacion_validar_configuracion_asistencia'],
 ['22.compensaciones_matriz_funciones.sql','f_private_compensacion_calendario_asignacion'],
 ['22.compensaciones_matriz_funciones.sql','f_post_tb_compensacion_regla','15e0cae605390cb3d11512515fcd2b76c8dfdcb42e2792c4273e9ed11386973c'],
 ['22.compensaciones_matriz_funciones.sql','f_patch_tb_compensacion_regla','995625715649292efa027dc034da59381f26a73b19c2dde64997d46dabf70e39'],
 ['25.compensaciones_asistencia_importacion_funciones.sql','f_private_asistencia_minutos_extra'],
 ['25.compensaciones_asistencia_importacion_funciones.sql','f_private_asistencia_consolidar_carga','728aceb28a834d9841f13aaffa4d32354359f2a63ecafa3c6d5f98c9c6cbcc19'],
 ['26.compensaciones_asistencia_correcciones_funciones.sql','f_post_tb_asistencia_solicitud_resolver','344853decc7929decb61807ffef6990b0fb39c727f90bd55b4820f9d2a4c0ac7'],
 ['30.compensaciones_preliquidacion_funciones.sql','f_private_compensacion_dias_programados'],
 ['30.compensaciones_preliquidacion_funciones.sql','f_private_compensacion_importe_extra'],
 ['30.compensaciones_preliquidacion_funciones.sql','f_private_compensacion_liquidacion_simular','72f52d3aad0523574b2c6335581db83fcb717f00000e41662c257354936c0279'],
];
const source=(file)=>fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8');
const body=(s)=>s.match(/\bAS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/\s+/g,' ').trim();
const extract=(file,name)=>{const s=source(file);const start=s.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`);const b=s.indexOf('AS $$',start);const end=s.indexOf('$$;',b+5);if(start<0||b<start||end<b)throw new Error('Definicion faltante: '+name);return s.slice(start,end+3);};
const blockSource=source('17.compensaciones_personal_configuracion.sql');const start=blockSource.indexOf('DO $refactor_b03_calendario_extras$');const end=blockSource.indexOf('$refactor_b03_calendario_extras$;',start+3);
if(start<0||end<start)throw new Error('Semilla B03 faltante');const seed=blockSource.slice(start,end+'$refactor_b03_calendario_extras$;'.length);
const quote=(s)=>"'"+s.replace(/'/g,"''")+"'";
const rulesQuery=`SELECT r.id,r.configuracion,r.fecha_actualizacion FROM tb_compensacion_regla r
 JOIN tb_compensacion_plan_version pv ON pv.id=r.id_plan_version JOIN tb_compensacion_plan p ON p.id=pv.id_plan
 WHERE p.codigo='PLAN_COMPENSACIONES_GENERAL' AND pv.numero_version=1 ORDER BY r.id`;
async function run(){const dir=artifactDir('B03');const report={block:'B03',environment:'development',applied:false,checks:[],changes:[],artifacts:path.relative(root,dir)};let tx=false;
 try{await client.connect();await client.query('BEGIN');tx=true;await client.query("SET LOCAL lock_timeout='5s'");
 const baseline=(await client.query(`SELECT proname,pg_get_function_identity_arguments(oid) AS signature,pg_get_functiondef(oid) AS definition,prosecdef,proconfig,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])`,[targets.map(t=>t[1])])).rows;
 const rules=(await client.query(rulesQuery)).rows;
 const concept=(await client.query("SELECT id FROM tb_compensacion_concepto WHERE codigo='BONO_HORAS_EXTRA'")).rows;
 fs.writeFileSync(path.join(dir,'baseline.json'),JSON.stringify({functions:baseline,rules,concept},null,2));
 for(const [file,name,expected] of targets){const sql=extract(file,name);const old=baseline.filter(b=>b.proname===name);
  if(old.length>1||(expected&&old.length!==1))throw new Error('Contrato ambiguo o ausente: '+name);
  if(old.length&&hash(old[0].definition)!==expected&&body(old[0].definition)!==body(sql))throw new Error('Destino difiere del baseline: '+name);
  await client.query(sql);report.changes.push({file,name,sha256:hash(sql)});
 }
 for(const [,name,expected]of targets){if(!expected){const signature=(await client.query("SELECT pg_get_function_identity_arguments(oid) AS s FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name])).rows[0].s;
  await client.query(`REVOKE ALL ON FUNCTION public.${name}(${signature}) FROM PUBLIC,anon,authenticated`);
  for(const role of ['anon','authenticated']){const allowed=(await client.query("SELECT has_function_privilege($1,oid,'EXECUTE') AS v FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$2",[role,name])).rows[0].v;if(allowed)throw new Error('Helper expuesto: '+name);report.checks.push({name:`privado_${name}_${role}`,actual:false});}
 }}
 report.checks.push(...await tests(client));
 for(const before of baseline){const after=(await client.query(`SELECT pg_get_function_identity_arguments(oid) AS signature,prosecdef,proconfig,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1`,[before.proname])).rows[0];for(const key of ['signature','prosecdef','proconfig','acl'])if(JSON.stringify(before[key])!==JSON.stringify(after[key]))throw new Error('Contrato alterado: '+before.proname+'/'+key);report.checks.push({name:'contrato_'+before.proname,actual:'conservado'});}
 await client.query('SAVEPOINT guard_matriz');
 await client.query("UPDATE tb_compensacion_plan_version SET estado_version='PUBLICADA',fecha_publicacion=now() WHERE id IN(SELECT r.id_plan_version FROM tb_compensacion_regla r JOIN tb_compensacion_plan_version pv ON pv.id=r.id_plan_version JOIN tb_compensacion_plan p ON p.id=pv.id_plan WHERE p.codigo='PLAN_COMPENSACIONES_GENERAL' AND pv.numero_version=1) AND estado_version='BORRADOR'");
 const guarded=JSON.stringify((await client.query(rulesQuery)).rows.map(({id,configuracion})=>({id,configuracion})));
 await client.query(seed);if(guarded!==JSON.stringify((await client.query(rulesQuery)).rows.map(({id,configuracion})=>({id,configuracion}))))throw new Error('Semilla toca matriz publicada');
 await client.query('ROLLBACK TO SAVEPOINT guard_matriz');report.checks.push({name:'respeta_publicadas',actual:true});
 await client.query(seed);const afterRules=(await client.query(rulesQuery)).rows;
 const newIds=afterRules.filter(r=>!rules.some(b=>b.id===r.id)).map(r=>r.id);
 report.rules_added=newIds.length;report.rules_updated=afterRules.filter(r=>rules.some(b=>b.id===r.id&&JSON.stringify(b.configuracion)!==JSON.stringify(r.configuracion))).length;
 await client.query(seed);if(JSON.stringify(afterRules)!==JSON.stringify((await client.query(rulesQuery)).rows))throw new Error('Semilla no idempotente');report.checks.push({name:'semilla_idempotente',actual:true});
 const nowFunctions=(await client.query("SELECT proname,pg_get_function_identity_arguments(oid) AS signature FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[targets.map(t=>t[1])])).rows;
 const rollback=[...baseline.map(b=>b.definition),
  ...(newIds.length?[`DELETE FROM public.tb_compensacion_regla WHERE id IN (${newIds.join(',')}) AND configuracion ->> 'fuente' = 'INFERENCIA_BETA_B03';`]:[]),
  ...rules.map(r=>`UPDATE public.tb_compensacion_regla SET configuracion=${quote(JSON.stringify(r.configuracion))}::jsonb,fecha_actualizacion=${quote(r.fecha_actualizacion.toISOString())}::timestamptz WHERE id=${r.id};`),
  ...(!concept.length?["DELETE FROM public.tb_compensacion_concepto WHERE codigo='BONO_HORAS_EXTRA' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_regla WHERE id_concepto=tb_compensacion_concepto.id);"]:[]),
  ...nowFunctions.filter(f=>!baseline.some(b=>b.proname===f.proname)).reverse().map(f=>`DROP FUNCTION IF EXISTS public.${f.proname}(${f.signature});`)
 ];
 fs.writeFileSync(path.join(dir,'rollback.sql'),'BEGIN;\n'+rollback.join('\n')+'\nCOMMIT;\n');
 const errors=Number((await client.query("SELECT count(*) AS n FROM f_private_compensacion_validacion_hallazgos(NULL,false) WHERE nivel='ERROR'")).rows[0].n);if(errors)throw new Error('Integridad bloquea COMMIT: '+errors);report.checks.push({name:'integridad_antes_commit',actual:0});
 report.changes.push({file:'17.compensaciones_personal_configuracion.sql',block:'refactor_b03_calendario_extras',sha256:hash(seed)});
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'validated_pending_finish'},null,2));
 await client.query(apply?'COMMIT':'ROLLBACK');tx=false;report.applied=apply;report.status=apply?'committed':'validated_rolled_back';fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
 console.log(JSON.stringify({status:report.status,checks:report.checks.length,rules_added:report.rules_added,rules_updated:report.rules_updated,artifacts:report.artifacts},null,2));
 }catch(e){if(tx)await client.query('ROLLBACK').catch(()=>{});fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'failed_rolled_back',error:{code:e.code,message:e.message}},null,2));console.error(JSON.stringify({status:'failed_rolled_back',code:e.code,message:e.message,artifacts:report.artifacts}));process.exitCode=1;}finally{await client.end();}}
run();
