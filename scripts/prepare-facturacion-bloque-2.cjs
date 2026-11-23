'use strict';
const fs=require('node:fs'),path=require('node:path');
const base=path.join(__dirname,'../backend/backend_implementacion');
const fn=(file,name)=>{const s=fs.readFileSync(path.join(base,file),'utf8').replace(/\r\n/g,'\n');const start=s.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'('),end=s.indexOf('$$;',s.indexOf('AS $$',start));if(start<0||end<0)throw Error(name);return s.slice(start,end+3);};
const helper=`CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_concepto_operativo(p_codigo text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
 SELECT coalesce(p_codigo IN('ATC_ERROR_DATOS','ATC_ERROR_REGISTRO','ATC_MAL_FLUJO','JEFE_ERROR_SUPERVISION','JEFE_ERROR_CUADRO')
   OR p_codigo ~ '^PAG_[A-Z_]+_(DESCUADRE|ERROR_CUADRO|ERROR_PAGO_CRITICO|RETRASO_VOUCHER|CIERRE_INCOMPLETO)$',false);
$$;`;
let source=fn('67.compensaciones_facturacion_auditoria.sql','f_private_compensacion_facturacion_auditoria_operacion');
// El contexto ya exige AUDITORIA y cargo Facturacion vigente. Leer una fuente
// por DNI no concede acceso al modulo bancario ni devuelve cuentas/balances.
source=source.replace("coalesce((ctx->>'es_admin')::boolean,false) OR EXISTS(","coalesce((ctx->>'es_admin')::boolean,false) OR nullif(ctx->>'id_asignacion','')::bigint IS NOT NULL OR EXISTS(");
let catalog=fn('82.compensaciones_jefatura_equipo.sql','f_get_tb_compensacion_incidencia_catalogo');
catalog=catalog.replace("WHERE UPPER(ep.nombre) = 'ACTIVO';",`WHERE UPPER(ep.nombre) = 'ACTIVO'
    AND (NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=5 AND NOT coalesce(flag_super_admin,false))
      OR public.f_private_compensacion_facturacion_concepto_operativo(pt.codigo));`);
let incident=fn('82.compensaciones_jefatura_equipo.sql','f_post_tb_compensacion_incidencia');
incident=incident.replace("  IF v_tipo.categoria = 'AUDITORIA_PAGO'",`  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=v_id_actor AND id_rol=5 AND NOT coalesce(flag_super_admin,false)) THEN
    PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=date_trunc('month',v_fecha)::date ORDER BY pe.id FOR UPDATE;
    IF NOT public.f_private_compensacion_facturacion_concepto_operativo(v_penalidad.codigo) THEN
      RAISE EXCEPTION 'Este concepto requiere Jefatura o Administracion; Facturacion reporta hallazgos operativos'; END IF;
    IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(p_referencias) ref
      JOIN public.tb_operacion_proceso o ON o.id=nullif(ref->>'id_operacion','')::bigint
      WHERE ref->>'tipo_referencia'='OPERACION'
        AND public.f_private_compensacion_facturacion_auditoria_operacion(o.id,btrim(o.dni_cliente)) IS NOT NULL) THEN
      RAISE EXCEPTION 'El hallazgo de Facturacion requiere una operacion real autorizada'; END IF;
    IF EXISTS(SELECT 1 FROM jsonb_array_elements(p_referencias) cli
      WHERE cli->>'tipo_referencia'='CLIENTE' AND NOT EXISTS(
        SELECT 1 FROM jsonb_array_elements(p_referencias) ref
        JOIN public.tb_operacion_proceso o ON o.id=nullif(ref->>'id_operacion','')::bigint
        WHERE ref->>'tipo_referencia'='OPERACION'
          AND (nullif(cli->>'id_cliente','') IS NULL OR o.id_cliente=(cli->>'id_cliente')::bigint)
          AND (nullif(btrim(cli->>'identificador_externo'),'') IS NULL OR btrim(o.dni_cliente)=btrim(cli->>'identificador_externo')))) THEN
      RAISE EXCEPTION 'El cliente no corresponde a las operaciones del hallazgo'; END IF;
    -- Un expediente por concepto y operacion, incluso si se cambia la clave de captura.
    FOR v_ref IN SELECT value FROM jsonb_array_elements(p_referencias) WHERE value->>'tipo_referencia'='OPERACION'
      ORDER BY (value->>'id_operacion')::bigint LOOP
      IF NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id=(v_ref->>'id_operacion')::bigint
        AND public.f_private_compensacion_facturacion_auditoria_operacion(o.id,btrim(o.dni_cliente)) IS NOT NULL) THEN
        RAISE EXCEPTION 'La referencia operativa no esta autorizada'; END IF;
      PERFORM pg_advisory_xact_lock(hashtextextended('facturacion:incidencia:'||v_penalidad.codigo||':'||(v_ref->>'id_operacion'),0));
      IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
        JOIN public.tb_compensacion_evento e ON e.id=r.id_evento
        LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=e.id_penalidad_tipo
        WHERE r.id_operacion=(v_ref->>'id_operacion')::bigint
          AND coalesce(e.datos#>>'{penalidad_tipo_snapshot,codigo}',e.criterios_validacion_snapshot->>'codigo_penalidad',pt.codigo)=v_penalidad.codigo
          AND e.estado_evento IN('BORRADOR','PENDIENTE','APROBADO','LIQUIDADO')) THEN
        RAISE EXCEPTION 'Ya existe un expediente de este concepto para la operacion'; END IF;
    END LOOP;
  END IF;

  IF v_tipo.categoria = 'AUDITORIA_PAGO'`);
let save=fn('67.compensaciones_facturacion_auditoria.sql','f_post_compensacion_facturacion_auditoria_guardar');
save=save.replace("AND public.f_private_compensacion_facturacion_auditoria_operacion(o.id,p_dni) IS NOT NULL) THEN",`AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id)->>'es_final')::boolean,false)
          AND upper(btrim(o.nombre_estado)) IN('PENDIENTE','PAGADO')
          AND upper(btrim(coalesce(o.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
          AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=o.id)) THEN`);
let list=fn('67.compensaciones_facturacion_auditoria.sql','f_get_compensacion_facturacion_auditoria');
list=list.replace('pag AS (SELECT * FROM base ORDER BY',`pag AS (SELECT base.*,
      public.f_private_compensacion_facturacion_auditoria_operacion(
        (datos->'operacion'->>'id')::bigint,datos->>'cliente_documento') operacion_actual FROM base ORDER BY`);
list=list.replace("  WITH base AS (",`  IF p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100)
    OR (p_estado IS NOT NULL AND p_estado NOT IN('PENDIENTE','APROBADO','RECHAZADO','LIQUIDADO')) THEN
    RAISE EXCEPTION 'Estado o paginacion invalida'; END IF;
  WITH base AS (`);
let resolve=fn('67.compensaciones_facturacion_auditoria.sql','f_post_compensacion_facturacion_auditoria_resolver');
resolve=resolve.replace("    IF ev.criterios_validacion_snapshot->>'politica_tarifa'",`    IF tipo.codigo='OPERACION_EXTRA' AND EXISTS(SELECT 1 FROM public.tb_operacion_proceso previa
      WHERE btrim(previa.dni_cliente)=ev.datos->>'cliente_documento' AND previa.id<>idop
        AND previa.fecha_registro<ev.fecha_registro
        AND public.f_private_compensacion_facturacion_auditoria_codigo(previa.codigo_operacion_deposito_cliente)
          =public.f_private_compensacion_facturacion_auditoria_codigo(ev.datos->>'codigo_externo')
        AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(previa.id)->>'es_final')::boolean,false)
        AND upper(btrim(previa.nombre_estado)) IN('PENDIENTE','PAGADO')
        AND upper(btrim(coalesce(previa.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=previa.id)) THEN
      RAISE EXCEPTION 'El comprobante ya tenia una operacion antes del reporte; requiere regularizacion'; END IF;
    IF ev.criterios_validacion_snapshot->>'politica_tarifa'`);
if(!resolve.includes('requiere regularizacion'))throw Error('No se aplico la verificacion de revision');
const parts=[helper,source,catalog,incident,save,list,resolve],names=parts.map(s=>s.match(/FUNCTION public\.(\w+)/)[1]);
for(const [s,marker] of [[catalog,'concepto_operativo(pt.codigo)'],[incident,'hallazgo de Facturacion'],[save,'coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado'],[list,'operacion_actual']])if(!s.includes(marker))throw Error('Reemplazo no aplicado: '+marker);
fs.writeFileSync(path.join(base,'86.compensaciones_facturacion_auditoria_operativa.sql'),`-- Facturacion bloque 2. Aplicar despues de SQL85. No DDL, tarifas ni pagos.
-- Los reportes permanecen sujetos a revision independiente, sin descuento automatico.
${parts.join('\n\n')}
REVOKE ALL ON FUNCTION public.f_private_compensacion_facturacion_concepto_operativo(text) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN (${names.map(n=>"'"+n+"'").join(',')})
ORDER BY n.nspname,p.proname;
`);console.log('SQL86: '+names.length+' funciones');
