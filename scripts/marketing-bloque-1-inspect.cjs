const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{
 if(!(c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'))throw Error('Solo desarrollo');
 const dir=path.join(root,'tmp/marketing-bloque-1');fs.mkdirSync(dir,{recursive:true});
 const names=['f_private_compensacion_contexto','f_private_compensacion_mis_bonos_catalogo','f_private_compensacion_mis_bonos_datos','f_get_compensacion_mis_bonos_descuentos','f_get_compensacion_mis_bonos_descuentos_detalle','f_get_tb_asistencia_panel','f_get_tb_asistencia_solicitud','f_post_tb_asistencia_solicitud','f_post_tb_asistencia_solicitud_resolver','f_get_tb_navegacion_x_usuario','f_private_compensacion_pagos_perfil','f_private_compensacion_asistencia_alcance'];
 const funcs=(await c.query("select proname,pg_get_function_identity_arguments(oid) args,pg_get_functiondef(oid) def from pg_proc where pronamespace='public'::regnamespace and proname=any($1)",[names])).rows;
 for(const f of funcs)fs.writeFileSync(path.join(dir,f.proname+'-'+(f.args.trim()?f.args.split(',').length:0)+'.sql'),f.def);
 const actor=(await c.query(`select u.id,u.username,u.id_rol,u.auth_user_id is not null vinculo_auth,c.id colaborador,c.nombre_completo,
 a.fecha_inicio,a.fecha_fin,ca.codigo cargo,s.nombre sede,j.nombre horario from tb_usuario u
 left join tb_compensacion_colaborador c on c.id_usuario=u.id left join tb_compensacion_asignacion a on a.id_colaborador=c.id
 left join tb_compensacion_cargo ca on ca.id=a.id_cargo left join tb_sucursal s on s.id=a.id_sucursal
 left join tb_compensacion_jornada j on j.id=a.id_jornada where u.username='marketing' order by a.id desc`)).rows;
 console.log(JSON.stringify({actor,functions:funcs.map(x=>x.proname)}));
 const permissions=(await c.query(`select pm.ruta,pm.nombre,pu.id_estado from tb_permiso_usuario pu join tb_permiso_menu pm on pm.id=pu.id_permiso_menu join tb_usuario u on u.id=pu.id_usuario where u.username='marketing' and pm.ruta is not null order by pm.ruta`)).rows;
 fs.writeFileSync(path.join(dir,'permisos-antes.json'),JSON.stringify(permissions,null,2));console.log(JSON.stringify({permissions}));
}finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1;});
