// Desarrollo exclusivamente; políticas y eventos de prueba siempre bajo ROLLBACK.
const fs = require('node:fs');
const path = require('node:path');
const {root,connection,artifactDir}=require('./db-development.cjs');
const names=['f_private_compensacion_calificacion_valida','f_private_compensacion_evento_tarifa_registro','f_put_compensacion_calificacion_validez','f_get_compensacion_calificaciones','f_post_tb_compensacion_evento_resolver'];
async function run(){
  const client=connection(process.argv[2]);const checks=[];
  const check=(name,a,b)=>{if(JSON.stringify(a)!==JSON.stringify(b))throw Error(name+': resultado inesperado');checks.push({name,ok:true});};
  try{
    await client.connect();
    if(process.argv.includes('--apply')){
      const source=fs.readFileSync(path.join(root,'backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql'),'utf8');
      await client.query('BEGIN');
      for(const name of names){
        const match=source.match(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\n\\$\\$;'));
        if(!match)throw Error('Falta '+name);await client.query(match[0]);
        const signatures=await client.query("SELECT oid::regprocedure::text signature FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name]);
        for(const r of signatures.rows){await client.query(`REVOKE ALL ON FUNCTION ${r.signature} FROM PUBLIC,anon,authenticated`);if(!name.startsWith('f_private'))await client.query(`GRANT EXECUTE ON FUNCTION ${r.signature} TO authenticated`);}
      }
      await client.query("NOTIFY pgrst,'reload schema'");await client.query('COMMIT');
    }
    await client.query('BEGIN');
    const fixtureChecks=await require('./pruebas-b02.cjs')(client,async(c,ctx)=>{
      const actor=(await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[ctx.actor])).rows[0];
      if(!actor.auth_user_id)throw Error('Falta identidad de prueba');
      await c.query('UPDATE tb_usuario SET id_rol=1 WHERE id=$1',[ctx.actor]);
      await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[actor.auth_user_id]);
      const error=async(name,fn,re)=>{await c.query('SAVEPOINT expected');let msg='';try{await fn();}catch(e){msg=e.message;}finally{await c.query('ROLLBACK TO SAVEPOINT expected');}check(name,re.test(msg),true);};
      const policy=async(dni,comment,advisor)=>(await c.query('SELECT f_put_compensacion_calificacion_validez($1,$2,$3) v',[dni,comment,advisor])).rows[0].v;
      await policy(true,false,false);
      const type=(await c.query("SELECT id,id_concepto FROM tb_compensacion_evento_tipo WHERE codigo='CALIFICACION_PRESENCIAL'")).rows[0];
      if(!type)throw Error('Falta tipo de calificación');
      await c.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,tipo_calculo,monto,id_estado,id_usuario)
        OVERRIDING SYSTEM VALUE VALUES(-411001,-92002,$1,'POR_UNIDAD',2,$2,$3)`,[type.id_concepto,ctx.estado,ctx.actor]);
      const snapshot=async()=>(await c.query("SELECT f_private_compensacion_evento_tarifa_registro($1,-92003,'2027-02-10T15:00:00Z') v",[type.id])).rows[0].v;
      const old=await snapshot();check('politica_capturada',old.validez_calificacion.comentario_obligatorio,false);
      await policy(true,true,true);const fresh=await snapshot();check('politica_nueva',fresh.validez_calificacion.comentario_obligatorio,true);
      const valid=async(data,comment,advisor,p)=>(await c.query('SELECT f_private_compensacion_calificacion_valida($1,$2,$3,$4) v',[data,comment,advisor,p])).rows[0].v;
      check('snapshot_anterior_conservado',await valid({estrellas:5,cliente_documento:'99990001'},'',-92003,old.validez_calificacion),true);
      check('snapshot_nuevo_exige_comentario',await valid({estrellas:5,cliente_documento:'99990001'},'',-92003,fresh.validez_calificacion),false);
      check('no_exige_dni_si_desactivado',await valid({estrellas:4},'',-92003,{dni_obligatorio:false}),true);
      for(const stars of [1,2,3,6,'muchas',null])check('estrellas_invalidas_'+stars,await valid({estrellas:stars,cliente_documento:'99990001'},'ok',-92003,{}),false);
      await c.query(`INSERT INTO tb_compensacion_evento(id,id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,datos,descripcion,estado_evento,id_usuario_registra,criterios_validacion_snapshot,importe_aprobado)
        OVERRIDING SYSTEM VALUE SELECT -412000-n,$1,-92003,$2,'2027-02-10T15:00:00Z','2027-02-01',
        jsonb_build_object('estrellas',CASE WHEN n=1 THEN 3 ELSE 5 END,'cliente_documento','99990001'),
        'FICTICIO CALIFICACIONES',CASE WHEN n<=2 THEN 'PENDIENTE' ELSE 'APROBADO' END,$3,$4,CASE WHEN n>2 THEN 2 ELSE NULL END
        FROM generate_series(1,205) n`,[type.id,ctx.sede,ctx.actor,old]);
      const list=async(stars=null,status=null,page=1)=>(await c.query("SELECT f_get_compensacion_calificaciones(p_busqueda=>'FICTICIO CALIFICACIONES',p_estrellas=>$1,p_estado=>$2,p_desde=>'2027-02-01',p_hasta=>'2027-02-28',p_pagina=>$3,p_tamano=>20) v",[stars,status,page])).rows[0].v;
      let result=await list();check('total_sin_recorte_200',result.total,205);check('pagina_20',result.items.length,20);check('paginas_11',result.total_paginas,11);
      check('ranking_completo',result.ranking[0].cantidad,203);check('importe_completo',Number(result.resumen.importe_aprobado),406);
      check('distribucion_completa',result.distribucion.reduce((n,d)=>n+d.cantidad,0),205);
      check('ultima_pagina',(await list(null,null,11)).items.length,5);
      check('filtro_estrellas',(await list(3)).total,1);check('no_validas',(await list(null,'NO_VALIDA')).total,1);
      await c.query(`INSERT INTO tb_compensacion_evento(id,id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,datos,descripcion,estado_evento,id_usuario_registra)
        OVERRIDING SYSTEM VALUE SELECT -413001,id,-92003,$1,'2027-02-10T15:00:00Z','2027-02-01','{"estrellas":5,"cliente_documento":"99990001"}',
        'FICTICIO CALIFICACIONES','PENDIENTE',$2 FROM tb_compensacion_evento_tipo WHERE codigo='COLABORADOR_MES_CALIFICACIONES'`,[ctx.sede,ctx.actor]);
      check('no_mezcla_bono_mensual',(await list()).total,205);
      await error('aprobar_3_estrellas',()=>c.query("SELECT f_post_tb_compensacion_evento_resolver(-412001,'APROBADO','',NULL,1)"),/propios|registro|registr|validez/i);
      const reviewer=(await c.query('SELECT id,auth_user_id FROM tb_usuario WHERE id<>$1 AND auth_user_id IS NOT NULL AND id_estado=$2 ORDER BY id LIMIT 1',[ctx.actor,ctx.estado])).rows[0];
      if(!reviewer)throw Error('Falta revisor');await c.query('UPDATE tb_usuario SET id_rol=1 WHERE id=$1',[reviewer.id]);await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[reviewer.auth_user_id]);
      await error('servidor_bloquea_3_estrellas',()=>c.query("SELECT f_post_tb_compensacion_evento_resolver(-412001,'APROBADO','',NULL,1)"),/validez/);
      await c.query("UPDATE tb_compensacion_evento SET descripcion='' WHERE id=-412002");
      await c.query("SELECT f_post_tb_compensacion_evento_resolver(-412002,'APROBADO','',NULL,1)");
      check('aprobacion_2',(await c.query('SELECT importe_aprobado FROM tb_compensacion_evento WHERE id=-412002')).rows[0].importe_aprobado,'2.00');
      await c.query('UPDATE tb_usuario SET id_rol=2,flag_super_admin=false WHERE id=$1',[reviewer.id]);
      await c.query(`INSERT INTO tb_compensacion_acceso(id_usuario,recurso,alcance,puede_consultar,puede_configurar,id_estado)
        VALUES($1,'EVIDENCIAS','PROPIO',true,false,$2) ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance='PROPIO',puede_consultar=true,id_estado=EXCLUDED.id_estado`,[reviewer.id,ctx.estado]);
      check('propio_no_filtra_personal_ajeno',(await list()).total,0);
      check('propio_sin_ranking_ajeno',(await list()).ranking.length,0);
      check('propio_sin_asesores_ajenos',(await list()).asesores.length,0);
      await c.query('SET LOCAL ROLE authenticated');check('authenticated_consulta',(await list()).total,0);await c.query('RESET ROLE');
      await c.query("DELETE FROM tb_compensacion_acceso WHERE id_usuario=$1 AND recurso='CONFIGURACION'",[reviewer.id]);
      await error('politica_sin_permiso',()=>policy(false,false,false),/permiso|acceso/i);
      await c.query('SET LOCAL ROLE anon');await error('anon_denegado',()=>list(),/permission denied/);await c.query('RESET ROLE');
    });
    await client.query('ROLLBACK');const dir=artifactDir('calificaciones-legacy');
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({checks,fixtureChecks:fixtureChecks.length,fixturesRolledBack:true,environment:'development'},null,2));
    console.log(JSON.stringify({checks:checks.length+fixtureChecks.length,fixturesRolledBack:true,artifacts:path.relative(root,dir)}));
  }finally{await client.query('ROLLBACK').catch(()=>{});await client.end();}
}
run().catch(e=>{console.error(JSON.stringify({status:'failed',message:e.message,code:e.code}));process.exitCode=1;});
