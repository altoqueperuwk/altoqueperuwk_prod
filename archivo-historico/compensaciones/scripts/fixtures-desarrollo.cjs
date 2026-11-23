// Datos sintéticos para DOM. Solo desarrollo, sin cambios a tb_usuario ni auth.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const client = connection(process.argv[2]);
const mode = process.argv[3] || '--inspect';
const prefix = 'DOM_BETA_FICTICIO';
const tables = ['tb_compensacion_colaborador','tb_compensacion_asignacion','tb_compensacion_plan','tb_compensacion_plan_version','tb_compensacion_regla','tb_compensacion_cuenta_pago','tb_asistencia_carga','tb_asistencia_jornada'];
async function inspect() {
  const counts = {};
  for (const table of tables) counts[table] = Number((await client.query(`SELECT count(*) AS n FROM public.${table}`)).rows[0].n);
  const users = (await client.query(`SELECT count(*) FILTER (WHERE u.id_rol=1 OR COALESCE(u.flag_super_admin,false)) AS administradores,
    count(*) FILTER (WHERE u.id_rol<>1 AND NOT COALESCE(u.flag_super_admin,false) AND NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador c WHERE c.id_usuario=u.id)) AS usuarios_libres
    FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE UPPER(e.nombre)='ACTIVO' AND u.auth_user_id IS NOT NULL`)).rows[0];
  const constraints = (await client.query(`SELECT conrelid::regclass::text AS tabla,conname,pg_get_constraintdef(oid) AS definicion
    FROM pg_constraint WHERE conrelid IN (SELECT oid FROM pg_class WHERE relnamespace='public'::regnamespace AND relname=ANY($1::text[])) ORDER BY conrelid,conname`,[tables])).rows;
  return { counts, users, constraints };
}
async function main() {
  if(!['--inspect','--seed-development','--validate-permissions','--cleanup-development'].includes(mode)) throw new Error('Modo desconocido');
  let tx=false,dir,report;
  try {
    await client.connect();
    if(mode==='--inspect') { await client.query('BEGIN READ ONLY'); console.log(JSON.stringify(await inspect(),null,2)); return; }
    dir=artifactDir('DOM-FIXTURES');
    report={environment:'development',prefix,mode,status:'started',checks:[],targetFingerprint:targetFingerprint(),frontendTarget:frontendTarget()};
    await client.query('BEGIN');tx=true;
    await client.query("SET LOCAL lock_timeout='5s'");await client.query('SET LOCAL jit=off');
    await client.query("SET LOCAL TIME ZONE 'America/Lima'");
    await client.query("SELECT pg_advisory_xact_lock(hashtext('DOM_BETA_FICTICIO'))");
    const protectedBefore=await protectedState();
    if(mode==='--seed-development') report.manifest=await seed();
    else report.manifest=await loadManifest(process.argv[4]);
    if(mode==='--cleanup-development') await cleanup(report.manifest);
    else report.checks=await validate(report.manifest);
    if(JSON.stringify(protectedBefore)!==JSON.stringify(await protectedState())) throw new Error('Cambió información protegida; se revierte la transacción');
    report.protectedTablesUnchanged=true;
    report.status='validated_pending_finish';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    await client.query(mode==='--validate-permissions'?'ROLLBACK':'COMMIT');tx=false;
    report.status=mode==='--validate-permissions'?'validated_rolled_back':mode==='--cleanup-development'?'fixtures_removed':'fixtures_committed';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    console.log(JSON.stringify({status:report.status,checks:report.checks.length,counts:Object.fromEntries(Object.entries(report.manifest.ids).map(([k,v])=>[k,v.length])),range:report.manifest.range,protectedTablesUnchanged:true,frontendTarget:report.frontendTarget,artifacts:path.relative(root,dir)},null,2));
  } catch(e) {
    if(tx)await client.query('ROLLBACK').catch(()=>{});
    if(dir)fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'failed_rolled_back',error:{code:e.code,message:e.message}},null,2));
    throw e;
  } finally { await client.query('ROLLBACK').catch(()=>{}); await client.end(); }
}
function targetFingerprint(){const p=client.connectionParameters;return hash([p.host,p.port,p.database,p.user].join('|'));}
function frontendTarget(){
  let url=process.env.VITE_SUPABASE_URL;
  const found=[];
  for(const name of ['.env','.env.local','.env.development','.env.development.local']){
    const file=path.join(root,name);if(!fs.existsSync(file))continue;
    const match=fs.readFileSync(file,'utf8').match(/^\s*VITE_SUPABASE_URL\s*=\s*(.*?)\s*$/m);
    if(match){url=match[1].replace(/^(['"])(.*)\1$/,'$2');found.push(name);}
  }
  if(process.env.VITE_SUPABASE_URL)url=process.env.VITE_SUPABASE_URL;
  const p=client.connectionParameters;
  const reference=p.host.match(/^db\.([\w-]+)\.supabase\.co$/)?.[1]||p.user.match(/^postgres\.([\w-]+)$/)?.[1];
  let configured=null;try{configured=url?new URL(url).hostname.match(/^([\w-]+)\.supabase\.co$/)?.[1]:null;}catch{}
  return {envFiles:found,projectMatches:reference&&configured?reference===configured:null,note:'Comparación de archivos locales, no verificación del servidor Vite ya iniciado'};
}
async function protectedState(){
  const result={};
  for(const table of ['tb_usuario','tb_compensacion_acceso',...tables]){
    const condition=tables.includes(table)?'WHERE id NOT BETWEEN -96999 AND -96000':'';
    result[table]=(await client.query(`SELECT md5(COALESCE(string_agg(row_to_json(t)::text,'' ORDER BY id),'')) AS digest FROM (SELECT * FROM public.${table} ${condition}) t`)).rows[0].digest;
  }
  return result;
}
async function loadManifest(file){
  if(!file)throw new Error('Indique el resultado.json de la creación de fixtures');
  const resolved=path.resolve(root,file),allowed=path.join(root,'refactorizacion_compensaciones','ejecuciones')+path.sep;
  if(!resolved.toLowerCase().startsWith(allowed.toLowerCase()))throw new Error('Manifiesto fuera del directorio de ejecuciones');
  const saved=JSON.parse(fs.readFileSync(resolved,'utf8'));
  if(saved.status!=='fixtures_committed'||saved.targetFingerprint!==targetFingerprint()||saved.prefix!==prefix)throw new Error('Manifiesto/destino incompatible');
  const m=saved.manifest;
  if(!m?.ids||Object.keys(m.ids).sort().join()!==[...tables].sort().join())throw new Error('Tablas inesperadas');
  for(const [table,ids]of Object.entries(m.ids)){
    if(!Array.isArray(ids)||ids.some(id=>!Number.isSafeInteger(id)||id<-96999||id>-96000))throw new Error('IDs fuera del lote');
    const rows=(await client.query(`SELECT * FROM public.${table} WHERE id=ANY($1::bigint[]) ORDER BY id`,[ids])).rows;
    if(hash(JSON.stringify(rows))!==m.rowHashes[table])throw new Error('Fixtures modificados o incompletos: '+table+'; revisar antes de validar/limpiar');
  }
  return m;
}
async function seed(){
  for(const table of tables)if(Number((await client.query(`SELECT count(*) AS n FROM public.${table} WHERE id BETWEEN -96999 AND -96000`)).rows[0].n))throw new Error('El rango de fixtures ya está ocupado: '+table);
  const admin=(await client.query("SELECT u.id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE UPPER(e.nombre)='ACTIVO' AND u.auth_user_id IS NOT NULL AND (u.id_rol=1 OR COALESCE(u.flag_super_admin,false)) ORDER BY u.id LIMIT 1")).rows[0];
  const users=(await client.query("SELECT u.id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE UPPER(e.nombre)='ACTIVO' AND u.auth_user_id IS NOT NULL AND u.id_rol<>1 AND NOT COALESCE(u.flag_super_admin,false) AND NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador c WHERE c.id_usuario=u.id) ORDER BY u.id LIMIT 5")).rows;
  if(!admin||users.length!==5)throw new Error('Se requieren administrador y cinco usuarios activos no vinculados');
  const state=(await client.query("SELECT id FROM tb_estado WHERE UPPER(nombre)='ACTIVO' ORDER BY id LIMIT 1")).rows[0]?.id;
  const sites=(await client.query("SELECT s.id FROM tb_sucursal s JOIN tb_estado e ON e.id=s.id_estado WHERE UPPER(e.nombre)='ACTIVO' ORDER BY s.id LIMIT 2")).rows;
  const bank=(await client.query('SELECT id FROM tb_banco ORDER BY id LIMIT 1')).rows[0]?.id;
  if(!state||sites.length!==2||!bank)throw new Error('Faltan estado, dos sedes activas o banco');
  const catalog=async(table,code)=>{const r=(await client.query(`SELECT id FROM public.${table} WHERE codigo=$1`,[code])).rows[0];if(!r)throw new Error('Falta catálogo '+code);return r.id;};
  const cargos=[];for(const code of ['ATENCION_CLIENTE','OPERADOR_ALTA_DEMANDA','ASISTENTE_VIRTUAL_PAGOS'])cargos.push(await catalog('tb_compensacion_cargo',code));
  const jornadas=[];for(const code of ['GENERAL_LUN_SAB_09_18','PART_TIME_LUN_SAB_08_12','PART_TIME_LUN_SAB_14_18_TEMPORAL','VIRTUAL_PAGOS_DESCANSO_JUEVES'])jornadas.push(await catalog('tb_compensacion_jornada',code));
  const conceptos=[];for(const code of ['SUELDO_BASE','BONO_PUNTUALIDAD','PENALIDAD_TARDANZA','BONO_CUADRE_PERFECTO'])conceptos.push(await catalog('tb_compensacion_concepto',code));
  const range=(await client.query("SELECT date_trunc('month',now())::date::text AS from,(date_trunc('month',now())+interval '1 month - 1 day')::date::text AS to")).rows[0];
  const ids=Object.fromEntries(tables.map(table=>[table,[]]));
  const insert=async(table,id,columns,values)=>{await client.query(`INSERT INTO public.${table}(id,${columns.join(',')}) OVERRIDING SYSTEM VALUE VALUES($1,${values.map((_,i)=>'$'+(i+2)).join(',')})`,[id,...values]);ids[table].push(id);};
  await insert('tb_compensacion_plan',-96001,['codigo','nombre','id_estado','id_usuario'],[prefix,'[FICTICIO DOM] Plan separado de pruebas',state,admin.id]);
  await insert('tb_compensacion_plan_version',-96002,['id_plan','numero_version','nombre','fecha_inicio','fecha_fin','estado_version','fecha_publicacion','id_usuario_publica','id_usuario','observacion'],[-96001,1,'[FICTICIO DOM] Referencia no productiva',range.from,range.to,'PUBLICADA',new Date(),admin.id,admin.id,'Solo fixtures visuales; no publicar ni migrar a producción']);
  const profiles=[
    {name:'[FICTICIO DOM] General Puntual',cargo:cargos[0],site:sites[0].id,jornada:jornadas[0]},
    {name:'[FICTICIO DOM] Operador Tarde',cargo:cargos[1],site:sites[0].id,jornada:jornadas[0]},
    {name:'[FICTICIO DOM] Part Time Mañana',cargo:cargos[0],site:sites[1].id,jornada:jornadas[1]},
    {name:'[FICTICIO DOM] Part Time Tarde',cargo:cargos[0],site:sites[1].id,jornada:jornadas[2]},
    {name:'[FICTICIO DOM] Virtual sin Marcación',cargo:cargos[2],site:sites[1].id,jornada:jornadas[3]},
  ];
  for(let i=0;i<profiles.length;i++){
    const p=profiles[i];p.id=-96010-i;p.asignacion=-96020-i;p.usuario=users[i].id;
    await insert('tb_compensacion_colaborador',p.id,['id_usuario','numero_documento','nombres','nombre_completo','email','codigo_huellero','fecha_ingreso','id_estado','id_usuario_registra'],[p.usuario,String(99980001+i),p.name,p.name,`dom-beta-${i}@example.invalid`,`${prefix}_${i}`,range.from,state,admin.id]);
    await insert('tb_compensacion_asignacion',p.asignacion,['id_colaborador','id_cargo','id_sucursal','id_jornada','id_plan','fecha_inicio','fecha_fin','modalidad','observacion','id_estado','id_usuario'],[p.id,p.cargo,p.site,p.jornada,-96001,range.from,range.to,i===4?'REMOTO':'PRESENCIAL',prefix,state,admin.id]);
    await insert('tb_compensacion_cuenta_pago',-96030-i,['id_colaborador','id_banco','tipo_cuenta','moneda','numero_cuenta','numero_cci','titular','es_principal','fecha_inicio','id_estado','id_usuario'],[p.id,bank,'AHORROS','PEN',`0000000000${101+i}`,`00000000000000000${101+i}`,p.name,true,range.from,state,admin.id]);
  }
  let ruleId=-96100;
  for(const [cargo,site,salary,bonus,late,cuadre]of [[cargos[0],sites[0].id,1250,50,0.5,0],[cargos[1],sites[0].id,2500,100,1,75],[cargos[0],sites[1].id,625,25,0.25,0],[cargos[2],sites[1].id,1500,null,null,null]]){
    for(const [concept,type,amount]of [[conceptos[0],'FIJO',salary],[conceptos[1],'FIJO',bonus],[conceptos[2],'POR_MINUTO',late],[conceptos[3],'FIJO',cuadre]]){
      if(amount===null)continue;
      await insert('tb_compensacion_regla',ruleId--,['id_plan_version','id_concepto','id_cargo','id_sucursal','tipo_calculo','monto','configuracion','id_estado','id_usuario'],[-96002,concept,cargo,site,type,amount,JSON.stringify({fixture:prefix,metodo_prorrateo:'DIAS_LABORABLES'}),state,admin.id]);
    }
  }
  for(let i=0;i<2;i++)await insert('tb_asistencia_carga',-96200-i,['nombre_archivo','ruta_archivo','hash_archivo','formato','fecha_desde','fecha_hasta','estado_carga','id_usuario','id_usuario_confirma','fecha_confirmacion'],[`${prefix}_sede_${i+1}.xlsx`,'synthetic-fixture://not-an-upload',hash(prefix+range.from+i),'XLSX',range.from,range.to,'CONFIRMADA',admin.id,admin.id,new Date(Date.now()+i*1000)]);
  let journeyId=-96300;
  for(let i=0;i<profiles.length;i++)for(let day=0;day<2;day++){
    const p=profiles[i],date=(await client.query('SELECT ($1::date+$2::integer)::text AS v',[range.from,day])).rows[0].v;
    const start=i===2?'08:00':i===3?'14:00':'09:00',end=i===2?'12:00':'18:00';
    const timestamp=time=>`${date}T${time}:00-05:00`;
    let entry=timestamp(start),exit=timestamp(end),status='COMPLETO',late=0,extra=0;
    if(i===0){entry=timestamp(day===0?'09:04':'09:00');if(day===1){exit=timestamp('18:20');extra=20;}}
    if(i===1){entry=timestamp('09:09');late=9;exit=timestamp(day===0?'17:30':'18:00');}
    if(i===2&&day===1){entry=null;status='FALTA_ENTRADA';}
    if(i===3&&day===1){exit=null;status='FALTA_SALIDA';}
    if(i===4){entry=null;exit=null;status='PENDIENTE';}
    const worked=entry&&exit?Math.max(0,(new Date(exit)-new Date(entry))/60000-60):0;
    await insert('tb_asistencia_jornada',journeyId--,['id_colaborador','id_asignacion','id_carga','fecha','entrada_programada','salida_programada','entrada_real','salida_real','minutos_tardanza','minutos_extra','minutos_trabajados','estado_dia','fuente','observacion','id_usuario'],[p.id,p.asignacion,i===4?null:p.site===sites[0].id?-96200:-96201,date,timestamp(start),timestamp(end),entry,exit,late,extra,worked,status,'MANUAL',`${prefix}: síntesis directa, no importación real`,admin.id]);
  }
  const rowHashes={};for(const [table,list]of Object.entries(ids))rowHashes[table]=hash(JSON.stringify((await client.query(`SELECT * FROM public.${table} WHERE id=ANY($1::bigint[]) ORDER BY id`,[list])).rows));
  return {range,ids,rowHashes,adminId:admin.id,viewerId:profiles[0].usuario,ownId:profiles[0].id,sites:sites.map(s=>s.id),prefix};
}
async function cleanup(m){
  for(const table of ['tb_asistencia_jornada','tb_asistencia_carga','tb_compensacion_cuenta_pago','tb_compensacion_asignacion','tb_compensacion_colaborador','tb_compensacion_regla','tb_compensacion_plan_version','tb_compensacion_plan']){
    await client.query(`DELETE FROM public.${table} WHERE id=ANY($1::bigint[])`,[m.ids[table]]);
  }
}
async function validate(m){
  const checks=[];
  const check=(name,value,expected)=>{if(JSON.stringify(value)!==JSON.stringify(expected))throw new Error('Prueba fallida: '+name);checks.push({name,passed:true});};
  const admin=(await client.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[m.adminId])).rows[0];
  const viewer=(await client.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[m.viewerId])).rows[0];
  if(!admin?.auth_user_id||!viewer?.auth_user_id)throw new Error('Sesiones de prueba no disponibles');
  const before=await protectedState();
  await client.query('SAVEPOINT permisos_temporales');
  const call=async(name,args,actor,role='authenticated')=>{
    await client.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[actor?.auth_user_id||'',JSON.stringify(actor?.auth_user_id?{sub:actor.auth_user_id,role}:{role})]);
    if(!['authenticated','anon'].includes(role))throw new Error('Rol de prueba inválido');
    await client.query(`SET LOCAL ROLE ${role}`);
    const names=Object.keys(args),values=Object.values(args);
    const result=(await client.query(`SELECT public.${name}(${names.map((key,i)=>`p_${key}:=$${i+1}`).join(',')}) AS v`,values)).rows[0].v;
    await client.query('RESET ROLE');return result;
  };
  const ficha=(actor,extra={})=>call('f_get_tb_compensacion_colaborador_ficha',{fecha_referencia:m.range.from,busqueda:'[FICTICIO DOM]',...extra},actor);
  const panel=(actor,extra={})=>call('f_get_tb_asistencia_panel',{fecha_desde:m.range.from,fecha_hasta:m.range.to,busqueda:'[FICTICIO DOM]',...extra},actor);
  const denied=async(name,args,actor,role='authenticated',code='P0001')=>{
    await client.query('SAVEPOINT intento_denegado');let rejected=false;
    try{await call(name,args,actor,role);}catch(e){rejected=e.code===code;}
    await client.query('ROLLBACK TO SAVEPOINT intento_denegado');return rejected;
  };
  const access=async(resource,scope,site,consult=true,edit=false)=>client.query(`INSERT INTO tb_compensacion_acceso(id_usuario,recurso,alcance,id_sucursal,puede_consultar,puede_registrar,puede_editar,puede_pagar,id_estado,id_usuario_registra)
    SELECT $1,$2,$3,$4,$5,true,$6,false,e.id,$7 FROM tb_estado e WHERE UPPER(e.nombre)='ACTIVO' ORDER BY e.id LIMIT 1
    ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance=EXCLUDED.alcance,id_sucursal=EXCLUDED.id_sucursal,puede_consultar=EXCLUDED.puede_consultar,puede_registrar=true,puede_editar=EXCLUDED.puede_editar,puede_pagar=false,id_estado=EXCLUDED.id_estado`,[m.viewerId,resource,scope,site,consult,edit,m.adminId]);
  try{
    let f=await ficha(admin),p=await panel(admin);
    check('administrador_ve_cinco_fichas',f.total,5);check('administrador_crea',f.permisos_accion.puede_crear,true);
    check('administrador_edita',f.items.every(i=>i.permisos_accion.puede_editar_ficha),true);
    check('referencias_no_liquidaciones',f.items.every(i=>i.compensacion.es_importe_liquidado===false),true);
    check('cuentas_enmascaradas',f.items.every(i=>i.cuentas_deposito.items.every(a=>a.numero_cuenta.includes('*'))),true);
    check('administrador_ve_diez_jornadas',p.total,10);check('archivos_multiples',p.cabecera.multiples_archivos,true);check('horarios_mixtos',p.cabecera.horarios_mixtos,true);
    for(const code of ['TARDE','A_TIEMPO','SIN_MARCACION','NO_APLICA'])check('estado_entrada_'+code,p.items.some(i=>i.estado_entrada===code),true);
    check('salida_anticipada',p.items.some(i=>i.estado_salida==='ANTICIPADA'),true);
    check('cuenta_completa_no_exportada',JSON.stringify(f).includes('0000000000101'),false);
    for(const name of ['f_get_tb_compensacion_colaborador_ficha','f_get_tb_asistencia_panel']){
      const acl=(await client.query("SELECT has_function_privilege('anon',p.oid,'EXECUTE') AS anon,has_function_privilege('authenticated',p.oid,'EXECUTE') AS authenticated FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname=$1",[name])).rows;
      check('acl_'+name,acl.map(a=>[a.anon,a.authenticated]),[[false,true]]);
    }
    await access('COLABORADORES','GLOBAL',null,true,true);await access('ASISTENCIA','GLOBAL',null);await access('LIQUIDACIONES','PROPIO',null);
    f=await ficha(viewer);p=await panel(viewer);
    check('global_no_administrador_cinco_fichas',f.total,5);check('global_no_administrador_diez_jornadas',p.total,10);
    check('global_finanzas_solo_propias',f.items.filter(i=>i.permisos_accion.puede_ver_compensacion).map(i=>String(i.id)),[String(m.ownId)]);
    const privateAcl=(await client.query("SELECT has_function_privilege('authenticated',p.oid,'EXECUTE') AS permitido FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname='f_private_compensacion_contexto'")).rows;
    check('helpers_privados_cerrados',privateAcl.every(a=>a.permitido===false)&&privateAcl.length>0,true);
    await access('COLABORADORES','SEDE',m.sites[0],true,true);await access('ASISTENCIA','SEDE',m.sites[0]);await access('LIQUIDACIONES','SEDE',m.sites[1]);
    f=await ficha(viewer);p=await panel(viewer);
    check('sede_ve_dos_fichas',f.total,2);check('sede_ve_cuatro_jornadas',p.total,4);
    check('sede_aisla_fichas',f.items.every(i=>String(i.asignacion.id_sucursal)===String(m.sites[0])),true);
    check('sede_sin_archivo_ajeno',String(p.cabecera.archivo.id),'-96200');
    check('finanzas_alcance_independiente',f.items.every(i=>i.compensacion.estado==='DATOS_RESTRINGIDOS'&&i.compensacion.sueldo_mensual_referencia===null&&i.compensacion.reglas_referencia.length===0),true);
    check('filtro_no_amplia_sede_fichas',(await ficha(viewer,{id_sucursal:m.sites[1]})).total,0);
    check('filtro_no_amplia_sede_jornadas',(await panel(viewer,{id_sucursal:m.sites[1]})).total,0);
    check('edicion_ajena_denegada',await denied('f_patch_tb_compensacion_colaborador',{id:-96012,nombre_completo:'NO_DEBE_GUARDARSE'},viewer),true);
    await access('COLABORADORES','SEDE',m.sites[0],true,false);
    check('consulta_no_autoriza_editar',await denied('f_patch_tb_compensacion_colaborador',{id:m.ownId,nombre_completo:'NO_DEBE_GUARDARSE'},viewer),true);
    await access('COLABORADORES','PROPIO',null,true,true);await access('ASISTENCIA','PROPIO',null);await access('LIQUIDACIONES','PROPIO',null);
    f=await ficha(viewer);p=await panel(viewer);
    check('propio_una_ficha',f.total,1);check('propio_identidad',String(f.items[0].id),String(m.ownId));
    check('propio_no_crea',f.permisos_accion.puede_crear,false);check('propio_no_edita',f.items[0].permisos_accion.puede_editar_ficha,false);
    check('propio_dos_jornadas',p.total,2);check('propio_archivo_restringido',p.cabecera.archivo,null);check('propio_no_lista_cargas',p.cabecera.multiples_archivos,null);
    check('propio_motivo_archivo',p.cabecera.estado_archivo,'RESTRINGIDO_POR_ALCANCE');
    check('propio_filtro_ajeno_ficha',(await ficha(viewer,{id:-96011})).total,0);
    check('propio_filtro_ajeno_jornada_denegado',await denied('f_get_tb_asistencia_panel',{fecha_desde:m.range.from,fecha_hasta:m.range.to,id_colaborador:-96011},viewer),true);
    check('propio_compensacion_autorizada',f.items[0].permisos_accion.puede_ver_compensacion,true);
    check('propio_no_modifica_ficha',await denied('f_patch_tb_compensacion_colaborador',{id:m.ownId,nombre_completo:'NO_DEBE_GUARDARSE'},viewer),true);
    await access('COLABORADORES','PROPIO',null,false);await access('ASISTENCIA','PROPIO',null,false);
    check('sin_consulta_ficha',await denied('f_get_tb_compensacion_colaborador_ficha',{},viewer),true);
    check('sin_consulta_panel',await denied('f_get_tb_asistencia_panel',{fecha_desde:m.range.from,fecha_hasta:m.range.to},viewer),true);
    check('sin_sesion',await denied('f_get_tb_compensacion_colaborador_ficha',{},null),true);
    check('anon_sin_execute',await denied('f_get_tb_asistencia_panel',{fecha_desde:m.range.from,fecha_hasta:m.range.to},null,'anon','42501'),true);
  }finally{await client.query('ROLLBACK TO SAVEPOINT permisos_temporales');}
  check('permisos_y_usuarios_restaurados',await protectedState(),before);
  await client.query('SAVEPOINT ensayo_limpieza');
  try{
    await cleanup(m);
    for(const [table,list]of Object.entries(m.ids))check('limpieza_exacta_'+table,Number((await client.query(`SELECT count(*) AS n FROM public.${table} WHERE id=ANY($1::bigint[])`,[list])).rows[0].n),0);
  }finally{await client.query('ROLLBACK TO SAVEPOINT ensayo_limpieza');}
  for(const [table,list]of Object.entries(m.ids))check('fixtures_no_mutados_'+table,hash(JSON.stringify((await client.query(`SELECT * FROM public.${table} WHERE id=ANY($1::bigint[]) ORDER BY id`,[list])).rows)),m.rowHashes[table]);
  return checks;
}
main().catch(e=>{console.error(JSON.stringify({status:'failed',code:e.code,message:e.message}));process.exitCode=1;});
