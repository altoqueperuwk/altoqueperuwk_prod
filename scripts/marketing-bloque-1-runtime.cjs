const path=require('node:path'),os=require('node:os');
const {connection}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{
 if(!(c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'))throw Error('Solo desarrollo');
 await c.query('begin read only');const actor=(await c.query("select u.auth_user_id,c.id from tb_usuario u join tb_compensacion_colaborador c on c.id_usuario=u.id where u.username='marketing' and u.id_rol=6")).rows[0];
 await c.query("select set_config('request.jwt.claim.sub',$1,true)",[actor.auth_user_id]);
 const data=(await c.query("select f_private_compensacion_liquidacion_simular(p.id,$1) v from tb_compensacion_periodo p where p.periodo=date_trunc('month',now() at time zone 'America/Lima')::date",[actor.id])).rows[0]?.v;
 console.log(JSON.stringify({puede_calcular:data?.puede_calcular,bloqueos:data?.bloqueos,detalles:data?.detalles?.map(x=>({codigo:x.concepto_codigo,importe:x.importe}))}));
 await c.query('rollback');
}finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1;});
