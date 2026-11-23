// Apply only the objects changed for the attendance editor. Development guard required.
const fs = require('node:fs');
const path = require('node:path');
const { connection, root, artifactDir } = require('./db-development.cjs');
const c = connection(process.env.ASISTENCIA_TEST_PG);
(async()=>{
  await c.connect();
  try {
    await c.query('BEGIN');
    const tableSql = fs.readFileSync(path.join(root,'backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql'),'utf8');
    for (const table of ['tb_asistencia_jornada','tb_asistencia_jornada_his']) {
      const match = tableSql.match(new RegExp(`ALTER TABLE public\\.${table}\\s+ADD COLUMN IF NOT EXISTS ingreso_justificado[\\s\\S]*?;`));
      if (!match) throw Error(`Missing ALTER for ${table}`);
      await c.query(match[0]);
    }
    const source = fs.readFileSync(path.join(root,'backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql'),'utf8');
    const names=['f_get_tb_asistencia_solicitud','f_post_tb_asistencia_solicitud','f_post_tb_asistencia_solicitud_resolver'];
    for (const name of names) {
      const match=source.match(new RegExp(`CREATE OR REPLACE FUNCTION public\\.${name}\\([\\s\\S]*?\\n\\$\\$;`));
      if (!match) throw Error(`Missing function ${name}`);
      await c.query(match[0]);
    }
    await c.query('COMMIT');
    const dir=artifactDir('ASISTENCIA-EDITOR-DEPLOY');
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({environment:'development',functions:names,columns:['ingreso_justificado','salida_justificada','dia_justificado'],committed:true},null,2));
    console.log(`Applied only attendance editor objects to development. ${dir}`);
  } catch(e) {await c.query('ROLLBACK');throw e;} finally {await c.end();}
})().catch(e=>{console.error(e.message);process.exitCode=1;});
