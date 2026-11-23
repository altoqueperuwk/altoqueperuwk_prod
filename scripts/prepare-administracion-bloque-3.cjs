const fs=require('node:fs'),path=require('node:path');const root=path.resolve(__dirname,'..');
const source=n=>fs.readFileSync(path.join(root,'tmp/administracion-bloque-3',n+'.sql'),'utf8');
const rep=(s,a,b)=>{if(!s.includes(a))throw Error('Ancla ausente: '+a.slice(0,100));return s.replace(a,b)};
let ctx=source('f_private_compensacion_contexto');
ctx=rep(ctx,"AND v_recurso IN('COLABORADORES','CONFIGURACION','ASISTENCIA') THEN",`AND (v_recurso IN('COLABORADORES','CONFIGURACION','ASISTENCIA','EVIDENCIAS','CATALOGO_EVIDENCIAS','LLAMADAS','REFERIDOS','CALIFICACIONES','TARJETAS','AUDITORIA') OR v_recurso LIKE 'BONO:%') THEN`);
ctx=rep(ctx,"v_ruta:=CASE v_recurso WHEN 'COLABORADORES' THEN '/compensaciones/colaboradores' WHEN 'CONFIGURACION' THEN '/compensaciones/configuracion' ELSE '/compensaciones/asistencia' END;",`v_ruta:=CASE v_recurso WHEN 'COLABORADORES' THEN '/compensaciones/colaboradores' WHEN 'CONFIGURACION' THEN '/compensaciones/configuracion'
      WHEN 'ASISTENCIA' THEN '/compensaciones/asistencia' WHEN 'LLAMADAS' THEN '/compensaciones/llamadas' WHEN 'REFERIDOS' THEN '/compensaciones/referidos'
      WHEN 'CALIFICACIONES' THEN '/compensaciones/calificaciones' WHEN 'TARJETAS' THEN '/compensaciones/tarjetas-erroneas' WHEN 'AUDITORIA' THEN '/compensaciones/auditoria-activa'
      WHEN 'EVIDENCIAS' THEN '/compensaciones/evidencias' WHEN 'CATALOGO_EVIDENCIAS' THEN '/compensaciones/evidencias'
      ELSE '/compensaciones/otros-bonos/'||lower(substring(v_recurso FROM 6)) END;
    IF v_recurso='BONO:RECUPERACION_CLIENTE' AND EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO' JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=v_actor.id AND pm.ruta='/compensaciones/otros-bonos/video_viral') THEN v_ruta:='/compensaciones/otros-bonos/video_viral'; END IF;
    IF v_recurso='CATALOGO_EVIDENCIAS' AND v_accion='CONSULTAR' THEN
      SELECT pm.ruta INTO v_ruta FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO' JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=v_actor.id AND (pm.ruta IN('/compensaciones/evidencias','/compensaciones/calificaciones','/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/tarjetas-erroneas') OR pm.ruta LIKE '/compensaciones/otros-bonos/%') ORDER BY pm.id LIMIT 1;
    END IF;`);
let alcance=source('f_private_compensacion_evento_validar_alcance');
alcance=rep(alcance,'  v_periodo_bloqueado date;','  v_periodo_bloqueado date;\n  v_revision_admin jsonb;');
alcance=rep(alcance,"  IF upper(btrim(p_accion)) IN ('REGISTRAR','APROBAR') AND EXISTS (",`  IF coalesce((v_contexto->>'es_super_admin')::boolean,false) THEN
    v_revision_admin:=public.f_private_compensacion_administracion_revision(p_id_evento);
    IF upper(p_accion)<>'CONSULTAR' AND NOT(v_revision_admin->>'permiso_decision')::boolean THEN RAISE EXCEPTION 'La consulta conjunta no permite decidir sin permiso de la opcion'; END IF;
    IF upper(p_accion)<>'CONSULTAR' AND (v_revision_admin->>'protegido')::boolean THEN RAISE EXCEPTION 'Periodo o sueldo consolidado; corresponde un ajuste auditado'; END IF;
    IF upper(p_accion) IN('APROBAR','REVISAR') AND ((v_revision_admin->>'propio')::boolean OR (v_revision_admin->>'automatico')::boolean) THEN RAISE EXCEPTION '%',v_revision_admin->>'motivo'; END IF;
  END IF;
  IF upper(btrim(p_accion)) IN ('REGISTRAR','APROBAR') AND EXISTS (`);
let resolver=source('f_post_tb_compensacion_evento_resolver');
resolver=rep(resolver,'    PERFORM public.f_private_compensacion_atc_trazabilidad_validar(p_id);',`    IF v_tipo.categoria='CALIFICACION' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
      CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(r.id_operacion) d
      WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION' AND d->>'dni'=v_evento.datos->>'cliente_documento') THEN
      RAISE EXCEPTION 'Vincula Efectivizacion pagada o Pago Deuda final con comision cobrada del mismo cliente'; END IF;
    PERFORM public.f_private_compensacion_atc_trazabilidad_validar(p_id);`);
const names=['f_private_compensacion_contexto','f_private_compensacion_evento_validar_alcance','f_private_compensacion_administracion_revision','f_get_compensacion_administracion_revision','f_post_compensacion_administracion_revision','f_post_tb_compensacion_evento_resolver'];
const sql='-- Administracion bloque 3. Requiere SQL95; sin nuevas tablas ni tarifas.\n'+fs.readFileSync(path.join(root,'scripts/administracion-bloque-3-revision.sql.txt'),'utf8')+'\n'+ctx+';\n'+alcance+';\n'+resolver+`;\nNOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN(${names.map(n=>"'"+n+"'").join(',')}) ORDER BY n.nspname,p.proname;
`;
fs.writeFileSync(path.join(root,'backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql'),sql);console.log(names.length+' funciones preparadas');
