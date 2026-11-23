// Pruebas en esquema aislado con ROLLBACK. --apply-development instala solo
// las dos funciones de SQL105, nunca semillas, permisos ni tablas historicas.
const fs = require('node:fs');
const assert = require('node:assert/strict');
const { connection } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c = connection('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const source = fs.readFileSync('backend/backend_implementacion/105.compensaciones_colaborador_usuario_cuentas.sql', 'utf8');
const patch = source.match(/CREATE OR REPLACE FUNCTION public\.f_patch_tb_compensacion_colaborador\([\s\S]*?\$function\$\s*;/)[0];
const ficha = source.match(/CREATE OR REPLACE FUNCTION public\.f_post_compensacion_colaborador_ficha\([\s\S]*?\$\$;/)[0];
const accountsSource = fs.readFileSync('backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql', 'utf8');
const accountPatch = accountsSource.match(/CREATE OR REPLACE FUNCTION public\.f_patch_tb_compensacion_cuenta_pago\([\s\S]*?\$\$;/)[0];
const accountPost = accountsSource.match(/CREATE OR REPLACE FUNCTION public\.f_post_tb_compensacion_cuenta_pago\([\s\S]*?\$\$;/)[0];
async function main() {
  assert.match(c.connectionParameters.host + ' ' + c.connectionParameters.user, /ouehhtlrcvcixurgonrb/);
  await c.connect();
  const schema = 'test_colaborador_edicion_' + process.pid;
  const tests = [];
  try {
    assert.equal((await c.query('SELECT system_identifier::text id FROM pg_control_system()')).rows[0].id, '7666007964130682852');
    if (process.argv.includes('--verify-installed')) {
      const installed = (await c.query(`SELECT proname,pg_get_functiondef(p.oid) definition FROM pg_proc p
        JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public'
        AND proname IN ('f_patch_tb_compensacion_colaborador','f_post_compensacion_colaborador_ficha')`)).rows;
      assert.equal(installed.length,2);
      assert.match(installed.find(f => f.proname === 'f_patch_tb_compensacion_colaborador').definition, /El usuario vinculado al colaborador no se puede cambiar/);
      assert.match(installed.find(f => f.proname === 'f_post_compensacion_colaborador_ficha').definition, /estado_inactivo/);
      console.log(JSON.stringify({verifiedDevelopment:true,installedFunctions:installed.map(f => f.proname),dataChanged:false}));
      return;
    }
    await c.query('BEGIN');
    await c.query(`CREATE SCHEMA ${schema}`);
    for (const table of ['tb_compensacion_colaborador','tb_compensacion_periodo','tb_compensacion_liquidacion',
      'tb_compensacion_cuenta_pago','tb_compensacion_asignacion','tb_compensacion_colaborador_importe']) {
      await c.query(`CREATE TABLE ${schema}.${table} (LIKE public.${table} INCLUDING ALL)`);
    }
    await c.query(`CREATE TABLE ${schema}.tb_estado(id bigint PRIMARY KEY,nombre text);
      INSERT INTO ${schema}.tb_estado VALUES(1,'ACTIVO'),(2,'INACTIVO');
      CREATE TABLE ${schema}.tb_banco(id bigint PRIMARY KEY,nombre text);
      INSERT INTO ${schema}.tb_banco VALUES(1,'Banco Test');
      CREATE FUNCTION ${schema}.f_private_compensacion_contexto(text,text) RETURNS jsonb LANGUAGE sql AS $$ SELECT '{"id_usuario":1,"alcance":"GLOBAL"}'::jsonb $$;
      CREATE FUNCTION ${schema}.f_private_compensacion_validar_colaborador(bigint,text,date) RETURNS jsonb LANGUAGE sql AS $$ SELECT '{"id_usuario":1,"alcance":"GLOBAL"}'::jsonb $$;
      CREATE FUNCTION ${schema}.f_private_compensacion_usuario_vincular_auth(bigint) RETURNS void LANGUAGE plpgsql AS $$ BEGIN RETURN; END $$;`);
    const rewrite = fn => fn.replaceAll('public.', schema + '.').replaceAll("'public'", "'"+schema+"'").replace(/search_path\s*=\s*public/g, 'search_path='+schema);
    for (const fn of [patch, accountPatch, accountPost, ficha]) await c.query(rewrite(fn));
    await c.query(`INSERT INTO ${schema}.tb_compensacion_colaborador(id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado)
      VALUES(1,'99123451','Prueba','Prueba Uno',current_date,1),(2,'99123452','Prueba','Prueba Dos',current_date,1)`);
    const invoke = async (datos) => c.query(`SELECT ${schema}.f_post_compensacion_colaborador_ficha($1::jsonb,NULL,1)`, [JSON.stringify(datos)]);
    const negative = async (action, pattern) => {
      await c.query('SAVEPOINT caso');
      let failed = false;
      try { await action(); } catch(e) { failed = true; assert.match(e.message, pattern); }
      assert.ok(failed);
      await c.query('ROLLBACK TO SAVEPOINT caso');
    };
    await negative(() => c.query(`SELECT ${schema}.f_patch_tb_compensacion_colaborador(p_id=>1,p_id_usuario=>2)`), /usuario vinculado/);
    await negative(() => invoke({p_id_usuario:2}), /usuario vinculado/);
    tests.push('usuario inmutable sin historial en RPC directa y ficha');
    await invoke({p_nombre_completo:'Nombre Editado',cuentas:[{idBanco:1,tipoCuenta:'AHORROS',numeroCuenta:'123456789',esPrincipal:true}]});
    assert.deepEqual((await c.query(`SELECT id_usuario::int,nombre_completo FROM ${schema}.tb_compensacion_colaborador WHERE id=1`)).rows[0], {id_usuario:1,nombre_completo:'Nombre Editado'});
    const account = (await c.query(`SELECT id::int FROM ${schema}.tb_compensacion_cuenta_pago WHERE id_colaborador=1`)).rows[0].id;
    tests.push('nombre editable y alta de cuenta atomica');
    await invoke({cuentas:[{id:account,idBanco:1,tipoCuenta:'CORRIENTE',numeroCuenta:null,esPrincipal:true}]});
    assert.equal((await c.query(`SELECT numero_cuenta FROM ${schema}.tb_compensacion_cuenta_pago WHERE id=$1`,[account])).rows[0].numero_cuenta,'123456789');
    tests.push('numero enmascarado conserva cuenta al editar');
    await negative(() => c.query(`SELECT ${schema}.f_post_compensacion_colaborador_ficha($1::jsonb,NULL,2)`,[JSON.stringify({cuentas:[{id:account,eliminar:true}]})]), /no pertenece/);
    tests.push('rechazo de cuenta ajena');
    await negative(() => invoke({cuentas:[{eliminar:true}]}), /sin identificador/);
    await invoke({cuentas:[{id:account,eliminar:true}]});
    const removed = (await c.query(`SELECT id_estado::int,es_principal,numero_cuenta FROM ${schema}.tb_compensacion_cuenta_pago WHERE id=$1`,[account])).rows[0];
    assert.deepEqual(removed,{id_estado:2,es_principal:false,numero_cuenta:'123456789'});
    tests.push('retiro logico conserva numero e historial');
    await negative(() => invoke({p_nombre_completo:'No Persistir',cuentas:[{id:999999,eliminar:true}]}), /no pertenece/);
    assert.equal((await c.query(`SELECT nombre_completo FROM ${schema}.tb_compensacion_colaborador WHERE id=1`)).rows[0].nombre_completo,'Nombre Editado');
    tests.push('ficha y cuentas revierten juntas ante error');
    await c.query('ROLLBACK');
    assert.equal((await c.query('SELECT to_regnamespace($1) n',[schema])).rows[0].n,null);
    const apply = process.argv.includes('--apply-development');
    if (apply) {
      await c.query('BEGIN');
      await c.query(patch);
      await c.query(ficha);
      await c.query("NOTIFY pgrst,'reload schema'");
      await c.query('COMMIT');
    }
    console.log(JSON.stringify({tests,fixturesRolledBack:true,appliedDevelopment:apply,dataChanged:false}));
  } finally { await c.query('ROLLBACK').catch(()=>{}); await c.end(); }
}
main().catch(e => { console.error(e.message); process.exitCode=1; });
