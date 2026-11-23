// Instalación dirigida a desarrollo: evoluciones SQL19 + SQL107 en una transacción.
// Sin --apply verifica las versiones de partida; nunca reinstala archivos históricos.
const fs = require('node:fs');
const assert = require('node:assert/strict');
const { connection, artifactDir } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const path = require('node:path');
const client = connection(process.env.COMPENSACION_PG_MODULE || 'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const base = 'backend/backend_implementacion/';
const sql = fs.readFileSync(base + '107.compensaciones_periodo_automatico.sql','utf8');
function definition(source, name) {
  const start = source.indexOf('CREATE OR REPLACE FUNCTION public.' + name + '(');
  assert.ok(start >= 0, name);
  const part = source.slice(start), marker = part.match(/\bAS\s+(\$\w*\$)/i);
  assert.ok(marker, name + ': delimitador');
  const bodyStart = marker.index + marker[0].length, end = part.indexOf(marker[1] + ';', bodyStart);
  return {text:part.slice(0,end+marker[1].length+1),body:part.slice(bodyStart,end).replace(/\r\n/g,'\n').trim()};
}
async function run() {
  await client.connect();
  try {
    assert.equal((await client.query('SELECT system_identifier::text FROM pg_control_system()')).rows[0].system_identifier, '7666007964130682852');
    const backups=[];
    for (const [name,args,file] of [
      ['f_get_tb_compensacion_periodo','bigint,date,date,character varying','24.compensaciones_periodos_funciones.sql'],
      ['f_private_compensacion_mis_bonos_datos','date,text','93.compensaciones_marketing_economia_revision.sql'],
      ['f_get_compensacion_cierre_periodos','','98.compensaciones_administracion_sueldos_cierre.sql'],
    ]) {
      const current=(await client.query('SELECT prosrc,pg_get_functiondef(oid) definition FROM pg_proc WHERE oid=to_regprocedure($1)', [`public.${name}(${args})`])).rows[0];
      assert.ok(current, name + ': no instalada');
      const installed=current.prosrc.replace(/\r\n/g,'\n').trim();
      assert.ok([definition(fs.readFileSync(base+file,'utf8'),name).body,definition(sql,name).body].includes(installed),
        name+': la versión instalada difiere de las bases revisadas; no se sobrescribe');
      backups.push({name,definition:current.definition});
    }
    if (!process.argv.includes('--apply')) { console.log('Desarrollo confirmado; tres contratos coinciden con la base revisada.'); return; }
    const dir=artifactDir('periodo-automatico');
    fs.writeFileSync(path.join(dir,'funciones-previas.json'),JSON.stringify(backups,null,2));
    const table=fs.readFileSync(base+'19.compensaciones_liquidaciones_cierres_reportes.sql','utf8');
    const blocks=[...table.matchAll(/-- INICIO EVOLUCION[^\n]*\n([\s\S]*?)-- FIN EVOLUCION[^\n]*/g)];
    assert.equal(blocks.length,2);
    const body=sql.slice(sql.indexOf('\nBEGIN;')+'\nBEGIN;'.length,sql.lastIndexOf('\nCOMMIT;'));
    try {
      await client.query('BEGIN');
      await client.query(blocks.map(m=>m[1]).join('\n'));
      await client.query(body);
      const result=(await client.query(`SELECT periodo::text,estado_periodo,numero_calculo,apertura_automatica,id_usuario_abre IS NULL sin_actor_humano
        FROM public.tb_compensacion_periodo WHERE periodo=date_trunc('month',statement_timestamp() AT TIME ZONE 'America/Lima')::date`)).rows[0];
      assert.ok(result);
      const jobs=(await client.query("SELECT schedule,active,command FROM cron.job WHERE jobname='compensaciones-periodo-actual'")).rows;
      assert.equal(jobs.length,1);
      assert.equal(jobs[0].active,true);
      await client.query('COMMIT');
      const report={environment:'development',periodo:result,job:jobs[0],financialActionsExecuted:false};
      fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
      console.log(JSON.stringify(report,null,2));
    } catch(error) { await client.query('ROLLBACK'); throw error; }
  } finally { await client.end(); }
}
run().catch(error=>{console.error(error.message);process.exitCode=1;});
