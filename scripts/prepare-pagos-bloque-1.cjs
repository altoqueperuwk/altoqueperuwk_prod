const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'..'),dir=path.join(root,'tmp/pagos-bloque-1');
const source=(name,n)=>fs.readFileSync(path.join(dir,`${name}-${n}.sql`),'utf8');
function replace(s,a,b){if(!s.includes(a))throw Error('Ancla ausente: '+a.slice(0,90));return s.replace(a,b);}
const cargos="'JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS'";
const profile=`CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_perfil(p_col bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE r jsonb; n integer;
BEGIN
 SELECT count(*),jsonb_agg(jsonb_build_object('codigo',ca.codigo,'nombre',ca.nombre,'fecha_inicio',a.fecha_inicio,'fecha_fin',a.fecha_fin))->0 INTO n,r
 FROM public.tb_usuario u JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
 JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
 JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
 JOIN public.tb_estado ect ON ect.id=ca.id_estado AND upper(btrim(ect.nombre))='ACTIVO'
 WHERE u.auth_user_id=auth.uid() AND u.id_rol=2 AND NOT coalesce(u.flag_super_admin,false) AND c.id=p_col
 AND ca.codigo IN(${cargos})
 AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN c.fecha_ingreso AND coalesce(c.fecha_cese,'infinity'::date)
 AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date);
 IF n<>1 THEN RAISE EXCEPTION 'Pagos requiere una asignacion laboral activa, unica y vigente del area'; END IF;
 RETURN r;
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_pagos_perfil(bigint) FROM PUBLIC,anon,authenticated;
`;
const route=`CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_ruta_permitida(p_ruta text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
 SELECT CASE WHEN p_ruta IS NULL THEN false
 WHEN p_ruta='/sistema' OR p_ruta LIKE '/sistema/%' THEN false
 WHEN p_ruta LIKE '/compensaciones/%' THEN split_part(split_part(rtrim(p_ruta,'/'), '?',1),'#',1)
 IN('/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/mis-bonos-descuentos')
 ELSE true END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_pagos_ruta_permitida(text) FROM PUBLIC,anon,authenticated;
`;
let context=source('f_private_compensacion_contexto',2);
if(context.includes('Bloque 1 de Pagos:'))throw Error('Usar definiciones anteriores a SQL88 del respaldo de instalacion; no generar sobre un parche ya instalado.');
context=replace(context,"  IF v_recurso='LIQUIDACIONES' THEN",`  IF v_actor.id_rol=2 THEN
    PERFORM public.f_private_compensacion_pagos_perfil(v_id_colaborador);
    IF v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA') OR
      (v_accion<>'CONSULTAR' AND NOT(v_recurso='ASISTENCIA' AND v_accion='REGISTRAR')) THEN
      RAISE EXCEPTION 'Bloque 1 de Pagos: consulta propia y solicitud de correccion, sin gestion administrativa';
    END IF;
  END IF;
  IF v_recurso='LIQUIDACIONES' THEN`);
context=replace(context,"  IF v_ruta IS NULL THEN",`  IF v_actor.id_rol=2 AND v_recurso='MIS_BONOS' THEN v_ruta:='/compensaciones/resumen'; END IF;
  IF v_ruta IS NULL THEN`);
context=replace(context,"  v_permitido :=",`  IF v_actor.id_rol=2 THEN
    v_capacidades:=jsonb_build_object('puede_consultar',true,'puede_registrar',v_recurso='ASISTENCIA',
      'puede_editar',false,'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  v_permitido :=`);
let nav=source('f_get_tb_navegacion_x_usuario',1);
nav=replace(nav,'WHERE id=p_id_usuario AND id_rol=4','WHERE id=p_id_usuario AND id_rol IN(2,4)');
nav=nav.replaceAll('public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text)',`(CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=2)
        THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
        ELSE public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) END)`);
let catalog=source('f_private_compensacion_mis_bonos_catalogo',1);
catalog=replace(catalog,'IMMUTABLE','STABLE');
catalog=replace(catalog,'WHERE p_id_rol=5;',`WHERE p_id_rol=5
 UNION ALL
 SELECT p.* FROM (VALUES
 ('BONO_PUNTUALIDAD','Bono Puntualidad y Disciplina','BONO',ARRAY['BONO_PUNTUALIDAD']),
 ('BONO_CUADRE_PERFECTO','Cuadre Perfecto','BONO',ARRAY['BONO_CUADRE_PERFECTO']),
 ('BONO_REPORTE_ABANDONO','Bono por Reporte de Abandono Comercial','BONO',ARRAY['BONO_REPORTE_ABANDONO']),
 ('BONO_DETECCION_ERROR_MANUAL','Deteccion de Error en Datos Manuales / Codigos','BONO',ARRAY['BONO_DETECCION_ERROR_MANUAL']),
 ('BONO_INNOVACION','Bono por Propuesta de Innovación','BONO',ARRAY['BONO_INNOVACION']),
 ('BONO_REGISTRO_PRESENCIAL','Atención / Registro Presencial','BONO',ARRAY['BONO_REGISTRO_PRESENCIAL']),
 ('COMISION_REFERIDO','Referido','COMISION',ARRAY['COMISION_REFERIDO']),
 ('COMISION_TIKTOK_LIVE','TIKTOK LIVE','COMISION',ARRAY['COMISION_TIKTOK_LIVE']),
 ('COMISION_REGISTRO_EFECTIVIZACION','Registro Nuevo y Efectivización','COMISION',ARRAY['COMISION_REGISTRO_EFECTIVIZACION']),
 ('PENALIDAD_TARDANZA','Tardanza','DESCUENTO',ARRAY['PENALIDAD_TARDANZA'])
 ) p(codigo,concepto,tipo,fuentes) WHERE p_id_rol=2
 UNION ALL
 SELECT 'PAG_'||x.sufijo,x.nombre,'DESCUENTO',array_agg(DISTINCT x.codigo ORDER BY x.codigo) FROM (
 SELECT pt.codigo,
 CASE WHEN pt.codigo LIKE '%_CIERRE_INCOMPLETO' THEN 'CIERRE_INCOMPLETO'
 WHEN pt.codigo LIKE '%_RETRASO_VOUCHER' THEN 'RETRASO_VOUCHER'
 WHEN pt.codigo LIKE '%_ERROR_PAGO_CRITICO' THEN 'ERROR_PAGO_CRITICO'
 WHEN pt.codigo LIKE '%_DESCUADRE' THEN 'DESCUADRE'
 WHEN pt.codigo LIKE '%_UNIFORME' THEN 'UNIFORME'
 WHEN pt.codigo LIKE '%_INDISCIPLINA' THEN 'INDISCIPLINA'
 WHEN pt.codigo LIKE '%_ERROR_CUADRO' THEN 'ERROR_CUADRO' END sufijo,
 CASE WHEN pt.codigo LIKE '%_CIERRE_INCOMPLETO' THEN 'Cierre Diario Incompleto'
 WHEN pt.codigo LIKE '%_RETRASO_VOUCHER' THEN 'Retraso de Vouchers'
 WHEN pt.codigo LIKE '%_ERROR_PAGO_CRITICO' THEN 'Error de Pago Crítico'
 WHEN pt.codigo LIKE '%_DESCUADRE' THEN 'Descuadre'
 WHEN pt.codigo LIKE '%_UNIFORME' THEN 'Falta de Uniforme Completo'
 WHEN pt.codigo LIKE '%_INDISCIPLINA' THEN 'Indisciplina Recurrente Activa'
 WHEN pt.codigo LIKE '%_ERROR_CUADRO' THEN 'Error en Cuadro de Comisiones' END nombre
 FROM public.tb_compensacion_penalidad_tipo pt JOIN public.tb_compensacion_cargo ca ON ca.id=pt.id_cargo
 WHERE ca.codigo IN(${cargos}) AND pt.codigo LIKE 'PAG_%' AND p_id_rol=2
 ) x WHERE x.sufijo IS NOT NULL GROUP BY x.sufijo,x.nombre;`);
let data=source('f_private_compensacion_mis_bonos_datos',2);
data=replace(data,'rol NOT IN(3,4,5)','rol NOT IN(2,3,4,5)');
data=replace(data," IF p_mes IS NULL",` IF rol=2 THEN PERFORM public.f_private_compensacion_pagos_perfil(col); END IF;
 IF p_mes IS NULL`);
data=replace(data,'NOT (rol=5 AND liquidacion IS NOT NULL)','NOT (rol IN(2,5) AND liquidacion IS NOT NULL)');
data=replace(data,"IF rol<>5 AND to_regprocedure","IF rol NOT IN(2,5) AND to_regprocedure");
data=replace(data,"OR rol=5) AND liquidacion","OR rol IN(2,5)) AND liquidacion");
data=data.replaceAll('CASE WHEN rol=5 OR','CASE WHEN rol IN(2,5) OR').replaceAll('CASE WHEN rol IN(3,5)','CASE WHEN rol IN(2,3,5)');
data=replace(data,"'seguimiento_consolidado',rol=5", "'cargo_actual',CASE WHEN rol=2 THEN public.f_private_compensacion_pagos_perfil(col) END,\n   'seguimiento_consolidado',rol IN(2,5)");
data=replace(data,"CASE WHEN rol=5 THEN 'El motor tiene una observacion en el periodo propio.'", "CASE WHEN rol IN(2,5) THEN 'El motor tiene una observacion en el periodo propio.'");
const defs=[profile,route,context,catalog,data,nav].map(def=>def.trim().endsWith(';')?def:def.trim()+';');
const names=defs.map(s=>s.match(/CREATE OR REPLACE FUNCTION public\.(\w+)/)[1]);
const sql='-- Pagos bloque 1: lectura propia, cargo vigente, navegacion y asistencia. Sin tablas ni tarifas nuevas.\n'+defs.join('\n\n')+`\n\nSELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN (${names.map(n=>"'"+n+"'").join(', ')})
ORDER BY n.nspname, p.proname;\n`;
fs.writeFileSync(path.join(root,'backend/backend_implementacion/88.compensaciones_pagos_accesos_personales.sql'),sql);console.log(JSON.stringify({functions:names}));
