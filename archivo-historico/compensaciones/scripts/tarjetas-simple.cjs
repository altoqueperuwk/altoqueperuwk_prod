// Solo desarrollo: despliegue selectivo y pruebas bajo ROLLBACK.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const { root, connection, artifactDir } = require('./db-development.cjs');
const names = ['f_post_tb_compensacion_evento_enviar', 'f_post_compensacion_tarjeta_tercero'];
async function run() {
  const client = connection(process.argv[2]); const checks = [];
  const check = (name, actual, expected) => { if (JSON.stringify(actual)!==JSON.stringify(expected)) throw Error(name+': resultado inesperado'); checks.push({name,ok:true}); };
  try {
    await client.connect();
    if (process.argv.includes('--apply')) {
      const source = fs.readFileSync(path.join(root,'backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql'),'utf8');
      await client.query('BEGIN');
      for (const name of names) {
        const match = source.match(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\n\\$\\$;'));
        if (!match) throw Error('Falta función '+name); await client.query(match[0]);
        const signatures = await client.query("SELECT oid::regprocedure::text signature FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name]);
        for (const row of signatures.rows) await client.query(`REVOKE ALL ON FUNCTION ${row.signature} FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION ${row.signature} TO authenticated`);
      }
      await client.query("NOTIFY pgrst, 'reload schema'"); await client.query('COMMIT');
    }
    await client.query('BEGIN');
    const fixtureChecks = await require('./pruebas-b02.cjs')(client,async(c,ctx)=>{
      await c.query("UPDATE tb_compensacion_asignacion SET fecha_inicio='2020-01-01',fecha_fin=NULL WHERE id=-92004");
      await c.query("UPDATE tb_compensacion_plan_version SET fecha_inicio='2020-01-01',fecha_fin=NULL WHERE id=-92002");
      await c.query("UPDATE tb_compensacion_colaborador SET fecha_ingreso='2020-01-01',fecha_cese=NULL WHERE id=-92003");
      await c.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,tipo_calculo,monto,id_estado,id_usuario)
        OVERRIDING SYSTEM VALUE SELECT -401001,-92002,id,'POR_UNIDAD',10,$1,$2 FROM tb_compensacion_concepto WHERE codigo='BONO_SEGURIDAD_TARJETA'`,[ctx.estado,ctx.actor]);
      const actor=(await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[ctx.actor])).rows[0];
      if(!actor.auth_user_id) throw Error('Falta identidad Auth de prueba');
      await c.query('UPDATE tb_usuario SET id_rol=1 WHERE id=$1',[ctx.actor]);
      await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[actor.auth_user_id]);
      const date=(await c.query("SELECT (now() AT TIME ZONE 'America/Lima')::date::text d")).rows[0].d;
      const key=crypto.randomUUID();
      const register=async(dni='99990001',name='Cliente ficticio',fecha=date,notes='Prueba ficticia',token=key)=>(await c.query('SELECT f_post_compensacion_tarjeta_tercero($1,$2,$3,$4,$5) v',[dni,name,fecha,notes,token])).rows[0].v;
      const expectError=async(name,fn,pattern)=>{ await c.query('SAVEPOINT expected_error'); let message=''; try{await fn();}catch(e){message=e.message;}finally{await c.query('ROLLBACK TO SAVEPOINT expected_error');} check(name,pattern.test(message),true); };
      const result=await register(); check('pendiente',result.estado_evento,'PENDIENTE');
      const event=(await c.query('SELECT * FROM tb_compensacion_evento WHERE id=$1',[result.id])).rows[0];
      check('beneficiario_sesion',Number(event.id_colaborador_beneficiario),-92003);
      check('registrador_sesion',Number(event.id_usuario_registra),Number(ctx.actor));
      check('fecha_detectada',event.datos.fecha_detectada,date); check('notas',event.descripcion,'Prueba ficticia');
      check('declaracion_no_adjunto',event.evidencia[0].tipo,'REGISTRO_TARJETA_TERCERO');
      check('reintento_id',(await register()).id,result.id);
      check('un_solo_envio',Number((await c.query("SELECT count(*) n FROM tb_compensacion_evento_revision WHERE id_evento=$1 AND decision='ENVIADO'",[result.id])).rows[0].n),1);
      await expectError('payload_distinto',()=>register('99990002'),/otra tarjeta/);
      await expectError('dni_invalido',()=>register('1'),/8 dígitos/);
      await expectError('nombre_vacio',()=>register('99990001',' '),/nombre/);
      await expectError('fecha_futura',()=>register('99990001','Cliente','2099-01-01'),/fecha/);
      await expectError('notas_largas',()=>register('99990001','Cliente',date,'x'.repeat(2001)),/2000/);
      await expectError('autoaprobacion',()=>c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','',NULL,1)",[result.id]),/propios|registro|registr/i);
      await c.query('SAVEPOINT fallo_envio');
      await c.query("UPDATE tb_compensacion_evento_tipo SET requiere_operacion=true WHERE codigo='SEGURIDAD_TARJETA'");
      const before=Number((await c.query('SELECT count(*) n FROM tb_compensacion_evento')).rows[0].n);
      await expectError('envio_fallido',()=>register('99990003','Cliente',date,'',crypto.randomUUID()),/operacion/);
      check('sin_borrador_residual',Number((await c.query('SELECT count(*) n FROM tb_compensacion_evento')).rows[0].n),before);
      await c.query('ROLLBACK TO SAVEPOINT fallo_envio');
      await c.query('SAVEPOINT sin_vinculo');
      await c.query("UPDATE tb_compensacion_colaborador SET id_estado=(SELECT id FROM tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1) WHERE id=-92003");
      await expectError('sin_colaborador',()=>register(),/colaborador activo/); await c.query('ROLLBACK TO SAVEPOINT sin_vinculo');
      await c.query('SAVEPOINT sin_permiso');
      await c.query('UPDATE tb_usuario SET id_rol=2,flag_super_admin=false WHERE id=$1',[ctx.actor]);
      await c.query(`INSERT INTO tb_compensacion_acceso(id_usuario,recurso,alcance,puede_consultar,puede_registrar,puede_aprobar,puede_revisar,id_estado)
        VALUES($1,'EVIDENCIAS','PROPIO',true,false,false,false,$2)
        ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance='PROPIO',id_sucursal=NULL,puede_consultar=true,puede_registrar=false,puede_aprobar=false,puede_revisar=false,id_estado=EXCLUDED.id_estado`,[ctx.actor,ctx.estado]);
      await expectError('sin_permiso_registro',()=>register('99990005','Cliente',date,'',crypto.randomUUID()),/permiso/);
      await c.query('ROLLBACK TO SAVEPOINT sin_permiso');
      await c.query('SET LOCAL ROLE authenticated'); check('authenticated_registra',(await register('99990004','Cliente',date,'',crypto.randomUUID())).estado_evento,'PENDIENTE'); await c.query('RESET ROLE');
      await c.query('SET LOCAL ROLE anon'); await expectError('anon_denegado',()=>register(),/permission denied/); await c.query('RESET ROLE');
      const second=await register('99990006','Segundo cliente',date,'',crypto.randomUUID());
      const reviewer=(await c.query('SELECT id,auth_user_id FROM tb_usuario WHERE id<>$1 AND auth_user_id IS NOT NULL AND id_estado=$2 ORDER BY id LIMIT 1',[ctx.actor,ctx.estado])).rows[0];
      if(!reviewer) throw Error('Falta revisor de prueba');
      await c.query('UPDATE tb_usuario SET id_rol=1 WHERE id=$1',[reviewer.id]); await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[reviewer.auth_user_id]);
      await c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','',NULL,1)",[result.id]);
      check('bono_10',Number((await c.query('SELECT importe_aprobado FROM tb_compensacion_evento WHERE id=$1',[result.id])).rows[0].importe_aprobado),10);
      await expectError('rechazo_sin_motivo',()=>c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'RECHAZADO','',NULL,NULL)",[second.id]),/motivo/);
      await c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'RECHAZADO','Detección no corresponde',NULL,NULL)",[second.id]);
      check('rechazo_con_motivo',(await c.query('SELECT estado_evento FROM tb_compensacion_evento WHERE id=$1',[second.id])).rows[0].estado_evento,'RECHAZADO');
    });
    await client.query('ROLLBACK'); const dir=artifactDir('tarjetas-simple');
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({environment:'development',functions:names,checks,fixtureChecks:fixtureChecks.length,fixturesRolledBack:true},null,2));
    console.log(JSON.stringify({checks:checks.length+fixtureChecks.length,fixturesRolledBack:true,artifacts:path.relative(root,dir)}));
  } finally {await client.query('ROLLBACK').catch(()=>{});await client.end();}
}
run().catch(e=>{console.error(JSON.stringify({status:'failed',message:e.message,code:e.code}));process.exitCode=1;});
