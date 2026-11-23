const fs=require('node:fs');const base='backend/backend_implementacion/';
const source=fs.readFileSync(base+'63.compensaciones_jefatura.sql','utf8');
let panel=source.match(/CREATE OR REPLACE FUNCTION public\.f_get_compensacion_jefatura\([\s\S]*?\n\$\$;/)[0]
.replaceAll('f_get_compensacion_jefatura','f_get_compensacion_facturacion')
.replace('id_rol=3','id_rol=5').replaceAll('Jefe de Tienda','Facturacion').replaceAll("ca.codigo='JEFE_TIENDA'","ca.codigo='FACTURACION'")
.replace('a.id_colaborador=col AND a.id_sucursal=sede AND','a.id_colaborador=col AND')
.replace(' SELECT ce.id_plan_version_origen',' sede:=asignacion.id_sucursal;\n SELECT ce.id_plan_version_origen');
const metrics=`   'auditorias_pendientes',(SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
     WHERE e.id_colaborador_beneficiario=col AND e.periodo_imputacion=mes AND e.estado_evento='PENDIENTE' AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA')),
   'registros_propios',(SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
     WHERE e.id_colaborador_beneficiario=col AND e.periodo_imputacion=mes AND e.estado_evento<>'ANULADO' AND t.codigo IN('PROPUESTA_INNOVACION','REFERIDO')),
   'incidencias_propias',(SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
     WHERE e.id_colaborador_responsable=col AND e.periodo_imputacion=mes AND e.estado_evento='PENDIENTE' AND t.categoria='PENALIDAD'));
END;
$$;`;
panel=panel.slice(0,panel.indexOf("   'equipo',"))+metrics;
panel=panel.replace('f_private_compensacion_jefatura_ruta_permitida','f_private_compensacion_facturacion_ruta_permitida');
const routes=['resumen','colaboradores','asistencia','referidos','incidencias','evidencias','auditoria-activa','mis-bonos-descuentos','otros-bonos/bono_puntualidad','otros-bonos/propuesta_innovacion'];
fs.writeFileSync(base+'66.compensaciones_facturacion.sql',`-- Facturacion: PDF pagina 4, consulta propia y responsabilidades. Sin tablas nuevas ni publicacion de matriz.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_ruta_permitida(p_ruta text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
 SELECT coalesce(p_ruta NOT LIKE '/compensaciones/%' OR p_ruta=ANY(ARRAY[${routes.map(r=>"'/compensaciones/"+r+"'").join(',')} ]::text[]),false);
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_facturacion_ruta_permitida(text) FROM PUBLIC,anon,authenticated;
${panel}
REVOKE ALL ON FUNCTION public.f_get_compensacion_facturacion(date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_facturacion(date) TO authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_private_compensacion_facturacion_ruta_permitida','f_get_compensacion_facturacion') ORDER BY n.nspname,p.proname;
`);
