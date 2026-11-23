// Despliegue selectivo exclusivamente en desarrollo; fixtures siempre ROLLBACK.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const { root, connection, artifactDir } = require('./db-development.cjs');
const names = ['f_get_tb_compensacion_evento', 'f_post_tb_compensacion_evento_enviar', 'f_get_compensacion_llamada_contexto', 'f_post_compensacion_llamada'];
async function run() {
  const client = connection(process.argv[2]);
  const checks = [];
  const check = (name, actual, expected) => { if (JSON.stringify(actual) !== JSON.stringify(expected)) throw Error(name+': resultado inesperado'); checks.push({name, ok:true}); };
  try {
    await client.connect();
    if (process.argv.includes('--apply')) {
      const source = fs.readFileSync(path.join(root,'backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql'),'utf8');
      await client.query('BEGIN');
      for (const name of names) {
        const match = source.match(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\n\\$\\$;'));
        if (!match) throw Error('No se encontró '+name);
        await client.query(match[0]);
        const signatures = await client.query('SELECT oid::regprocedure::text AS signature FROM pg_proc WHERE pronamespace=\'public\'::regnamespace AND proname=$1',[name]);
        for (const row of signatures.rows) { await client.query(`REVOKE ALL ON FUNCTION ${row.signature} FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION ${row.signature} TO authenticated`); }
      }
      await client.query("NOTIFY pgrst, 'reload schema'");
      await client.query('COMMIT');
    }
    await client.query('BEGIN');
    await client.query("SET LOCAL TIME ZONE 'America/Lima'");
    const fixtureChecks = await require('./pruebas-b02.cjs')(client,async(c,ctx,test)=>{
      // Reutiliza el fixture aislado, ampliando su vigencia únicamente en esta transacción.
      await c.query("UPDATE tb_compensacion_asignacion SET fecha_inicio='2020-01-01',fecha_fin=NULL WHERE id=-92004");
      await c.query("UPDATE tb_compensacion_plan_version SET fecha_inicio='2020-01-01',fecha_fin=NULL WHERE id=-92002");
      await c.query("UPDATE tb_compensacion_colaborador SET fecha_ingreso='2020-01-01',fecha_cese=NULL WHERE id=-92003");
      await c.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,tipo_calculo,monto,id_estado,id_usuario)
        OVERRIDING SYSTEM VALUE SELECT -381001,-92002,id,'POR_UNIDAD',0.2,$1,$2 FROM tb_compensacion_concepto WHERE codigo='COMISION_LLAMADA'`,[ctx.estado,ctx.actor]);
      const actor = (await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[ctx.actor])).rows[0];
      if (!actor.auth_user_id) throw Error('El actor de prueba no tiene identidad Auth');
      await c.query('UPDATE tb_usuario SET id_rol=1 WHERE id=$1',[ctx.actor]);
      await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[actor.auth_user_id]);
      const context = (await c.query('SELECT f_get_compensacion_llamada_contexto() AS v')).rows[0].v;
      check('beneficiario_desde_sesion',Number(context.id_colaborador),-92003);
      check('permiso_registrar',context.puede_registrar,true);
      const key=crypto.randomUUID();
      const register=async(dni='99990001',name='Cliente ficticio',token=key)=>(await c.query('SELECT f_post_compensacion_llamada($1,$2,$3) AS v',[dni,name,token])).rows[0].v;
      const result=await register();
      check('guardado_pendiente',result.estado_evento,'PENDIENTE');
      const event=(await c.query('SELECT * FROM tb_compensacion_evento WHERE id=$1',[result.id])).rows[0];
      check('actor_sin_suplantacion',Number(event.id_usuario_registra),Number(ctx.actor));
      check('beneficiario_automatico',Number(event.id_colaborador_beneficiario),-92003);
      check('dni_snapshot',event.datos.cliente_documento,'99990001');
      check('nombre_snapshot',event.datos.cliente_nombre,'Cliente ficticio');
      const search=async(value)=>(await c.query("SELECT f_get_tb_compensacion_evento(p_categoria=>'LLAMADA',p_busqueda=>$1) AS v",[value])).rows[0].v;
      check('busqueda_dni',(await search('99990001')).items.some(x=>x.id===result.id),true);
      check('busqueda_nombre',(await search('Cliente ficticio')).items.some(x=>x.id===result.id),true);
      check('reintento_mismo_id',(await register()).id,result.id);
      check('reintento_una_revision',Number((await c.query("SELECT count(*) n FROM tb_compensacion_evento_revision WHERE id_evento=$1 AND decision='ENVIADO'",[result.id])).rows[0].n),1);
      check('sin_cliente_artificial',Number((await c.query('SELECT count(*) n FROM tb_compensacion_evento_referencia WHERE id_evento=$1 AND id_cliente IS NULL AND identificador_externo=$2',[result.id,'99990001'])).rows[0].n),1);
      const expectError=async(name,fn,pattern)=>{
        await c.query('SAVEPOINT expected_error'); let message='';
        try { await fn(); } catch(e) {message=e.message;} finally {await c.query('ROLLBACK TO SAVEPOINT expected_error');}
        check(name,pattern.test(message),true);
      };
      await expectError('dni_invalido',()=>register('123','Cliente',crypto.randomUUID()),/8 dígitos/);
      await expectError('nombre_obligatorio',()=>register('99990001',' ',crypto.randomUUID()),/nombre/);
      await expectError('reintento_distinto_payload',()=>register('99990002'),/otra llamada/);
      await c.query('SAVEPOINT send_failure');
      await c.query("UPDATE tb_compensacion_evento_tipo SET requiere_operacion=true WHERE codigo='LLAMADA_CONTACTO'");
      const before=Number((await c.query('SELECT count(*) n FROM tb_compensacion_evento')).rows[0].n);
      await expectError('fallo_envio',()=>register('99990003','Cliente',crypto.randomUUID()),/operacion/);
      check('fallo_envio_sin_borrador',Number((await c.query('SELECT count(*) n FROM tb_compensacion_evento')).rows[0].n),before);
      await c.query('ROLLBACK TO SAVEPOINT send_failure');
      await c.query('SAVEPOINT otro_tipo');
      await c.query("UPDATE tb_compensacion_evento SET estado_evento='BORRADOR',id_tipo_evento=(SELECT id FROM tb_compensacion_evento_tipo WHERE categoria='CALIFICACION' AND requiere_cliente ORDER BY id LIMIT 1) WHERE id=$1",[result.id]);
      await expectError('referencia_externa_no_habilita_otros_tipos',()=>c.query('SELECT f_post_tb_compensacion_evento_enviar($1)',[result.id]),/referencia de cliente/);
      await c.query('ROLLBACK TO SAVEPOINT otro_tipo');
      await c.query('SAVEPOINT no_colaborador');
      await c.query("UPDATE tb_compensacion_colaborador SET id_estado=(SELECT id FROM tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1) WHERE id=-92003");
      await expectError('sin_colaborador_bloqueado',()=>register('99990004','Cliente',crypto.randomUUID()),/colaborador activo/);
      await c.query('ROLLBACK TO SAVEPOINT no_colaborador');
      await expectError('no_autoaprobacion',()=>c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','',NULL,1)",[result.id]),/propios|registro|registr/i);
      await c.query('SAVEPOINT restricted_user');
      await c.query('UPDATE tb_usuario SET id_rol=2,flag_super_admin=false WHERE id=$1',[ctx.actor]);
      await c.query(`INSERT INTO tb_compensacion_acceso(id_usuario,recurso,alcance,puede_consultar,puede_registrar,puede_aprobar,puede_revisar,id_estado)
        VALUES($1,'EVIDENCIAS','PROPIO',true,false,false,true,$2)
        ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance='PROPIO',id_sucursal=NULL,puede_consultar=true,puede_registrar=false,puede_aprobar=false,puede_revisar=true,id_estado=EXCLUDED.id_estado`,[ctx.actor,ctx.estado]);
      const limited=(await c.query('SELECT f_get_compensacion_llamada_contexto() AS v')).rows[0].v;
      check('contexto_sin_permiso_registro',limited.puede_registrar,false);
      check('revision_independiente_aprobacion',limited.puede_revisar && !limited.puede_aprobar,true);
      await expectError('rpc_denegada_sin_permiso',()=>register('99990006','Cliente',crypto.randomUUID()),/permiso/);
      await c.query('UPDATE tb_compensacion_acceso SET puede_registrar=true WHERE id_usuario=$1 AND recurso=\'EVIDENCIAS\'',[ctx.actor]);
      await c.query('SET LOCAL ROLE authenticated');
      check('rol_authenticated_registra',(await register('99990007','Cliente autenticado ficticio',crypto.randomUUID())).estado_evento,'PENDIENTE');
      await c.query('RESET ROLE');
      await c.query('SET LOCAL ROLE anon');
      await expectError('rol_anon_denegado',()=>register(),/permission denied/);
      await c.query('RESET ROLE');
      await c.query('ROLLBACK TO SAVEPOINT restricted_user');
      const second=await register('99990005','Segundo cliente ficticio',crypto.randomUUID());
      const reviewer=(await c.query('SELECT id,auth_user_id FROM tb_usuario WHERE id<>$1 AND auth_user_id IS NOT NULL AND id_estado=$2 ORDER BY id LIMIT 1',[ctx.actor,ctx.estado])).rows[0];
      if(!reviewer)throw Error('Falta revisor autenticado para prueba aislada');
      await c.query('UPDATE tb_usuario SET id_rol=1 WHERE id=$1',[reviewer.id]);
      await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[reviewer.auth_user_id]);
      await c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','',NULL,1)",[result.id]);
      const approved=(await c.query('SELECT estado_evento,importe_aprobado FROM tb_compensacion_evento WHERE id=$1',[result.id])).rows[0];
      check('jefe_aprueba',approved.estado_evento,'APROBADO');
      check('tarifa_capturada_020',Number(approved.importe_aprobado),0.2);
      await expectError('rechazo_exige_motivo',()=>c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'RECHAZADO','',NULL,NULL)",[second.id]),/motivo/);
      await c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'RECHAZADO','Llamada no contestada',NULL,NULL)",[second.id]);
      check('jefe_rechaza',(await c.query('SELECT estado_evento FROM tb_compensacion_evento WHERE id=$1',[second.id])).rows[0].estado_evento,'RECHAZADO');
      for(const signature of ['f_post_compensacion_llamada(character varying,character varying,uuid)','f_get_compensacion_llamada_contexto()']) {
        const privileges=(await c.query("SELECT has_function_privilege('anon',$1,'EXECUTE') a,has_function_privilege('authenticated',$1,'EXECUTE') b",['public.'+signature])).rows[0];
        check('anon_denegado_'+signature,privileges.a,false); check('authenticated_'+signature,privileges.b,true);
      }
    });
    await client.query('ROLLBACK');
    const dir=artifactDir('llamadas-simple');
    const report={environment:'development',applied:process.argv.includes('--apply'),functions:names,checks,fixtureChecks:fixtureChecks.length,fixturesRolledBack:true};
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    console.log(JSON.stringify({applied:report.applied,checks:checks.length+fixtureChecks.length,fixturesRolledBack:true,artifacts:path.relative(root,dir)}));
  } finally { await client.query('ROLLBACK').catch(()=>{}); await client.end(); }
}
run().catch(error=>{console.error(JSON.stringify({status:'failed',message:error.message,code:error.code}));process.exitCode=1;});
