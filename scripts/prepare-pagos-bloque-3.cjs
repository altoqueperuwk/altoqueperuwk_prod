const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'..'),dir=path.join(root,'tmp/pagos-bloque-3');
const get=(name,n)=>fs.readFileSync(path.join(dir,`${name}-${n}.sql`),'utf8');
const replace=(s,a,b)=>{if(!s.includes(a))throw Error('Ancla ausente: '+a.slice(0,90));return s.replace(a,()=>b);};
const parts=[fs.readFileSync(path.join(root,'scripts/pagos-bloque-3-control.sql.txt'),'utf8')];
let s=get('f_private_compensacion_reglas_colaborador_fecha',3);
s=replace(s,'    RETURN NEXT r;',`    IF codigo IN('COMISION_REGISTRO_EFECTIVIZACION','COMISION_AUDITAR_NUEVOS') AND EXISTS(
      SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
      JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE a.id_colaborador=p_id_colaborador AND p_fecha BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
       AND ca.codigo IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS')
       AND (r.id_cargo IS NULL OR r.id_cargo=a.id_cargo)) THEN
      r.configuracion:=coalesce(r.configuracion,'{}')||jsonb_build_object('fuente_operacion','OPERACION_PAGADA_GESTOR','politica_atribucion','PAGOS_GESTOR_7D_V1','dias_maximos_operacion',7);
    END IF;
    RETURN NEXT r;`);parts.push(s);
s=get('f_private_compensacion_facturacion_descuento_incidente',1)
 .replaceAll('f_private_compensacion_facturacion_descuento_incidente','f_private_compensacion_pagos_descuento_incidente')
 .replace("pt.codigo NOT IN ('FAC_UNIFORME','FAC_INDISCIPLINA')", () => "pt.codigo !~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$'")
 .replaceAll("pt.codigo='FAC_UNIFORME'", () => "pt.codigo ~ '_UNIFORME$'")
 .replaceAll("='FAC_UNIFORME'", () => " ~ '^PAG_[A-Z_]+_UNIFORME$'")
 .replace("IN ('FAC_UNIFORME','FAC_INDISCIPLINA')", () => "~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$'")
 .replace("ca.codigo='FACTURACION'", "ca.codigo IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS')")
 .replaceAll('FACTURACION','Pagos').replaceAll('Facturacion','Pagos');
parts.push(s);
s=get('f_post_tb_compensacion_incidencia_resolver',3);
s=replace(s,"    IF v_penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA') THEN",`    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(CIERRE_INCOMPLETO|RETRASO_VOUCHER|DESCUADRE|ERROR_PAGO_CRITICO)$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL OR jsonb_array_length(v_evento.evidencia)=0 THEN
        RAISE EXCEPTION 'El control de Pagos requiere evidencia y revision administrativa independiente'; END IF;
      IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia ref JOIN public.tb_operacion_proceso o ON o.id=ref.id_operacion
        JOIN public.tb_compensacion_colaborador responsable ON responsable.id=v_evento.id_colaborador_responsable
        WHERE ref.id_evento=p_id AND ref.tipo_referencia='OPERACION' AND coalesce(o.id_usuario_gestor,o.id_usuario)=responsable.id_usuario) THEN
        RAISE EXCEPTION 'Vincula la operacion del gestor responsable'; END IF;
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(CIERRE_INCOMPLETO|RETRASO_VOUCHER)$' AND NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento_referencia ref JOIN public.tb_operacion_proceso o ON o.id=ref.id_operacion
      CROSS JOIN LATERAL public.f_private_compensacion_pagos_fuentes(v_evento.id_colaborador_responsable,(o.fecha_pagado AT TIME ZONE 'America/Lima')::date) f
      WHERE ref.id_evento=p_id AND (f->>'id')::bigint=o.id AND f->>'pagada'='true' AND v_evento.fecha_evento>(f->>'limite')::timestamptz
        AND CASE WHEN v_penalidad.codigo ~ '_CIERRE_INCOMPLETO$' THEN f->>'cierre_estado' IN('POR_REVISAR','FUERA_DE_PLAZO')
          ELSE f->>'entrega_tardia'='true' OR (f->>'entrega_id' IS NULL AND now()>(f->>'limite')::timestamptz) END) THEN
      RAISE EXCEPTION 'No se acredita incumplimiento del plazo de 48 horas'; END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$' THEN
      v_importe_descuento:=public.f_private_compensacion_pagos_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'politica_descuento','PAGOS_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_ERROR_CUADRO$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL THEN
        RAISE EXCEPTION 'Cuadro de Pagos requiere revision administrativa motivada'; END IF;
      v_importe_descuento:=0;
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',0,'revision_admin_confirmada',true,'id_usuario_revision_admin',v_id_actor,'calculo_mensual','PAGOS_ERROR_CUADRO');
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_ERROR_PAGO_CRITICO$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL
        OR coalesce(v_evento.datos->>'monto_perdido','') !~ '^[0-9]+(\\.[0-9]{1,2})?$'
        OR (v_evento.datos->>'monto_perdido')::numeric<=0 THEN
        RAISE EXCEPTION 'Error critico requiere perdida monetaria sustentada y revision administrativa'; END IF;
      IF coalesce((v_evento.datos->>'cuotas')::integer,1)<>1 THEN
        RAISE EXCEPTION 'El fraccionamiento requiere plan de ajustes mensual autorizado, no un descuento total automatico'; END IF;
      v_importe_descuento:=greatest(v_penalidad.monto_referencia,(v_evento.datos->>'monto_perdido')::numeric);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'monto_perdido',(v_evento.datos->>'monto_perdido')::numeric,'base_calculo','MONTO_PERDIDO','revision_admin_confirmada',true);
    END IF;
    IF v_penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA') THEN`);parts.push(s);
// Mismo contrato de cuotas porcentuales y deduccion de ajustes explicitos, con PT de Pagos.
s=get('f_private_compensacion_jefatura_cuadro',3).replaceAll('f_private_compensacion_jefatura_cuadro','f_private_compensacion_pagos_cuadro');
s=replace(s,"p.codigo)='JEFE_ERROR_CUADRO'", "p.codigo) ~ '^PAG_[A-Z_]+_ERROR_CUADRO$'");
s=s.replaceAll("'JEFE_ERROR_CUADRO'",'pt.codigo').replaceAll("'JEFE_ERROR_CUADRO:'", "pt.codigo||':'")
 .replaceAll('JEFE_ERROR_CUADRO requiere','Error de cuadro de Pagos requiere').replaceAll('Tramos de JEFE_ERROR_CUADRO','Tramos de cuadro de Pagos').replaceAll('Falta concepto de descuento de JEFE_ERROR_CUADRO','Falta concepto de descuento de cuadro de Pagos').replaceAll('JEFE_CUADRO:','PAGOS_CUADRO:');parts.push(s);
s=get('f_post_tb_compensacion_incidencia_descargo',3);
s=replace(s,"  v_contexto := public.f_private_compensacion_contexto('INCIDENCIAS', 'REGISTRAR');",`  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=2 AND NOT coalesce(flag_super_admin,false)) THEN
    v_contexto:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
    PERFORM public.f_private_compensacion_pagos_perfil((v_contexto->>'id_colaborador')::bigint);
  ELSE v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR'); END IF;`);parts.push(s);
s=get('f_get_compensacion_clientes_nuevos',8);
s=s.replace('es_jefe boolean;','es_jefe boolean; es_pagos boolean;');
s=replace(s,"  IF p_mes IS NULL",`  SELECT id_rol=2 INTO es_pagos FROM public.tb_usuario WHERE id=usuario;
  IF p_mes IS NULL`);
s=replace(s,"WHERE pagada.id IS NOT NULL AND col.id_usuario=c.id_usuario", "WHERE pagada.id IS NOT NULL AND col.id_usuario=CASE WHEN es_pagos THEN usuario ELSE c.id_usuario END");
s=replace(s,"public.f_private_compensacion_reglas_fecha(a.id_plan,(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date)","public.f_private_compensacion_reglas_colaborador_fecha(a.id_plan,(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date,col.id)");
s=replace(s,"AND co.codigo='COMISION_REGISTRO_EFECTIVIZACION'","AND (co.codigo='COMISION_REGISTRO_EFECTIVIZACION' OR (es_pagos AND co.codigo='COMISION_AUDITAR_NUEVOS'))");
s=replace(s,"AND r.configuracion->>'fuente_operacion'='CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'",`AND ((NOT es_pagos AND r.configuracion->>'fuente_operacion'='CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS') OR
         (es_pagos AND r.configuracion->>'fuente_operacion'='OPERACION_PAGADA_GESTOR' AND coalesce(pagada.id_usuario_gestor,pagada.id_usuario)=usuario))`);
s=replace(s,'WHERE (c.id_usuario=usuario OR (es_jefe',`WHERE (c.id_usuario=usuario OR (es_pagos AND coalesce(pagada.id_usuario_gestor,pagada.id_usuario,pendiente.id_usuario_gestor,pendiente.id_usuario)=usuario) OR (es_jefe`);
parts.push(s);
s=get('f_post_tb_compensacion_evento_resolver',5);
s=replace(s,"  IF v_decision = 'APROBADO' THEN",`  IF v_tipo.codigo='CUADRE_PERFECTO' AND v_decision='APROBADO' THEN
    IF v_evento.datos->>'flujo' IS DISTINCT FROM 'PAGOS_CUADRE_V1'
      OR v_evento.datos#>>'{revision_bancaria,id_usuario}' IS DISTINCT FROM v_id_actor::text
      OR v_evento.datos#>>'{revision_bancaria,huella}' IS DISTINCT FROM public.f_private_compensacion_pagos_cuadre_fuente(v_evento.id_colaborador_beneficiario,v_evento.periodo_imputacion)->>'huella'
      OR coalesce(p_cantidad,1)<>1 OR coalesce(p_base_calculo,0)<>0 THEN
      RAISE EXCEPTION 'Cuadre Perfecto requiere conciliacion bancaria especializada vigente y una sola unidad'; END IF;
  END IF;
  IF v_decision = 'APROBADO' THEN`);parts.push(s);
s=get('f_private_compensacion_liquidacion_simular',2);
s=replace(s,"WHERE te.categoria NOT IN ('PENALIDAD', 'AUDITORIA_PAGO')",`WHERE te.categoria NOT IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND (NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador cp JOIN public.tb_usuario up ON up.id=cp.id_usuario WHERE cp.id=p_id_colaborador AND up.id_rol=2)
      OR public.f_private_compensacion_pagos_evento_vigente(ev.id))`);
s=replace(s,"WHEN penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA')", "WHEN penalidad.codigo ~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$' THEN public.f_private_compensacion_pagos_descuento_incidente(ev.id)\n      WHEN penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA')");
s=replace(s,"AND penalidad.codigo <> 'JEFE_ERROR_CUADRO'", "AND penalidad.codigo <> 'JEFE_ERROR_CUADRO' AND penalidad.codigo !~ '^PAG_[A-Z_]+_ERROR_CUADRO$'");
s=replace(s,'  UNION ALL SELECT linea FROM detalle_eventos',`  UNION ALL SELECT linea FROM detalle_eventos
  UNION ALL SELECT j FROM public.f_private_compensacion_pagos_detalles(p_id_periodo,p_id_colaborador) j`);
s=replace(s,'  ), bloqueos AS (',`  ), bloqueos AS (
  SELECT jsonb_build_object('codigo','PAGOS_FUENTE_EN_REVISION','mensaje','Una fuente aprobada de Pagos requiere nueva revision','id_evento',e.id) bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2
  WHERE c.id=p_id_colaborador AND e.estado_evento='APROBADO' AND e.id_penalidad_tipo IS NULL AND NOT public.f_private_compensacion_pagos_evento_vigente(e.id)
  UNION ALL`);
s=replace(s,'    SELECT linea FROM detalles_base\n    UNION ALL',`    SELECT linea FROM detalles_base
    UNION ALL SELECT x FROM public.f_private_compensacion_pagos_cuadro(p_id_periodo,p_id_colaborador,
      coalesce((SELECT sum((linea->>'importe')::numeric) FROM detalles_base WHERE linea->>'categoria'='COMISION' AND linea->>'naturaleza'='INGRESO'),0)) x
    UNION ALL`);
s=replace(s,'public.f_private_compensacion_reglas_fecha(t.id_plan, t.fecha_inicio) r','public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, t.fecha_inicio, p_id_colaborador) r');
s=replace(s,"AND co.naturaleza = 'INGRESO'",`AND co.naturaleza = 'INGRESO'
    AND (co.codigo NOT IN('COMISION_REGISTRO_EFECTIVIZACION','COMISION_AUDITAR_NUEVOS') OR t.cargo_codigo NOT IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS') OR EXISTS(
      SELECT 1 FROM public.tb_cliente cn WHERE cn.id=fo.id_cliente
      AND fo.fecha_atribucion BETWEEN cn.fecha_registro AND cn.fecha_registro+interval '168 hours'
      AND fo.id_operacion=(SELECT first_op.id FROM public.tb_operacion_proceso first_op
        CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(first_op.id) st
        WHERE first_op.id_cliente=cn.id AND st->>'pagada'='true'
          AND (st->>'fecha_pago')::timestamptz BETWEEN cn.fecha_registro AND cn.fecha_registro+interval '168 hours'
        ORDER BY (st->>'fecha_pago')::timestamptz,first_op.id LIMIT 1)))`);parts.push(s);
const extra=fs.readFileSync(path.join(root,'scripts/pagos-bloque-3-economia.sql.txt'),'utf8');parts.splice(1,0,extra);
s=get('f_private_compensacion_mis_bonos_datos',2);
s=s.replace('WHERE rol=5 AND liquidacion IS NULL', 'WHERE rol IN(2,5) AND liquidacion IS NULL');
s=replace(s,"OR (te.codigo='PROPUESTA_INNOVACION' AND NOT public.f_private_compensacion_innovacion_comprobada(ev.id)))", "OR (te.codigo='PROPUESTA_INNOVACION' AND NOT public.f_private_compensacion_innovacion_comprobada(ev.id)) OR (rol=2 AND NOT public.f_private_compensacion_pagos_evento_vigente(ev.id)))");
s=s.replaceAll('AND rol IN(3,4)','AND rol IN(2,3,4)');parts.push(s);
s=get('f_private_compensacion_mis_bonos_catalogo',1);
// Solo la rama Pagos: conserva el codigo origen del concepto de Jefe Superior.
const branch=s.indexOf("WHERE p_id_rol=2");
if(branch<0)throw Error('Catalogo sin rama Pagos');
const head=s.slice(0,branch),last=head.lastIndexOf("ARRAY['COMISION_REGISTRO_EFECTIVIZACION']");
if(last<0)throw Error('Catalogo Pagos sin concepto registro');
s=s.slice(0,last)+s.slice(last).replace("ARRAY['COMISION_REGISTRO_EFECTIVIZACION']","ARRAY['COMISION_REGISTRO_EFECTIVIZACION','COMISION_AUDITAR_NUEVOS']");parts.push(s);
const names=[...parts.join('\n').matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(x=>x[1]);
const text=`-- Pagos bloque 3. Aplicar despues de SQL89. Politica confirmada: 48h, recurrencia laboral, gestor.
${parts.map(p=>p.trim().endsWith(';')?p:p.trim()+';').join('\n\n')}
REVOKE ALL ON FUNCTION public.f_private_compensacion_pagos_descuento_incidente(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_pagos_cuadro(bigint,bigint,numeric) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN (${names.map(n=>"'"+n+"'").join(',')}) ORDER BY n.nspname,p.proname;
`;
fs.writeFileSync(path.join(root,'backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql'),text);console.log(names.length+' funciones');
