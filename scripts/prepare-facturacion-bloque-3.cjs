'use strict';
const fs=require('node:fs'),path=require('node:path');
const base=path.join(__dirname,'../backend/backend_implementacion');
const fn=(file,name)=>{const s=fs.readFileSync(path.join(base,file),'utf8').replace(/\r\n/g,'\n');const start=s.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'('),end=s.indexOf('$$;',s.indexOf('AS $$',start));if(start<0||end<0)throw Error(name);return s.slice(start,end+3);};
let discipline=fn('69.compensaciones_facturacion_descuentos.sql','f_private_compensacion_facturacion_descuento_incidente');
discipline=discipline.replace('j.fecha>=mes AND j.fecha<dia','j.fecha>=mes AND j.fecha<=dia AND j.entrada_real<ev.fecha_evento');
let innovation=fn('85.compensaciones_jefatura_bonos_propios.sql','f_post_compensacion_atc_innovacion_registrar')
 .replace('id_rol IN(3,4)','id_rol IN(3,4,5)').replace('colaborador ATC o Jefatura autenticado','colaborador ATC, Jefatura o Facturacion autenticado');
innovation=innovation.replace('  SELECT t.id INTO STRICT tipo',`  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=5) AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='FACTURACION'
    JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
    WHERE a.id_colaborador=colaborador AND p_fecha BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
      AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN
    RAISE EXCEPTION 'Requiere cargo FACTURACION vigente en la fecha de la propuesta y al registrar'; END IF;
  SELECT t.id INTO STRICT tipo`);
const validity=`CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_vigente(p_id bigint)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
BEGIN
 RETURN EXISTS(SELECT 1 FROM public.tb_compensacion_evento e
   JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA')
   JOIN public.tb_compensacion_evento_referencia r ON r.id_evento=e.id AND r.tipo_referencia='OPERACION'
   JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
   JOIN public.tb_cliente c ON c.id=o.id_cliente AND btrim(c.numero_documento)=e.datos->>'cliente_documento'
   CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) st
   WHERE e.id=p_id AND e.estado_evento='APROBADO' AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
     AND (e.datos->'operacion'->>'id')::bigint=o.id AND btrim(o.dni_cliente)=e.datos->>'cliente_documento'
     AND (SELECT count(*) FROM public.tb_compensacion_evento_referencia x WHERE x.id_evento=e.id AND x.tipo_referencia='OPERACION')=1
     AND coalesce((st->>'es_final')::boolean,false) AND upper(btrim(o.nombre_estado)) IN('PENDIENTE','PAGADO')
     AND upper(btrim(coalesce(o.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
     AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=o.id)
     AND e.importe_aprobado IS NOT NULL AND e.importe_aprobado>=0
     AND e.criterios_validacion_snapshot->>'politica_tarifa'='REGISTRO_V1'
     AND e.importe_aprobado=round(least((e.criterios_validacion_snapshot#>>'{regla_registro,monto}')::numeric,
       coalesce((e.criterios_validacion_snapshot#>>'{regla_registro,tope_importe}')::numeric,(e.criterios_validacion_snapshot#>>'{regla_registro,monto}')::numeric)),2)
     AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento_revision rev WHERE rev.id_evento=e.id
       AND rev.etapa='ADMIN_FACTURACION' AND rev.decision='APROBADO' AND rev.id_usuario_revisor<>e.id_usuario_registra
       AND (rev.datos_decision->>'importe_aprobado')::numeric=e.importe_aprobado
       AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador co
         WHERE co.id IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable) AND co.id_usuario=rev.id_usuario_revisor))
     AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia rr JOIN public.tb_compensacion_evento ee ON ee.id=rr.id_evento
       WHERE rr.id_operacion=o.id AND ee.id<>e.id AND ee.id_tipo_evento=e.id_tipo_evento AND ee.estado_evento IN('APROBADO','LIQUIDADO'))
     AND (t.codigo<>'OPERACION_EXTRA' OR (o.fecha_registro>=e.fecha_registro
       AND public.f_private_compensacion_facturacion_auditoria_codigo(o.codigo_operacion_deposito_cliente)
         =public.f_private_compensacion_facturacion_auditoria_codigo(e.datos->>'codigo_externo')
       AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso previa WHERE previa.id<>o.id
         AND btrim(previa.dni_cliente)=e.datos->>'cliente_documento' AND previa.fecha_registro<e.fecha_registro
         AND public.f_private_compensacion_facturacion_auditoria_codigo(previa.codigo_operacion_deposito_cliente)
           =public.f_private_compensacion_facturacion_auditoria_codigo(e.datos->>'codigo_externo')
         AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(previa.id)->>'es_final')::boolean,false)
         AND upper(btrim(previa.nombre_estado)) IN('PENDIENTE','PAGADO')
         AND upper(btrim(coalesce(previa.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
         AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=previa.id))))) ;
EXCEPTION WHEN invalid_text_representation OR numeric_value_out_of_range THEN RETURN false;
END;
$$;`;
let details=fn('67.compensaciones_facturacion_auditoria.sql','f_private_compensacion_facturacion_auditoria_detalles');
details=details.replace("'id_asignacion',(e.criterios_validacion_snapshot->>'id_asignacion_registro')::bigint", "'id_asignacion',NULL")
 .replace("'id_plan_version',(e.criterios_validacion_snapshot#>>'{regla_registro,id_plan_version}')::bigint", "'id_plan_version',NULL")
 .replace("'fecha_evento',e.fecha_evento,'evidencia',e.evidencia", "'fecha_evento',e.fecha_evento,'id_asignacion_registro',e.criterios_validacion_snapshot->'id_asignacion_registro','evidencia',e.evidencia");
details=details.replace("AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA');","AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA')\n    AND public.f_private_compensacion_facturacion_auditoria_vigente(e.id);");
let engine=fn('30.compensaciones_preliquidacion_funciones.sql','f_private_compensacion_liquidacion_simular');
engine=engine.replace('), bloqueos AS (',`), bloqueos AS (
  SELECT jsonb_build_object('codigo','FACTURACION_AUDITORIA_EN_REVISION','mensaje','Una fuente de auditoria aprobada requiere nueva revision antes de consolidar','id_evento',e.id) AS bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  WHERE e.id_colaborador_beneficiario=p_id_colaborador AND e.estado_evento='APROBADO' AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
    AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','FACTURACION_INNOVACION_EN_IMPLEMENTACION','mensaje','La propuesta requiere implementacion comprobada antes de consolidar','id_evento',e.id)
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo='PROPUESTA_INNOVACION'
  JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario
  JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=5
  WHERE c.id=p_id_colaborador AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_innovacion_comprobada(e.id)
  UNION ALL`);
let data=fn('76.compensaciones_dashboard_filtros.sql','f_private_compensacion_mis_bonos_datos');
data=data.replace("IF p_vista='SEGUIMIENTO' AND periodo IS NOT NULL THEN","IF p_vista='SEGUIMIENTO' AND periodo IS NOT NULL AND NOT (rol=5 AND liquidacion IS NOT NULL) THEN")
 .replace("IF to_regprocedure('public.f_private_compensacion_seguimiento_consultar(bigint,bigint)') IS NOT NULL THEN","IF rol<>5 AND to_regprocedure('public.f_private_compensacion_seguimiento_consultar(bigint,bigint)') IS NOT NULL THEN")
 .replace("ELSIF p_vista='LIQUIDADO' AND liquidacion IS NOT NULL THEN","ELSIF (p_vista='LIQUIDADO' OR rol=5) AND liquidacion IS NOT NULL THEN")
 .replace("WHERE j->>'categoria'<>'SUELDO'",`WHERE j->>'categoria'<>'SUELDO'
     AND NOT(rol=5 AND liquidacion IS NULL AND ev.estado_evento='APROBADO' AND (
       (ev.datos->>'flujo'='FACTURACION_AUDITORIA_V1' AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(ev.id))
       OR (EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo tipo WHERE tipo.id=ev.id_tipo_evento AND tipo.codigo='PROPUESTA_INNOVACION')
         AND NOT public.f_private_compensacion_innovacion_comprobada(ev.id))))`);
// NOT(NULL) must not remove automatic lines without an event.
data=data.replace("AND NOT(rol=5 AND liquidacion IS NULL AND ev.estado_evento='APROBADO'", "AND NOT(rol=5 AND liquidacion IS NULL AND coalesce(ev.estado_evento='APROBADO',false)");
const pending=`pendientes_facturacion AS (
   SELECT ca.codigo,co.codigo concepto_origen,ev.fecha_evento::text fecha_filtro,'FACTURACION_REVISION:'||ev.id clave,ev.fecha_evento::text fecha,
     ca.concepto descripcion,CASE WHEN te.codigo='PROPUESTA_INNOVACION' THEN 'EN_IMPLEMENTACION' ELSE 'EN_REVISION' END estado,
     0::numeric cantidad,NULL::numeric importe,true pendiente,'EVENTO'::text origen,NULL::text documento,NULL::text cliente,NULL::text operacion
   FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
   JOIN public.tb_compensacion_concepto co ON co.id=te.id_concepto
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON co.codigo=ANY(ca.fuentes)
   WHERE rol=5 AND liquidacion IS NULL AND p_vista='SEGUIMIENTO' AND ev.estado_evento='APROBADO'
     AND ev.id_colaborador_beneficiario=col AND ev.periodo_imputacion=mes
     AND ((ev.datos->>'flujo'='FACTURACION_AUDITORIA_V1' AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(ev.id))
       OR (te.codigo='PROPUESTA_INNOVACION' AND NOT public.f_private_compensacion_innovacion_comprobada(ev.id)))
 ), `;
data=data.replace('pendientes_auditoria AS (',pending+'pendientes_auditoria AS (')
 .replace('UNION ALL SELECT * FROM pendientes_auditoria','UNION ALL SELECT * FROM pendientes_facturacion UNION ALL SELECT * FROM pendientes_auditoria')
 .replace("'liquidacion_disponible',liquidacion IS NOT NULL,",`'liquidacion_disponible',liquidacion IS NOT NULL,
   'estado_liquidacion',(SELECT estado_liquidacion FROM public.tb_compensacion_liquidacion WHERE id=liquidacion),
   'seguimiento_consolidado',rol=5 AND liquidacion IS NOT NULL AND p_vista='SEGUIMIENTO',`);
data=data.replaceAll("ev.datos->>'flujo'='FACTURACION_AUDITORIA_V1'", "coalesce(ev.datos->>'flujo','')='FACTURACION_AUDITORIA_V1'");
let filter=fn('76.compensaciones_dashboard_filtros.sql','f_private_compensacion_dashboard_filtrar')
 .replace("'OPERACION_PENDIENTE')","'OPERACION_PENDIENTE','EN_IMPLEMENTACION','EN_REVISION')");
let summary=fn('76.compensaciones_dashboard_filtros.sql','f_get_compensacion_mis_bonos_descuentos');
summary=summary.replace("WHEN p_vista='SEGUIMIENTO' THEN",`WHEN p_vista='SEGUIMIENTO' AND coalesce((datos->>'seguimiento_consolidado')::boolean,false) THEN
 'Periodo consolidado: se conservan los importes aprobados. Cambios posteriores requieren revision y ajuste autorizado; no se recalcula el pago.'
 WHEN p_vista='SEGUIMIENTO' THEN`);
const reopen=`CREATE OR REPLACE FUNCTION public.f_post_compensacion_facturacion_auditoria_reabrir(p_id bigint,p_version timestamptz,p_motivo text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; mes date; paso integer;
BEGIN
 ctx:=public.f_private_compensacion_facturacion_auditoria_contexto('REVISAR');
 IF NOT coalesce((ctx->>'es_admin')::boolean,false) OR nullif(btrim(p_motivo),'') IS NULL THEN
   RAISE EXCEPTION 'Solo Administracion reabre con motivo obligatorio'; END IF;
 SELECT periodo_imputacion INTO mes FROM public.tb_compensacion_evento WHERE id=p_id;
 PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=mes ORDER BY id FOR UPDATE;
 SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
 IF ev.id IS NULL OR ev.datos->>'flujo' IS DISTINCT FROM 'FACTURACION_AUDITORIA_V1' OR ev.estado_evento<>'APROBADO' THEN
   RAISE EXCEPTION 'Solo se reabre una auditoria aprobada no liquidada'; END IF;
 IF p_version IS NULL OR p_version IS DISTINCT FROM ev.fecha_actualizacion THEN RAISE EXCEPTION 'El reporte cambio; actualiza el listado'; END IF;
 IF ev.id_usuario_registra=(ctx->>'id_usuario')::bigint OR (ctx->>'id_colaborador')::bigint IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable) THEN
   RAISE EXCEPTION 'La revision debe ser independiente del reportante y beneficiario'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=mes AND estado_periodo IN('APROBADO','CERRADO')) OR EXISTS(
   SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo p ON p.id=l.id_periodo
   WHERE p.periodo=mes AND l.id_colaborador=ev.id_colaborador_beneficiario AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')) THEN
   RAISE EXCEPTION 'El periodo esta consolidado; corresponde ajuste autorizado'; END IF;
 SELECT coalesce(max(numero_paso),0)+1 INTO paso FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
 INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
 VALUES(p_id,paso,'ADMIN_FACTURACION','OBSERVADO',btrim(p_motivo),(ctx->>'id_usuario')::bigint,
   jsonb_build_object('accion','REAPERTURA','importe_aprobado_anterior',ev.importe_aprobado,'estado_anterior',ev.estado_evento));
 UPDATE public.tb_compensacion_evento SET estado_evento='PENDIENTE',importe_aprobado=NULL,id_regla_aplicada=NULL,
   base_calculo=NULL,cantidad=NULL,tarifa_aplicada=NULL,fecha_actualizacion=clock_timestamp() WHERE id=p_id;
 RETURN (SELECT to_jsonb(e) FROM public.tb_compensacion_evento e WHERE id=p_id);
END;
$$;`;
let auditList=fn('86.compensaciones_facturacion_auditoria_operativa.sql','f_get_compensacion_facturacion_auditoria');
auditList=auditList.replace('SELECT e.*,t.codigo tipo,c.nombre_completo beneficiario,',`SELECT e.*,t.codigo tipo,c.nombre_completo beneficiario,
      (e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(e.id)) requiere_revision,`)
 .replace("FROM base WHERE estado_evento='PENDIENTE'", "FROM base WHERE estado_evento='PENDIENTE' OR requiere_revision")
 .replace("FROM base WHERE estado_evento IN('APROBADO','LIQUIDADO')", "FROM base WHERE estado_evento IN('APROBADO','LIQUIDADO') AND NOT requiere_revision");
const parts=[discipline,innovation,validity,details,engine,data,filter,summary,reopen,auditList];
for(const [s,marker] of [[discipline,'j.entrada_real<ev.fecha_evento'],[innovation,'id_rol IN(3,4,5)'],[details,'auditoria_vigente(e.id)'],[engine,'FACTURACION_AUDITORIA_EN_REVISION'],[data,'pendientes_facturacion'],[filter,"'EN_IMPLEMENTACION'"],[summary,'seguimiento_consolidado']])if(!s.includes(marker))throw Error(marker);
const names=parts.map(s=>s.match(/FUNCTION public\.(\w+)/)[1]);
fs.writeFileSync(path.join(base,'87.compensaciones_facturacion_bonos_consolidacion.sql'),`-- Bloque 3 Facturacion. Aplicar despues de SQL86. No DDL ni cambios de tarifas/pagos.
-- Criterio confirmado 02/11/2026: primer hecho pierde bono; posteriores descuentan.
${parts.join('\n\n')}
REVOKE ALL ON FUNCTION public.f_private_compensacion_facturacion_auditoria_vigente(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_facturacion_auditoria_reabrir(bigint,timestamptz,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_facturacion_auditoria_reabrir(bigint,timestamptz,text) TO authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN (${names.map(n=>"'"+n+"'").join(',')})
ORDER BY n.nspname,p.proname;
`);console.log('SQL87: '+names.length+' funciones');
