const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const tests = require('./pruebas-b02.cjs');
const client = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const targets = [
  ['30.compensaciones_preliquidacion_funciones.sql','f_private_compensacion_dias_laborables',null],
  ['30.compensaciones_preliquidacion_funciones.sql','f_private_compensacion_liquidacion_simular','9f88a428c804e1f750a0d359f47e050c3226e9a88e697fcab474b63b1293826a'],
  ['25.compensaciones_asistencia_importacion_funciones.sql','f_private_asistencia_consolidar_carga','cbb41e382dbc3b14f6bcfb019a6a528550de41213e6ae34b9272b5c827ab3e6b'],
];
function extract(file, name) {
  const source = fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8');
  const start = source.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`);
  const body = source.indexOf('AS $$',start);
  const end = source.indexOf('$$;',body+5);
  if(start<0||body<start||end<body) throw new Error(`Definicion no encontrada: ${name}`);
  return source.slice(start,end+3);
}
const seedSource = fs.readFileSync(path.join(root,'backend/backend_implementacion/17.compensaciones_personal_configuracion.sql'),'utf8');
const seedStart = seedSource.indexOf('DO $refactor_b02_prorrateo$');
const seedEnd = seedSource.indexOf('$refactor_b02_prorrateo$;',seedStart+3);
if(seedStart<0||seedEnd<seedStart) throw new Error('Bloque de datos B02 ausente');
const seed = seedSource.slice(seedStart,seedEnd+'$refactor_b02_prorrateo$;'.length);
const functionBody = (sql) => sql.match(/\bAS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/\s+/g,' ').trim();
const quote = (str) => "'"+str.replace(/'/g,"''")+"'";
async function run() {
  let tx = false;
  const dir = artifactDir('B02');
  const report = { block:'B02',environment:'development',applied:false,checks:[],changes:[],artifacts:path.relative(root,dir) };
  try {
    await client.connect();await client.query('BEGIN');tx=true;
    await client.query("SET LOCAL lock_timeout='5s'");
    const baseline = (await client.query(`SELECT proname,pg_get_function_identity_arguments(oid) AS signature,
      pg_get_functiondef(oid) AS definition,prosecdef,proconfig,proacl::text AS acl FROM pg_proc
      WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[]) ORDER BY proname`,[targets.map((t)=>t[1])])).rows;
    const rules = (await client.query(`SELECT r.id,r.configuracion,r.fecha_actualizacion FROM tb_compensacion_regla r
      JOIN tb_compensacion_plan_version pv ON pv.id=r.id_plan_version JOIN tb_compensacion_plan p ON p.id=pv.id_plan
      JOIN tb_compensacion_concepto co ON co.id=r.id_concepto
      WHERE p.codigo='PLAN_COMPENSACIONES_GENERAL' AND pv.numero_version=1 AND co.codigo='SUELDO_BASE'`)).rows;
    fs.writeFileSync(path.join(dir,'baseline.json'),JSON.stringify({functions:baseline,rules},null,2));
    const rollback = baseline.map((b)=>b.definition).join('\n\n')+'\n'+rules.map((r)=>
      `UPDATE public.tb_compensacion_regla SET configuracion=${quote(JSON.stringify(r.configuracion))}::jsonb,fecha_actualizacion=${quote(r.fecha_actualizacion.toISOString())}::timestamptz WHERE id=${r.id};`).join('\n');
    fs.writeFileSync(path.join(dir,'rollback.sql'),`BEGIN;\n${rollback}\n${baseline.some((b)=>b.proname===targets[0][1])?'':'DROP FUNCTION IF EXISTS public.f_private_compensacion_dias_laborables(date,date,smallint[]);'}\nCOMMIT;\n`);
    for(const [file,name,expectedHash] of targets) {
      const sql=extract(file,name);const old=baseline.filter((b)=>b.proname===name);
      if(old.length>1 || (expectedHash && old.length!==1)) throw new Error(`Contrato ausente o ambiguo: ${name}`);
      if(old.length && hash(old[0].definition)!==expectedHash && functionBody(old[0].definition)!==functionBody(sql)) throw new Error(`Destino difiere del baseline B02: ${name}`);
      await client.query(sql);report.changes.push({file,name,sha256:hash(sql)});
    }
    await client.query('REVOKE ALL ON FUNCTION public.f_private_compensacion_dias_laborables(date,date,smallint[]) FROM PUBLIC,anon,authenticated');
    report.checks=await tests(client);
    for(const role of ['anon','authenticated']) {
      const allowed=(await client.query(`SELECT has_function_privilege($1,'public.f_private_compensacion_dias_laborables(date,date,smallint[])','EXECUTE') AS v`,[role])).rows[0].v;
      if(allowed) throw new Error(`Helper publico para ${role}`);
      report.checks.push({name:`helper_privado_${role}`,actual:false});
    }
    for(const before of baseline.filter((b)=>b.proname!==targets[0][1])) {
      const after=(await client.query(`SELECT pg_get_function_identity_arguments(oid) AS signature,prosecdef,proconfig,proacl::text AS acl FROM pg_proc
        WHERE pronamespace='public'::regnamespace AND proname=$1`,[before.proname])).rows[0];
      for(const key of ['signature','prosecdef','proconfig','acl']) if(JSON.stringify(before[key])!==JSON.stringify(after[key])) throw new Error(`Contrato alterado: ${before.proname}/${key}`);
      report.checks.push({name:`contrato_${before.proname}`,actual:'conservado'});
    }
    await client.query('SAVEPOINT matriz_publicada');
    const configQuery='SELECT id,configuracion FROM tb_compensacion_regla WHERE id=ANY($1::bigint[]) ORDER BY id';
    const configParams=[rules.map((r)=>r.id)];
    const configBefore=JSON.stringify((await client.query(configQuery,configParams)).rows);
    await client.query(`UPDATE tb_compensacion_plan_version SET estado_version='PUBLICADA',fecha_publicacion=now()
      WHERE id IN (SELECT r.id_plan_version FROM tb_compensacion_regla r WHERE r.id=ANY($1::bigint[]))
      AND estado_version='BORRADOR'`, configParams);
    await client.query(seed);
    if(configBefore!==JSON.stringify((await client.query(configQuery,configParams)).rows)) throw new Error('Semilla modifica una matriz publicada');
    await client.query('ROLLBACK TO SAVEPOINT matriz_publicada');
    report.checks.push({name:'semilla_respeta_matriz_publicada',actual:true});
    await client.query(seed);
    const changed=(await client.query(configQuery,configParams)).rows;
    report.rules_changed=changed.filter((r)=>JSON.stringify(r.configuracion)!==JSON.stringify(rules.find((b)=>b.id===r.id).configuracion)).length;
    const first=JSON.stringify(changed);
    await client.query(seed);
    const second=(await client.query(configQuery,configParams)).rows;
    if(first!==JSON.stringify(second)) throw new Error('Actualizacion de datos no idempotente');
    report.checks.push({name:'semilla_idempotente',actual:true});
    const errors=Number((await client.query("SELECT COUNT(*) AS total FROM public.f_private_compensacion_validacion_hallazgos(NULL,false) WHERE nivel='ERROR'")).rows[0].total);
    if(errors) throw new Error(`Validacion integral bloquea el COMMIT: ${errors} errores`);
    report.checks.push({name:'validacion_integral_antes_commit',actual:0,expected:0});
    report.changes.push({file:'17.compensaciones_personal_configuracion.sql',block:'refactor_b02_prorrateo',sha256:hash(seed)});
    // COMMIT solo con flag explicito; por defecto toda la compilacion y fixtures se revierten.
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'validated_pending_finish'},null,2));
    await client.query(apply?'COMMIT':'ROLLBACK');tx=false;
    report.applied=apply;report.status=apply?'committed':'validated_rolled_back';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    console.log(JSON.stringify(report,null,2));
  } catch(e) {
    if(tx) await client.query('ROLLBACK').catch(()=>{});
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'failed_rolled_back',error:{code:e.code,message:e.message}},null,2));
    console.error(JSON.stringify({status:'failed_rolled_back',code:e.code,message:e.message,artifacts:path.relative(root,dir)}));process.exitCode=1;
  } finally {await client.end();}
}
run();
