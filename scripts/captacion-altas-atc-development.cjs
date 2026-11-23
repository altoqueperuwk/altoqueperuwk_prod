const fs=require('node:fs'),path=require('node:path'),os=require('node:os'),assert=require('node:assert/strict'),crypto=require('node:crypto');
const {connection,artifactDir}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const source=fs.readFileSync('backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql','utf8');
const names=['f_post_tb_cliente','f_patch_tb_cliente'];
const patch=names.map(n=>{const start=source.indexOf('CREATE OR REPLACE FUNCTION public.'+n+'(');assert.ok(start>=0);return source.slice(start,source.indexOf('$$;',source.indexOf('AS $$',start))+3);}).join('\n');
const value=async(q,p=[])=>(await c.query(q,p)).rows[0]?.v;
const claim=async(u)=>c.query("select set_config('request.jwt.claim.sub',$1,true)",[u.auth_user_id]);
const rpc=async(q,p=[])=>{await c.query('set local role authenticated');try{return await value(q,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(q,p=[])=>{await c.query('savepoint denial');let e;try{await rpc(q,p);}catch(cause){e=cause;}finally{await c.query('rollback to savepoint denial');}assert.ok(e,'Debe denegar');};
const clone=async(table,seed,patch)=>{const cols=await value("select string_agg(quote_ident(attname),',' order by attnum) v from pg_attribute where attrelid=$1::regclass and attnum>0 and not attisdropped and attgenerated='' and attname<>'id'",['public.'+table]);return(await c.query(`insert into public.${table}(${cols}) select ${cols} from jsonb_populate_record(null::public.${table},$1::jsonb) returning *`,[JSON.stringify({...seed,...patch})])).rows[0]};
const doc=async()=>{for(;;){const d=String(crypto.randomInt(91000000,91999999));if(!await value('select exists(select 1 from tb_cliente where numero_documento=$1) v',[d]))return d;}};
(async()=>{await c.connect();const tests=[];try{
 const dir=artifactDir('captacion-altas-atc');fs.writeFileSync(path.join(dir,'funciones-antes.json'),JSON.stringify((await c.query("select proname,pg_get_functiondef(oid) definition from pg_proc where pronamespace='public'::regnamespace and proname=any($1)",[names])).rows,null,2));
 await c.query("begin;set local lock_timeout='8s';set local statement_timeout='45s'");await c.query(patch);
 const users=(await c.query("select id,username,auth_user_id,nombre from tb_usuario where username in('atc_ivonne','administrador')")).rows;
 const atc=users.find(u=>u.username==='atc_ivonne'),admin=users.find(u=>u.username==='administrador');assert.ok(atc&&admin);await claim(atc);
 const active=await value("select id v from tb_estado where upper(nombre)='ACTIVO' order by id limit 1");
 const community=await value("select id v from tb_comunidad where upper(nombre)='ATK1' order by id limit 1");
 const month=await value("select date_trunc('month',now() at time zone 'America/Lima')::date::text v");
 const list=()=>rpc('select f_get_compensacion_clientes_nuevos($1,1,100) v',[month]);
 const byId=async id=>(await list()).items.find(x=>Number(x.id)===Number(id));
 // Mismo contrato RPC que /atencion/cliente, incluso si una version antigua omite el autor.
 const documentA=await doc();const a=await rpc('select f_post_tb_cliente(1,$1,$2,null,$3,$4) v',[documentA,'QA ATC CLIENTES',community,active]);assert.ok(a?.id);
 assert.equal(Number(await value('select id_usuario v from tb_cliente where id=$1',[a.id])),Number(atc.id));
 assert.equal((await byId(a.id)).estado,'ESPERANDO_OPERACION');
 await denied('select f_post_tb_cliente(1,$1,$2,null,$3,$4,$5) v',[await doc(),'QA AUTOR AJENO',community,active,admin.id]);
 await denied('select f_post_tb_cliente(1,$1,$2,null,$3,$4) v',[documentA,'QA DUPLICADO',community,active]);
 tests.push('Clientes: alta atribuida a ATC, aparece automaticamente; duplicado y autor ajeno rechazados');
 // Un cliente sin autor ya existente no se convierte en nuevo por editarlo.
 const old=await clone('tb_cliente',(await c.query('select * from tb_cliente where id=$1',[a.id])).rows[0],{numero_documento:await doc(),id_usuario:null,nombre:'QA EXISTENTE SIN AUTOR'});
 await rpc('select f_patch_tb_cliente(p_id:=$1,p_nombre:=$2,p_id_usuario:=$3) v',[old.id,'QA EXISTENTE EDITADO',atc.id]);assert.equal(await value('select id_usuario v from tb_cliente where id=$1',[old.id]),null);assert.equal(await byId(old.id),undefined);
 tests.push('Editar un existente no crea ni reasigna una captacion');
 // Contrato real de /operaciones/pagodeuda: nuevo DNI -> cliente y operacion en una transaccion.
 const bank=(await c.query("select id_banco_cliente,nombre_banco_cliente from tb_operacion_proceso where upper(coalesce(tipo_flujo_pago_deuda,''))='SOLICITUD' and id_banco_cliente is not null order by id desc limit 1")).rows[0];assert.ok(bank);
 const documentB=await doc();const debt=await rpc('select f_post_tb_pago_deuda_solicitud(p_id_usuario:=$1,p_dni_cliente:=$2,p_nombre_cliente:=$3,p_id_banco_cliente:=$4,p_nombre_banco_cliente:=$5,p_monto_deposito_cliente:=1000,p_id_comunidad:=$6,p_tipo_documento_cliente:=1) v',[atc.id,documentB,'QA ATC PAGO DEUDA',bank.id_banco_cliente,bank.nombre_banco_cliente,community]);assert.ok(debt&&!debt.error,JSON.stringify(debt));
 const b=(await c.query('select * from tb_cliente where numero_documento=$1',[documentB])).rows[0];assert.ok(b);assert.equal(Number(b.id_usuario),Number(atc.id));assert.ok(await byId(b.id));
 await rpc('select f_post_tb_pago_deuda_solicitud(p_id_usuario:=$1,p_dni_cliente:=$2,p_nombre_cliente:=$3,p_id_banco_cliente:=$4,p_nombre_banco_cliente:=$5,p_monto_deposito_cliente:=1000,p_id_comunidad:=$6,p_tipo_documento_cliente:=1) v',[atc.id,documentB,'QA ATC PAGO DEUDA',bank.id_banco_cliente,bank.nombre_banco_cliente,community]);assert.equal(Number(await value('select count(*) v from tb_cliente where numero_documento=$1',[documentB])),1);
 tests.push('Pago Deuda: alta visible automaticamente, sin duplicar cliente por solicitudes posteriores');
 // Adelantar solo relojes de fixtures para evaluar pagos reales posteriores al registro.
 await c.query("update tb_cliente set fecha_registro=now()-interval '1 hour' where id=any($1::bigint[])",[[a.id,b.id]]);
 const paid=(await c.query("select * from tb_operacion_proceso where upper(tipo_servicio)='EFECTIVIZACION' and id_operacion_padre is null order by id desc limit 1")).rows[0];assert.ok(paid);
 const op=await clone('tb_operacion_proceso',paid,{id_cliente:a.id,dni_cliente:documentA,nombre_cliente:'QA ATC CLIENTES',nombre_estado:'Pagado',fecha_registro:new Date().toISOString(),fecha_pagado:new Date().toISOString(),tipo_flujo_pago_deuda:null,id_operacion_padre:null,codigo_operacion_deposito_cliente:'QA-ATC-ALTA',monto_deposito_cliente:1000});
 let row=await byId(a.id);assert.equal(Number(row.id_operacion),Number(op.id));assert.equal(row.estado,'BONO_HABILITADO');assert.equal(row.estado_aprobacion,'PENDIENTE_APROBACION');assert.equal(Number(row.ganancia),0);
 const family=(await c.query("select id,id_operacion_padre,tipo_flujo_pago_deuda from tb_operacion_proceso where id_cliente=$1 order by id",[b.id])).rows;
 const lastBank=family.filter(x=>x.tipo_flujo_pago_deuda==='BANCO').at(-1),root=family.find(x=>String(x.id)===String(lastBank?.id_operacion_padre));assert.ok(root&&lastBank);
 await c.query("update tb_operacion_proceso set nombre_estado='Pagado',fecha_pagado=now(),resultado_comision_servicio=10 where id=any($1::bigint[])",[[root.id,lastBank.id]]);
 row=await byId(b.id);assert.notEqual(row.estado,'BONO_HABILITADO');
 const cashSeed=(await c.query('select * from tb_operacion_caja order by id desc limit 1')).rows[0];assert.ok(cashSeed);
 await clone('tb_operacion_caja',cashSeed,{id_operacion_proceso:root.id,id_operacion_caja_relacionada:null,tipo_origen:'PAGO_DEUDA_COMISION',tipo_movimiento:'INGRESO',monto_ingreso:10,monto_egreso:0,fecha_registro:new Date().toISOString()});
 row=await byId(b.id);assert.equal(row.estado,'BONO_HABILITADO');assert.equal(Number(row.id_operacion),Number(lastBank.id));assert.equal(row.estado_aprobacion,'PENDIENTE_APROBACION');
 tests.push('Match automatico: Efectivizacion pagada; Pago Deuda solo con comision final cobrada; ambos requieren aprobacion');
 await c.query("update tb_cliente set fecha_registro=now()-interval '8 days' where id=$1",[a.id]);
 const originalMonth=await value("select date_trunc('month',fecha_registro at time zone 'America/Lima')::date::text v from tb_cliente where id=$1",[a.id]);
 row=(await rpc('select f_get_compensacion_clientes_nuevos(p_mes:=$1,p_documento:=$2) v',[originalMonth,documentA])).items.find(x=>Number(x.id)===Number(a.id));assert.equal(row.estado,'BLOQUEADO');
 tests.push('Pago fuera de los siete dias no habilita la captacion');
 await c.query('rollback');
 if(process.argv.includes('--apply')){await c.query('begin');await c.query(patch);await c.query("NOTIFY pgrst,'reload schema'");await c.query('commit');}
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({tests,fixturesRolledBack:true,applied:process.argv.includes('--apply')},null,2));console.log(JSON.stringify({passed:tests.length,applied:process.argv.includes('--apply'),dir}));
}catch(e){await c.query('rollback').catch(()=>{});throw e;}finally{await c.end();}})().catch(e=>{console.error(e.message,e.where||'');process.exitCode=1;});
