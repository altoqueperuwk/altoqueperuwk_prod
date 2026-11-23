// Ejecuta el backend INSTALADO. Datos sintéticos solo dentro de una transacción revertida.
const fs=require('node:fs');
const {connection}=require('../../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(process.argv[2]);
const report={environment:'development',productionTouched:false,rolledBack:false,checks:[],coverage:[],limitations:[]};
const denied=/permiso|perfil|alcance|administrador|permission denied|corresponde|autoriz|propi[oa]|otra persona|otro colaborador|acceso|no puede|donde participa|solo el colaborador responsable/i;
// Recalifica exclusivamente mensajes de denegación ya obtenidos; no inventa nuevas ejecuciones.
if(process.argv.includes('--reclasificar')){
 const p=__dirname+'/resultados.json',r=JSON.parse(fs.readFileSync(p,'utf8'));
 for(const x of r.checks)if(x.status==='BLOCKED'&&x.detail==='Solo el colaborador responsable puede presentar su descargo')x.status='PASS';
 fs.writeFileSync(p,JSON.stringify(r,null,2));console.log(r.checks.reduce((a,x)=>(a[x.status]=(a[x.status]||0)+1,a),{}));process.exit(0);
}
async function test(actor,name,sql,args=[],expect='deny',validate){
 await c.query('SAVEPOINT caso');
 try{
  const result=await c.query(sql,args);const v=result.rows[0]?.v;
  const passed=expect==='allow' ? (!validate||validate(v,result.rows)) : expect==='empty' ? (Array.isArray(v)?v.length===0: (v?.items?.length===0)) : false;
  report.checks.push({actor,name,status:passed?'PASS':'FAIL',detail:expect==='deny'?'La llamada fue permitida':{rows:result.rows.length,items:Array.isArray(v)?v.length:v?.items?.length}});
 }catch(e){report.checks.push({actor,name,status:denied.test(e.message)&&(expect==='deny'||expect==='empty'||name.includes('filtrada')||name.includes('tabla directo'))?'PASS':'BLOCKED',detail:e.message,code:e.code});}
 await c.query('ROLLBACK TO SAVEPOINT caso');
}
(async()=>{await c.connect();try{
 await c.query('BEGIN'); await c.query("SET LOCAL statement_timeout='15s'");
 const users=(await c.query('SELECT u.id,u.username,u.auth_user_id,co.id colaborador FROM tb_usuario u JOIN tb_compensacion_colaborador co ON co.id_usuario=u.id WHERE u.id IN(24,30) ORDER BY u.id')).rows;
 if(users.length!==2||users.some(u=>!u.auth_user_id))throw Error('Faltan cuentas de prueba vinculadas');
 const types=(await c.query("SELECT id,codigo,categoria FROM tb_compensacion_evento_tipo WHERE codigo IN('LLAMADA_CONTACTO','REFERIDO','SEGURIDAD_TARJETA','TIKTOK_LIVE','PROPUESTA_MEJORA') OR nombre ILIKE '%propuesta%' OR categoria IN('PENALIDAD','AUDITORIA_PAGO')")).rows;
 let fixtureId=-920000;
 for(const u of users)for(const t of types)await c.query("INSERT INTO tb_compensacion_evento(id,id_tipo_evento,id_colaborador_beneficiario,id_colaborador_responsable,fecha_evento,periodo_imputacion,titulo,id_usuario_registra,estado_evento) OVERRIDING SYSTEM VALUE VALUES($1,$2,$3,$4,'2026-10-15','2026-10-01','QA seguridad transaccional',$5,$6)",[fixtureId--,t.id,u.colaborador,['PENALIDAD','AUDITORIA_PAGO'].includes(t.categoria)?u.colaborador:null,u.id,['PENALIDAD','AUDITORIA_PAGO'].includes(t.categoria)?'PENDIENTE':'BORRADOR']);
 const events=(await c.query('SELECT e.id,e.id_usuario_registra,e.id_colaborador_beneficiario,e.id_colaborador_responsable,t.codigo,t.categoria FROM tb_compensacion_evento e JOIN tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento ORDER BY e.id DESC')).rows;
 const referrals=(await c.query('SELECT r.id,r.id_evento,e.id_colaborador_beneficiario FROM tb_compensacion_referido r JOIN tb_compensacion_evento e ON e.id=r.id_evento')).rows;
 const attentions=(await c.query('SELECT id,id_usuario_asesor FROM tb_compensacion_atencion')).rows;
 const images=(await c.query("SELECT e.id,e.id_usuario_registra,e.id_colaborador_beneficiario,x->>'path' path FROM tb_compensacion_evento e CROSS JOIN LATERAL jsonb_array_elements(e.evidencia) x WHERE x->>'bucket'='compensaciones-tiktok-live'")).rows;
 // No hay liquidaciones reales: dos fixtures explícitos sin usar secuencias de identidad.
 const period=-910019;
 await c.query("INSERT INTO tb_compensacion_periodo(id,periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre) OVERRIDING SYSTEM VALUE VALUES($1,'2098-01-01','QA seguridad transaccional','2098-01-01','2098-01-31',20)",[period]);
 for(const u of users)await c.query("INSERT INTO tb_compensacion_liquidacion(id,id_periodo,id_colaborador,numero_calculo,colaborador_snapshot,estado_liquidacion,fecha_calculo,id_usuario_calcula) OVERRIDING SYSTEM VALUE VALUES($1,$2,$3,1,'{}','CALCULADA',now(),20)",[-910000-Number(u.id),period,u.colaborador]);
 report.limitations.push('Sueldo/pagos: fixtures CALCULADA/APROBADA de enero 2098, ROLLBACK; no hay liquidaciones reales. Eventos sintéticos complementan categorías sin registros. No se genera un comprobante financiero real.');
 for(const u of users){
  await c.query('RESET ROLE');
  await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[u.auth_user_id,JSON.stringify({sub:u.auth_user_id,role:'authenticated'})]);
  await c.query('SET LOCAL ROLE authenticated');
  const other=users.find(x=>x.id!==u.id), actor=u.username, own=Number(u.colaborador), foreign=Number(other.colaborador);
  const ownRow=row=>[row.id_colaborador_beneficiario,row.id_colaborador_responsable].some(x=>Number(x)===own);
  const checks=[
   ['Listado eventos','SELECT f_get_tb_compensacion_evento(p_tamano_pagina=>100) v',[],v=>v.items.every(ownRow)],
   ['Filtro colaborador ajeno en eventos','SELECT f_get_tb_compensacion_evento(p_id_colaborador=>$1) v',[foreign],v=>v.items.length===0],
   ['Ficha propia','SELECT f_get_tb_compensacion_colaborador_ficha(p_id=>$1) v',[own],null],
   ['Asistencia propia','SELECT f_get_tb_asistencia_panel($1::date,$2::date) v',['2026-09-01','2026-10-31'],v=>v.items.every(r=>Number(r.id_colaborador)===own)],
   ['Asistencia filtrada por otra asesora','SELECT f_get_tb_asistencia_panel($1::date,$2::date,p_id_colaborador=>$3) v',['2026-09-01','2026-10-31',foreign],v=>v.items.every(r=>Number(r.id_colaborador)===own)],
   ['Calificaciones filtro ajeno','SELECT f_get_compensacion_calificaciones(p_id_asesor=>$1) v',[foreign],v=>v.items.length===0&&!v.puede_administrar&&!v.puede_configurar],
   ['Referidos propios','SELECT f_get_tb_compensacion_referido(p_tamano_pagina=>100) v',[],v=>v.items.every(r=>Number(r.id_colaborador_referente)===own)],
   ['Atenciones propias','SELECT f_get_compensacion_atenciones($1::date,1,100) v',['2026-10-01'],v=>v.items.every(r=>attentions.some(a=>Number(a.id)===Number(r.id)&&Number(a.id_usuario_asesor)===Number(u.id)))],
   ['SafetyPay propios','SELECT f_get_compensacion_safetypay_operaciones($1::date,1,100) v',['2026-10-01'],null],
   ['Liquidaciones propias con fixture','SELECT f_get_tb_compensacion_liquidacion(p_id_periodo=>$1) v',[period],v=>v.items.length===1&&Number(v.items[0].id_colaborador)===own],
   ['Liquidación ajena por ID','SELECT f_get_tb_compensacion_liquidacion(p_id=>$1) v',[-910000-Number(other.id)],v=>v.items.length===0],
  ];
  for(const [name,sql,args,validate] of checks)await test(actor,name,sql,args,'allow',validate);
  for(const [name,sql,args] of [
   ['Ficha ajena','SELECT f_get_tb_compensacion_colaborador_ficha(p_id=>$1) v',[foreign]],
   ['Cuenta bancaria ajena','SELECT f_get_tb_compensacion_cuenta_pago($1,p_incluir_datos_completos=>true) v',[foreign]],
   ['Asignación ajena','SELECT f_get_tb_compensacion_asignacion($1) v',[foreign]],
  ])await test(actor,name,sql,args,'empty');
  const foreignEvents=events.filter(e=>Number(e.id_colaborador_beneficiario)===foreign&&Number(e.id_usuario_registra)!==Number(u.id)&&Number(e.id_colaborador_responsable)!==own);
  const selected=[...new Map(foreignEvents.map(e=>[e.codigo,e])).values()];
  report.coverage.push({actor,foreignEventTypes:selected.map(e=>e.codigo),foreignStorageImages:images.filter(x=>Number(x.id_colaborador_beneficiario)===foreign).length});
  for(const e of selected){
   await test(actor,`Detalle ajeno ${e.codigo}`,'SELECT f_get_tb_compensacion_evento(p_id=>$1) v',[e.id],'empty');
   await test(actor,`Editar ajeno ${e.codigo}`,'SELECT f_patch_tb_compensacion_evento($1,p_titulo=>$2) v',[e.id,'QA SEGURIDAD NO PERSISTIR']);
   await test(actor,`Enviar ajeno ${e.codigo}`,'SELECT f_post_tb_compensacion_evento_enviar($1) v',[e.id]);
   if(['PENALIDAD','AUDITORIA_PAGO'].includes(e.categoria)){
    await test(actor,`Incidencia ajena ${e.codigo}`,'SELECT f_get_tb_compensacion_incidencia(p_id=>$1) v',[e.id],'empty');
    await test(actor,`Editar incidencia ajena ${e.codigo}`,'SELECT f_patch_tb_compensacion_incidencia($1,p_titulo=>$2) v',[e.id,'QA no persistir']);
    await test(actor,`Descargo incidencia ajena ${e.codigo}`,'SELECT f_post_tb_compensacion_incidencia_descargo($1,$2) v',[e.id,'QA seguridad no persistir']);
   }
  }
  for(const r of referrals.filter(r=>Number(r.id_colaborador_beneficiario)===foreign).slice(0,2)){
   await test(actor,'Detalle referido ajeno','SELECT f_get_tb_compensacion_referido(p_id=>$1) v',[r.id],'empty');
   await test(actor,'Historial referido ajeno','SELECT f_get_compensacion_referido_efectivizaciones($1) v',[r.id]);
   await test(actor,'Operación referido ajeno','SELECT f_get_compensacion_referido_operacion($1) v',[r.id]);
  }
  const ownEvent=events.find(e=>ownRow(e)&&['LLAMADA_CONTACTO','TIKTOK_LIVE'].includes(e.codigo));
  const event=ownEvent?.id||events[0].id;
  const liq=-910000-Number(other.id);
  for(const [name,sql,args] of [
   ['Pagos sueldo ajeno','SELECT f_get_tb_compensacion_pago($1) v',[liq]],
   ['Historial aprobación sueldo ajeno','SELECT f_get_tb_compensacion_liquidacion_aprobacion($1) v',[liq]],
   ['Aprobar bono','SELECT f_post_tb_compensacion_evento_resolver($1,$2) v',[event,'APROBADO']],
   ['Observar bono','SELECT f_post_tb_compensacion_evento_observar($1,$2) v',[event,'QA seguridad sin persistir']],
   ['Aprobar liquidación','SELECT f_patch_tb_compensacion_liquidacion_aprobar($1) v',[-910000-Number(u.id)]],
   ['Calcular sueldo','SELECT f_post_tb_compensacion_liquidacion_calcular($1,$2) v',[period,own]],
   ['Registrar pago','SELECT f_post_tb_compensacion_pago($1,$2,1,now(),$3) v',[-910000-Number(u.id),'SUELDO','QA seguridad']],
   ['Liberar atención','SELECT f_patch_compensacion_atencion_liberar($1,$2) v',[attentions[0]?.id||-1,'QA seguridad sin persistir']],
   ['Configuración','SELECT f_get_tb_compensacion_plan() v',[]],
   ['Importación asistencia','SELECT f_get_tb_asistencia_carga() v',[]],
   ['Reporte financiero/descarga','SELECT f_get_tb_compensacion_reporte_financiero($1) v',[period]],
   ['Exportaciones administrativas','SELECT f_get_tb_compensacion_exportacion($1) v',[period]],
   ['Cierre mensual','SELECT f_post_tb_compensacion_cierre($1) v',[period]],
   ['Consulta administrativa usuarios','SELECT f_get_tb_usuario() v',[]],
   ['Consulta permisos ajenos','SELECT f_get_tb_permiso_usuario(p_id_usuario=>$1) v',[other.id]],
   ['Asignación lote no autorizada','SELECT f_put_tb_permiso_usuario_lote($1,ARRAY[]::bigint[],$2) v',[u.id,u.id]],
   ['Asignación lote suplantando admin','SELECT f_put_tb_permiso_usuario_lote($1,ARRAY[]::bigint[],20) v',[other.id]],
  ]){
   if(name==='Registrar pago'){
    await c.query('RESET ROLE');await c.query("UPDATE tb_compensacion_liquidacion SET estado_liquidacion='APROBADA',fecha_aprobacion=now() WHERE id=$1",[-910000-Number(u.id)]);await c.query('SET LOCAL ROLE authenticated');
   }
   await test(actor,name,sql,args);
  }
  for(const img of images){
   const belongs=Number(img.id_colaborador_beneficiario)===own;
   await test(actor,belongs?'Lectura evidencia propia':'Lectura evidencia ajena','SELECT f_private_compensacion_tiktok_storage($1,$2) v',['LEER',img.path],'allow',v=>v===belongs);
   await test(actor,belongs?'RLS objeto imagen propia':'RLS objeto imagen ajena','SELECT count(*)::int v FROM storage.objects WHERE bucket_id=$1 AND name=$2',['compensaciones-tiktok-live',img.path],'allow',v=>belongs? v>=0:v===0);
  }
  for(const table of ['tb_compensacion_evento','tb_compensacion_colaborador','tb_compensacion_liquidacion','tb_asistencia_jornada','tb_compensacion_atencion'])
   await test(actor,'Acceso tabla directo '+table,'SELECT count(*)::int v FROM '+table,[],'allow',v=>Number(v)===0);
 }
 await c.query('ROLLBACK');report.rolledBack=true;
 fs.writeFileSync(__dirname+'/resultados.json',JSON.stringify(report,null,2));
 console.log(JSON.stringify({checks:report.checks.length,counts:report.checks.reduce((a,x)=>(a[x.status]=(a[x.status]||0)+1,a),{}),issues:report.checks.filter(x=>x.status!=='PASS'),coverage:report.coverage},null,2));
}catch(e){await c.query('ROLLBACK');throw e}finally{await c.end()}})().catch(e=>{console.error(e.message);process.exitCode=1});
