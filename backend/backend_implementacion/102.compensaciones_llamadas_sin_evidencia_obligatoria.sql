-- Retira evidencia obligatoria solo de Llamadas. Mantiene revision independiente y tarifas.
-- Requiere 101. Conserva adjuntos antiguos y la evidencia obligatoria de Tarjetas.
BEGIN;
CREATE OR REPLACE FUNCTION public.f_post_compensacion_llamada_trazable(
 p_dni varchar,p_nombre varchar,p_clave uuid,p_celular text,p_id_colaborador bigint,p_evidencia text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $function$
DECLARE resultado jsonb;
BEGIN
 resultado:=public.f_post_compensacion_llamada_contacto(p_dni,p_nombre,p_clave,p_celular,p_id_colaborador);
 -- Compatibilidad con clientes antiguos que aun envian un enlace voluntariamente.
 IF nullif(btrim(p_evidencia),'') IS NOT NULL THEN
  PERFORM public.f_post_compensacion_atc_sustento((resultado->>'id')::bigint,p_evidencia,NULL);
 END IF;
 RETURN resultado;
END; $function$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_llamada_trazable(varchar,varchar,uuid,text,bigint,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_llamada_trazable(varchar,varchar,uuid,text,bigint,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_trazabilidad_validar(p_id_evento bigint)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE; dni text;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  SELECT * INTO tipo FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento;
  IF tipo.categoria IN('LLAMADA','TARJETA_TERCERO') THEN
    IF tipo.categoria='TARJETA_TERCERO' AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e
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
  IF tipo.categoria='REFERIDO' AND ev.datos->>'flujo_referido'='MATCH_7_DIAS_V2' THEN
    IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido rr
      CROSS JOIN LATERAL public.f_private_compensacion_referido_coincidencias(rr.id) j
      JOIN public.tb_compensacion_evento_referencia er ON er.id_operacion=(j->>'id')::bigint AND er.id_evento=ev.id
      WHERE rr.id_evento=ev.id) THEN RAISE EXCEPTION 'El referido no coincide con su efectivizacion dentro de siete dias'; END IF;
    RETURN;
  END IF;
  IF tipo.categoria<>'CALIFICACION' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' AND identificador_externo ~ '^https://[^[:space:]]+$')
    THEN RAISE EXCEPTION 'Vincula la conversacion de Pancake antes de aprobar el bono'; END IF;
END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_trazabilidad_validar(bigint) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_post_compensacion_llamada_trazable','f_private_compensacion_atc_trazabilidad_validar')
ORDER BY n.nspname,p.proname;
