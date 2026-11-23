const path=require('node:path');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(root,'tmp/liderazgo-runtime/node_modules/pg'));
(async()=>{await c.connect();try{
 await c.query('BEGIN');
 const a=(await c.query('select auth_user_id from tb_usuario where id=24 and id_rol=4')).rows[0];
 await c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
 const ctx=(await c.query("select f_private_compensacion_contexto('LIQUIDACIONES','CONSULTAR') v")).rows[0].v;
 const cases=[['detalle',"select f_get_compensacion_mis_bonos_descuentos_detalle('2026-10-01','SEGUIMIENTO','COMISION_TIKTOK_LIVE',1,20) v",[]],['tiktok',"select count(*) from f_private_compensacion_tiktok_clientes($1)",[ctx.id_colaborador]]];
 for(const jit of ['on','off']){
  await c.query('SET LOCAL jit='+jit);
  for(const [name,sql,args] of cases){let start=performance.now(); const r=await c.query(sql,args); console.log(JSON.stringify({name,jit,ms:Math.round(performance.now()-start),total:r.rows[0]?.v?.total??Number(r.rows[0]?.count)}));}
 }
 await c.query('ROLLBACK');
}catch(e){await c.query('ROLLBACK');console.error(e.message);process.exitCode=1;}finally{await c.end();}})();
