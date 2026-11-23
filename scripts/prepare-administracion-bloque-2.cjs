const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'..'),dir=path.join(root,'tmp/administracion-bloque-2');
const source=n=>fs.readFileSync(path.join(dir,n+'.sql'),'utf8');
const change=(s,a,b)=>{if(!s.includes(a))throw Error('Ancla SQL no encontrada: '+a.slice(0,100));return s.replace(a,b)};
let nav=source('f_get_tb_navegacion_x_usuario');
nav=change(nav,'CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=6)',"CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=1) THEN true WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=6)");
let ctx=source('f_private_compensacion_contexto');
ctx=change(ctx,'  IF v_es_super_admin THEN\n',`  -- Bloque 2: el rol administrativo no sustituye la asignacion del modulo.
  IF v_es_super_admin AND NOT coalesce(v_actor.flag_super_admin,false) AND v_recurso IN('COLABORADORES','CONFIGURACION','ASISTENCIA') THEN
    v_ruta:=CASE v_recurso WHEN 'COLABORADORES' THEN '/compensaciones/colaboradores' WHEN 'CONFIGURACION' THEN '/compensaciones/configuracion' ELSE '/compensaciones/asistencia' END;
    IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=v_actor.id AND pm.ruta=v_ruta) THEN RAISE EXCEPTION 'No tiene acceso administrativo a la opcion %',v_ruta; END IF;
  END IF;
  IF v_es_super_admin THEN
`);
let assignment=source('f_post_tb_compensacion_asignacion_cambio');
assignment=change(assignment,"pe.estado_periodo = 'CERRADO'","pe.estado_periodo IN('APROBADO','CERRADO')");
assignment=change(assignment,"pe.estado_periodo = 'CERRADO'","pe.estado_periodo IN('APROBADO','CERRADO')");
const anchor='  IF v_alcance = \'SEDE\' AND (';
assignment=change(assignment,anchor,`  IF EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo pe ON pe.id=l.id_periodo
    WHERE l.id_colaborador=p_id_colaborador AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA') AND pe.fecha_fin>=p_fecha_inicio) THEN
    RAISE EXCEPTION 'La asignacion afecta un sueldo aprobado; usa una vigencia posterior';
  END IF;
  IF v_actual.id IS NOT NULL AND v_actual.fecha_inicio=p_fecha_inicio AND EXISTS(
    SELECT 1 FROM public.tb_asistencia_jornada WHERE id_asignacion=v_actual.id) THEN
    RAISE EXCEPTION 'La asignacion ya tiene asistencia; registra un cambio con vigencia posterior';
  END IF;
  ${anchor.trimStart()}`);
for(const [table,param,label] of [['tb_compensacion_cargo','p_id_cargo','cargo'],['tb_sucursal','p_id_sucursal','sucursal'],['tb_compensacion_jornada','p_id_jornada','jornada'],['tb_compensacion_plan','p_id_plan','plan']]){
 assignment=change(assignment,`SELECT 1 FROM public.${table} WHERE id = ${param}`,`SELECT 1 FROM public.${table} WHERE id = ${param} AND id_estado IN(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO')`);
}
let resolver=source('f_post_tb_asistencia_solicitud_resolver');
resolver=change(resolver,'  IF v_solicitud.id_usuario_solicita = v_id_actor THEN',`  IF v_solicitud.id_usuario_solicita = v_id_actor OR v_solicitud.id_colaborador = nullif(v_contexto->>'id_colaborador','')::bigint THEN`);
resolver=change(resolver,"pe.estado_periodo = 'CERRADO'","pe.estado_periodo IN('APROBADO','CERRADO')");
let solicitudes=source('f_get_tb_asistencia_solicitud');
solicitudes=change(solicitudes,'so.id_usuario_solicita = (v_contexto ->> \'id_usuario\')::bigint AS es_solicitud_propia',"(so.id_usuario_solicita = (v_contexto ->> 'id_usuario')::bigint OR so.id_colaborador = v_id_colaborador_actor) AS es_solicitud_propia");
solicitudes=change(solicitudes,"AND so.id_usuario_solicita <> (v_contexto ->> 'id_usuario')::bigint AS puede_resolver","AND so.id_usuario_solicita <> (v_contexto ->> 'id_usuario')::bigint AND so.id_colaborador IS DISTINCT FROM v_id_colaborador_actor AS puede_resolver");
let ficha=source('f_patch_tb_compensacion_colaborador');
ficha=change(ficha,'  WHERE id = p_id;','  WHERE id = p_id FOR UPDATE;');
ficha=change(ficha,'  PERFORM public.f_private_compensacion_usuario_vincular_auth(',`  IF EXISTS(WITH cambios AS(
    SELECT least(p_fecha_ingreso,v_actual.fecha_ingreso) desde,greatest(p_fecha_ingreso,v_actual.fecha_ingreso)-1 hasta
     WHERE p_fecha_ingreso IS NOT NULL AND p_fecha_ingreso<>v_actual.fecha_ingreso
    UNION ALL SELECT least(p_fecha_cese,coalesce(v_actual.fecha_cese,'infinity'::date))+1,
      greatest(p_fecha_cese,coalesce(v_actual.fecha_cese,'infinity'::date))
     WHERE p_fecha_cese IS NOT NULL AND p_fecha_cese IS DISTINCT FROM v_actual.fecha_cese
   ) SELECT 1 FROM cambios d JOIN public.tb_compensacion_periodo pe ON daterange(pe.fecha_inicio,pe.fecha_fin,'[]') && daterange(d.desde,greatest(d.desde,d.hasta),'[]')
    WHERE pe.estado_periodo IN('APROBADO','CERRADO') OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l
      WHERE l.id_periodo=pe.id AND l.id_colaborador=p_id AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'))) THEN
    RAISE EXCEPTION 'La fecha laboral afecta un periodo o sueldo aprobado';
  END IF;
  IF p_id_usuario IS NOT NULL AND p_id_usuario IS DISTINCT FROM v_actual.id_usuario AND (
    EXISTS(SELECT 1 FROM public.tb_asistencia_jornada WHERE id_colaborador=p_id) OR
    EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion WHERE id_colaborador=p_id) OR
    EXISTS(SELECT 1 FROM public.tb_compensacion_evento WHERE p_id IN(id_colaborador_beneficiario,id_colaborador_responsable))) THEN
    RAISE EXCEPTION 'La ficha tiene historial operativo; no se puede reasignar su usuario';
  END IF;
  PERFORM public.f_private_compensacion_usuario_vincular_auth(`);
const names=['f_get_tb_navegacion_x_usuario','f_private_compensacion_contexto','f_post_tb_compensacion_asignacion_cambio','f_get_compensacion_personal_catalogos','f_get_compensacion_equipo_administracion','f_put_compensacion_equipo_liderazgo','f_post_tb_asistencia_solicitud_resolver','f_get_tb_asistencia_solicitud','f_patch_tb_compensacion_colaborador'];
const sql='-- Administracion bloque 2. Requiere SQL94. Sin nuevas tablas ni tarifas.\n'+nav+';\n'+ctx+';\n'+assignment+';\n'+resolver+';\n'+solicitudes+';\n'+ficha+';\n'+fs.readFileSync(path.join(root,'scripts/administracion-bloque-2-personal.sql.txt'),'utf8')+`\n
REVOKE ALL ON FUNCTION public.f_get_compensacion_personal_catalogos() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.f_get_compensacion_equipo_administracion(date,bigint,bigint,integer,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_personal_catalogos() TO authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_equipo_administracion(date,bigint,bigint,integer,integer) TO authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN (${names.map(n=>"'"+n+"'").join(',')}) ORDER BY n.nspname,p.proname;
`;
fs.writeFileSync(path.join(root,'backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql'),sql);console.log(names.length+' funciones preparadas');
