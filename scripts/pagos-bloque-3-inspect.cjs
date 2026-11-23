const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{
 if(!(c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'))throw Error('Solo desarrollo');
 const dir=path.join(root,'tmp/pagos-bloque-3');fs.mkdirSync(dir,{recursive:true});
 const rows=(await c.query(`select p.proname,pg_get_function_identity_arguments(p.oid) args,pg_get_functiondef(p.oid) def from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and (p.proname like '%compensacion%')`)).rows;
 fs.writeFileSync(path.join(dir,'functions.json'),JSON.stringify(rows));
 for(const f of rows)fs.writeFileSync(path.join(dir,f.proname+'-'+(f.args.trim()?f.args.split(',').length:0)+'.sql'),f.def);
 console.log('Definiciones de desarrollo guardadas: '+rows.length);
 const columns=(await c.query("select table_name,column_name,data_type from information_schema.columns where table_schema='public' and table_name in('tb_operacion_proceso','tb_caja_operativa_cierre','tb_compensacion_penalidad_tipo') order by table_name,ordinal_position")).rows;
 fs.writeFileSync(path.join(dir,'columns.json'),JSON.stringify(columns));
 console.log(JSON.stringify(columns.filter(x=>x.table_name==='tb_operacion_proceso'&&/voucher|archivo|cierre|adjunt|comprob|usuario/.test(x.column_name)).map(x=>x.column_name)));
 console.log(JSON.stringify((await c.query("select co.codigo,ca.codigo cargo,r.monto,r.configuracion from tb_compensacion_regla r join tb_compensacion_concepto co on co.id=r.id_concepto join tb_compensacion_cargo ca on ca.id=r.id_cargo where co.codigo='COMISION_REGISTRO_EFECTIVIZACION' and ca.codigo in('OPERADOR_ALTA_DEMANDA','JEFE_SUPERIOR_PAGOS') order by r.id desc limit 6")).rows));
 console.log(JSON.stringify((await c.query(`select distinct a.id_plan,p.codigo,ca.codigo cargo,
 (select jsonb_agg(jsonb_build_object('codigo',co.codigo,'monto',r.monto,'cargo',r.id_cargo)) from f_private_compensacion_reglas_fecha(a.id_plan,current_date) r join tb_compensacion_concepto co on co.id=r.id_concepto where co.codigo in('COMISION_REGISTRO_EFECTIVIZACION','COMISION_AUDITAR_NUEVOS')) reglas
 from tb_compensacion_asignacion a join tb_compensacion_colaborador c on c.id=a.id_colaborador join tb_usuario u on u.id=c.id_usuario and u.username='bcp_uno'
 join tb_compensacion_plan p on p.id=a.id_plan join tb_compensacion_cargo ca on ca.id=a.id_cargo where current_date between a.fecha_inicio and coalesce(a.fecha_fin,'infinity'::date)`)).rows));
}finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1;});

