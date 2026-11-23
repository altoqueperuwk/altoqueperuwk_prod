// Verificacion transaccional: datos de prueba siempre revertidos. --apply instala solo en desarrollo.
const fs=require('node:fs'),path=require('node:path'),os=require('node:os'),assert=require('node:assert/strict'),crypto=require('node:crypto');
const {connection,artifactDir}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const section=(file,start,end)=>{const s=fs.readFileSync(file,'utf8');assert.ok(s.includes(start)&&s.includes(end));return s.slice(s.indexOf(start),s.indexOf(end)+end.length)};
const schema=section('backend/backend_implementacion/99.compensaciones_captacion_revision.sql','-- CAPTACION_CONCEPTOS_100_BEGIN','-- CAPTACION_CONCEPTOS_100_END')+'\n'+section('backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql','-- REFERIDO_RECURRENTES_100_BEGIN','-- REFERIDO_RECURRENTES_100_END');
const source=fs.readFileSync('backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql','utf8');
const patch=source.split('COMMIT;')[0].replace('BEGIN;','');
const value=async(q,p=[])=>(await c.query(q,p)).rows[0]?.v;
const claim=u=>c.query("select set_config('request.jwt.claim.sub',$1,true)",[u.auth_user_id]);
const rpc=async(q,p=[])=>{await c.query('set local role authenticated');try{return await value(q,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(q,p,pattern)=>{await c.query('savepoint denial');let e;try{await rpc(q,p);}catch(x){e=x;}await c.query('rollback to savepoint denial');assert.ok(e,'Debe denegar');if(pattern)assert.match(e.message,pattern);};
const clone=async(table,seed,patch)=>{const cols=await value("select string_agg(quote_ident(attname),',' order by attnum) v from pg_attribute where attrelid=$1::regclass and attnum>0 and not attisdropped and attgenerated='' and attname<>'id'",['public.'+table]);return(await c.query(`insert into public.${table}(${cols}) select ${cols} from jsonb_populate_record(null::public.${table},$1::jsonb) returning *`,[JSON.stringify({...seed,...patch})])).rows[0]};
const doc=async()=>{for(;;){const d=String(crypto.randomInt(91000000,91999999));if(!await value('select exists(select 1 from tb_cliente where numero_documento=$1) v',[d]))return d;}};
(async()=>{await c.connect();const checks=[];try{
 await c.query("begin;set local lock_timeout='8s';set local statement_timeout='60s'");await c.query(schema);await c.query(patch);
 const users=(await c.query("select * from tb_usuario where username in('administrador','atc_ivonne')")).rows;const admin=users.find(u=>u.username==='administrador'),atc=users.find(u=>u.username==='atc_ivonne');assert.ok(admin&&atc);await claim(admin);
 const month=await value("select date_trunc('month',now() at time zone 'America/Lima')::date::text v");
 const general=()=>rpc('select f_get_compensacion_clientes_nuevos($1,1,100) v',[month]);const live=()=>rpc('select f_get_compensacion_tiktok_clientes($1,1,100) v',[month]);
 const g='COMISION_REGISTRO_EFECTIVIZACION',t='COMISION_TIKTOK_LIVE';
 const row=(await general()).items.find(x=>x.canal==='TIKTOK_LIVE'&&x.puede_resolver);assert.ok(row,'Se requiere captacion LIVE elegible en desarrollo');
 const get=concept=>rpc('select f_get_compensacion_captacion_revision_concepto($1,$2,$3) v',[row.id,row.id_colaborador,concept]);
 const approve=async concept=>{const j=await get(concept);return rpc('select f_post_compensacion_captacion_resolver_concepto($1,$2,$3,$4,$5) v',[row.id,row.id_colaborador,concept,j.revision_version,'APROBADO']);};
 const beforeG=await get(g),beforeT=await get(t);assert.equal(Number(beforeG.comision_propuesta),0.7);assert.equal(Number(beforeT.comision_propuesta),0.7);assert.notEqual(beforeG.id_regla,beforeT.id_regla);
 await claim(atc);await denied('select f_get_compensacion_captacion_revision_concepto($1,$2,$3) v',[row.id,row.id_colaborador,g],/exclusiva/);await claim(admin);
 await c.query('savepoint separate');await approve(t);assert.equal((await get(t)).ganancia,0.7);assert.equal((await get(g)).ganancia,0);assert.equal((await get(g)).estado_aprobacion,beforeG.estado_aprobacion);
 await approve(g);assert.equal((await general()).items.find(x=>x.id===row.id).ganancia,0.7);assert.equal((await live()).items.find(x=>x.id===row.id).ganancia,0.7);
 const period=await value("select id v from tb_compensacion_periodo where periodo=date_trunc('month',$1::timestamptz at time zone 'America/Lima')::date",[row.fecha_efectiva]);assert.ok(period);
 const motor=await value('select f_private_compensacion_liquidacion_simular($1,$2) v',[period,row.id_colaborador]);const lines=motor.detalles.filter(x=>Number(x.id_operacion)===Number(row.id_operacion)&&[g,t].includes(x.concepto_codigo));assert.equal(lines.length,2);assert.equal(new Set(lines.map(x=>x.clave_origen)).size,2);assert.equal(lines.reduce((a,x)=>a+Number(x.importe),0),1.4);
 await denied('select f_post_compensacion_captacion_resolver_concepto($1,$2,$3,$4,$5) v',[row.id,row.id_colaborador,g,beforeG.revision_version,'APROBADO'],/cambiaron/);
 await c.query('savepoint reversal');await c.query("update tb_operacion_proceso set nombre_estado='Pendiente',fecha_pagado=null where id=$1",[row.id_operacion]);assert.equal((await get(g)).ganancia,0);assert.equal((await get(t)).ganancia,0);await c.query('rollback to savepoint reversal');
 await c.query('savepoint consolidated');await c.query("update tb_compensacion_periodo set estado_periodo='APROBADO',fecha_aprobacion=now() where id=$1",[period]);assert.equal((await get(g)).puede_resolver,false);await c.query('rollback to savepoint consolidated');await c.query('rollback to savepoint separate');checks.push('LIVE y Registro: 0.70 propio, decisiones independientes, dos lineas de sueldo (1.40 total), permisos, duplicado y reversas');console.log(checks.at(-1));
 const seed=(await c.query('select * from tb_operacion_proceso where id=$1',[row.id_operacion])).rows[0];assert.ok(seed.id_banco_cliente);
 const dni=await doc(),key=crypto.randomUUID();await claim(atc);
 const register=(d=dni,k=key)=>rpc('select f_post_compensacion_referido_declaracion($1,$2,$3,$4,$5,$6) v',[d,'QA comisiones separadas',k,'QA REFERIDO NUEVO',1000,seed.id_banco_cliente]);
 const ref=await register();const idem=await register();assert.equal(idem.id,ref.id);
 const client=(await c.query('select * from tb_cliente where numero_documento=$1',[dni])).rows[0];assert.equal(Number(client.id_usuario),Number(atc.id));
 const match=()=>value('select f_private_compensacion_referido_match($1) v',[ref.id]);assert.equal((await match()).estado,'ESPERANDO');
 const own=(await general()).items.find(x=>Number(x.id)===Number(client.id));assert.equal(own.canal,'REFERIDO');assert.equal(own.estado,'ESPERANDO_OPERACION');
 const stamp=await value('select now()::text v');
 const op=await clone('tb_operacion_proceso',seed,{id_cliente:client.id,dni_cliente:dni,nombre_cliente:'QA REFERIDO NUEVO',fecha_registro:stamp,fecha_pagado:stamp,fecha_deposito_cliente:stamp,nombre_estado:'Pagado',comision_servicio:1,comision_monto_extra_servicio:0,id_operacion_padre:null,flag_derivado:false,codigo_operacion_deposito_cliente:'QA-'+crypto.randomUUID()});
 assert.equal((await match()).estado,'ENCONTRADO');
 for(const [label,fields] of [['monto',{monto_deposito_cliente:1001}],['tasa',{comision_servicio:1.5}],['pendiente',{nombre_estado:'Pendiente',fecha_pagado:null}],['POS',{tipo_servicio:'POS'}],['Pago Deuda',{tipo_servicio:'PAGO DEUDA'}],['anterior',{fecha_pagado:new Date(Date.parse(stamp)-1000).toISOString()}],['vencida',{fecha_pagado:new Date(Date.parse(stamp)+168*3600000+1000).toISOString()}],['banco',{id_banco_cliente:null}]]){
   await c.query('savepoint mismatch');for(const [col,v]of Object.entries(fields))await c.query(`update tb_operacion_proceso set ${col}=$1 where id=$2`,[v,op.id]);assert.equal((await match()).cantidad,0,label);await c.query('rollback to savepoint mismatch');
 }
 await c.query('savepoint ambiguous');await clone('tb_operacion_proceso',op,{fecha_pagado:stamp,codigo_operacion_deposito_cliente:'QA-'+crypto.randomUUID()});assert.equal((await match()).estado,'AMBIGUO');assert.equal(await rpc('select f_get_compensacion_referido_operacion($1) v',[ref.id]),null);await c.query('rollback to savepoint ambiguous');
 const ref2=await register(dni,crypto.randomUUID());assert.notEqual(ref2.id,ref.id);assert.equal((await c.query('select count(*) from tb_cliente where numero_documento=$1',[dni])).rows[0].count,'1');
 await claim(admin);const validated=await rpc('select f_post_compensacion_referido_validar($1,$2) v',[ref.id,op.id]);assert.equal(validated.estado_evento,'APROBADO');
 const commission=await value('select importe_comision v from tb_compensacion_referido_operacion where id_referido=$1',[ref.id]);assert.equal(Number(commission),4);assert.equal(await value('select count(*)::int v from f_private_compensacion_referido_coincidencias($1)',[ref2.id]),0);
 await denied('select f_post_compensacion_referido_validar($1,$2) v',[ref2.id,op.id],/coincide/);
 const gref=(await general()).items.find(x=>Number(x.id)===Number(client.id));assert.equal(gref.ganancia,0);assert.equal(gref.comision_propuesta,0.7);assert.equal(gref.estado_aprobacion,'PENDIENTE_APROBACION');
 checks.push('Referido nuevo/antiguo y recurrente; idempotencia; match DNI/monto/banco/pago/1%/168h; ambiguo sin elegir; 0.40%=4; operacion no duplicada; Registro pendiente independiente');console.log(checks.at(-1));
 await c.query('rollback');
 if(process.argv.includes('--apply')){await c.query('begin');await c.query(schema);await c.query(patch);await c.query('commit');}
 const dir=artifactDir('captacion-conceptos');fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({passed:true,checks,fixturesRolledBack:true,applied:process.argv.includes('--apply')},null,2));console.log(JSON.stringify({passed:true,applied:process.argv.includes('--apply'),dir}));
 }catch(e){await c.query('rollback').catch(()=>{});throw e;}finally{await c.end();}})().catch(e=>{console.error(e.message,e.where||'');process.exitCode=1});
