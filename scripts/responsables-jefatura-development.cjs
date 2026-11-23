// Regresión de equipo vigente: fixtures aislados y contratos reales en ROLLBACK.
// --apply instala únicamente SQL109 en desarrollo tras comprobar la versión base.
const fs=require('node:fs');
const assert=require('node:assert/strict');
const path=require('node:path');
const {connection,artifactDir}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(process.env.COMPENSACION_PG_MODULE || 'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const base='backend/backend_implementacion/';
function definition(file){
  const src=fs.readFileSync(base+file,'utf8'),a=src.indexOf('CREATE OR REPLACE FUNCTION public.f_private_compensacion_equipo_visible(');
  const p=src.slice(a),m=p.match(/\bAS\s+(\$\w*\$)/i),start=m.index+m[0].length,end=p.indexOf(m[1]+';',start);
  return {sql:p.slice(0,end+m[1].length+1),body:p.slice(start,end).replace(/\r\n/g,'\n').trim()};
}
const old=definition('82.compensaciones_jefatura_equipo.sql'),next=definition('109.compensaciones_equipo_visible_sede.sql');
const schema='test_responsables_'+Date.now();
async function run(){
  await c.connect();
  try {
    assert.equal((await c.query('SELECT system_identifier::text FROM pg_control_system()')).rows[0].system_identifier,'7666007964130682852');
    const installed=(await c.query("SELECT prosrc,pg_get_functiondef(oid) definition FROM pg_proc WHERE oid='public.f_private_compensacion_equipo_visible(jsonb,bigint,date,boolean)'::regprocedure")).rows[0];
    assert.ok([old.body,next.body].includes(installed.prosrc.replace(/\r\n/g,'\n').trim()),'la versión instalada debe ser la base revisada o SQL109');
    const checks=[];let report;
    await c.query('BEGIN');
    try {
      await c.query(`CREATE SCHEMA ${schema};
        CREATE TABLE ${schema}.tb_estado(id bigint,nombre text);
        INSERT INTO ${schema}.tb_estado VALUES(1,'ACTIVO'),(2,'INACTIVO');
        CREATE TABLE ${schema}.tb_usuario(id bigint,id_rol bigint,flag_super_admin boolean DEFAULT false,id_estado bigint DEFAULT 1);
        CREATE TABLE ${schema}.tb_compensacion_colaborador(id bigint,id_usuario bigint,id_estado bigint DEFAULT 1,fecha_ingreso date DEFAULT '2026-01-01',fecha_cese date);
        CREATE TABLE ${schema}.tb_compensacion_cargo(id bigint,codigo text,id_estado bigint DEFAULT 1);
        INSERT INTO ${schema}.tb_compensacion_cargo VALUES(1,'JEFE_TIENDA',1),(2,'ATC',1),(3,'ATC_INACTIVO',2);
        CREATE TABLE ${schema}.tb_compensacion_asignacion(id bigint,id_colaborador bigint,id_sucursal bigint,id_cargo bigint,id_estado bigint DEFAULT 1,fecha_inicio date DEFAULT '2026-01-01',fecha_fin date);
        CREATE TABLE ${schema}.tb_compensacion_equipo_liderazgo(id_jefe bigint,id_subordinado bigint,fecha_desde date,fecha_hasta date);
        INSERT INTO ${schema}.tb_usuario(id,id_rol) VALUES(100,3),(101,4),(102,4),(103,3),(104,1),(105,4),(106,4),(107,4),(108,4),(109,4),(110,4),(111,4),(112,4);
        INSERT INTO ${schema}.tb_compensacion_colaborador(id,id_usuario) SELECT id,id FROM ${schema}.tb_usuario;
        INSERT INTO ${schema}.tb_compensacion_asignacion(id,id_colaborador,id_sucursal,id_cargo)
          SELECT id,id,CASE WHEN id=102 THEN 2 ELSE 1 END,CASE WHEN id IN(100,103) THEN 1 WHEN id=112 THEN 3 ELSE 2 END FROM ${schema}.tb_usuario;
        UPDATE ${schema}.tb_usuario SET id_estado=2 WHERE id=105;
        UPDATE ${schema}.tb_compensacion_colaborador SET id_estado=2 WHERE id=106;
        UPDATE ${schema}.tb_compensacion_asignacion SET fecha_inicio='2026-11-10' WHERE id=107;
        UPDATE ${schema}.tb_compensacion_colaborador SET fecha_cese='2026-11-08' WHERE id=108;
        UPDATE ${schema}.tb_compensacion_asignacion SET id_estado=2 WHERE id=111;
        INSERT INTO ${schema}.tb_compensacion_asignacion(id,id_colaborador,id_sucursal,id_cargo,fecha_inicio)
          VALUES(1009,109,2,2,'2026-11-01'),(1010,110,1,1,'2026-11-01');`);
      const adapt=d=>d.sql.replaceAll('public.',schema+'.');
      const ctx={id_usuario:100,id_colaborador:100,id_sucursal_alcance:1,alcance:'SEDE'};
      const visible=async(id,day='2026-11-09',own=false,context=ctx)=>(await c.query(`SELECT ${schema}.f_private_compensacion_equipo_visible($1::jsonb,$2,$3::date,$4) allowed`,[JSON.stringify(context),id,day,own])).rows[0].allowed;
      await c.query(adapt(old));
      assert.equal(await visible(101),false);
      checks.push('reproduce el fallo antiguo: equipo manual vacío ocultaba al ATC vigente de la sede');
      await c.query(adapt(next));
      assert.equal(await visible(101),true);
      checks.push('mismo ATC visible por asignaciones sin crear equipo manual');
      for(const id of [102,103,104,105,106,107,108,109,110,111,112])assert.equal(await visible(id),false,'no debe ser visible el fixture '+id);
      checks.push('excluye otra sede, jefes, administración, usuarios/fichas/asignaciones/cargos inactivos, futuros y cesados');
      assert.equal(await visible(109,'2026-10-31'),true);
      assert.equal(await visible(109,'2026-11-09'),false);
      checks.push('un traslado se evalúa por fecha y no rescata una asignación anterior solapada');
      assert.equal(await visible(100),false);assert.equal(await visible(100,'2026-11-09',true),true);
      checks.push('propio únicamente con incluir_propio; nunca como responsable de su reporte');
      assert.equal(await visible(101,'2026-11-09',false,{...ctx,id_sucursal_alcance:2}),false);
      checks.push('contexto de sede incoherente no habilita el equipo');
      await c.query(`INSERT INTO ${schema}.tb_compensacion_equipo_liderazgo VALUES(100,102,'2026-01-01',NULL)`);
      assert.equal(await visible(102),false);
      checks.push('una relación manual antigua no habilita otra sede');
      assert.equal(await visible(102,'2026-11-09',false,{id_usuario:104,id_colaborador:104,alcance:'GLOBAL'}),true);
      checks.push('otros perfiles conservan el comportamiento del filtro adicional, sin sustituir su autorización');

      const actor=(await c.query(`SELECT u.auth_user_id,c.id FROM public.tb_usuario u
        JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id WHERE u.id_rol=3
        AND u.auth_user_id IS NOT NULL AND ($1::text IS NULL OR c.numero_documento=$1)
        ORDER BY c.id LIMIT 1`,[process.env.COMPENSACION_TEST_DOCUMENTO || null])).rows[0];
      assert.ok(actor,'fixture de Jefatura con sesión');
      await c.query(next.sql);
      await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[actor.auth_user_id,JSON.stringify({sub:actor.auth_user_id,role:'authenticated'})]);
      const context=(await c.query("SELECT public.f_private_compensacion_contexto('INCIDENCIAS','CONSULTAR') ctx")).rows[0].ctx;
      assert.equal(context.alcance,'SEDE');
      await c.query('SET LOCAL ROLE authenticated');
      const catalog=(await c.query('SELECT public.f_get_tb_compensacion_incidencia_catalogo(NULL,NULL) result')).rows[0].result;
      assert.ok(catalog.responsables.length>0,'hay colaboradores vigentes que deben aparecer');
      assert.ok(catalog.responsables.every(p=>Number(p.id_sucursal)===Number(context.id_sucursal_alcance)&&Number(p.id)!==Number(actor.id)));
      checks.push('RPC real de catálogo para Jefatura devuelve responsables de su sede y excluye al actor');
      const id=catalog.responsables[0].id;
      const selected=(await c.query('SELECT public.f_get_tb_compensacion_incidencia_catalogo($1,NULL) result',[id])).rows[0].result;
      assert.ok(Array.isArray(selected.penalidades));
      checks.push('seleccionar un responsable autorizado permite cargar su catálogo de penalidades');
      const team=(await c.query('SELECT public.f_get_tb_compensacion_colaborador() result')).rows[0].result;
      const allowedIds=new Set([...catalog.responsables.map(p=>Number(p.id)),Number(actor.id)]);
      assert.ok(team.items.length>1);
      assert.ok(team.items.every(p=>allowedIds.has(Number(p.id))));
      checks.push('consulta real de Colaboradores mantiene al actor y equipo autorizado sin otras sedes');
      await c.query('RESET ROLE');
      const outsider=(await c.query(`SELECT c.id FROM public.tb_compensacion_colaborador c JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
        WHERE a.id_sucursal<>$1 AND current_date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date) LIMIT 1`,[context.id_sucursal_alcance])).rows[0];
      assert.ok(outsider);
      await c.query('SAVEPOINT fuera_de_sede');await c.query('SET LOCAL ROLE authenticated');
      await assert.rejects(()=>c.query('SELECT public.f_get_tb_compensacion_incidencia_catalogo($1,NULL)',[outsider.id]),/no pertenece a su equipo/);
      await c.query('ROLLBACK TO SAVEPOINT fuera_de_sede');
      checks.push('RPC sigue rechazando responsables de otra sede');
      assert.equal((await c.query("SELECT has_function_privilege('authenticated','public.f_private_compensacion_equipo_visible(jsonb,bigint,date,boolean)','EXECUTE') allowed")).rows[0].allowed,false);
      checks.push('helper privado sin ejecución directa por authenticated');
      report={checks:checks.length,results:checks,responsibles:catalog.responsables.length,penaltiesForSelected:selected.penalidades.length,fixturesRolledBack:true};
    } finally {await c.query('ROLLBACK');}
    if(process.argv.includes('--apply')){
      const dir=artifactDir('responsables-jefatura');fs.writeFileSync(path.join(dir,'funcion-previa.sql'),installed.definition);
      try {await c.query('BEGIN');await c.query(next.sql);await c.query('COMMIT');}
      catch(error){await c.query('ROLLBACK');throw error;}
      report.installed='development';fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    }
    console.log(JSON.stringify(report,null,2));
  } finally {await c.end();}
}
run().catch(error=>{console.error(error.message);process.exitCode=1;});
