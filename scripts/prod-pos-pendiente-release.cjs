// Deploy only the already-tested POS pending filter, without changing business data.
const fs=require('node:fs'),assert=require('node:assert/strict');
const {make}=require('C:/Users/Lenovo/AppData/Local/Temp/atk-performance-release-20261020/audit.cjs');
const dir='D:/empresa/altoqueperuwk_prod/archivo-historico/outputs/pos-pendiente-filter-prod-20261021';
const devdir='D:/empresa/altoqueperuwk_prod/archivo-historico/outputs/pos-pendiente-filter-dev-20261021';
const name='f_get_tb_operacion_bandeja_unificada';
const norm=s=>s.replace(/\r\n/g,'\n').trim();
const body=norm(fs.readFileSync(devdir+'/applied.sql','utf8').match(/AS (\$\w*\$)([\s\S]*)\1;?\s*$/)[2]);
const newBlock=`
      OR (
        a.filtro_estado = 'PENDIENTE'
        AND (
          UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'POS'
          OR LOWER(BTRIM(COALESCE(op.ruta_origen, ''))) = 'pos'
        )
        AND (op.id_estado = 7 OR UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'SOLICITADO')
      )`;
assert.ok(body.includes(newBlock));assert.equal(JSON.parse(fs.readFileSync(devdir+'/deployed.json','utf8')).committed,true);
const metaSql="SELECT oid,pg_get_function_arguments(oid) args,pg_get_function_result(oid) result,proacl,proconfig,proowner,prosecdef,pg_get_functiondef(oid) definition,prosrc body FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1";
async function rows(c,x,filter){return (await c.query(`SELECT * FROM public.${name}(p_tab:='UNIFICADO',p_ruta:=$1,p_id_empresa:=$2,p_id_empresa_cuenta_bancaria:=$3,p_filtro_estado:=$4)`,[x.route,x.company,x.account,filter])).rows.map(r=>r[name]);}
async function main(){fs.mkdirSync(dir,{recursive:true});assert.ok(!fs.existsSync(dir+'/deployed.json'),'Already deployed; verify first');const c=make();await c.connect();try{
 await c.query("BEGIN ISOLATION LEVEL REPEATABLE READ; SET LOCAL lock_timeout='2s'; SET LOCAL statement_timeout='12s'");
 const before=(await c.query(metaSql,[name])).rows;assert.equal(before.length,1);assert.equal(norm(before[0].body),body.replace(newBlock,''),'Production differs from tested baseline; stop');
 const contexts=(await c.query("SELECT DISTINCT lower(ruta_destino) route,id_empresa_salida company,id_empresa_cuenta_salida account FROM tb_operacion_proceso WHERE lower(ruta_destino) IN ('bcp','bbva','interbank','scotiabank','banbif') AND (lower(ruta_origen)='pos' OR upper(tipo_servicio)='POS') AND id_caja_cierre IS NULL AND id_empresa_salida IS NOT NULL AND id_empresa_cuenta_salida IS NOT NULL")).rows;
 const checks=[];for(const x of contexts)checks.push({...x,all:await rows(c,x,'Todos'),pending:await rows(c,x,'Pendiente'),paid:await rows(c,x,'Pagado')});
 const history=async()=> (await c.query(`SELECT jsonb_agg(r ORDER BY r::text) value FROM public.${name}(p_tab:='UNIFICADO',p_ruta:='bbva',p_filtro_estado:='Todos',p_fecha_caja_cierre_desde:='2026-10-20T00:00:00-05:00',p_fecha_caja_cierre_hasta:='2026-10-20T23:59:59.999-05:00') r`)).rows[0].value;
 const historyBefore=await history();
 fs.writeFileSync(dir+'/before.json',JSON.stringify(before,null,2));fs.writeFileSync(dir+'/rollback.sql',before[0].definition+';\n');
 const applied=before[0].definition.replace(/AS (\$\w*\$)[\s\S]*\1;?\s*$/,()=>`AS $pos_filter$\n${body}\n$pos_filter$;`);
 await c.query(applied);
 const after=(await c.query(metaSql,[name])).rows[0];const strip=x=>{const {definition,body,...rest}=x;return rest;};assert.deepEqual(strip(after),strip(before[0]));assert.equal(norm(after.body),body);
 const report=[];for(const x of checks){const all=await rows(c,x,'Todos'),pending=await rows(c,x,'Pendiente'),paid=await rows(c,x,'Pagado');
  assert.deepEqual(all,x.all,'Todos unchanged');assert.deepEqual(paid,x.paid,'Pagado unchanged');
  const expected=all.filter(r=>r.nombre_estado?.trim().toUpperCase()==='PENDIENTE'||((r.ruta_origen?.trim().toLowerCase()==='pos'||r.tipo_servicio?.trim().toUpperCase()==='POS')&&(Number(r.id_estado)===7||r.nombre_estado?.trim().toUpperCase()==='SOLICITADO')));
  assert.deepEqual(pending.map(r=>r.id).sort(),expected.map(r=>r.id).sort(),'Exact pending set');
  for(const old of x.pending)assert.ok(pending.some(r=>r.id===old.id),'Existing pending retained');
  report.push({route:x.route,company:x.company,account:x.account,all:all.length,paid:paid.length,pendingBefore:x.pending.length,pendingAfter:pending.length,added:pending.length-x.pending.length});
 }
 assert.deepEqual(await history(),historyBefore,'Historical Todos unchanged');
 await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');
 fs.writeFileSync(dir+'/applied.sql',applied);fs.writeFileSync(dir+'/deployed.json',JSON.stringify({environment:'production',committed:true,at:new Date().toISOString(),report,historicalTodosUnchanged:true,contractPreserved:true},null,2));
 assert.equal(norm((await c.query(metaSql,[name])).rows[0].body),body,'Postcommit definition');
 console.log(JSON.stringify({committed:true,report,historicalTodosUnchanged:true},null,2));
 }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{await c.end();}}
main().catch(e=>{console.error(e.message.replaceAll(process.env.ATK_PROD_DB_PASSWORD||'__NONE__','[redacted]'));process.exitCode=1;});
