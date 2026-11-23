// Reemplazo selectivo; sin semillas, cambios de usuarios ni datos de prueba permanentes.
const fs=require('node:fs'),path=require('node:path');
const {root,connection,artifactDir,hash}=require('./db-development.cjs');
const client=connection(process.argv[2]),apply=process.argv.includes('--apply-development');
const objects=[
  [21,'f_get_tb_compensacion_colaborador_ficha','dcf3b825606a72748b076c248f0f142bc7d1f773364cd60bafba78bd5033f443'],
  [23,'f_post_tb_compensacion_meta_sede','aac9f3c6acfe10f779bc3cd3ffb88936c54fc0434c02c484c06dd5a495cc0ac7'],
  [23,'f_patch_tb_compensacion_meta_sede','c6f23eb5b32598e9ef3fc66f37559f6afe6f07292c42530a02f6a00920480d19'],
  [28,'f_post_tb_compensacion_referido_resolver','f05dcad2f9c6c1f871bb34284730ff392d7ee677bb35380212261b7270b9f7a0'],
];
const norm=s=>s.match(/AS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/--[^\n]*/g,'').replace(/\s+/g,' ').trim();
async function run(){
  const dir=artifactDir('CONFIG-SIMPLE-06'),report={environment:'development',applied:false,checks:[],artifacts:path.relative(root,dir)};let tx=false;
  try{
    await client.connect();await client.query('BEGIN');tx=true;await client.query("SET LOCAL lock_timeout='5s'");
    const before=(await client.query("SELECT proname,pg_get_functiondef(oid) AS definition,pg_get_function_identity_arguments(oid) AS signature,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[objects.map(x=>x[1])])).rows;
    fs.writeFileSync(path.join(dir,'baseline.json'),JSON.stringify(before,null,2));
    fs.writeFileSync(path.join(dir,'rollback.sql'),'BEGIN;\n'+before.map(x=>x.definition).join('\n')+'\nCOMMIT;');
    for(const [n,name,expected]of objects){
      report.stage=name;
      const folder=path.join(root,'backend/backend_implementacion'),file=fs.readdirSync(folder).find(x=>x.startsWith(n+'.'));
      const source=fs.readFileSync(path.join(folder,file),'utf8').replace(/\r\n/g,'\n'),i=source.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'('),b=source.indexOf('AS $$',i),e=source.indexOf('$$;',b+5);
      if(i<0||b<i||e<b)throw Error('Definicion incompleta: '+name);
      const ddl=source.slice(i,e+3),old=before.filter(x=>x.proname===name);
      if(old.length!==1||![expected,hash(norm(ddl))].includes(hash(norm(old[0].definition))))throw Error('Diferencia ajena al bloque: '+name);
      await client.query(ddl);
      const after=(await client.query("SELECT pg_get_function_identity_arguments(oid) AS signature,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name])).rows[0];
      if(after.signature!==old[0].signature||after.acl!==old[0].acl)throw Error('Contrato alterado: '+name);
      report.checks.push('contrato_'+name);
    }
    for(const suite of ['pruebas-configuracion-simple-06','pruebas-b2-01','pruebas-configuracion-simple-05','pruebas-configuracion-simple-04']){
      report.stage=suite;
      await client.query('SAVEPOINT suite');report.checks.push(...await require('./'+suite+'.cjs')(client));await client.query('ROLLBACK TO SAVEPOINT suite');
    }
    await client.query("NOTIFY pgrst,'reload schema'");await client.query(apply?'COMMIT':'ROLLBACK');tx=false;
    report.applied=apply;report.status=apply?'committed':'validated_rolled_back';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({status:report.status,checks:report.checks.length,artifacts:report.artifacts}));
  }catch(e){if(tx)await client.query('ROLLBACK').catch(()=>{});report.status='failed_rolled_back';report.error={message:e.message,code:e.code};fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.error(JSON.stringify(report.error));process.exitCode=1;}
  finally{await client.end();}
}run();
