const fs=require('node:fs'),path=require('node:path');
const {root,connection,artifactDir,hash}=require('./db-development.cjs');
const client=connection(process.argv[2]),peer=connection(process.argv[2]),apply=process.argv.includes('--apply-development');
for(const c of [client,peer])c.on('error',e=>console.error(JSON.stringify({connection_error:e.code||e.message})));
const objects=[
 ['f_private_compensacion_evento_validar_alcance','4b50b3c2c6b0a0797e73829f7d5dda6bd04c117b5a6e7d9a49445b6b798135b8'],
 ['f_post_tb_compensacion_evento_resolver','f220f691e08b1ac60bae6364f36ee849b7458ee695b1c48e6520885dba272af7'],
];
const norm=s=>s.match(/AS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/--[^\n]*/g,'').replace(/\s+/g,' ').trim();
(async()=>{
 const dir=artifactDir('CONFIG-SIMPLE-09'),report={environment:'development',applied:false,checks:[],artifacts:path.relative(root,dir)};let tx=false;
 const check=(name,ok)=>{if(!ok)throw Error('Caso fallido: '+name);return name;};
 try{
  await client.connect();await peer.connect();await client.query('BEGIN');tx=true;await client.query("SET LOCAL lock_timeout='5s'");
  const before=(await client.query("SELECT proname,pg_get_functiondef(oid) AS definition,pg_get_function_identity_arguments(oid) AS signature,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[objects.map(x=>x[0])])).rows;
  fs.writeFileSync(path.join(dir,'baseline.json'),JSON.stringify(before,null,2));
  fs.writeFileSync(path.join(dir,'rollback.sql'),'BEGIN;\n'+before.map(x=>x.definition).join('\n')+"\nNOTIFY pgrst,'reload schema';\nCOMMIT;");
  const source=fs.readFileSync(path.join(root,'backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql'),'utf8');
  for(const[name,expected]of objects){
   report.stage=name;const i=source.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'('),b=source.indexOf('AS $$',i),e=source.indexOf('$$;',b+5),ddl=source.slice(i,e+3),old=before.filter(x=>x.proname===name);
   if(i<0||b<i||e<b||old.length!==1||![expected,hash(norm(ddl))].includes(hash(norm(old[0].definition))))throw Error('Cambio ajeno al bloque: '+name);
   await client.query(ddl);report.checks.push('compilado_'+name);
  }
  const lockKey=await client.query("SELECT hashtextextended('compensacion:jefatura:-204005:2028-02-01:'||(SELECT id FROM tb_compensacion_concepto WHERE codigo='BONO_META_SEDE')::text,0) AS key");
  const key=lockKey.rows[0].key;
  const afterApproval=async()=>{
   await peer.query('BEGIN');let timeout=false;
   try{
    const acquired=(await peer.query('SELECT pg_try_advisory_xact_lock($1::bigint) AS ok',[key])).rows[0].ok;
    check('segunda_sesion_no_entra_en_bono_en_revision',!acquired);
    await peer.query("SET LOCAL lock_timeout='400ms'");
    try{await peer.query('SELECT pg_advisory_xact_lock($1::bigint)',[key]);}catch(e){timeout=e.code==='55P03';}
    return [check('segunda_sesion_no_entra_en_bono_en_revision',!acquired),check('segunda_sesion_espera_commit_o_rollback',timeout)];
   }finally{await peer.query('ROLLBACK');}
  };
  const afterPayment=require('./pruebas-configuracion-simple-09.cjs');
  report.stage='pruebas-configuracion-simple-09';
  report.checks.push(...await require('./pruebas-configuracion-simple-08.cjs')(client,{afterApproval,afterPayment}));
  await peer.query('BEGIN');
  report.checks.push(check('lock_liberado_al_revertir_fixture',(await peer.query('SELECT pg_try_advisory_xact_lock($1::bigint) AS ok',[key])).rows[0].ok));await peer.query('ROLLBACK');
  for(const suite of ['pruebas-configuracion-simple-02','pruebas-configuracion-simple-07','pruebas-configuracion-simple-06','pruebas-b2-01','pruebas-configuracion-simple-05','pruebas-configuracion-simple-04']){
   report.stage=suite;await client.query('SAVEPOINT suite');report.checks.push(...await require('./'+suite+'.cjs')(client));await client.query('ROLLBACK TO SAVEPOINT suite');
  }
  await client.query("NOTIFY pgrst,'reload schema'");await client.query(apply?'COMMIT':'ROLLBACK');tx=false;report.applied=apply;report.status=apply?'committed':'validated_rolled_back';
  fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({status:report.status,checks:report.checks.length,artifacts:report.artifacts}));
 }catch(e){if(tx)await client.query('ROLLBACK').catch(()=>{});report.status='failed_rolled_back';report.error={message:e.message,code:e.code,where:e.where};fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.error(JSON.stringify(report.error));process.exitCode=1;}
 finally{await peer.end().catch(()=>{});await client.end().catch(()=>{});}
})();
