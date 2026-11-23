// Horarios efectivos: DDL selectivo, destino de desarrollo y fixtures revertidas.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const client = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const objects = [
  [20,'f_patch_tb_compensacion_jornada',null,'e2f7e6b3d89fb7dee35a193972d48630a57e91d7b33d035c68504e93d598e50c'],
  [22,'f_private_compensacion_jornada_fecha','bigint,date'],
  [22,'f_private_compensacion_jornada_tramos','bigint'],
  [22,'f_private_compensacion_horario_asignacion','bigint,date'],
  [22,'f_post_compensacion_configuracion_guardar',null,'3f7f06fc521fc313becebaf9991871f3ace48e9f398180b330d7b38ab7267b4e'],
  [25,'f_private_asistencia_consolidar_carga',null,'0075b09877a91b0233316b89463f7890373a88d2a3c449e140d64f2d0e5d73a7'],
  [25,'f_get_tb_asistencia_panel',null,'a7da37329e072e0f0b39167d5019f078d2e6aaa4f2867e9150b0e00d8706e8e8'],
  [26,'f_post_tb_asistencia_solicitud_resolver',null,'de6a7e3ec0fbc914927d898526b789a1c5ee164f4259ae13903c5e8a22152104'],
  [30,'f_private_compensacion_liquidacion_simular',null,'a282f656aa761da81a26eaf4effaa232c15fbdb6deaf6111bb25cb3653f14394'],
];
const folder = path.join(root,'backend/backend_implementacion');
const file = n => fs.readdirSync(folder).find(x => x.startsWith(n+'.'));
const source = n => fs.readFileSync(path.join(folder,file(n)),'utf8').replace(/\r\n/g,'\n');
const extract = (sql,name) => {
  const i=sql.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'('),b=sql.indexOf('AS $$',i),e=sql.indexOf('$$;',b+5);
  if(i<0||b<i||e<b) throw Error('Definicion incompleta: '+name);
  return sql.slice(i,e+3);
};
const normalize = s => s.match(/AS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/--[^\n]*/g,'').replace(/\s+/g,' ').trim();
const alter = table => {
  const s=source(18),i=s.indexOf('ALTER TABLE public.'+table+'\n  ADD COLUMN IF NOT EXISTS horario_snapshot');
  if(i<0) throw Error('ALTER ausente: '+table);
  return s.slice(i,s.indexOf(';',i)+1);
};
async function run(){
  const dir=artifactDir('CONFIG-SIMPLE-05'),report={environment:'development',applied:false,checks:[],changes:[],artifacts:path.relative(root,dir)};
  let tx=false;
  try{
    await client.connect();await client.query('BEGIN');tx=true;await client.query("SET LOCAL lock_timeout='5s'");
    const baseline=(await client.query("SELECT proname,pg_get_functiondef(oid) AS definition,pg_get_function_identity_arguments(oid) AS signature,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[objects.map(x=>x[1])])).rows;
    fs.writeFileSync(path.join(dir,'baseline.json'),JSON.stringify(baseline,null,2));
    const hadTable=(await client.query("SELECT to_regclass('public.tb_compensacion_jornada_vigencia') IS NOT NULL AS v")).rows[0].v;
    const columns=(await client.query("SELECT table_name FROM information_schema.columns WHERE table_schema='public' AND table_name=ANY($1::text[]) AND column_name='horario_snapshot'",[['tb_asistencia_jornada','tb_asistencia_jornada_his']])).rows.map(x=>x.table_name);
    const rollback=baseline.map(x=>x.definition).join('\n')+'\n'+objects.filter(x=>!baseline.some(b=>b.proname===x[1])).reverse().map(x=>`DROP FUNCTION IF EXISTS public.${x[1]}(${x[2]});`).join('\n');
    const guards=(!hadTable?"\nDO $$ BEGIN IF EXISTS(SELECT 1 FROM public.tb_compensacion_jornada_vigencia) THEN RAISE EXCEPTION 'Hay horarios guardados: requiere recuperacion de datos'; END IF; END $$;\nDROP TABLE public.tb_compensacion_jornada_vigencia;":'')+['tb_asistencia_jornada','tb_asistencia_jornada_his'].filter(x=>!columns.includes(x)).map(x=>`\nDO $$ BEGIN IF EXISTS(SELECT 1 FROM public.${x} WHERE horario_snapshot IS NOT NULL) THEN RAISE EXCEPTION 'Hay jornadas con captura: requiere recuperacion de datos'; END IF; END $$;\nALTER TABLE public.${x} DROP COLUMN horario_snapshot;`).join('\n');
    fs.writeFileSync(path.join(dir,'rollback.sql'),'BEGIN;\n'+rollback+guards+'\nCOMMIT;');
    const s=source(17),table=s.slice(s.indexOf('CREATE TABLE IF NOT EXISTS public.tb_compensacion_jornada_vigencia ('));
    await client.query(table);report.changes.push({file:file(17),sha256:hash(table)});
    for(const t of ['tb_asistencia_jornada','tb_asistencia_jornada_his']){const ddl=alter(t);await client.query(ddl);report.changes.push({file:file(18),table:t,sha256:hash(ddl)});}
    for(const[n,name,signature,expected]of objects){
      const ddl=extract(source(n),name),existing=baseline.filter(x=>x.proname===name);
      if(existing.length>1||expected&&!existing.length)throw Error('Contrato ausente/ambiguo: '+name);
      if(existing.length&&![hash(normalize(ddl)),expected].includes(hash(normalize(existing[0].definition))))throw Error('Diferencia ajena al bloque: '+name);
      await client.query(ddl);
      if(!existing.length)await client.query(`REVOKE ALL ON FUNCTION public.${name}(${signature}) FROM PUBLIC,anon,authenticated`);
      else{
        const after=(await client.query("SELECT proacl::text AS acl,pg_get_function_identity_arguments(oid) AS signature FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name])).rows[0];
        if(after.acl!==existing[0].acl||after.signature!==existing[0].signature)throw Error('Contrato alterado: '+name);
        report.checks.push('contrato_'+name);
      }
      report.changes.push({file:file(n),name,sha256:hash(ddl)});
    }
    report.checks.push(...await require('./pruebas-configuracion-simple-05.cjs')(client));
    report.checks.push(...await require('./pruebas-configuracion-simple-04.cjs')(client));
    report.checks.push(...await require('./pruebas-configuracion-simple-03.cjs')(client));
    report.checks.push(...await require('./pruebas-configuracion-simple-02.cjs')(client));
    await client.query('SAVEPOINT compatibility_regression');
    const regression=await require('./pruebas-b04.cjs')(client);report.checks.push(...regression.map(x=>x.name??x));
    await client.query('ROLLBACK TO SAVEPOINT compatibility_regression');
    await client.query("NOTIFY pgrst,'reload schema'");await client.query(apply?'COMMIT':'ROLLBACK');tx=false;
    report.applied=apply;report.status=apply?'committed':'validated_rolled_back';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({status:report.status,checks:report.checks.length,artifacts:report.artifacts}));
  }catch(e){
    if(tx)await client.query('ROLLBACK').catch(()=>{});report.status='failed_rolled_back';report.error={message:e.message,code:e.code};
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.error(JSON.stringify(report.error));process.exitCode=1;
  }finally{await client.end();}
}
run();
