const fs=require('node:fs'),path=require('node:path');
const {root,connection,artifactDir,hash}=require('./db-development.cjs');
const client=connection(process.argv[2]),apply=process.argv.includes('--apply-development');
const objects=[
 [23,'f_private_compensacion_meta_evaluar',null,'bigint,bigint,date'],
 [30,'f_private_compensacion_meta_area_calcular',null,'bigint,bigint'],
 [30,'f_private_compensacion_liquidacion_simular','c543c6d5a2d48670702a2dfc6ac2207f57f84c954f8a345bbcf95e649aefeea3','bigint,bigint'],
];
const norm=s=>s.match(/AS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/--[^\n]*/g,'').replace(/\s+/g,' ').trim();
(async()=>{
 const dir=artifactDir('CONFIG-SIMPLE-07'),report={environment:'development',applied:false,checks:[],artifacts:path.relative(root,dir)};let tx=false;
 try{
  await client.connect();await client.query('BEGIN');tx=true;await client.query("SET LOCAL lock_timeout='5s'");
  const before=(await client.query("SELECT proname,pg_get_functiondef(oid) AS definition,pg_get_function_identity_arguments(oid) AS signature,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[objects.map(x=>x[1])])).rows;
  fs.writeFileSync(path.join(dir,'baseline.json'),JSON.stringify(before,null,2));
  fs.writeFileSync(path.join(dir,'rollback.sql'),'BEGIN;\n'+before.map(x=>x.definition).join('\n')+'\n'+objects.filter(x=>!before.some(b=>b.proname===x[1])).reverse().map(x=>`DROP FUNCTION public.${x[1]}(${x[3]});`).join('\n')+"\nNOTIFY pgrst,'reload schema';\nCOMMIT;");
  for(const[n,name,expected,signature]of objects){
   report.stage=name;
   const folder=path.join(root,'backend/backend_implementacion'),file=fs.readdirSync(folder).find(x=>x.startsWith(n+'.'));
   const source=fs.readFileSync(path.join(folder,file),'utf8').replace(/\r\n/g,'\n'),i=source.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'('),b=source.indexOf('AS $$',i),e=source.indexOf('$$;',b+5);
   if(i<0||b<i||e<b)throw Error('Definicion incompleta: '+name);
   const ddl=source.slice(i,e+3),old=before.filter(x=>x.proname===name);
   if(old.length>1||old.length===0&&expected||old.length===1&&![expected,hash(norm(ddl))].includes(hash(norm(old[0].definition))))throw Error('Cambio ajeno al bloque: '+name);
   await client.query(ddl);
   if(!expected)await client.query(`REVOKE ALL ON FUNCTION public.${name}(${signature}) FROM PUBLIC,anon,authenticated`);
   report.checks.push('compilado_'+name);
  }
  for(const suite of ['pruebas-configuracion-simple-07','pruebas-configuracion-simple-06','pruebas-b2-01','pruebas-configuracion-simple-05','pruebas-configuracion-simple-04']){
   report.stage=suite;await client.query('SAVEPOINT suite');report.checks.push(...await require('./'+suite+'.cjs')(client));await client.query('ROLLBACK TO SAVEPOINT suite');
  }
  await client.query("NOTIFY pgrst,'reload schema'");await client.query(apply?'COMMIT':'ROLLBACK');tx=false;report.applied=apply;report.status=apply?'committed':'validated_rolled_back';
  fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({status:report.status,checks:report.checks.length,artifacts:report.artifacts}));
 }catch(e){if(tx)await client.query('ROLLBACK').catch(()=>{});report.status='failed_rolled_back';report.error={message:e.message,code:e.code,where:e.where};fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.error(JSON.stringify(report.error));process.exitCode=1;}
 finally{await client.end();}
})();
