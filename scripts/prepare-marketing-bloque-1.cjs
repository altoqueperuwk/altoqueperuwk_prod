const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'..'),dir=path.join(root,'tmp/marketing-bloque-1');
const get=(name,n)=>fs.readFileSync(path.join(dir,`${name}-${n}.sql`),'utf8');
const replace=(s,a,b)=>{if(!s.includes(a))throw Error('Ancla ausente: '+a.slice(0,80));return s.replace(a,()=>b);};
const profile=get('f_private_compensacion_pagos_perfil',1)
 .replaceAll('f_private_compensacion_pagos_perfil','f_private_compensacion_marketing_perfil')
 .replace('u.id_rol=2','u.id_rol=6')
 .replace("ca.codigo IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS')","ca.codigo='DISENO_MARKETING'")
 .replace('Pagos requiere','Marketing requiere');
const route=`CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_ruta_permitida(p_ruta text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
 SELECT CASE WHEN p_ruta IS NULL THEN false
 WHEN split_part(split_part(rtrim(p_ruta,'/'),'?',1),'#',1) IN('/sistema','/reportes','/dashboard')
   OR p_ruta LIKE '/sistema/%' OR p_ruta LIKE '/reportes/%' THEN false
 WHEN p_ruta='/compensaciones' OR p_ruta LIKE '/compensaciones/%' THEN split_part(split_part(rtrim(p_ruta,'/'),'?',1),'#',1)
   IN('/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/mis-bonos-descuentos')
 ELSE true END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_ruta_permitida(text) FROM PUBLIC,anon,authenticated;`;
let context=get('f_private_compensacion_contexto',2);
if(context.includes('Marketing bloque 1:'))throw Error('No generar sobre SQL91 ya instalado');
context=replace(context,"  IF v_actor.id_rol=2 THEN",`  IF v_actor.id_rol=6 THEN
    PERFORM public.f_private_compensacion_marketing_perfil(v_id_colaborador);
    IF v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA') OR
      (v_accion<>'CONSULTAR' AND NOT(v_recurso='ASISTENCIA' AND v_accion='REGISTRAR')) THEN
      RAISE EXCEPTION 'Marketing bloque 1: consulta propia y solicitud de correccion, sin gestion administrativa';
    END IF;
  END IF;
  IF v_actor.id_rol=2 THEN`);
context=replace(context,"IF v_actor.id_rol=2 AND v_recurso='MIS_BONOS'", "IF v_actor.id_rol IN(2,6) AND v_recurso='MIS_BONOS'");
context=replace(context,"  v_permitido :=",`  IF v_actor.id_rol=6 THEN
    v_capacidades:=jsonb_build_object('puede_consultar',true,'puede_registrar',v_recurso='ASISTENCIA',
      'puede_editar',false,'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  v_permitido :=`);
let nav=get('f_get_tb_navegacion_x_usuario',1);
nav=replace(nav,'id_rol IN(2,4)','id_rol IN(2,4,6)');
nav=nav.replaceAll('(CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=2)',
 `(CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=6)
        THEN public.f_private_compensacion_marketing_ruta_permitida(pm.ruta::text)
        WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=2)`);
let catalog=get('f_private_compensacion_mis_bonos_catalogo',1);
catalog=replace(catalog,') x WHERE x.sufijo IS NOT NULL GROUP BY x.sufijo,x.nombre;',`) x WHERE x.sufijo IS NOT NULL GROUP BY x.sufijo,x.nombre
 UNION ALL
 SELECT m.* FROM (VALUES
 ('BONO_PUNTUALIDAD','Bono Puntualidad y Disciplina','BONO',ARRAY['BONO_PUNTUALIDAD']),
 ('BONO_VIDEO_VIRAL','Bono por Video Viral','BONO',ARRAY['BONO_VIDEO_VIRAL']),
 ('BONO_INNOVACION','Bono por Propuesta de Innovación','BONO',ARRAY['BONO_INNOVACION']),
 ('BONO_RECUPERACION','Recuperación','BONO',ARRAY['BONO_RECUPERACION']),
 ('COMISION_ALERTA_TEMPRANA','Bono Co-Fiscalización / Alerta Temprana','COMISION',ARRAY['COMISION_ALERTA_TEMPRANA']),
 ('COMISION_REFERIDO','Referido','COMISION',ARRAY['COMISION_REFERIDO']),
 ('COMISION_TIKTOK_LIVE','TikTok Live','COMISION',ARRAY['COMISION_TIKTOK_LIVE']),
 ('MKT_UNIFORME','Falta de Uniforme Completo','DESCUENTO',ARRAY['MKT_UNIFORME']),
 ('MKT_INDISCIPLINA','Indisciplina Recurrente Activa','DESCUENTO',ARRAY['MKT_INDISCIPLINA'])
 ) m(codigo,concepto,tipo,fuentes) WHERE p_id_rol=6;`);
let data=get('f_private_compensacion_mis_bonos_datos',2);
data=replace(data,'rol NOT IN(2,3,4,5)','rol NOT IN(2,3,4,5,6)');
data=replace(data," IF p_mes IS NULL",` IF rol=6 THEN PERFORM public.f_private_compensacion_marketing_perfil(col); END IF;
 IF p_mes IS NULL`);
data=data.replaceAll('rol IN(2,5)','rol IN(2,5,6)').replaceAll('rol NOT IN(2,5)','rol NOT IN(2,5,6)').replaceAll('rol IN(2,3,5)','rol IN(2,3,5,6)');
data=replace(data,"'cargo_actual',CASE WHEN rol=2 THEN public.f_private_compensacion_pagos_perfil(col) END", "'cargo_actual',CASE WHEN rol=2 THEN public.f_private_compensacion_pagos_perfil(col) WHEN rol=6 THEN public.f_private_compensacion_marketing_perfil(col) END");
data=replace(data,"Consulta exclusiva del perfil personal ATC, Jefe o Facturacion", "Consulta exclusiva de un perfil personal de Compensaciones");
data=replace(data,"CASE WHEN rol IN(2,5,6) THEN 'El motor tiene una observacion en el periodo propio.'", "CASE WHEN rol=6 AND b->>'codigo'='ASISTENCIA_INCOMPLETA' THEN 'Faltan jornadas de asistencia consolidadas para este periodo.' WHEN rol IN(2,5,6) THEN 'El motor tiene una observacion en el periodo propio.'");
const defs=[profile,route,context,catalog,data,nav].map(d=>d.trim().endsWith(';')?d:d.trim()+';');
const names=defs.map(d=>d.match(/CREATE OR REPLACE FUNCTION public\.(\w+)/)[1]);
const sql=`-- Marketing bloque 1. Requiere SQL90. Alcance personal; sin tablas, tarifas o permisos nuevos.
${defs.join('\n\n')}
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_perfil(bigint) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN (${names.map(n=>"'"+n+"'").join(',')}) ORDER BY n.nspname,p.proname;
`;
fs.writeFileSync(path.join(root,'backend/backend_implementacion/91.compensaciones_marketing_accesos_personales.sql'),sql);
console.log(JSON.stringify({functions:names}));
