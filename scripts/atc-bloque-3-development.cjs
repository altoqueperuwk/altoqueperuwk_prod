'use strict';
// SQL81 y RPC reales en DESARROLLO. Fixtures siempre ROLLBACK; --apply instala solo la función.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const crypto = require('node:crypto');
const { connection, artifactDir, root, hash } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const apply = process.argv.includes('--apply');
const c = connection(path.join(os.tmpdir(), 'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const sql = fs.readFileSync(path.join(root, 'backend/backend_implementacion/81.compensaciones_atc_innovacion_registro.sql'), 'utf8');
const tests = [];
const val = async (s, p=[]) => (await c.query(s,p)).rows[0]?.v;
const claim = async user => c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [user,JSON.stringify({sub:user,role:'authenticated'})]);
const rpc = async (s,p=[]) => { await c.query('set local role authenticated'); try { return await val(s,p); } finally { await c.query('reset role'); } };
const denied = async (s,p=[]) => {
    await c.query('savepoint denied'); let error;
    try { await rpc(s,p); } catch(e) { error=e; }
    finally { await c.query('rollback to savepoint denied'); await c.query('release savepoint denied'); }
    assert.ok(error,'el servidor debe rechazar el caso');
};
(async()=> {
    let started=false;
    await c.connect();
    try {
        assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'),'solo desarrollo autorizado');
        const dir=artifactDir('atc-bloque-3-sql81');
        await c.query("begin; set local lock_timeout='3s'; set local statement_timeout='45s'"); started=true;
        const backup=(await c.query("select pg_get_functiondef(oid) definicion,proacl::text acl from pg_proc where pronamespace='public'::regnamespace and proname='f_post_compensacion_atc_innovacion_registrar'")).rows;
        assert.ok(backup.length<=1); fs.writeFileSync(path.join(dir,'funcion-antes.json'),JSON.stringify(backup,null,2));
        await c.query(sql);
        const actors=(await c.query(`select u.id,u.auth_user_id,c.id colaborador from tb_usuario u join tb_compensacion_colaborador c on c.id_usuario=u.id
            join tb_estado e on e.id=u.id_estado where u.id_rol=4 and u.auth_user_id is not null and upper(btrim(e.nombre))='ACTIVO' order by u.id`)).rows;
        assert.ok(actors.length>=2); const [actor,other]=actors;
        const admin=await val("select auth_user_id v from tb_usuario where id_rol=1 and auth_user_id is not null order by id limit 1"); assert.ok(admin);
        await claim(actor.auth_user_id);
        const date=await val("select (now() at time zone 'America/Lima')::date::text v");
        const payroll=await val('select count(*)::int v from tb_compensacion_liquidacion');
        const query='select f_post_compensacion_atc_innovacion_registrar($1,$2,$3,$4,$5) v';
        const args=[date,'SYNTHETIC ROLLBACK','Propuesta de prueba transaccional',crypto.randomUUID(),true];
        const first=await rpc(query,args); const retry=await rpc(query,args);
        assert.equal(first.id,retry.id); assert.equal(retry.estado_evento,'PENDIENTE');
        assert.equal(await val('select importe_aprobado v from tb_compensacion_evento where id=$1',[first.id]),null);
        assert.equal(await val('select count(*)::int v from tb_compensacion_evento_revision where id_evento=$1',[first.id]),1);
        tests.push('Guardar atómico: reintento mismo evento y una revisión, sin aprobación ni importe');
        const draftArgs=[...args]; draftArgs[3]=crypto.randomUUID(); draftArgs[4]=false;
        const draft=await rpc(query,draftArgs); assert.equal(draft.estado_evento,'BORRADOR');
        draftArgs[4]=true; const sent=await rpc(query,draftArgs); assert.equal(sent.id,draft.id); assert.equal(sent.estado_evento,'PENDIENTE');
        tests.push('Borrador y envío posterior conservan un evento');
        await denied(query,[date,'Otro título',args[2],args[3],true]);
        await denied(query,[date,'   ',args[2],crypto.randomUUID(),true]);
        await denied(query,[date,args[1],'   ',crypto.randomUUID(),true]);
        tests.push('Clave con otro contenido y campos obligatorios vacíos rechazados');
        await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO',null,null,null) v",[first.id]);
        tests.push('ATC no autoaprueba su propuesta');
        await claim(other.auth_user_id); const second=await rpc(query,args); assert.notEqual(second.id,first.id);
        assert.equal(String(await val('select id_colaborador_beneficiario v from tb_compensacion_evento where id=$1',[second.id])),String(other.colaborador));
        tests.push('Misma clave de otro ATC queda atribuida a su propia ficha');
        await claim(admin); await denied(query,args); tests.push('Administrador no suplanta esta captura personal');
        assert.equal(await val('select count(*)::int v from tb_compensacion_liquidacion'),payroll);
        await c.query('rollback'); started=false;
        assert.equal(await val('select exists(select 1 from tb_compensacion_evento where id=$1) v',[first.id]),false);
        if(apply) {
            await c.query("begin; set local lock_timeout='3s'; set local statement_timeout='45s'"); started=true;
            await c.query(sql); await c.query('commit'); started=false;
        }
        const result={development:true,fixturesRolledBack:true,applied:apply,sqlHash:hash(sql),tests};
        fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(result,null,2));
        tests.forEach(test=>console.log('PASS '+test)); console.log(JSON.stringify({passed:tests.length,applied:apply,fixturesRolledBack:true,dir}));
    } finally { if(started)await c.query('rollback').catch(()=>{}); await c.end(); }
})().catch(error=>{console.error(error.code||'ASSERT',error.message);process.exitCode=1;});
