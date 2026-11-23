// Prepara un parche acotado desde las funciones fuente; no conecta ni instala SQL.
const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'../backend/backend_implementacion');
const parts=['-- Jefatura, bloque 2. Requiere SQL82/83. No altera tablas, tarifas ni pagos.'],names=[];
function read(file,name){const text=fs.readFileSync(path.join(root,file),'utf8');const m=text.match(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([^]*?\\n\\$\\$;'));if(!m)throw Error('Falta '+name);return m[0];}
function add(file,name,edits){let s=read(file,name);for(const [old,next] of edits){if(!s.includes(old))throw Error(name+' no contiene '+old);s=s.replaceAll(old,()=>next);}parts.push(s);names.push(name);}
const events='27.compensaciones_evidencias_funciones.sql';
const visible="(public.f_private_compensacion_equipo_visible(v_contexto,coalesce(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable),(ev.fecha_evento AT TIME ZONE 'America/Lima')::date) OR coalesce((v_contexto->>'id_colaborador')::bigint IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable),false))";
add(events,'f_private_compensacion_evento_validar_alcance',[
 ["-- Referidos: jefatura registra, la revision pertenece exclusivamente a administracion.", "-- Jefatura revisa la primera operacion del equipo; adicionales y reversas son administrativos."],
 ["Solo el administrador puede aprobar o rechazar referidos", "Las operaciones adicionales del referido requieren Administracion"],
 ["AND NOT COALESCE((v_contexto->>'es_super_admin')::boolean,false)\n     AND EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo t\n       WHERE t.id=v_evento.id_tipo_evento AND t.categoria='REFERIDO')", "AND NOT COALESCE((v_contexto->>'es_super_admin')::boolean,false)\n     AND v_evento.datos ? 'id_referido'\n     AND EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo t\n       WHERE t.id=v_evento.id_tipo_evento AND t.categoria='REFERIDO')"],
 ["  IF v_alcance='SEDE' AND upper(btrim(p_accion)) IN('APROBAR','REVISAR') THEN",`  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,coalesce(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable),(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date) THEN
    IF NOT coalesce(v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable),false) THEN
      RAISE EXCEPTION 'El registro no pertenece a su equipo vigente';
    END IF;
  END IF;
  IF v_alcance='SEDE' AND upper(btrim(p_accion)) IN('REGISTRAR','EDITAR')
    AND v_evento.id_usuario_registra IS DISTINCT FROM (v_contexto->>'id_usuario')::bigint
    AND v_evento.id_colaborador_beneficiario IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Solo puede modificar registros propios; la supervision no concede edicion del equipo';
  END IF;
  IF v_alcance='SEDE' AND upper(btrim(p_accion)) IN('APROBAR','REVISAR') THEN`],
 ["IF v_evento.id_colaborador_beneficiario=v_id_colaborador_actor OR", "IF v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable) OR"]]);
add(events,'f_get_compensacion_evidencia_colaboradores',[
 ["WHERE ctx->>'alcance'='GLOBAL'", "WHERE public.f_private_compensacion_equipo_visible(ctx,c.id,(now() AT TIME ZONE 'America/Lima')::date) AND (ctx->>'alcance'='GLOBAL'"],
 ["(a.fecha_fin IS NULL OR a.fecha_fin>=CURRENT_DATE)))", "(a.fecha_fin IS NULL OR a.fecha_fin>=CURRENT_DATE))))"]]);
add(events,'f_get_tb_compensacion_evento',[
 ["WHERE te.categoria IN ('CALIFICACION', 'LLAMADA', 'TARJETA_TERCERO', 'REFERIDO', 'OTRO')", `WHERE ${visible}\n      AND te.categoria IN ('CALIFICACION', 'LLAMADA', 'TARJETA_TERCERO', 'REFERIDO', 'OTRO')`]]);
add(events,'f_get_compensacion_calificaciones',[
 ["WHERE te.codigo='CALIFICACION_PRESENCIAL'", `WHERE ${visible}\n      AND te.codigo='CALIFICACION_PRESENCIAL'`]]);
add(events,'f_post_tb_compensacion_evento',[
 ["  IF v_alcance = 'SEDE' AND v_id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance", `  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,coalesce(p_id_colaborador_beneficiario,p_id_colaborador_responsable),(p_fecha_evento AT TIME ZONE 'America/Lima')::date) THEN
    RAISE EXCEPTION 'El beneficiario no pertenece a su equipo vigente';
  END IF;
  IF v_alcance = 'SEDE' AND v_id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance`]]);
add(events,'f_get_compensacion_tarjeta_contexto',[
 ['DECLARE ctx jsonb;', 'DECLARE ctx jsonb; puede_capturar boolean; tipo bigint;'],
 ["  RETURN jsonb_build_object(", `  puede_capturar:=COALESCE((ctx->>'puede_registrar')::boolean,false);
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=3 AND NOT coalesce(flag_super_admin,false)) THEN
    SELECT id INTO tipo FROM public.tb_compensacion_evento_tipo WHERE codigo='SEGURIDAD_TARJETA';
    BEGIN
      PERFORM public.f_private_compensacion_evento_tarifa_registro(tipo,(ctx->>'id_colaborador')::bigint,now());
    EXCEPTION WHEN raise_exception THEN puede_capturar:=false;
    END;
  END IF;
  RETURN jsonb_build_object(`],
 ["'puede_registrar',COALESCE((ctx->>'puede_registrar')::boolean,false)", "'puede_registrar',puede_capturar"]]);
add('28.compensaciones_referidos_funciones.sql','f_get_tb_compensacion_referido',[
 ["WHERE te.categoria = 'REFERIDO'", "WHERE public.f_private_compensacion_equipo_visible(v_contexto,r.id_colaborador_referente,(r.fecha_referencia AT TIME ZONE 'America/Lima')::date)\n      AND te.categoria = 'REFERIDO'"]]);
add('38.compensaciones_referidos_operaciones_consulta.sql','f_get_compensacion_referido_contexto',[
 ["'puede_aprobar',v_admin AND COALESCE((v_ctx->>'puede_aprobar')::boolean,false)", "'puede_agregar_efectivizacion',v_admin,'puede_revertir',v_admin,\n   'puede_aprobar',COALESCE((v_ctx->>'puede_aprobar')::boolean,false)"],
 ["'puede_revisar',v_admin AND COALESCE((v_ctx->>'puede_revisar')::boolean,false)", "'puede_revisar',COALESCE((v_ctx->>'puede_revisar')::boolean,false)"]]);
add('28.compensaciones_referidos_funciones.sql','f_post_compensacion_referido_efectivizacion',[
 ["BEGIN\n SELECT * INTO v_ref", `BEGIN
 IF NOT coalesce((public.f_private_compensacion_contexto('REFERIDOS','CONSULTAR')->>'es_super_admin')::boolean,false) THEN
   RAISE EXCEPTION 'Las efectivizaciones adicionales requieren Administracion';
 END IF;
 SELECT * INTO v_ref`]]);
add('38.compensaciones_referidos_operaciones_consulta.sql','f_get_compensacion_referido_operaciones',[
 ["IF NOT COALESCE((v_ctx->>'es_super_admin')::boolean,false) THEN", "IF NOT COALESCE((v_ctx->>'es_super_admin')::boolean,false) AND (v_ctx->>'alcance'<>'SEDE' OR p_id IS NULL) THEN"],
 ['Solo el administrador puede consultar operaciones para validar referidos', 'Abre un referido autorizado; la consulta general requiere Administracion']]);
add('28.compensaciones_referidos_funciones.sql','f_get_compensacion_referido_operacion',[
 ["'banco',op.nombre_banco_cliente,'monto',op.monto_deposito_cliente,", "'banco',op.nombre_banco_cliente,'monto',op.monto_deposito_cliente,\n    'conversacion',(SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=v_referido.id_evento AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1),"]]);
parts.push(`-- Revision de primera operacion y sustento en una transaccion; nunca calcula una tarifa nueva.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_validar(
  p_id bigint,p_id_operacion bigint,p_conversacion text DEFAULT NULL,p_comentario text DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE caso public.tb_compensacion_referido%ROWTYPE; ctx jsonb; existente text; enlace text:=nullif(btrim(p_conversacion),'');
  fecha_operacion timestamptz; periodo_original date;
BEGIN
  SELECT * INTO caso FROM public.tb_compensacion_referido WHERE id=p_id;
  IF caso.id IS NULL THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  IF p_id_operacion IS NULL THEN RAISE EXCEPTION 'Selecciona una operacion elegible'; END IF;
  SELECT periodo_imputacion INTO periodo_original FROM public.tb_compensacion_evento WHERE id=caso.id_evento;
  SELECT coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) INTO fecha_operacion FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
  PERFORM id FROM public.tb_compensacion_periodo WHERE periodo IN(periodo_original,date_trunc('month',fecha_operacion AT TIME ZONE 'America/Lima')::date) ORDER BY id FOR UPDATE;
  ctx:=public.f_private_compensacion_evento_validar_alcance(caso.id_evento,'APROBAR',true);
  SELECT * INTO caso FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
  PERFORM id FROM public.tb_operacion_proceso WHERE id=p_id_operacion FOR SHARE;
  IF periodo_original IS DISTINCT FROM (SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=caso.id_evento)
    OR fecha_operacion IS DISTINCT FROM (SELECT coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) FROM public.tb_operacion_proceso WHERE id=p_id_operacion) THEN
    RAISE EXCEPTION 'El referido o la operacion cambiaron; actualiza antes de validar';
  END IF;
  IF caso.estado_referido<>'PENDIENTE' THEN RAISE EXCEPTION 'Solo se valida un referido pendiente'; END IF;
  SELECT identificador_externo INTO existente FROM public.tb_compensacion_evento_referencia
    WHERE id_evento=caso.id_evento AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1;
  IF enlace IS NULL THEN enlace:=existente; END IF;
  IF enlace IS NULL OR length(enlace)>250 OR enlace !~ '^https://[^[:space:]]+$' THEN
    RAISE EXCEPTION 'Adjunta el enlace HTTPS de la conversacion que sustenta el referido';
  END IF;
  IF existente IS NOT NULL AND existente IS DISTINCT FROM enlace THEN RAISE EXCEPTION 'El referido ya tiene otra conversacion vinculada'; END IF;
  IF existente IS NULL THEN
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,identificador_externo,id_usuario)
    VALUES(caso.id_evento,'PANCAKE',enlace,(ctx->>'id_usuario')::bigint);
  END IF;
  RETURN public.f_post_tb_compensacion_referido_resolver(p_id,'APROBADO',p_id_operacion,p_comentario);
END;
$$;`);
names.push('f_post_compensacion_referido_validar');
parts.push(`REVOKE ALL ON FUNCTION public.f_post_compensacion_referido_validar(bigint,bigint,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_referido_validar(bigint,bigint,text,text) TO authenticated;`);
add('47.compensaciones_atenciones_safetypay_auto.sql','f_private_compensacion_atencion_safetypay_insertar',[
 ['AND u.id_rol = 4', 'AND u.id_rol IN(3,4)'],
 ['  IF NEW.fecha_deposito_cliente IS NULL THEN', `  -- Jefatura necesita identidad, asignacion y permiso SafetyPay vigentes.
  -- Sin ese permiso no se altera el registro bancario ni se concede acceso nuevo.
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=NEW.id_usuario AND id_rol=3) THEN
    BEGIN
      IF public.f_private_compensacion_safetypay_usuario() IS DISTINCT FROM NEW.id_usuario THEN RETURN NEW; END IF;
    EXCEPTION WHEN raise_exception THEN RETURN NEW;
    END;
  END IF;
  IF NEW.fecha_deposito_cliente IS NULL THEN`]]);
let safety=read('53.compensaciones_safetypay_panel_sede.sql','f_private_compensacion_atc_safetypay_filas');
safety=safety.replace('SELECT op.id,op.nombre_cliente::text cliente,op.dni_cliente::text documento,',`SELECT public.f_private_compensacion_equipo_visible(ctx,c.id,(coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date) visible_equipo,
      op.id,op.nombre_cliente::text cliente,op.dni_cliente::text documento,`);
const tail='SELECT b.*,b.codigo_cliente IS NOT NULL AND count(*) OVER(PARTITION BY b.banco,b.codigo_cliente)>1 duplicado FROM base b;';
if(!safety.includes(tail))throw Error('SafetyPay contrato distinto');
safety=safety.replace(tail,`SELECT b.id,b.cliente,b.documento,b.codigo_cliente,b.tarjeta,b.banco,b.codigo,b.monto,b.operacion,b.colaborador,b.fecha,b.estado,b.duplicado
  FROM (SELECT base.*,base.codigo_cliente IS NOT NULL AND count(*) OVER(PARTITION BY base.banco,base.codigo_cliente)>1 duplicado FROM base) b
  WHERE b.visible_equipo;`);
parts.push(safety);names.push('f_private_compensacion_atc_safetypay_filas');
let clients=read('55.compensaciones_clientes_nuevos_atc.sql','f_get_compensacion_clientes_nuevos');
clients=clients.replace('DECLARE usuario bigint; resultado jsonb;', 'DECLARE usuario bigint; resultado jsonb; ctx jsonb; es_jefe boolean;')
 .replace('  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();',`  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
  ctx:=public.f_private_compensacion_atencion_contexto()||jsonb_build_object('id_colaborador',
    (SELECT id FROM public.tb_compensacion_colaborador WHERE id_usuario=usuario LIMIT 1));
  SELECT id_rol=3 AND NOT coalesce(flag_super_admin,false) INTO es_jefe FROM public.tb_usuario WHERE id=usuario;`)
 .replace("SELECT j FROM public.f_private_compensacion_tiktok_clientes(\n      (SELECT id FROM public.tb_compensacion_colaborador WHERE id_usuario=usuario)) j",`SELECT j FROM public.tb_compensacion_colaborador col
      CROSS JOIN LATERAL public.f_private_compensacion_tiktok_clientes(col.id) j
      WHERE (col.id_usuario=usuario OR es_jefe) AND EXISTS(SELECT 1 FROM public.tb_cliente cliente_live WHERE cliente_live.id_usuario=col.id_usuario
        AND (cliente_live.fecha_registro AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
        AND (cliente_live.fecha_registro AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
        AND public.f_private_compensacion_equipo_visible(ctx,col.id,(cliente_live.fecha_registro AT TIME ZONE 'America/Lima')::date))`)
 .replace('SELECT c.id,c.nombre,c.numero_documento documento,c.tipo_documento,c.celular,c.id_comunidad,c.fecha_registro,',`SELECT c.id,c.nombre,c.numero_documento documento,c.tipo_documento,c.celular,c.id_comunidad,c.fecha_registro,
      (SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id_usuario=c.id_usuario LIMIT 1) registrado_por,
      c.id_usuario=usuario propio,`)
 .replace("now()<=c.fecha_registro+interval '168 hours'", "c.id_usuario=usuario AND now()<=c.fecha_registro+interval '168 hours'")
 .replace('WHERE pagada.id IS NOT NULL AND col.id_usuario=usuario','WHERE pagada.id IS NOT NULL AND col.id_usuario=c.id_usuario')
 .replace("WHERE c.id_usuario=usuario AND (c.fecha_registro",`WHERE (c.id_usuario=usuario OR (es_jefe AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador propietario
        WHERE propietario.id_usuario=c.id_usuario AND public.f_private_compensacion_equipo_visible(ctx,propietario.id,(c.fecha_registro AT TIME ZONE 'America/Lima')::date))))
      AND (c.fecha_registro`);
if(!clients.includes('registrado_por')||clients.includes('WHERE c.id_usuario=usuario AND'))throw Error('Cliente no actualizado');
parts.push(clients);names.push('f_get_compensacion_clientes_nuevos');
parts.push(`SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
 pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN (${names.map(name=>"'"+name+"'").join(',')})
ORDER BY n.nspname,p.proname;`);
fs.writeFileSync(path.join(root,'84.compensaciones_jefatura_supervision_comercial.sql'),parts.join('\n\n')+'\n');console.log('Preparadas '+names.length+' funciones');
