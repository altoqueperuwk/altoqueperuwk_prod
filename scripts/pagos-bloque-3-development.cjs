const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto');
const {connection,root,artifactDir,hash}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const file='backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql',sql=fs.readFileSync(path.join(root,file),'utf8'),tests=[];
const val=async(s,p=[])=>(await c.query(s,p)).rows[0]?.v;
const claim=async a=>c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
const rpc=async(s,p=[])=>{await c.query('set local role authenticated');try{return await val(s,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(s,p=[])=>{await c.query('savepoint deny');let error;try{await rpc(s,p);}catch(e){error=e;}finally{await c.query('rollback to savepoint deny');await c.query('release savepoint deny');}assert.ok(error,'Debe rechazar '+s);};
const clone=async(table,seed,patch)=>{const fields=await val("select string_agg(quote_ident(attname),',' order by attnum) v from pg_attribute where attrelid=$1::regclass and attnum>0 and not attisdropped and attgenerated='' and attname<>'id'",['public.'+table]);return (await c.query(`insert into public.${table}(${fields}) select ${fields} from jsonb_populate_record(null::public.${table},$1::jsonb) returning *`,[JSON.stringify({...seed,...patch})])).rows[0];};
(async()=>{let open=false;await c.connect();try{
 assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'));
 const dir=artifactDir('pagos-bloque-3-sql90'),names=[...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(x=>x[1]);
 fs.writeFileSync(path.join(dir,'funciones-antes.json'),JSON.stringify((await c.query("select proname,pg_get_functiondef(oid) definicion,proacl::text acl from pg_proc where pronamespace='public'::regnamespace and proname=any($1)",[names])).rows,null,2));
 await c.query("begin;set local lock_timeout='3s';set local statement_timeout='45s'");open=true;await c.query(sql);
 const actors=(await c.query(`select u.id,u.username,u.auth_user_id,u.id_rol,c.id colaborador from tb_usuario u join tb_compensacion_colaborador c on c.id_usuario=u.id where u.auth_user_id is not null and u.id_rol in(1,2,4,5) order by u.id`)).rows;
 const actor=actors.find(x=>x.username==='bcp_uno'&&Number(x.id_rol)===2),admin=actors.find(x=>Number(x.id_rol)===1),other=actors.find(x=>Number(x.id_rol)===4);assert.ok(actor&&admin&&other);
 const date=await val("select (now() at time zone 'America/Lima')::date::text v"),month=date.slice(0,7)+'-01',token='PAG2-'+crypto.randomUUID().slice(0,9),dni=String(92000000+crypto.randomInt(999999));
 const fixtures=await require('./pagos-bloque-3-scenarios.cjs')({c,val,claim,rpc,denied,clone,actor,admin,other,date,tests,token});
 await c.query('rollback');open=false;assert.equal(await val('select exists(select 1 from tb_usuario where id=$1) v',[fixtures.userId]),false);
 let applied=false;if(process.argv.includes('--apply')){await c.query('begin');open=true;await c.query(sql);await c.query('commit');open=false;applied=true;}
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,applied,sqlHash:hash(sql),fixturesRolledBack:true,permissionsChanged:false,tests},null,2));console.log(JSON.stringify({passed:tests.length,applied,dir}));
}finally{if(open)await c.query('rollback').catch(()=>{});await c.end();}})().catch(e=>{console.error(e.code||'ASSERT',e.message,e.where||'',e.position?sql.slice(Math.max(0,Number(e.position)-180),Number(e.position)+180):'');process.exitCode=1;});


