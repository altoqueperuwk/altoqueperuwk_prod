const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(root+'/tmp/liderazgo-runtime/node_modules/pg');
(async()=>{await c.connect();try{
console.log(JSON.stringify((await c.query(`SELECT r.id,r.nombre,array_agg(u.username) FILTER(WHERE u.id IS NOT NULL) usuarios FROM tb_rol r LEFT JOIN tb_usuario u ON u.id_rol=r.id GROUP BY r.id,r.nombre ORDER BY r.id`)).rows));
console.log(JSON.stringify((await c.query(`SELECT u.id,u.username,u.id_rol,u.id_sucursal,c.id colaborador FROM tb_usuario u LEFT JOIN tb_compensacion_colaborador c ON c.id_usuario=u.id WHERE u.id_rol=5`)).rows));
console.log(JSON.stringify((await c.query(`SELECT u.username,pm.ruta FROM tb_usuario u JOIN tb_permiso_usuario pu ON pu.id_usuario=u.id JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu JOIN tb_estado e ON e.id=pu.id_estado AND upper(e.nombre)='ACTIVO' WHERE u.id_rol=5 ORDER BY u.username,pm.ruta`)).rows));
}finally{await c.end()}})();

