// Development-only reader deployment. No financial data updates.
const fs=require('node:fs'),assert=require('node:assert/strict');
const {make,extract}=require('./dev-match-concurrency.cjs');
const dir='D:/empresa/altoqueperuwk_prod/archivo-historico/outputs/pos-pendiente-filter-dev-20261021';
const name='f_get_tb_operacion_bandeja_unificada';
const candidate=extract('10.retenciones_scotiabank_banbif.sql',name);
const getBody=s=>s.match(/AS (\$\w*\$)([\s\S]*)\1;?\s*$/)[2];
const norm=s=>s.replace(/\r\n/g,'\n').trim();
const newBlock=`
      OR (
        a.filtro_estado = 'PENDIENTE'
        AND (
          UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'POS'
          OR LOWER(BTRIM(COALESCE(op.ruta_origen, ''))) = 'pos'
        )
        AND (op.id_estado = 7 OR UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'SOLICITADO')
      )`;
const body=norm(getBody(candidate));
assert.ok(body.includes(newBlock));
async function rows(c,company,account,filter){return (await c.query(`SELECT * FROM public.${name}(p_tab:='UNIFICADO',p_ruta:='bbva',p_id_empresa:=$1,p_id_empresa_cuenta_bancaria:=$2,p_filtro_estado:=$3)`,[company,account,filter])).rows.map(x=>x[name]);}
async function main(){fs.mkdirSync(dir,{recursive:true});const c=make();await c.connect();try{
 await c.query("BEGIN ISOLATION LEVEL REPEATABLE READ; SET LOCAL lock_timeout='2s'; SET LOCAL statement_timeout='12s'");
 const meta=async()=> (await c.query("SELECT oid,pg_get_function_arguments(oid) args,proacl,proconfig,proowner,prosecdef,pg_get_functiondef(oid) definition,prosrc body FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name])).rows;
 const before=await meta();assert.equal(before.length,1);assert.equal(norm(before[0].body),body.replace(newBlock,''),'live baseline differs; do not deploy unrelated changes');
 const contexts=(await c.query("SELECT DISTINCT id_empresa_salida company,id_empresa_cuenta_salida account FROM tb_operacion_proceso WHERE lower(ruta_destino)='bbva' AND (lower(ruta_origen)='pos' OR upper(tipo_servicio)='POS') AND id_caja_cierre IS NULL AND id_empresa_salida IS NOT NULL AND id_empresa_cuenta_salida IS NOT NULL")).rows;
 assert.ok(contexts.length,'no POS test contexts');
 const checks=[];for(const x of contexts)checks.push({...x,all:await rows(c,x.company,x.account,'Todos'),pending:await rows(c,x.company,x.account,'Pendiente'),paid:await rows(c,x.company,x.account,'Pagado')});
 fs.writeFileSync(dir+'/before.json',JSON.stringify(before,null,2));fs.writeFileSync(dir+'/rollback.sql',before[0].definition+';\n');
 const applied=before[0].definition.replace(/AS (\$\w*\$)[\s\S]*\1;?\s*$/,()=>`AS $pos_filter$\n${body}\n$pos_filter$;`);
 await c.query(applied);
 const after=await meta();const strip=x=>{const {definition,body,...rest}=x;return rest;};assert.deepEqual(strip(after[0]),strip(before[0]));assert.equal(norm(after[0].body),body);
 const report=[];for(const x of checks){const all=await rows(c,x.company,x.account,'Todos'),pending=await rows(c,x.company,x.account,'Pendiente'),paid=await rows(c,x.company,x.account,'Pagado');
  assert.deepEqual(all,x.all,'Todos unchanged');assert.deepEqual(paid,x.paid,'Pagado unchanged');
  const added=pending.filter(r=>!x.pending.some(y=>y.id===r.id));assert.ok(added.every(r=>(Number(r.id_estado)===7||r.nombre_estado.trim().toUpperCase()==='SOLICITADO')&&(r.ruta_origen?.trim().toLowerCase()==='pos'||r.tipo_servicio?.trim().toUpperCase()==='POS')));
  for(const old of x.pending)assert.ok(pending.some(y=>y.id===old.id),'existing pending retained');
  const expected=all.filter(r=>r.nombre_estado?.trim().toUpperCase()==='PENDIENTE'||((r.ruta_origen?.trim().toLowerCase()==='pos'||r.tipo_servicio?.trim().toUpperCase()==='POS')&&(Number(r.id_estado)===7||r.nombre_estado?.trim().toUpperCase()==='SOLICITADO')));
  assert.deepEqual(pending.map(r=>r.id).sort(),expected.map(r=>r.id).sort(),'exact pending set');
  report.push({company:x.company,account:x.account,all:all.length,pendingBefore:x.pending.length,pendingAfter:pending.length,paid:paid.length,addedIds:added.map(r=>r.id)});
 }
 assert.ok(report.some(x=>x.addedIds.length),'No real requested POS case verified');
 if(process.argv.includes('--deploy')){assert.ok(!fs.existsSync(dir+'/deployed.json'),'already deployed');await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');assert.equal(norm((await meta())[0].body),body);fs.writeFileSync(dir+'/applied.sql',applied);fs.writeFileSync(dir+'/deployed.json',JSON.stringify({environment:'development',at:new Date().toISOString(),report,committed:true},null,2));}
 else await c.query('ROLLBACK');console.log(JSON.stringify({report,committed:process.argv.includes('--deploy')},null,2));
 }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{await c.end();}}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
