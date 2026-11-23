// Despliegue selectivo y pruebas ficticias bajo rollback; exclusivamente desarrollo.
const fs=require('node:fs'),path=require('node:path');
const {root,connection,artifactDir}=require('./db-development.cjs');
const c=connection(process.argv[2]),dir=artifactDir('COLABORADOR-IMPORTES');
const files=['20.compensaciones_seguridad_personal_funciones.sql','21.compensaciones_asignaciones_cuentas_funciones.sql','22.compensaciones_matriz_funciones.sql','27.compensaciones_evidencias_funciones.sql','30.compensaciones_preliquidacion_funciones.sql'];
const names=['f_private_compensacion_reglas_colaborador_fecha','f_private_compensacion_importes_tramos','f_post_compensacion_colaborador_ficha','f_get_compensacion_colaborador_importes','f_get_tb_compensacion_colaborador_ficha','f_private_compensacion_evento_tarifa_registro','f_private_compensacion_liquidacion_simular'];
const source=files.map(f=>fs.readFileSync(path.join(root,'backend/backend_implementacion',f),'utf8')).join('\n');
const schema=fs.readFileSync(path.join(root,'backend/backend_implementacion/17.compensaciones_personal_configuracion.sql'),'utf8');
const ddl=schema.slice(schema.indexOf('-- Condiciones individuales:'),schema.indexOf('CREATE TABLE IF NOT EXISTS public.tb_compensacion_colaborador_his AS'));
const report={environment:'development',applied:false,fixturesRolledBack:false,checks:[]};
const check=(name,a,b=true)=>{if(JSON.stringify(a)!==JSON.stringify(b))throw Error(name+': '+JSON.stringify(a));report.checks.push(name);};
async function apply(){
 await c.query(ddl);
 for(const name of names){const m=source.match(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\n\\$\\$;'));if(!m)throw Error('Falta '+name);await c.query(m[0]);
 const sigs=(await c.query("SELECT oid::regprocedure::text sig FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name])).rows;
 for(const {sig} of sigs){await c.query(`REVOKE ALL ON FUNCTION ${sig} FROM PUBLIC,anon,authenticated`);if(!name.startsWith('f_private'))await c.query(`GRANT EXECUTE ON FUNCTION ${sig} TO authenticated`);}}
}
async function actor(id){const r=(await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[id])).rows[0];check('actor_con_auth',Boolean(r?.auth_user_id));await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[r.auth_user_id,JSON.stringify({sub:r.auth_user_id,role:'authenticated'})]);}
const rpc=async(sql,args=[])=>{await c.query('SET LOCAL ROLE authenticated');const r=(await c.query(sql,args)).rows[0].v;await c.query('RESET ROLE');return r;};
async function denied(name,fn){await c.query('SAVEPOINT denied');let error;try{await fn();}catch(e){error=e;}await c.query('ROLLBACK TO SAVEPOINT denied');check(name,Boolean(error));}
(async()=>{try{
 await c.connect();report.baseline=(await c.query("SELECT oid::regprocedure::text signature,pg_get_functiondef(oid) definition,proacl::text acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[names])).rows;
 await c.query('BEGIN');await apply();
 const common=await require('./pruebas-b02.cjs')(c,async(_,ctx)=>{
   const admin=(await c.query('SELECT id FROM tb_usuario WHERE (id_rol=1 OR flag_super_admin) AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1')).rows[0];await actor(admin.id);
   await c.query("UPDATE tb_compensacion_plan_version SET fecha_inicio='2020-01-01',fecha_fin=NULL WHERE id=-92002");
   await c.query("UPDATE tb_compensacion_asignacion SET fecha_inicio='2020-01-01',fecha_fin=NULL,id_cargo=$1 WHERE id=-92004",[ctx.cargo]);
   await c.query("UPDATE tb_compensacion_colaborador SET fecha_ingreso='2020-01-01',fecha_cese=NULL WHERE id=-92003");
   await c.query("UPDATE tb_compensacion_regla SET configuracion='{\"metodo_prorrateo\":\"DIAS_LABORABLES\"}' WHERE id=-92006");
   await c.query(`INSERT INTO tb_compensacion_regla(id_plan_version,id_concepto,tipo_calculo,monto,id_estado,id_usuario)
     SELECT -92002,id,'FIJO',50,$1,$2 FROM tb_compensacion_concepto WHERE codigo='BONO_PUNTUALIDAD'`,[ctx.estado,ctx.actor]);
   await c.query(`INSERT INTO tb_asistencia_jornada(id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario)
     SELECT -92003,-92004,d::date,'COMPLETO','MANUAL',$1 FROM generate_series('2027-02-01'::date,'2027-02-28'::date,interval '1 day') d WHERE extract(isodow FROM d)<7 ON CONFLICT(id_colaborador,fecha) DO UPDATE SET estado_dia='COMPLETO'`,[ctx.actor]);
   const data={p_id_usuario:Number(ctx.actor),p_tipo_documento:'DNI',p_numero_documento:'99994801',p_nombre_completo:'QA importes personales',p_fecha_ingreso:'2020-01-01',p_id_estado:Number(ctx.estado)};
   const money={sueldo_mensual:1800,penalidad_minuto:0.75,bono_puntualidad:80};
   const save=()=>rpc('SELECT f_post_compensacion_colaborador_ficha($1,$2,-92003) v',[data,money]);
   await save();check('guardado_individual',(await c.query('SELECT count(*)::int n FROM tb_compensacion_colaborador_importe WHERE id_colaborador=-92003')).rows[0].n,1);
   await save();check('reintento_no_nueva_vigencia',(await c.query('SELECT count(*)::int n FROM tb_compensacion_colaborador_importe WHERE id_colaborador=-92003')).rows[0].n,1);
   const get=()=>rpc('SELECT f_get_compensacion_colaborador_importes($1,$2,-92001,$3,-92003) v',[ctx.cargo,ctx.sede,'2027-02-01']);
   check('precarga_personal',(await get()).sueldo_mensual,1800);
   check('base_no_mutada',Number((await c.query('SELECT monto FROM tb_compensacion_regla WHERE id=-92006')).rows[0].monto),1200);
   check('otro_colaborador_sin_override',Number((await c.query("SELECT monto FROM f_private_compensacion_reglas_colaborador_fecha(-92001,'2027-02-01',NULL) WHERE id=-92006")).rows[0].monto),1200);
   const fiche=await rpc("SELECT f_get_tb_compensacion_colaborador_ficha(p_id:=-92003,p_fecha_referencia:='2027-02-01') v");
   check('tarjeta_sueldo_personal',fiche.items[0].compensacion.sueldo_mensual_referencia,1800);
   check('tarjeta_penalidad_personal',fiche.items[0].compensacion.reglas_referencia.find(r=>r.codigo==='PENALIDAD_TARDANZA').monto,0.75);
   const sim=async()=>(await c.query('SELECT f_private_compensacion_liquidacion_simular(-92005,-92003) v')).rows[0].v;
   check('sueldo_en_calculo',(await sim()).total_sueldo,1800);
   check('penalidad_en_calculo',(await sim()).total_descuentos,22.5);
   const tipo=(await c.query("SELECT id FROM tb_compensacion_evento_tipo te WHERE te.id_concepto=(SELECT id FROM tb_compensacion_concepto WHERE codigo='BONO_PUNTUALIDAD') LIMIT 1")).rows[0];
   check('tipo_bono_disponible',Boolean(tipo));
   const tarifa=(await c.query("SELECT f_private_compensacion_evento_tarifa_registro($1,-92003,'2027-02-01T12:00:00-05:00') v",[tipo.id])).rows[0].v;
   check('bono_tarifa_personal',Number(tarifa.regla_registro.monto),80);
   const free=(await c.query('SELECT u.id FROM tb_usuario u WHERE NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador co WHERE co.id_usuario=u.id) ORDER BY u.id LIMIT 1')).rows[0];
   check('usuario_libre_para_alta',Boolean(free));
   const createData={...data,p_id_usuario:Number(free.id),p_numero_documento:'99994802',p_nombres:'QA nueva ficha',p_fecha_ingreso:'2027-02-01',p_id_cargo:Number(ctx.cargo),p_id_sucursal:Number(ctx.sede),p_id_jornada:Number(ctx.jornada),p_id_plan:-92001,p_modalidad:'PRESENCIAL'};
   await c.query('SAVEPOINT alta');
   const created=await rpc('SELECT f_post_compensacion_colaborador_ficha($1,$2,NULL) v',[createData,money]);
   check('alta_y_asignacion_atomicas',Boolean(created.id&&created.id_asignacion));
   check('alta_importe_desde_ingreso',(await c.query("SELECT fecha_desde::text d FROM tb_compensacion_colaborador_importe WHERE id_colaborador=$1",[created.id])).rows[0].d,'2027-02-01');
   await c.query('ROLLBACK TO SAVEPOINT alta');
   await denied('alta_invalida_rollback_total',()=>rpc('SELECT f_post_compensacion_colaborador_ficha($1,$2,NULL) v',[createData,{...money,bono_puntualidad:-1}]));
   check('alta_invalida_no_deja_ficha',(await c.query("SELECT count(*)::int n FROM tb_compensacion_colaborador WHERE numero_documento='99994802'")).rows[0].n,0);
   await denied('negativo_rollback',()=>rpc('SELECT f_post_compensacion_colaborador_ficha($1,$2,-92003) v',[{...data,p_nombre_completo:'NO GUARDAR'},{...money,sueldo_mensual:-1}]));
   check('ficha_atomica_sin_cambio',(await c.query('SELECT nombre_completo FROM tb_compensacion_colaborador WHERE id=-92003')).rows[0].nombre_completo,data.p_nombre_completo);
   await denied('string_no_numerico',()=>rpc('SELECT f_post_compensacion_colaborador_ficha($1,$2,-92003) v',[data,{...money,penalidad_minuto:'NaN'}]));
   await c.query('SAVEPOINT sin_base');
   await c.query("UPDATE tb_compensacion_plan_version SET estado_version='BORRADOR' WHERE id_plan=-92001");
   await denied('sin_configuracion_efectiva_no_ignora_importes',()=>rpc('SELECT f_post_compensacion_colaborador_ficha($1,$2,-92003) v',[data,money]));
   await c.query('ROLLBACK TO SAVEPOINT sin_base');
   // Vigencia posterior: divide sueldo/prorrateo sin reasignar marcaciones.
   await c.query("INSERT INTO tb_compensacion_colaborador_importe(id_colaborador,fecha_desde,sueldo_mensual,penalidad_minuto,bono_puntualidad,id_usuario) VALUES(-92003,'2027-02-15',2400,0,0,$1)",[ctx.actor]);
   check('cambio_medio_mes_prorrateado',(await sim()).total_sueldo,2100);
   check('tramos_diferenciados',(await c.query("SELECT count(*)::int n FROM f_private_compensacion_importes_tramos(-92003,'2027-02-01','2027-02-28')")).rows[0].n,2);
   check('cero_no_hereda',(await get()).sueldo_mensual,1800);
   const cero=await rpc("SELECT f_get_compensacion_colaborador_importes($1,$2,-92001,'2027-02-20',-92003) v",[ctx.cargo,ctx.sede]);check('bono_cero_conservado',cero.bono_puntualidad,0);
   const restricted=(await c.query('SELECT id FROM tb_usuario WHERE id_rol<>1 AND NOT coalesce(flag_super_admin,false) AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1')).rows[0];
   check('usuario_restringido_disponible',Boolean(restricted));
   await c.query('SAVEPOINT permisos');
   for(const resource of ['COLABORADORES','LIQUIDACIONES'])await c.query(`INSERT INTO tb_compensacion_acceso(id_usuario,recurso,alcance,puede_consultar,puede_registrar,puede_editar,id_estado,id_usuario_registra)
     VALUES($1,$2,'GLOBAL',$3,true,true,$4,$5) ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance='GLOBAL',puede_consultar=EXCLUDED.puede_consultar,puede_registrar=true,puede_editar=true,id_estado=EXCLUDED.id_estado`,[restricted.id,resource,resource==='COLABORADORES',ctx.estado,admin.id]);
   await actor(restricted.id);check('sin_finanzas_no_expone_importes',(await get()).puede_personalizar,false);
   await denied('sin_finanzas_no_guarda_importes',()=>rpc('SELECT f_post_compensacion_colaborador_ficha($1,$2,-92003) v',[data,money]));
   await c.query('ROLLBACK TO SAVEPOINT permisos');await actor(admin.id);
   await c.query("DELETE FROM tb_compensacion_colaborador_importe WHERE id_colaborador=-92003 AND fecha_desde='2027-02-15'");
   // Cierre ficticio del mes actual: debe impedir una nueva tarifa y revertir ficha.
   const future=(await c.query("SELECT (now() AT TIME ZONE 'America/Lima')::date d")).rows[0].d;
   await c.query("INSERT INTO tb_compensacion_periodo(periodo,nombre,fecha_inicio,fecha_fin,estado_periodo,id_usuario_abre,fecha_aprobacion,fecha_cierre) VALUES(date_trunc('month',$1::date)::date,'QA cierre',date_trunc('month',$1::date)::date,(date_trunc('month',$1::date)+interval '1 month - 1 day')::date,'CERRADO',$2,now(),now()) ON CONFLICT(periodo) DO UPDATE SET estado_periodo='CERRADO',fecha_aprobacion=now(),fecha_cierre=now()",[future,ctx.actor]);
   await denied('cerrado_no_modificable',()=>rpc('SELECT f_post_compensacion_colaborador_ficha($1,$2,-92003) v',[data,{...money,sueldo_mensual:2000}]));
 });report.commonChecks=common.length;
 for(const name of names){const a=(await c.query("SELECT bool_and(NOT has_function_privilege('anon',oid,'EXECUTE')) ok FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name])).rows[0];check('acl_'+name,a.ok);}
 await c.query('ROLLBACK');report.fixturesRolledBack=true;
 if(process.argv.includes('--apply-development')){await c.query('BEGIN');await apply();await c.query("NOTIFY pgrst,'reload schema'");await c.query('COMMIT');report.applied=true;}
 report.status='passed';
 }catch(e){await c.query('ROLLBACK').catch(()=>{});report.fixturesRolledBack=true;report.status='failed';report.error={message:e.message,code:e.code};process.exitCode=1;}
 finally{fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({...report,baseline:undefined,artifacts:dir}));await c.end();}
})();
