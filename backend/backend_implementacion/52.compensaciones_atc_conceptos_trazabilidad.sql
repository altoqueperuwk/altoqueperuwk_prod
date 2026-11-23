-- Consultas personales y trazabilidad ATC. Dependencias: 20, 27, 29, 44.
-- No abre Incidencias a ATC, no aprueba bonos ni cambia tarifas o reglas de referidos.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_atc_descuentos(
  p_codigo text, p_mes date, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb; items jsonb; total bigint;
BEGIN
  ctx:=public.f_private_compensacion_contexto('MIS_BONOS','CONSULTAR');
  IF ctx->>'alcance'<>'PROPIO' OR NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=4)
    THEN RAISE EXCEPTION 'Consulta exclusiva del perfil personal ATC'; END IF;
  IF p_codigo IS NULL OR p_codigo NOT IN('ATC_ERROR_DATOS','ATC_ABANDONO_CHAT','ATC_MAL_FLUJO','ATC_PROCESO_AIRE','ATC_ERROR_REGISTRO','ATC_UNIFORME','ATC_INDISCIPLINA')
    THEN RAISE EXCEPTION 'Concepto de descuento no permitido'; END IF;
  IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100)
    THEN RAISE EXCEPTION 'Periodo o paginacion invalida'; END IF;
  SELECT count(*) INTO total FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
    WHERE ev.id_colaborador_responsable=(ctx->>'id_colaborador')::bigint AND pt.codigo=p_codigo
      AND ev.estado_evento<>'BORRADOR'
      AND ev.fecha_evento>=date_trunc('month',p_mes)::timestamp AT TIME ZONE 'America/Lima'
      AND ev.fecha_evento<(date_trunc('month',p_mes)+interval '1 month')::timestamp AT TIME ZONE 'America/Lima';
  SELECT coalesce(jsonb_agg(to_jsonb(q) ORDER BY q.fecha DESC,q.id DESC),'[]'::jsonb) INTO items FROM (
    SELECT ev.id,ev.fecha_evento fecha,ev.descripcion motivo,ev.estado_evento estado,
      CASE WHEN ev.estado_evento IN('APROBADO','LIQUIDADO') THEN ev.importe_aprobado END importe
    FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
    WHERE ev.id_colaborador_responsable=(ctx->>'id_colaborador')::bigint AND pt.codigo=p_codigo
      AND ev.estado_evento<>'BORRADOR'
      AND ev.fecha_evento>=date_trunc('month',p_mes)::timestamp AT TIME ZONE 'America/Lima'
      AND ev.fecha_evento<(date_trunc('month',p_mes)+interval '1 month')::timestamp AT TIME ZONE 'America/Lima'
    ORDER BY ev.fecha_evento DESC,ev.id DESC LIMIT p_tamano OFFSET ((p_pagina::bigint-1)*p_tamano)
  ) q;
  RETURN jsonb_build_object('items',items,'total',total);
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_atc_descuentos(text,date,integer,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_atc_descuentos(text,date,integer,integer) TO authenticated;

-- Busca solo para un evento al que el actor tenga acceso, con DNI exacto.
-- No expone datos de cuentas, tarjetas, gestores ni catalogos generales.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_evento_operaciones(p_id_evento bigint,p_codigo text,p_dni text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  dni text; items jsonb;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id_evento,'CONSULTAR',false);
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  SELECT * INTO tipo FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento;
  IF tipo.categoria NOT IN('TARJETA_TERCERO','CALIFICACION','REFERIDO') AND tipo.codigo<>'TIKTOK_LIVE'
    THEN RAISE EXCEPTION 'Este concepto no admite vinculacion operativa'; END IF;
  IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) AND (
    NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=4)
    OR ctx->>'alcance'<>'PROPIO' OR ev.id_colaborador_beneficiario IS DISTINCT FROM (ctx->>'id_colaborador')::bigint)
    THEN RAISE EXCEPTION 'Solo puedes vincular tus propios registros'; END IF;
  dni:=coalesce(nullif(ev.datos->>'cliente_documento',''),nullif(ev.datos->>'numero_documento',''),
    (SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='CLIENTE' ORDER BY id LIMIT 1));
  IF dni IS NULL OR dni !~ '^[0-9]{8}$' OR p_dni IS DISTINCT FROM dni THEN RAISE EXCEPTION 'El DNI debe coincidir con el cliente del registro'; END IF;
  IF nullif(btrim(p_codigo),'') IS NOT NULL AND (length(btrim(p_codigo))<3 OR length(btrim(p_codigo))>100)
    THEN RAISE EXCEPTION 'El codigo debe tener entre 3 y 100 caracteres'; END IF;
  SELECT coalesce(jsonb_agg(q.d),'[]'::jsonb) INTO items FROM (
    SELECT d FROM public.tb_operacion_proceso op
    CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(op.id) d
    WHERE op.id_operacion_padre IS NULL AND d->>'dni'=dni AND (d->>'pagada')::boolean
      AND (nullif(btrim(p_codigo),'') IS NULL OR strpos(lower(coalesce(d->>'codigo','')),lower(btrim(p_codigo)))>0)
    ORDER BY op.id DESC LIMIT 30
  ) q;
  RETURN jsonb_build_object('items',items);
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_evento_operaciones(bigint,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_evento_operaciones(bigint,text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_evento_operacion_vincular(p_id_evento bigint,p_id_operacion bigint,p_pancake text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; d jsonb; dni text;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id_evento,'CONSULTAR',true);
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF ev.estado_evento NOT IN('BORRADOR','PENDIENTE') THEN RAISE EXCEPTION 'Solo se vinculan registros pendientes o en borrador'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=ev.periodo_imputacion AND estado_periodo='CERRADO')
    THEN RAISE EXCEPTION 'El periodo esta cerrado'; END IF;
  IF nullif(btrim(p_pancake),'') IS NULL OR length(btrim(p_pancake))>250 OR btrim(p_pancake) !~ '^https://[^[:space:]]+$'
    THEN RAISE EXCEPTION 'Ingresa el enlace HTTPS de la conversacion de Pancake (hasta 250 caracteres)'; END IF;
  dni:=coalesce(nullif(ev.datos->>'cliente_documento',''),nullif(ev.datos->>'numero_documento',''),
    (SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='CLIENTE' ORDER BY id LIMIT 1));
  -- Reutiliza exactamente la misma autorizacion y elegibilidad que el buscador.
  d:=public.f_private_compensacion_atencion_operacion(p_id_operacion);
  PERFORM public.f_get_compensacion_evento_operaciones(ev.id,NULL,dni);
  IF d IS NULL OR NOT coalesce((d->>'pagada')::boolean,false) OR (d->>'id')::bigint IS DISTINCT FROM p_id_operacion OR d->>'dni' IS DISTINCT FROM dni
    THEN RAISE EXCEPTION 'La operacion no esta pagada, disponible o no corresponde al cliente'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='OPERACION' AND id_operacion<>p_id_operacion)
    THEN RAISE EXCEPTION 'El registro ya tiene otra operacion vinculada; requiere revision administrativa'; END IF;
  INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,datos_snapshot,id_usuario)
    SELECT ev.id,'OPERACION',p_id_operacion,d,(ctx->>'id_usuario')::bigint
    WHERE NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='OPERACION' AND id_operacion=p_id_operacion);
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' AND identificador_externo<>btrim(p_pancake))
    THEN RAISE EXCEPTION 'Ya existe una conversacion de Pancake vinculada'; END IF;
  INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,identificador_externo,datos_snapshot,id_usuario)
    SELECT ev.id,'PANCAKE',btrim(p_pancake),'{}',(ctx->>'id_usuario')::bigint
    WHERE NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' AND identificador_externo=btrim(p_pancake));
  UPDATE public.tb_compensacion_evento SET fecha_actualizacion=clock_timestamp(),
    datos=datos||jsonb_build_object('trazabilidad_operacion',d,'trazabilidad_usuario',(ctx->>'id_usuario')::bigint)
    WHERE id=ev.id;
  RETURN jsonb_build_object('id_evento',ev.id,'operacion',d,'pancake',btrim(p_pancake));
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_evento_operacion_vincular(bigint,bigint,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_evento_operacion_vincular(bigint,bigint,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_trazabilidad_validar(p_id_evento bigint)
RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public
AS $$
DECLARE ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE; dni text;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  SELECT * INTO tipo FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento;
  IF (tipo.categoria NOT IN('TARJETA_TERCERO','CALIFICACION','REFERIDO') AND tipo.codigo<>'TIKTOK_LIVE')
    OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=ev.id_colaborador_beneficiario AND u.id_rol=4)
    THEN RETURN; END IF;
  dni:=coalesce(nullif(ev.datos->>'cliente_documento',''),nullif(ev.datos->>'numero_documento',''),
    (SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='CLIENTE' ORDER BY id LIMIT 1));
  IF dni IS NULL OR NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_evento_referencia r
    CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(r.id_operacion) d
    WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION' AND (d->>'pagada')::boolean AND d->>'dni'=dni)
    THEN RAISE EXCEPTION 'Vincula una operacion pagada del cliente antes de aprobar el bono'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' AND identificador_externo ~ '^https://[^[:space:]]+$')
    THEN RAISE EXCEPTION 'Vincula la conversacion de Pancake antes de aprobar el bono'; END IF;
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_trazabilidad_validar(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_atencion_trazable(p_id_operacion bigint,p_pancake text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE resultado jsonb;
BEGIN
  IF nullif(btrim(p_pancake),'') IS NULL OR length(btrim(p_pancake))>250 OR btrim(p_pancake) !~ '^https://[^[:space:]]+$'
    THEN RAISE EXCEPTION 'Ingresa el enlace HTTPS de la conversacion de Pancake'; END IF;
  resultado:=public.f_post_compensacion_atencion(p_id_operacion);
  IF resultado#>>'{operacion_snapshot,pancake}' IS NOT NULL AND resultado#>>'{operacion_snapshot,pancake}' IS DISTINCT FROM btrim(p_pancake)
    THEN RAISE EXCEPTION 'La atencion ya tiene otra conversacion vinculada'; END IF;
  UPDATE public.tb_compensacion_atencion SET operacion_snapshot=operacion_snapshot||jsonb_build_object('pancake',btrim(p_pancake))
    WHERE id=(resultado->>'id')::bigint;
  RETURN (SELECT to_jsonb(a) FROM public.tb_compensacion_atencion a WHERE a.id=(resultado->>'id')::bigint);
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_atencion_trazable(bigint,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_atencion_trazable(bigint,text) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_get_compensacion_atc_descuentos')
ORDER BY n.nspname, p.proname;
