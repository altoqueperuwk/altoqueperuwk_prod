// Local generation only. Never connects to PostgreSQL.
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const dir = path.join(root, 'tmp/administracion-bloque-5');
const read = n => fs.readFileSync(path.join(dir, `${n}.sql`), 'utf8').replace(/\r\n/g, '\n').trim();
const rep = (s, a, b) => {
  if (s.split(a).length !== 2) throw Error(`Expected exactly one anchor: ${a.slice(0,100)}`);
  return s.replace(a, () => b);
};
const parts = [];
let s = read('f_private_compensacion_contexto');
s = rep(s, '  IF v_es_super_admin THEN\n', `  -- SQL98: exact menu permission also for administrative salaries/closing.
  IF v_es_super_admin AND NOT coalesce(v_actor.flag_super_admin,false)
     AND v_recurso IN('LIQUIDACIONES','CIERRES') THEN
    v_ruta:=CASE v_recurso WHEN 'LIQUIDACIONES' THEN '/compensaciones/liquidaciones' ELSE '/compensaciones/cierres' END;
    IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu
      JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=v_actor.id AND pm.ruta=v_ruta) THEN
      RAISE EXCEPTION 'No tiene acceso administrativo a la opcion %',v_ruta;
    END IF;
  END IF;
  IF v_es_super_admin THEN
`); parts.push(s);
s = read('f_private_compensacion_liquidacion_validar_alcance');
s = rep(s, '  RETURN v_contexto;', `  IF upper(btrim(p_accion)) IN('APROBAR','REVISAR','PAGAR') AND EXISTS(
    SELECT 1 FROM public.tb_compensacion_colaborador c
    WHERE c.id=p_id_colaborador AND c.id_usuario=(v_contexto->>'id_usuario')::bigint) THEN
    RAISE EXCEPTION 'No puede revisar, aprobar ni pagar su propia ficha';
  END IF;
  RETURN v_contexto;`); parts.push(s);
for (const [name, param] of [
  ['f_private_compensacion_liquidacion_decidir','p_comentario'],
  ['f_patch_tb_compensacion_liquidacion_reabrir_revision','p_motivo'],
  ['f_post_tb_compensacion_cierre_reabrir','p_motivo'],
  ['f_post_tb_compensacion_ajuste_decidir','p_comentario'],
  ['f_post_tb_compensacion_ajuste_anular','p_motivo']
]) {
  s=read(name);
  s=rep(s,'BEGIN\n',`BEGIN
  IF length(btrim(coalesce(${param},'')))<10 THEN RAISE EXCEPTION 'La justificacion requiere al menos diez caracteres'; END IF;
`); parts.push(s);
}
// Reuse the exact precision and signature comparison from the existing decision engine.
const decision = read('f_private_compensacion_liquidacion_decidir');
let check = decision.slice(decision.indexOf('    v_simulacion := public.f_private_compensacion_liquidacion_simular('), decision.indexOf('\n  v_estado_liquidacion := CASE'));
check = check.slice(0,check.lastIndexOf('\n  END IF;'));
check = check.replace(/RAISE EXCEPTION\s*'La liquidacion no puede aprobarse porque existen bloqueos actuales: %',\s*v_simulacion -> 'bloqueos';/, 'RETURN false;');
check = check.replace(/RAISE EXCEPTION\s*'El calculo quedo desactualizado; debe recalcularse antes de aprobar';/,'RETURN false;');
parts.push(`CREATE OR REPLACE FUNCTION public.f_private_compensacion_sueldo_fuente_vigente(p_id_liquidacion bigint)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE; v_simulacion jsonb; v_firma_persistida jsonb; v_firma_simulada jsonb;
BEGIN
 SELECT * INTO v_liquidacion FROM public.tb_compensacion_liquidacion WHERE id=p_id_liquidacion;
 IF v_liquidacion.id IS NULL THEN RETURN false; END IF;
 -- Approved financial snapshots are frozen. Payment never depends on live recalculation.
 IF v_liquidacion.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA') THEN RETURN true; END IF;
${check}
 RETURN true;
EXCEPTION WHEN raise_exception OR data_exception THEN RETURN false;
END; $$;`);
parts.push(`CREATE OR REPLACE FUNCTION public.f_private_compensacion_sueldo_version(p_id bigint)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT md5(jsonb_build_object('liquidacion',to_jsonb(l),'periodo',to_jsonb(p),
   'snapshot',public.f_private_compensacion_liquidacion_snapshot(l.id))::text)
 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo p ON p.id=l.id_periodo WHERE l.id=p_id;
$$;`);
parts.push(`CREATE OR REPLACE FUNCTION public.f_get_compensacion_sueldo_revision(p_id_liquidacion bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE l public.tb_compensacion_liquidacion%ROWTYPE; p public.tb_compensacion_periodo%ROWTYPE; ctx jsonb;
 independiente boolean; vigente boolean; revisable boolean; reabrible boolean; pagable boolean; motivo text;
BEGIN
 SELECT * INTO l FROM public.tb_compensacion_liquidacion WHERE id=p_id_liquidacion;
 IF l.id IS NULL THEN RAISE EXCEPTION 'La liquidacion no existe'; END IF;
 SELECT * INTO p FROM public.tb_compensacion_periodo WHERE id=l.id_periodo;
 ctx:=public.f_private_compensacion_liquidacion_validar_alcance(l.id_colaborador,'CONSULTAR',p.fecha_fin);
 independiente:=l.id_usuario_calcula IS DISTINCT FROM (ctx->>'id_usuario')::bigint AND NOT EXISTS(
  SELECT 1 FROM public.tb_compensacion_colaborador c WHERE c.id=l.id_colaborador AND c.id_usuario=(ctx->>'id_usuario')::bigint);
 -- Never consult live operational sources for an approved/frozen financial snapshot.
 vigente:=CASE WHEN l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA') THEN true
   ELSE public.f_private_compensacion_sueldo_fuente_vigente(l.id) END;
 revisable:=independiente AND l.estado_liquidacion='CALCULADA' AND p.estado_periodo IN('ABIERTO','EN_CALCULO','EN_REVISION','OBSERVADO','REABIERTO')
  AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_aprobacion a WHERE a.id_liquidacion=l.id);
 reabrible:=independiente AND l.estado_liquidacion='APROBADA' AND p.estado_periodo IN('EN_REVISION','OBSERVADO','REABIERTO')
  AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pago pa WHERE pa.id_liquidacion=l.id);
 pagable:=NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c WHERE c.id=l.id_colaborador AND c.id_usuario=(ctx->>'id_usuario')::bigint)
  AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL') AND (public.f_private_compensacion_pago_resumen(l.id)->>'saldo_total')::numeric>0
  AND (p.estado_periodo<>'CERRADO' OR EXISTS(SELECT 1 FROM public.tb_compensacion_cierre ci WHERE ci.id_periodo=p.id AND ci.estado_cierre='VIGENTE' AND ci.snapshot_resumen->>'politica_pago'='PERMITIR_CUENTAS_POR_PAGAR'));
 motivo:=CASE WHEN l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA') THEN 'Importes aprobados conservados; correcciones mediante ajuste'
  WHEN NOT independiente THEN 'Se requiere un revisor independiente del calculador y del beneficiario'
  WHEN l.estado_liquidacion='CALCULADA' AND NOT vigente THEN 'La fuente cambio o tiene bloqueos; recalcule antes de aprobar' ELSE coalesce(l.observacion,'') END;
 RETURN jsonb_build_object('id',l.id,'version',public.f_private_compensacion_sueldo_version(l.id),'estado',l.estado_liquidacion,
  'motivo',motivo,'fuente_vigente',vigente,'puede_aprobar',revisable AND vigente,'puede_observar',revisable,
  'puede_rechazar',revisable,'puede_reabrir',reabrible,'puede_pagar',pagable);
END; $$;`);
parts.push(`CREATE OR REPLACE FUNCTION public.f_post_compensacion_sueldo_revision(p_id_liquidacion bigint,p_version text,p_accion text,p_comentario text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE l public.tb_compensacion_liquidacion%ROWTYPE; dto jsonb; accion text:=upper(btrim(coalesce(p_accion,''))); resultado jsonb;
BEGIN
 IF accion NOT IN('APROBAR','OBSERVAR','RECHAZAR','REABRIR') OR length(btrim(coalesce(p_comentario,'')))<10 THEN RAISE EXCEPTION 'Accion invalida o motivo menor a diez caracteres'; END IF;
 SELECT * INTO l FROM public.tb_compensacion_liquidacion WHERE id=p_id_liquidacion;
 IF l.id IS NULL THEN RAISE EXCEPTION 'La liquidacion no existe'; END IF;
 PERFORM id FROM public.tb_compensacion_periodo WHERE id=l.id_periodo FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_liquidacion WHERE id=l.id FOR UPDATE;
 dto:=public.f_get_compensacion_sueldo_revision(l.id);
 IF p_version IS NULL OR p_version IS DISTINCT FROM dto->>'version' THEN RAISE EXCEPTION 'La ficha cambio; actualice la revision'; END IF;
 IF NOT coalesce((dto->>('puede_'||lower(accion)))::boolean,false) THEN RAISE EXCEPTION 'La ficha no permite esta accion: %',dto->>'motivo'; END IF;
 CASE accion
 WHEN 'APROBAR' THEN resultado:=public.f_patch_tb_compensacion_liquidacion_aprobar(l.id,p_comentario);
 WHEN 'OBSERVAR' THEN resultado:=public.f_patch_tb_compensacion_liquidacion_observar(l.id,p_comentario);
 WHEN 'RECHAZAR' THEN resultado:=public.f_patch_tb_compensacion_liquidacion_rechazar(l.id,p_comentario);
 WHEN 'REABRIR' THEN resultado:=public.f_patch_tb_compensacion_liquidacion_reabrir_revision(l.id,p_comentario);
 END CASE;
 RETURN resultado||jsonb_build_object('revision',public.f_get_compensacion_sueldo_revision(l.id));
END; $$;`);
// Locks match the existing close order. The parent period serializes existing writers.
parts.push(`CREATE OR REPLACE FUNCTION public.f_private_compensacion_cierre_bloquear(p_id_periodo bigint)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE p public.tb_compensacion_periodo%ROWTYPE;
BEGIN
 SELECT * INTO p FROM public.tb_compensacion_periodo WHERE id=p_id_periodo FOR UPDATE;
 IF p.id IS NULL THEN RAISE EXCEPTION 'El periodo no existe'; END IF;
 PERFORM id FROM public.tb_compensacion_cierre WHERE id_periodo=p.id ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_liquidacion WHERE id_periodo=p.id ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_evento WHERE periodo_imputacion=p.periodo ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_ajuste WHERE id_periodo_destino=p.id ORDER BY id FOR UPDATE;
 PERFORM s.id FROM public.tb_asistencia_solicitud s JOIN public.tb_asistencia_jornada j ON j.id=s.id_jornada
  WHERE j.fecha BETWEEN p.fecha_inicio AND p.fecha_fin ORDER BY s.id FOR UPDATE OF s;
END; $$;`);
parts.push(`CREATE OR REPLACE FUNCTION public.f_private_compensacion_cierre_version(p_id_periodo bigint,p_exigir_pago_total boolean)
RETURNS text LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT md5(jsonb_build_object('periodo',to_jsonb(p),'politica',coalesce(p_exigir_pago_total,true),
  'prevalidacion',public.f_private_compensacion_cierre_prevalidar(p.id,p_exigir_pago_total,'CONSULTAR'),
  'liquidaciones',(SELECT coalesce(jsonb_agg(jsonb_build_object('fila',to_jsonb(l),'snapshot',public.f_private_compensacion_liquidacion_snapshot(l.id)) ORDER BY l.id),'[]') FROM public.tb_compensacion_liquidacion l WHERE l.id_periodo=p.id),
  'eventos',(SELECT coalesce(jsonb_agg(to_jsonb(e) ORDER BY e.id),'[]') FROM public.tb_compensacion_evento e WHERE e.periodo_imputacion=p.periodo),
  'ajustes',(SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY a.id),'[]') FROM public.tb_compensacion_ajuste a WHERE a.id_periodo_destino=p.id),
  'asistencia',(SELECT coalesce(jsonb_agg(to_jsonb(j) ORDER BY j.id),'[]') FROM public.tb_asistencia_jornada j WHERE j.fecha BETWEEN p.fecha_inicio AND p.fecha_fin),
  'solicitudes',(SELECT coalesce(jsonb_agg(to_jsonb(s) ORDER BY s.id),'[]') FROM public.tb_asistencia_solicitud s JOIN public.tb_asistencia_jornada j ON j.id=s.id_jornada WHERE j.fecha BETWEEN p.fecha_inicio AND p.fecha_fin),
  'cierres',(SELECT coalesce(jsonb_agg(to_jsonb(c) ORDER BY c.id),'[]') FROM public.tb_compensacion_cierre c WHERE c.id_periodo=p.id))::text)
 FROM public.tb_compensacion_periodo p WHERE p.id=p_id_periodo;
$$;`);
parts.push(`CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_cierre_prevalidar(p_id_periodo bigint,p_exigir_pago_total boolean DEFAULT true)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT public.f_private_compensacion_cierre_prevalidar(p_id_periodo,p_exigir_pago_total,'CONSULTAR')
  ||jsonb_build_object('version',public.f_private_compensacion_cierre_version(p_id_periodo,p_exigir_pago_total));
$$;`);
parts.push(`CREATE OR REPLACE FUNCTION public.f_post_compensacion_cierre_versionado(p_id_periodo bigint,p_version text,p_exigir_pago_total boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
BEGIN
 PERFORM public.f_private_compensacion_contexto('CIERRES','CERRAR');
 PERFORM public.f_private_compensacion_cierre_bloquear(p_id_periodo);
 IF p_version IS NULL OR p_version IS DISTINCT FROM public.f_private_compensacion_cierre_version(p_id_periodo,p_exigir_pago_total) THEN
  RAISE EXCEPTION 'La prevalidacion cambio; actualice antes de cerrar';
 END IF;
 RETURN public.f_post_tb_compensacion_cierre(p_id_periodo,p_exigir_pago_total);
END; $$;`);
parts.push(`CREATE OR REPLACE FUNCTION public.f_get_compensacion_cierre_periodos()
RETURNS SETOF jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
BEGIN
 PERFORM public.f_private_compensacion_contexto('CIERRES','CONSULTAR');
 RETURN QUERY SELECT jsonb_build_object('id',pe.id,'periodo',pe.periodo,'nombre',pe.nombre,
  'fecha_inicio',pe.fecha_inicio,'fecha_fin',pe.fecha_fin,'zona_horaria',pe.zona_horaria,'estado_periodo',pe.estado_periodo,
  'tiene_cierre_vigente',EXISTS(SELECT 1 FROM public.tb_compensacion_cierre ci WHERE ci.id_periodo=pe.id AND ci.estado_cierre='VIGENTE'))
 FROM public.tb_compensacion_periodo pe ORDER BY pe.periodo DESC,pe.id DESC;
END; $$;`);
// Payment/reversal remain append-only; retry checks precede terminal state checks.
s=read('f_post_tb_compensacion_pago');
if(s.split('p_fecha_pago::date').length!==5) throw Error('Expected four account validity date comparisons');
s=s.replaceAll('p_fecha_pago::date',"(p_fecha_pago AT TIME ZONE 'America/Lima')::date");
s=rep(s,'  v_politica_cierre character varying(50);','  v_politica_cierre character varying(50);\n  v_existente public.tb_compensacion_pago%ROWTYPE; v_payload jsonb;');
s=rep(s,'BEGIN\n',`BEGIN
  IF nullif(btrim(p_referencia),'') IS NULL OR p_monto IS NULL OR p_monto<>round(p_monto,2) THEN
    RAISE EXCEPTION 'Referencia y monto exacto obligatorios'; END IF;
`);
const payAuth=`  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_liquidacion.id_colaborador, 'PAGAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;`;
s=rep(s,payAuth,'');
s=rep(s,"  IF v_liquidacion.estado_liquidacion NOT IN ('APROBADA', 'PAGO_PARCIAL') THEN",`${payAuth}
  v_payload:=jsonb_build_object('liquidacion',p_id_liquidacion,'componente',p_componente,'monto',p_monto,
    'fecha',extract(epoch FROM p_fecha_pago),'referencia',p_referencia,'medio',p_medio_pago,'cuenta',p_id_cuenta_pago,'observacion',p_observacion);
  PERFORM pg_advisory_xact_lock(hashtextextended('compensacion:pago:ref:'||v_referencia,0));
  SELECT * INTO v_existente FROM public.tb_compensacion_pago WHERE tipo_movimiento='PAGO' AND referencia=v_referencia;
  IF v_existente.id IS NOT NULL THEN
    IF v_existente.id_liquidacion IS DISTINCT FROM p_id_liquidacion OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_aprobacion a WHERE a.id_liquidacion=p_id_liquidacion
        AND a.etapa='SOLICITUD_PAGO_V98' AND a.datos_decision->>'id_pago'=v_existente.id::text
        AND a.datos_decision->'payload'=v_payload) THEN
      RAISE EXCEPTION 'Referencia de pago reutilizada con payload diferente'; END IF;
    RETURN jsonb_build_object('id_pago',v_existente.id,'id_liquidacion',p_id_liquidacion,'componente',v_existente.componente,
      'monto',v_existente.monto,'referencia',v_existente.referencia,'resumen',public.f_private_compensacion_pago_resumen(p_id_liquidacion),'reutilizado',true);
  END IF;
  IF v_liquidacion.estado_liquidacion NOT IN ('APROBADA', 'PAGO_PARCIAL') THEN`);
s=rep(s,'  v_resumen := public.f_private_compensacion_pago_sincronizar(',`  INSERT INTO public.tb_compensacion_aprobacion(alcance,id_liquidacion,numero_paso,etapa,decision,comentario,id_usuario_aprueba,datos_decision)
  SELECT 'LIQUIDACION',p_id_liquidacion,coalesce(max(numero_paso),0)+1,'SOLICITUD_PAGO_V98','APROBADO',btrim(p_observacion),v_id_actor,
    jsonb_build_object('id_pago',v_id_pago,'payload',v_payload) FROM public.tb_compensacion_aprobacion WHERE id_liquidacion=p_id_liquidacion;
  v_resumen := public.f_private_compensacion_pago_sincronizar(`);
parts.push(s);
s=read('f_post_tb_compensacion_pago_reversar');
s=rep(s,'p_fecha_reversa timestamp with time zone DEFAULT now()', 'p_fecha_reversa timestamp with time zone DEFAULT NULL::timestamp with time zone');
s=rep(s,'  v_cierre public.tb_compensacion_cierre%ROWTYPE;','  v_cierre public.tb_compensacion_cierre%ROWTYPE;\n  v_existente public.tb_compensacion_pago%ROWTYPE; v_payload jsonb;\n  v_fecha_reversa timestamp with time zone:=coalesce(p_fecha_reversa,now());');
s=rep(s,'IF p_fecha_reversa IS NULL OR p_fecha_reversa > now() THEN','IF v_fecha_reversa > now() THEN');
s=rep(s,'IF p_fecha_reversa < v_pago.fecha_pago THEN','IF v_fecha_reversa < v_pago.fecha_pago THEN');
s=rep(s,'v_pago.moneda, p_fecha_reversa, v_pago.medio_pago, v_referencia,','v_pago.moneda, v_fecha_reversa, v_pago.medio_pago, v_referencia,');
s=rep(s,'BEGIN\n',`BEGIN
  IF nullif(btrim(p_referencia),'') IS NULL OR length(btrim(coalesce(p_motivo,'')))<10 THEN RAISE EXCEPTION 'Referencia y motivo de al menos diez caracteres obligatorios'; END IF;
`);
s=rep(s,payAuth,'');
s=rep(s,'  IF v_fecha_reversa < v_pago.fecha_pago THEN',`${payAuth}
  v_payload:=jsonb_build_object('pago',p_id_pago,'referencia',p_referencia,'motivo',p_motivo,'fecha',extract(epoch FROM p_fecha_reversa));
  PERFORM pg_advisory_xact_lock(hashtextextended('compensacion:reversa:ref:'||v_referencia,0));
  SELECT * INTO v_existente FROM public.tb_compensacion_pago WHERE tipo_movimiento='REVERSA' AND referencia=v_referencia;
  IF v_existente.id IS NOT NULL THEN
    IF v_existente.id_pago_origen IS DISTINCT FROM p_id_pago OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_aprobacion a WHERE a.id_liquidacion=v_pago.id_liquidacion
      AND a.etapa='SOLICITUD_REVERSA_V98' AND a.datos_decision->>'id_pago'=v_existente.id::text
      AND a.datos_decision->'payload'=v_payload) THEN RAISE EXCEPTION 'Referencia de reversa reutilizada con payload diferente'; END IF;
    RETURN jsonb_build_object('id_reversa',v_existente.id,'id_pago_origen',p_id_pago,'id_liquidacion',v_pago.id_liquidacion,
      'monto',v_pago.monto,'resumen',public.f_private_compensacion_pago_resumen(v_pago.id_liquidacion),'reutilizado',true);
  END IF;
  IF v_fecha_reversa < v_pago.fecha_pago THEN`);
s=rep(s,'  v_resumen := public.f_private_compensacion_pago_sincronizar(',`  INSERT INTO public.tb_compensacion_aprobacion(alcance,id_liquidacion,numero_paso,etapa,decision,comentario,id_usuario_aprueba,datos_decision)
  SELECT 'LIQUIDACION',v_pago.id_liquidacion,coalesce(max(numero_paso),0)+1,'SOLICITUD_REVERSA_V98','APROBADO',v_motivo,v_id_actor,
    jsonb_build_object('id_pago',v_id_reversa,'payload',v_payload) FROM public.tb_compensacion_aprobacion WHERE id_liquidacion=v_pago.id_liquidacion;
  v_resumen := public.f_private_compensacion_pago_sincronizar(`);parts.push(s);
// The optional request marker persists in evidence together with the original payload.
s=read('f_post_tb_compensacion_ajuste');
s=rep(s,'  v_id_ajuste bigint;',`  v_id_ajuste bigint;
  v_clave uuid; v_marcadores jsonb; v_existente public.tb_compensacion_ajuste%ROWTYPE; v_evidencia_original jsonb;
  v_payload jsonb; v_evidencia_guardar jsonb:=p_evidencia;`);
s=rep(s,'BEGIN\n',`BEGIN
  IF length(btrim(coalesce(p_motivo,'')))<10 OR p_monto IS NULL OR p_monto<>round(p_monto,2) THEN RAISE EXCEPTION 'Justificacion minima diez caracteres y monto exacto obligatorios'; END IF;
  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) NOT IN('array','object') THEN RAISE EXCEPTION 'Evidencia JSON invalida'; END IF;
  SELECT coalesce(jsonb_agg(x),'[]') INTO v_marcadores FROM jsonb_array_elements(CASE jsonb_typeof(p_evidencia) WHEN 'array' THEN p_evidencia ELSE jsonb_build_array(p_evidencia) END) x WHERE x->>'tipo'='SOLICITUD_AJUSTE';
  IF jsonb_array_length(v_marcadores)>1 THEN RAISE EXCEPTION 'Solo se admite una clave de solicitud'; END IF;
  IF jsonb_array_length(v_marcadores)=1 THEN
    IF nullif(v_marcadores->0->>'clave','') IS NULL THEN RAISE EXCEPTION 'La solicitud requiere clave UUID'; END IF;
    v_clave:=(v_marcadores->0->>'clave')::uuid;
    IF (jsonb_typeof(p_evidencia)='object' AND p_evidencia ? '_solicitud_v98') OR EXISTS(
      SELECT 1 FROM jsonb_array_elements(CASE jsonb_typeof(p_evidencia) WHEN 'array' THEN p_evidencia ELSE '[]'::jsonb END) x WHERE x->>'tipo'='SOLICITUD_PAYLOAD_V98') THEN
      RAISE EXCEPTION 'La evidencia contiene metadatos reservados del servidor'; END IF;
    v_payload:=jsonb_build_object('periodo',p_id_periodo_destino,'colaborador',p_id_colaborador,'concepto',p_id_concepto,
      'naturaleza',p_naturaleza,'monto',p_monto,'motivo',p_motivo,'detalle',p_id_detalle_origen,'evidencia',p_evidencia);
    PERFORM public.f_private_compensacion_liquidacion_validar_alcance(p_id_colaborador,'REGISTRAR',(SELECT fecha_fin FROM public.tb_compensacion_periodo WHERE id=p_id_periodo_destino));
    -- Parent before request lock: same order as all existing adjustment writers.
    PERFORM id FROM public.tb_compensacion_periodo WHERE id=p_id_periodo_destino FOR UPDATE;
    PERFORM pg_advisory_xact_lock(hashtextextended('compensacion:ajuste:solicitud:'||v_clave::text,0));
    SELECT a.* INTO v_existente FROM public.tb_compensacion_ajuste a WHERE EXISTS(
      SELECT 1 FROM jsonb_array_elements(CASE jsonb_typeof(a.evidencia) WHEN 'array' THEN a.evidencia ELSE jsonb_build_array(a.evidencia) END) x
      WHERE x->>'tipo'='SOLICITUD_AJUSTE' AND translate(lower(x->>'clave'),'-{}','')=replace(v_clave::text,'-','')) ORDER BY a.id LIMIT 1;
    IF v_existente.id IS NOT NULL THEN
      IF jsonb_typeof(v_existente.evidencia)='array' THEN
        SELECT x->'payload' INTO v_evidencia_original FROM jsonb_array_elements(v_existente.evidencia) x WHERE x->>'tipo'='SOLICITUD_PAYLOAD_V98';
      ELSE v_evidencia_original:=v_existente.evidencia->'_solicitud_v98'; END IF;
      IF v_existente.id_periodo_destino IS DISTINCT FROM p_id_periodo_destino OR v_existente.id_colaborador IS DISTINCT FROM p_id_colaborador
        OR v_existente.id_concepto IS DISTINCT FROM p_id_concepto OR v_existente.id_detalle_origen IS DISTINCT FROM p_id_detalle_origen
        OR v_existente.naturaleza IS DISTINCT FROM v_naturaleza OR v_existente.monto IS DISTINCT FROM p_monto OR v_existente.motivo IS DISTINCT FROM v_motivo
        OR v_evidencia_original IS DISTINCT FROM v_payload OR v_existente.id_usuario_solicita IS DISTINCT FROM (SELECT id FROM public.tb_usuario WHERE auth_user_id=auth.uid()) THEN
        RAISE EXCEPTION 'Clave de ajuste reutilizada con payload diferente'; END IF;
      RETURN jsonb_build_object('id',v_existente.id,'estado_ajuste',v_existente.estado_ajuste,'monto',v_existente.monto,'reutilizado',true);
    END IF;
    v_evidencia_guardar:=CASE jsonb_typeof(p_evidencia) WHEN 'object' THEN p_evidencia||jsonb_build_object('_solicitud_v98',v_payload)
      ELSE p_evidencia||jsonb_build_array(jsonb_build_object('tipo','SOLICITUD_PAYLOAD_V98','payload',v_payload)) END;
  END IF;
`);
s=rep(s,"    p_evidencia, 'PENDIENTE', v_id_actor", "    v_evidencia_guardar, 'PENDIENTE', v_id_actor");parts.push(s);
// Signature-specific privileges, including every replacement, independent of inherited grants.
const signatures = parts.map(p => p.match(/CREATE OR REPLACE FUNCTION public\.(\w+)/)[1]);
// Existing SECURITY DEFINER delegates retain owner execution; RPC clients must use tokens.
const sealedLegacy = new Set(['f_post_tb_compensacion_cierre',
 'f_patch_tb_compensacion_liquidacion_aprobar','f_patch_tb_compensacion_liquidacion_observar',
 'f_patch_tb_compensacion_liquidacion_rechazar','f_patch_tb_compensacion_liquidacion_reabrir_revision']);
const affected = [...new Set([...signatures,...sealedLegacy])];
const types={
 f_private_compensacion_contexto:'character varying,character varying', f_private_compensacion_liquidacion_validar_alcance:'bigint,character varying,date',
 f_private_compensacion_liquidacion_decidir:'bigint,character varying,text',f_patch_tb_compensacion_liquidacion_reabrir_revision:'bigint,text',
 f_post_tb_compensacion_cierre_reabrir:'bigint,text',f_post_tb_compensacion_ajuste_decidir:'bigint,character varying,text',f_post_tb_compensacion_ajuste_anular:'bigint,text',
 f_private_compensacion_sueldo_fuente_vigente:'bigint',f_private_compensacion_sueldo_version:'bigint',f_get_compensacion_sueldo_revision:'bigint',
 f_post_compensacion_sueldo_revision:'bigint,text,text,text',f_private_compensacion_cierre_bloquear:'bigint',f_private_compensacion_cierre_version:'bigint,boolean',
 f_get_tb_compensacion_cierre_prevalidar:'bigint,boolean',f_post_compensacion_cierre_versionado:'bigint,text,boolean',
 f_get_compensacion_cierre_periodos:'',f_post_tb_compensacion_cierre:'bigint,boolean',
 f_patch_tb_compensacion_liquidacion_aprobar:'bigint,text',f_patch_tb_compensacion_liquidacion_observar:'bigint,text',f_patch_tb_compensacion_liquidacion_rechazar:'bigint,text',
 f_post_tb_compensacion_pago:'bigint,character varying,numeric,timestamp with time zone,character varying,character varying,bigint,text',
 f_post_tb_compensacion_pago_reversar:'bigint,character varying,text,timestamp with time zone',
 f_post_tb_compensacion_ajuste:'bigint,bigint,bigint,character varying,numeric,text,bigint,jsonb'
};
const acl=affected.map(n=>{
 if(!Object.hasOwn(types,n)) throw Error('Missing signature '+n);
 return `REVOKE ALL ON FUNCTION public.${n}(${types[n]}) FROM PUBLIC,anon,authenticated;`+(n.startsWith('f_private_')||sealedLegacy.has(n)?'':`\nGRANT EXECUTE ON FUNCTION public.${n}(${types[n]}) TO authenticated;`);
}).join('\n');
fs.writeFileSync(path.join(root,'backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql'),
 `-- Administracion bloque 5. Basado en snapshots post97. Sin DDL de tablas.\n-- Generado localmente por scripts/prepare-administracion-bloque-5.cjs.\n-- Legacy closure/review functions below are internal delegates only (ACL revoked).\n\n${parts.map(p=>p.trim().endsWith(';')?p:p+';').join('\n\n')}\n\n${acl}\n\nSELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||\n pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement\nFROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace\nWHERE p.proname IN (${affected.map(n=>`'${n}'`).join(',')})\nORDER BY n.nspname,p.proname;\n`);
console.log(`SQL98: ${signatures.length} funciones; generacion local, sin DB.`);
