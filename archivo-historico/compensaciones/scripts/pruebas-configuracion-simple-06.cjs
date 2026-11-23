const regression=require('./pruebas-b02.cjs');
module.exports=async client=>{
  const own=[];
  await regression(client,async(c,ctx)=>{
    const check=(name,actual,expected)=>{if(JSON.stringify(actual)!==JSON.stringify(expected))throw Error(`${name}: ${JSON.stringify(actual)} != ${JSON.stringify(expected)}`);own.push({name,actual,expected});};
    const admin=(await c.query("SELECT auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL AND (id_rol=1 OR flag_super_admin) ORDER BY id LIMIT 1")).rows[0];
    await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[admin.auth_user_id]);
    await c.query("UPDATE tb_compensacion_plan_version SET estado_version='BORRADOR' WHERE id=-92002");
    await c.query(`INSERT INTO tb_compensacion_configuracion_efectiva(id_plan,id_plan_version_origen,fecha_desde,reglas_snapshot,id_usuario)
      SELECT -92001,-92002,'2027-02-01',jsonb_agg(CASE WHEN r.id=-92006 THEN to_jsonb(r)||'{"monto":1750}'::jsonb ELSE to_jsonb(r) END),$1
      FROM tb_compensacion_regla r WHERE r.id_plan_version=-92002`,[ctx.actor]);
    await c.query(`INSERT INTO tb_compensacion_jornada_vigencia(id_jornada,fecha_desde,horario_snapshot,id_usuario)
      SELECT id,'2027-02-01',to_jsonb(j)||'{"hora_entrada":"10:00:00","minutos_tolerancia":8}'::jsonb,$1
      FROM tb_compensacion_jornada j WHERE id=$2`,[ctx.actor,ctx.jornada]);
    const ficha=()=>c.query("SELECT f_get_tb_compensacion_colaborador_ficha(p_id:=-92003,p_fecha_referencia:='2027-02-02') AS v");
    const first=(await ficha()).rows[0].v.items[0];
    check('ficha_tarifa_efectiva_sin_publicar',first.compensacion.sueldo_mensual_referencia,1750);
    check('ficha_horario_por_fecha',first.jornada.hora_entrada,'10:00:00');
    check('ficha_tolerancia_por_fecha',first.jornada.minutos_tolerancia,8);
    await c.query('UPDATE tb_compensacion_regla SET monto=999 WHERE id=-92006');
    check('ficha_no_lee_tarifa_editable',(await ficha()).rows[0].v.items[0].compensacion.sueldo_mensual_referencia,1750);
    const create=()=>c.query("SELECT f_post_tb_compensacion_meta_sede(-92002,$1,'TEST_META','2027-02-01',100) AS v",[ctx.sede]);
    const meta=(await create()).rows[0].v;
    await c.query('SELECT f_patch_tb_compensacion_meta_sede(p_id:=$1,p_valor_meta:=120)',[meta.id]);
    check('meta_mes_abierto_editable',Number((await c.query('SELECT valor_meta FROM tb_compensacion_meta_sede WHERE id=$1',[meta.id])).rows[0].valor_meta),120);
    const fail=async(name,callback)=>{await c.query('SAVEPOINT denied');let denied=false;try{await callback();}catch(e){denied=/mes aprobado o cerrado/.test(e.message);}finally{await c.query('ROLLBACK TO SAVEPOINT denied');}check(name,denied,true);};
    for(const state of ['APROBADO','CERRADO']){
      await c.query('UPDATE tb_compensacion_periodo SET estado_periodo=$1::varchar,fecha_aprobacion=now(),fecha_cierre=CASE WHEN $1::varchar=\'CERRADO\' THEN now() ELSE NULL END WHERE id=-92005',[state]);
      await fail('meta_alta_protegida_'+state,create);
      await fail('meta_edicion_protegida_'+state,()=>c.query('SELECT f_patch_tb_compensacion_meta_sede(p_id:=$1,p_valor_meta:=130)',[meta.id]));
      await fail('meta_no_evade_cierre_moviendo_mes_'+state,()=>c.query("SELECT f_patch_tb_compensacion_meta_sede(p_id:=$1,p_periodo:='2027-03-01')",[meta.id]));
    }
    check('meta_importe_conservado_tras_rechazo',Number((await c.query('SELECT valor_meta FROM tb_compensacion_meta_sede WHERE id=$1',[meta.id])).rows[0].valor_meta),120);
  });return own;
};
