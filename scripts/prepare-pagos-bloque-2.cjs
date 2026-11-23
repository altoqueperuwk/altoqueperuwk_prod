const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'..'),dir=path.join(root,'tmp/pagos-bloque-2');
const get=(name,n)=>fs.readFileSync(path.join(dir,`${name}-${n}.sql`),'utf8');
const change=(s,a,b)=>{if(!s.includes(a))throw Error('Ancla ausente: '+a.slice(0,75));return s.replace(a,b);};
const parts=[];
let s=get('f_private_compensacion_contexto',2);
s=change(s,"v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA') OR\n      (v_accion<>'CONSULTAR' AND NOT(v_recurso='ASISTENCIA' AND v_accion='REGISTRAR'))",`v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA','CATALOGO_EVIDENCIAS','REFERIDOS','CALIFICACIONES','AUDITORIA',
      'BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:REPORTE_ABANDONO') OR
      v_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR')`);
s=s.replace('Bloque 1 de Pagos: consulta propia y solicitud de correccion, sin gestion administrativa','Pagos: captura y consulta propias, sin gestion administrativa');
// El catalogo se resuelve desde una entrada realmente asignada; nunca habilita una bandeja global.
s=change(s,"IF v_actor.id_rol=4 AND v_recurso='CATALOGO_EVIDENCIAS'", "IF v_actor.id_rol IN(2,4) AND v_recurso='CATALOGO_EVIDENCIAS'");
s=s.replace("AND (pm.ruta IN('/compensaciones/llamadas'", "AND (pm.ruta IN('/compensaciones/auditoria-activa','/compensaciones/llamadas'");
s=change(s,'public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text)',`CASE WHEN v_actor.id_rol=2 THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
        ELSE public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) END`);
s=change(s,"v_capacidades:=jsonb_build_object('puede_consultar',true,'puede_registrar',v_recurso='ASISTENCIA',\n      'puede_editar',false",`v_capacidades:=jsonb_build_object('puede_consultar',true,
      'puede_registrar',v_recurso IN('ASISTENCIA','REFERIDOS','AUDITORIA','BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:REPORTE_ABANDONO'),
      'puede_editar',v_recurso IN('REFERIDOS','BONO:PROPUESTA_INNOVACION')`);
parts.push(s);
s=get('f_private_compensacion_pagos_ruta_permitida',1);
s=change(s,"'/compensaciones/mis-bonos-descuentos')",`'/compensaciones/mis-bonos-descuentos','/compensaciones/atenciones','/compensaciones/referidos',
 '/compensaciones/calificaciones','/compensaciones/auditoria-activa','/compensaciones/otros-bonos/tiktok_live',
 '/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/reporte_abandono')`);parts.push(s);
s=get('f_private_compensacion_atencion_contexto',0);
s=change(s,'u.id_rol NOT IN(3,4)','u.id_rol NOT IN(2,3,4)');
s=change(s,"  RETURN jsonb_build_object",`  IF NOT admin AND u.id_rol=2 THEN
    PERFORM public.f_private_compensacion_pagos_perfil((SELECT id FROM public.tb_compensacion_colaborador WHERE id_usuario=u.id));
  END IF;
  RETURN jsonb_build_object`);
s=s.replace('u.id_rol IN(3,4)','u.id_rol IN(2,3,4)');parts.push(s);
s=get('f_private_compensacion_cliente_nuevo_usuario',0).replace('(u.id_rol=4 OR','(u.id_rol IN(2,4) OR');parts.push(s);
s=get('f_post_compensacion_atc_innovacion_registrar',5).replace('id_rol IN(3,4,5)','id_rol IN(2,3,4,5)');
s=change(s,'  SELECT t.id INTO STRICT tipo',`  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=2) AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
    JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
    WHERE a.id_colaborador=colaborador AND ca.codigo IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS')
    AND p_fecha BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN
    RAISE EXCEPTION 'Requiere cargo de Pagos vigente en la fecha de la propuesta'; END IF;
  SELECT t.id INTO STRICT tipo`);parts.push(s);
s=get('f_private_compensacion_evento_contexto',2);
s=change(s,'  -- La bandeja conjunta',`  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=2 AND NOT coalesce(u.flag_super_admin,false)) THEN
    IF v_tipo.codigo NOT IN('PROPUESTA_INNOVACION','REFERIDO','REGISTRO_PRESENCIAL','CALIFICACION_PRESENCIAL','TIKTOK_LIVE','REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') THEN
      RAISE EXCEPTION 'El concepto no corresponde al perfil de Pagos'; END IF;
    IF v_tipo.codigo IN('REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') AND p_accion<>'CONSULTAR' THEN
      RAISE EXCEPTION 'Las detecciones requieren la captura operativa especializada'; END IF;
  END IF;
  -- La bandeja conjunta`);
s=change(s,"WHEN 'AUDITORIA_PAGO' THEN CASE WHEN v_tipo.codigo IN('AUDITORIA_ACTIVA','DETECCION_ERROR_PAGO','OPERACION_EXTRA')", "WHEN 'AUDITORIA_PAGO' THEN CASE WHEN v_tipo.codigo IN('AUDITORIA_ACTIVA','DETECCION_ERROR_PAGO','OPERACION_EXTRA','DETECCION_ERROR_MANUAL')");parts.push(s);
s=get('f_get_compensacion_calificacion_operaciones',1).replace('id_rol IN(1,4)','id_rol IN(1,2,4)');parts.push(s);
s=get('f_private_compensacion_tiktok_clientes',1);
s=change(s,"WHERE op.id_cliente=c.id AND (s.estado->>'pagada')::boolean",`WHERE op.id_cliente=c.id AND (s.estado->>'pagada')::boolean
     AND (NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=c.id_usuario AND id_rol=2)
       OR coalesce(op.id_usuario_gestor,op.id_usuario)=c.id_usuario)`);parts.push(s);
s=get('f_private_compensacion_calificacion_propia',0)
 .replace("ca.codigo IN('ATENCION_CLIENTE','JEFE_TIENDA')", "ca.codigo IN('ATENCION_CLIENTE','JEFE_TIENDA','JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS')")
 .replace('u.id_rol<>4','u.id_rol NOT IN(2,4)');
s=change(s,"  WHERE u.auth_user_id=auth.uid()", "  WHERE (u.id_rol<>2 OR public.f_private_compensacion_pagos_perfil(c.id) IS NOT NULL) AND u.auth_user_id=auth.uid()");parts.push(s);
s=get('f_post_compensacion_calificacion_publica',5);
s=change(s,"WHERE codigo='CALIFICACION_PRESENCIAL';",`WHERE codigo=CASE WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario
    WHERE c.id=l.id_colaborador AND u.id_rol=2) THEN 'REGISTRO_PRESENCIAL' ELSE 'CALIFICACION_PRESENCIAL' END;`);parts.push(s);
s=get('f_get_compensacion_calificaciones',8).replace("AND te.codigo='CALIFICACION_PRESENCIAL'", "AND te.codigo IN('CALIFICACION_PRESENCIAL','REGISTRO_PRESENCIAL')");parts.push(s);
s=get('f_post_tb_compensacion_evento_resolver',5);
s=change(s,"  IF v_decision = 'APROBADO' THEN",`  IF v_evento.datos->>'flujo'='PAGOS_DETECCION_V1' THEN
    IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL THEN
      RAISE EXCEPTION 'La deteccion requiere revision independiente de Administracion y motivo'; END IF;
    IF coalesce(p_cantidad,1)<>1 OR coalesce(p_base_calculo,0)<>0 THEN
      RAISE EXCEPTION 'Un hecho acredita como maximo una unidad'; END IF;
    IF v_decision='APROBADO' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
      JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
      WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION'
        AND btrim(o.dni_cliente)=v_evento.datos#>>'{operacion,dni}'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id)) THEN
      RAISE EXCEPTION 'La fuente operativa fue retirada o cambio de cliente'; END IF;
  END IF;
  IF v_tipo.codigo='REGISTRO_PRESENCIAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
    JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=v_evento.id_colaborador_beneficiario AND u.id_rol=2)
    AND v_decision='APROBADO' THEN
    IF NOT public.f_private_compensacion_calificacion_valida(v_evento.datos,v_evento.descripcion,v_evento.id_colaborador_beneficiario,
       v_evento.criterios_validacion_snapshot->'validez_calificacion') OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento_referencia r
      CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(r.id_operacion) d
      WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION' AND d->>'dni'=v_evento.datos->>'cliente_documento') THEN
      RAISE EXCEPTION 'La atencion requiere calificacion valida y operacion final pagada del cliente'; END IF;
  END IF;
  IF v_decision = 'APROBADO' THEN`);parts.push(s);
// El catalogo de Pagos no expone conceptos de otros perfiles ni su configuracion.
s=get('f_get_tb_compensacion_evento_tipo',4);
s=change(s,'  WHERE (p_id IS NULL OR t.id = p_id)',`  WHERE (NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=2)
    OR t.codigo IN('PROPUESTA_INNOVACION','REFERIDO','REGISTRO_PRESENCIAL','CALIFICACION_PRESENCIAL','TIKTOK_LIVE','REPORTE_ABANDONO','DETECCION_ERROR_MANUAL'))
    AND (p_id IS NULL OR t.id = p_id)`);parts.push(s);
const dedicated=fs.readFileSync(path.join(root,'scripts/pagos-bloque-2-detecciones.sql.txt'),'utf8');
parts.push(dedicated);
const names=[...parts.join('\n').matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(x=>x[1]);
fs.writeFileSync(path.join(root,'backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql'),`-- Pagos bloque 2. Aplicar despues de SQL88. Sin DDL, permisos asignados ni tarifas nuevas.
${parts.map(part => part.trim().endsWith(';') ? part : part.trim()+';').join('\n\n')}
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN (${names.map(n=>"'"+n+"'").join(',')})
ORDER BY n.nspname,p.proname;
`);console.log(names.length+' funciones preparadas');
