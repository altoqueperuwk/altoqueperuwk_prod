// Datos ficticios autorizados por el usuario; solo en desarrollo.
// No crea cuentas Auth, ni altera permisos, sueldos o fichas existentes.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {root,connection,artifactDir}=require('./db-development.cjs');
const c=connection(path.join(root,'tmp/liderazgo-runtime/node_modules/pg'));
const dir=artifactDir('colaboradores-dummy'),apply=process.argv.includes('--apply');
const report={development:true,dummy:true,applied:false,items:[]};
(async()=>{let tx=false;try{
  await c.connect();await c.query('BEGIN');tx=true;await c.query("SET LOCAL lock_timeout='5s'");
  const admin=(await c.query("SELECT id,auth_user_id FROM tb_usuario WHERE username='administrador' AND id_rol=1 AND auth_user_id IS NOT NULL")).rows[0];assert.ok(admin);
  const model=(await c.query("SELECT a.id_cargo,a.id_jornada,a.id_plan FROM tb_compensacion_asignacion a JOIN tb_compensacion_colaborador c ON c.id=a.id_colaborador JOIN tb_usuario u ON u.id=c.id_usuario WHERE u.username='jefe_lince' AND a.fecha_fin IS NULL ORDER BY a.fecha_inicio DESC LIMIT 1")).rows[0];assert.ok(model);
  const date=(await c.query("SELECT (now() AT TIME ZONE 'America/Lima')::date::text fecha")).rows[0].fecha;
  await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[admin.auth_user_id,JSON.stringify({sub:admin.auth_user_id,role:'authenticated'})]);
  for(const [username,documento] of [['jefe_norte','99000014'],['jefe_miraflores','99000021']]){
    const user=(await c.query("SELECT u.id,u.nombre,u.id_sucursal,c.id colaborador FROM tb_usuario u LEFT JOIN tb_compensacion_colaborador c ON c.id_usuario=u.id WHERE u.username=$1",[username])).rows[0];assert.ok(user?.id_sucursal);
    if(user.colaborador){report.items.push({username,status:'already_exists',id:user.colaborador});continue;}
    assert.equal((await c.query("SELECT count(*)::int n FROM tb_compensacion_colaborador WHERE numero_documento=$1",[documento])).rows[0].n,0,'Documento ficticio ya utilizado');
    await c.query('SAVEPOINT person');
    try{
      await c.query('SET LOCAL ROLE authenticated');
      const result=(await c.query("SELECT f_post_tb_compensacion_colaborador(p_tipo_documento=>'DNI',p_numero_documento=>$1::varchar,p_nombres=>$2::varchar,p_apellido_paterno=>NULL,p_apellido_materno=>NULL,p_nombre_completo=>$2::varchar,p_fecha_ingreso=>$3::date,p_id_cargo=>$4::bigint,p_id_sucursal=>$5::bigint,p_id_jornada=>$6::bigint,p_id_plan=>$7::bigint,p_id_usuario=>$8::bigint,p_codigo_huellero=>$1::varchar) v",[documento,user.nombre,date,model.id_cargo,user.id_sucursal,model.id_jornada,model.id_plan,user.id])).rows[0].v;
      await c.query('RESET ROLE');
      const saved=(await c.query("SELECT c.id,c.numero_documento,c.fecha_ingreso::text,a.id_sucursal FROM tb_compensacion_colaborador c JOIN tb_compensacion_asignacion a ON a.id_colaborador=c.id AND a.fecha_fin IS NULL WHERE c.id_usuario=$1",[user.id])).rows[0];
      assert.equal(saved.numero_documento,documento);assert.equal(saved.fecha_ingreso,date);assert.equal(String(saved.id_sucursal),String(user.id_sucursal));
      report.items.push({username,status:'created',id:saved.id,documentoFicticio:documento,fechaIngresoFicticia:date,result});
    }catch(e){await c.query('ROLLBACK TO SAVEPOINT person');report.items.push({username,status:'blocked',reason:e.message});}
  }
  await c.query(apply?'COMMIT':'ROLLBACK');tx=false;report.applied=apply;report.status=report.items.some(item=>item.status==='blocked')?'partial':'completed';
}catch(e){if(tx)await c.query('ROLLBACK').catch(()=>{});report.status='failed';report.error=e.message;process.exitCode=1;}
finally{fs.writeFileSync(path.join(dir,'report.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({...report,report:path.relative(root,path.join(dir,'report.json'))}));await c.end();}})();
