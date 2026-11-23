// Read-only, bounded observation plus concurrent GET checks. Never executes payments.
const fs=require('node:fs');
const {Client}=require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const root='D:/empresa/altoqueperuwk_prod';
const uri=fs.readFileSync(root+'/.env.example','utf8').match(/postgres(?:ql)?:\/\/[^\s"']+/)?.[0];
const u=new URL(uri);
if(u.hostname!=='aws-0-us-east-2.pooler.supabase.com'||!decodeURIComponent(u.username).includes('ouehhtlrcvcixurgonrb'))throw Error('Development-only guard');
const make=()=>new Client({connectionString:uri,ssl:{ca:fs.readFileSync('C:/Users/Lenovo/Downloads/prod-ca-2021.crt','utf8'),rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:12000,application_name:'codex_dev_bcp_read_test'});
async function main(){
 const monitor=make(), workers=[make(),make(),make()];
 await monitor.connect();
 const samples=[], requests=[];
 try{
  await monitor.query("SET statement_timeout='5s'");
  const observation=(async()=>{const end=Date.now()+45000;while(Date.now()<end){
   const r=(await monitor.query(`SELECT pid,application_name,state,wait_event_type,wait_event,pg_blocking_pids(pid) blockers FROM pg_stat_activity WHERE datname=current_database() AND pid<>pg_backend_pid() AND backend_type='client backend' AND state<>'idle'`)).rows;
   samples.push({at:new Date().toISOString(),active:r.length,blocked:r.filter(x=>x.blockers.length),lock_waits:r.filter(x=>x.wait_event_type==='Lock')});
   await new Promise(r=>setTimeout(r,500));
  }})();
  await Promise.all(workers.map(async(c,index)=>{await c.connect();await c.query("SET statement_timeout='8s'; SET lock_timeout='1s'");
   for(let i=0;i<4;i++){
    const queries=["SELECT count(*) FROM public.f_get_tb_operacion_bandeja_unificada(p_tab:='Unificado',p_ruta:='bcp',p_id_empresa:=2)","SELECT * FROM public.f_get_tb_operacion_retencion_empresa_badges(p_ruta:='bcp')","SELECT public.f_get_tb_ruta_operacion_gastos_salida_v2(p_ruta:='bcp',p_id_empresa:=2)"];
    const start=performance.now();try{await c.query(queries[index]);requests.push({worker:index,iteration:i,ms:Math.round(performance.now()-start),ok:true});}catch(e){requests.push({worker:index,iteration:i,ok:false,code:e.code});}
   }
  }));
  await observation;
  const result={scope:'development concurrent GET only; no payment validation',samples,requests};
  fs.writeFileSync(root+'/archivo-historico/outputs/sql-bcp-performance-20261020/lock-observation.json',JSON.stringify(result,null,2));
  console.log(JSON.stringify({samples:samples.length,blockedSamples:samples.filter(x=>x.blocked.length).length,lockWaitSamples:samples.filter(x=>x.lock_waits.length).length,requests:requests.length,errors:requests.filter(x=>!x.ok)}));
 }finally{await Promise.allSettled([monitor,...workers].map(c=>c.end()));}
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
