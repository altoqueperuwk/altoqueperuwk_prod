-- Contacto sin pago obligatorio; intento bloqueado documentado.
-- Dependencias: 27, 37, 44, 50, 52 y parches vigentes. No ejecutar remotamente.
-- Sin cambios de tablas, tarifas ni aprobaciones automaticas.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_atc_sustento(
  p_id bigint, p_evidencia text, p_codigo_operacion text
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE;
  categoria text; op bigint; total integer; prueba jsonb;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'CONSULTAR',true);
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
  SELECT t.categoria INTO categoria FROM public.tb_compensacion_evento_tipo t WHERE t.id=ev.id_tipo_evento;
  IF categoria NOT IN('LLAMADA','TARJETA_TERCERO') OR categoria IS NULL THEN
    RAISE EXCEPTION 'Este registro no admite sustento de contacto o tarjeta'; END IF;
  IF ev.id_usuario_registra IS DISTINCT FROM (ctx->>'id_usuario')::bigint THEN
    RAISE EXCEPTION 'Solo el autor puede completar el sustento'; END IF;
  IF ev.estado_evento NOT IN('BORRADOR','PENDIENTE') THEN
    RAISE EXCEPTION 'Solo puedes completar registros pendientes o en borrador'; END IF;
  PERFORM 1 FROM public.tb_compensacion_periodo
    WHERE periodo=ev.periodo_imputacion AND estado_periodo='ABIERTO' FOR SHARE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'El periodo no esta abierto'; END IF;
  IF p_evidencia IS NULL OR btrim(p_evidencia) !~ '^https://[^[:space:]]+$'
    OR length(btrim(p_evidencia))>2000 THEN
    RAISE EXCEPTION 'Ingresa un enlace HTTPS de evidencia (hasta 2000 caracteres)'; END IF;
  IF nullif(btrim(p_codigo_operacion),'') IS NOT NULL THEN
    IF length(btrim(p_codigo_operacion))>100 THEN RAISE EXCEPTION 'Codigo demasiado largo'; END IF;
    -- DNI y codigo exactos, sin exigir pago ni exponer catalogos generales.
    SELECT count(*),min(o.id) INTO total,op FROM public.tb_operacion_proceso o
    WHERE o.id_operacion_padre IS NULL
      AND btrim(o.codigo_operacion_deposito_cliente)=btrim(p_codigo_operacion)
      AND btrim(o.dni_cliente)=ev.datos->>'cliente_documento'
      AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id);
    IF total<>1 THEN RAISE EXCEPTION 'Operacion inexistente o ambigua para este DNI; verifica el codigo'; END IF;
  END IF;
  prueba:=jsonb_build_object('tipo','SUSTENTO_ATC','url',btrim(p_evidencia),
    'codigo_operacion',nullif(btrim(p_codigo_operacion),''),'id_usuario',(ctx->>'id_usuario')::bigint);
  IF EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e WHERE e->>'tipo'='SUSTENTO_ATC') THEN
    IF EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e
      WHERE e->>'tipo'='SUSTENTO_ATC' AND e IS DISTINCT FROM prueba) THEN
      RAISE EXCEPTION 'El registro ya tiene otro sustento; requiere revision'; END IF;
    RETURN jsonb_build_object('id',ev.id,'estado_evento',ev.estado_evento);
  END IF;
  IF op IS NOT NULL THEN
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
      WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION' AND r.id_operacion IS DISTINCT FROM op) THEN
      RAISE EXCEPTION 'Ya existe otra operacion vinculada'; END IF;
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,datos_snapshot,id_usuario)
      SELECT ev.id,'OPERACION',op,jsonb_build_object('codigo',btrim(p_codigo_operacion)),(ctx->>'id_usuario')::bigint
      WHERE NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
        WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION' AND r.id_operacion=op);
  END IF;
  UPDATE public.tb_compensacion_evento SET evidencia=evidencia||jsonb_build_array(prueba),
    fecha_actualizacion=clock_timestamp() WHERE id=ev.id;
  RETURN jsonb_build_object('id',ev.id,'estado_evento',ev.estado_evento);
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_atc_sustento(bigint,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_atc_sustento(bigint,text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_llamada_trazable(
  p_dni varchar,p_nombre varchar,p_clave uuid,p_celular text,p_id_colaborador bigint,p_evidencia text
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE resultado jsonb;
BEGIN
  resultado:=public.f_post_compensacion_llamada_contacto(p_dni,p_nombre,p_clave,p_celular,p_id_colaborador);
  PERFORM public.f_post_compensacion_atc_sustento((resultado->>'id')::bigint,p_evidencia,NULL);
  RETURN resultado;
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_llamada_trazable(varchar,varchar,uuid,text,bigint,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_llamada_trazable(varchar,varchar,uuid,text,bigint,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_tarjeta_trazable(
  p_dni varchar,p_nombre varchar,p_fecha date,p_notas varchar,p_clave uuid,p_evidencia text,p_codigo_operacion text
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE resultado jsonb;
BEGIN
  resultado:=public.f_post_compensacion_tarjeta_tercero(p_dni,p_nombre,p_fecha,p_notas,p_clave);
  PERFORM public.f_post_compensacion_atc_sustento((resultado->>'id')::bigint,p_evidencia,p_codigo_operacion);
  RETURN resultado;
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_tarjeta_trazable(varchar,varchar,date,varchar,uuid,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_tarjeta_trazable(varchar,varchar,date,varchar,uuid,text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_trazabilidad_validar(p_id_evento bigint)
RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public
AS $$
DECLARE ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE; dni text;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  SELECT * INTO tipo FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento;
  IF tipo.categoria IN('LLAMADA','TARJETA_TERCERO') THEN
    IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e
      WHERE e->>'tipo'='SUSTENTO_ATC' AND e->>'url' ~ '^https://[^[:space:]]+$' AND length(e->>'url')<=2000) THEN
      RAISE EXCEPTION 'Adjunta evidencia del contacto o deteccion antes de aprobar'; END IF;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
      LEFT JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
      WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION' AND
        (o.id IS NULL OR btrim(o.dni_cliente) IS DISTINCT FROM ev.datos->>'cliente_documento'
         OR EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id))) THEN
      RAISE EXCEPTION 'La operacion vinculada no esta disponible o no corresponde al cliente'; END IF;
    RETURN;
  END IF;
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
  IF tipo.categoria<>'CALIFICACION' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' AND identificador_externo ~ '^https://[^[:space:]]+$')
    THEN RAISE EXCEPTION 'Vincula la conversacion de Pancake antes de aprobar el bono'; END IF;
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_trazabilidad_validar(bigint) FROM PUBLIC,anon,authenticated;
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_post_compensacion_atc_sustento','f_post_compensacion_llamada_trazable',
  'f_post_compensacion_tarjeta_trazable','f_private_compensacion_atc_trazabilidad_validar')
ORDER BY n.nspname,p.proname;
