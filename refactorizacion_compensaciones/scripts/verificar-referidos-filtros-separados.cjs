/** SQL132: solo desarrollo; por defecto valida y revierte. --apply requiere aprobación. */
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { connection, root } = require('./db-development.cjs');
const args = process.argv.slice(2);
const pg = args.find(x => x.startsWith('--pg-module='));
assert(pg && args.every(x => x === '--apply' || x.startsWith('--pg-module=')), 'Argumentos inválidos');
const apply = args.includes('--apply');
const source = fs.readFileSync(path.join(root, 'backend/backend_implementacion/132.compensaciones_referidos_filtros_separados.sql'), 'utf8');
const definition = source.slice(source.indexOf('CREATE OR REPLACE FUNCTION'), source.indexOf('$function$;') + '$function$;'.length);
const norm = x => x.replaceAll('\r\n', '\n').trim();
const oldSource = fs.readFileSync(path.join(root, 'backend/backend_implementacion/128.compensaciones_referidos_busqueda_documento_exacto.sql'), 'utf8');
const oldBody = oldSource.split('$function$')[1];
const newBody = definition.split('$function$')[1];
const extra = newBody.slice(newBody.indexOf("      AND (NULLIF(btrim(p_documento_cliente)"), newBody.indexOf("      AND (\n        v_alcance"));
assert(extra && norm(newBody.replace(extra, '')) === norm(oldBody), 'Cambio no autorizado fuera de filtros');
const signature = 'public.f_get_compensacion_referidos_filtrados(bigint,bigint,bigint,character varying,date,date,character varying,integer,integer,text,text,text)';
async function main() {
  const client = connection(pg.slice('--pg-module='.length));
  let transaction = false;
  try {
    await client.connect();
    const old = await client.query("SELECT prosrc, proacl::text, proowner, proconfig, prosecdef FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='f_get_tb_compensacion_referido'");
    assert.equal(old.rowCount, 1);
    assert.equal(norm(old.rows[0].prosrc), norm(oldBody), 'RPC anterior cambió');
    const before = await client.query('SELECT to_regprocedure($1)::text AS signature', [signature]);
    assert.equal(before.rows[0].signature, null, 'Nueva RPC ya existe: revisar antes de modificar');
    await client.query('BEGIN'); transaction = true;
    await client.query(definition);
    await client.query(`REVOKE ALL ON FUNCTION ${signature} FROM PUBLIC,anon`);
    await client.query(`GRANT EXECUTE ON FUNCTION ${signature} TO authenticated`);
    const meta = await client.query("SELECT prosrc, prosecdef, proconfig, proacl::text FROM pg_proc WHERE oid=$1::regprocedure", [signature]);
    assert.equal(norm(meta.rows[0].prosrc), norm(newBody));
    assert(meta.rows[0].prosecdef);
    assert(meta.rows[0].proconfig.includes('search_path=pg_catalog, public'));
    const access = await client.query("SELECT has_function_privilege('anon',$1,'EXECUTE') anon, has_function_privilege('authenticated',$1,'EXECUTE') authenticated", [signature]);
    assert.equal(access.rows[0].anon, false); assert.equal(access.rows[0].authenticated, true);
    // Analiza la consulta completa contra el esquema; PREPARE no lee filas de negocio.
    let query = newBody.slice(newBody.indexOf('WITH base AS ('), newBody.indexOf('RETURN jsonb_build_object')).trim().replace(/;$/, '').replace('INTO v_total, v_resumen, v_items', '');
    const vars = {v_contexto:"'{}'::jsonb",v_alcance:"'GLOBAL'::varchar",v_id_colaborador_actor:'NULL::bigint',v_id_sucursal_alcance:'NULL::bigint',v_tamano:'20',v_pagina:'1',p_id:'NULL::bigint',p_id_colaborador_referente:'NULL::bigint',p_id_sucursal:'NULL::bigint',p_estado_referido:'NULL::varchar',p_fecha_desde:'NULL::date',p_fecha_hasta:'NULL::date',p_busqueda:'NULL::varchar',p_documento_cliente:'NULL::text',p_nombre_cliente:'NULL::text',p_colaborador:'NULL::text'};
    for(const [name,value] of Object.entries(vars)) query=query.replace(new RegExp(`\\b${name}\\b`,'g'),value);
    await client.query(`PREPARE verify_referidos_filtros AS ${query}`);
    await client.query('DEALLOCATE verify_referidos_filtros');
    const pred = extra.trim().replace(/^AND /,'').replaceAll('p_documento_cliente','$1::text').replaceAll('p_nombre_cliente','$2::text').replaceAll('p_colaborador','$3::text');
    const cases = [
      [null,null,null,true], ['00000001',null,null,true],['0000000',null,null,false],['0000',null,null,false],[' 00000001 ',null,null,true],
      [null,'cliente fict',null,true],[null,'inexistente',null,false],[null,null,'equipo ui',true],[null,null,'00000002',true],[null,null,'0000000',false],
      ['00000001','ficticio','00000002',true],['00000001','ficticio','otro',false],['00000003','ficticio','equipo',false],['','', '',true],
    ];
    for(const [dni,name,collaborator,expected] of cases){
      const r=await client.query(`WITH r AS (SELECT '00000001'::text documento_referido_snapshot,'Cliente Ficticio UI'::text nombre_referido_snapshot), c AS (SELECT '00000002'::text numero_documento,'Equipo UI'::text nombre_completo) SELECT EXISTS(SELECT 1 FROM r CROSS JOIN c WHERE ${pred}) matches`,[dni,name,collaborator]);
      assert.equal(r.rows[0].matches,expected);
    }
    const previous = await client.query("SELECT prosrc, proacl::text, proowner, proconfig, prosecdef FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='f_get_tb_compensacion_referido'");
    assert.deepEqual(previous.rows, old.rows, 'RPC previa alterada');
    // Compara el alcance real de lectura de los tres perfiles sin emitir filas ni identidades.
    const actors = await client.query("SELECT DISTINCT ON (id_rol) id_rol,auth_user_id FROM public.tb_usuario WHERE id_rol IN (1,3,4) AND auth_user_id IS NOT NULL ORDER BY id_rol,id");
    const profiles = [];
    for(const actor of actors.rows){
      await client.query('SAVEPOINT profile_read');
      try {
        await client.query("SELECT set_config('request.jwt.claims',$1,true),set_config('request.jwt.claim.sub',$2,true)",[JSON.stringify({sub:actor.auth_user_id,role:'authenticated'}),actor.auth_user_id]);
        await client.query('SET LOCAL ROLE authenticated');
        const parity = await client.query('SELECT public.f_get_tb_compensacion_referido() = public.f_get_compensacion_referidos_filtrados() AS identical');
        assert.equal(parity.rows[0].identical,true,'Diferencia de alcance o resultado por perfil');
        profiles.push({role:actor.id_rol,parity:true});
        await client.query('RESET ROLE');
      } catch(e) {
        await client.query('ROLLBACK TO SAVEPOINT profile_read');
        if(!e.code) throw e;
        profiles.push({role:actor.id_rol,parity:false,code:e.code});
      }
      await client.query('RELEASE SAVEPOINT profile_read');
    }
    await client.query('SAVEPOINT unauthorized_read');
    let anonDenied=false;
    try {await client.query('SET LOCAL ROLE anon'); await client.query('SELECT public.f_get_compensacion_referidos_filtrados()');}
    catch(e){anonDenied=e.code==='42501';await client.query('ROLLBACK TO SAVEPOINT unauthorized_read');}
    assert(anonDenied,'Anon no fue bloqueado por ACL');
    await client.query('RELEASE SAVEPOINT unauthorized_read');
    if(apply){ await client.query("NOTIFY pgrst, 'reload schema'"); await client.query('COMMIT'); }
    else await client.query('ROLLBACK');
    transaction=false;
    const after=await client.query('SELECT to_regprocedure($1)::text signature',[signature]);
    assert.equal(!!after.rows[0].signature,apply);
    console.log(JSON.stringify({environment:'development',mode:apply?'apply':'rollback',predicateCases:cases.length,queryAnalyzed:true,oldRpcPreserved:true,aclVerified:true,profiles,anonDenied,businessRowsWritten:false,persistentChange:apply}));
  } catch(e){if(transaction) await client.query('ROLLBACK').catch(()=>{});console.error(JSON.stringify({failed:true,code:e.code||'VERIFICATION_FAILED',message:e.code?undefined:e.message}));process.exitCode=1;}
  finally {await client.end().catch(()=>{});}
}
main();
