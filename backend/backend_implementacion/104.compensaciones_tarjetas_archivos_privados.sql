-- Plan 74: archivos reales privados para Tarjetas. Requiere 103.
-- Sin cambios de tablas de negocio, tarifas o permisos de revision.
BEGIN;
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
VALUES('compensaciones-tarjetas-erroneas','compensaciones-tarjetas-erroneas',false,5242880,
 ARRAY['image/jpeg','image/png','image/webp']::text[])
ON CONFLICT(id) DO UPDATE SET public=false,file_size_limit=EXCLUDED.file_size_limit,allowed_mime_types=EXCLUDED.allowed_mime_types;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_tarjeta_archivo_valido(p_evidencia jsonb,p_autor bigint)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,storage AS $$
DECLARE propietario uuid; objeto storage.objects%ROWTYPE;
BEGIN
 SELECT auth_user_id INTO propietario FROM public.tb_usuario WHERE id=p_autor;
 IF propietario IS NULL OR p_evidencia->>'tipo' IS DISTINCT FROM 'IMAGEN_TARJETA'
  OR p_evidencia->>'bucket' IS DISTINCT FROM 'compensaciones-tarjetas-erroneas'
  OR split_part(coalesce(p_evidencia->>'path',''),'/',1)<>propietario::text
  OR coalesce(p_evidencia->>'path','') !~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp)$'
  OR coalesce(length(btrim(p_evidencia->>'nombre')),0) NOT BETWEEN 1 AND 255 THEN RETURN false; END IF;
 SELECT * INTO objeto FROM storage.objects WHERE bucket_id='compensaciones-tarjetas-erroneas' AND name=p_evidencia->>'path';
 IF objeto.id IS NULL OR coalesce(objeto.owner_id,objeto.owner::text) IS DISTINCT FROM propietario::text
  OR coalesce(objeto.metadata->>'mimetype','') NOT IN('image/jpeg','image/png','image/webp')
  OR objeto.metadata->>'mimetype' IS DISTINCT FROM p_evidencia->>'mime_type'
  OR coalesce(objeto.metadata->>'size','') !~ '^[0-9]+$'
  OR objeto.metadata->>'size' IS DISTINCT FROM p_evidencia->>'size' THEN RETURN false; END IF;
 RETURN (objeto.metadata->>'size')::bigint BETWEEN 1 AND 5242880;
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_tarjeta_archivo_valido(jsonb,bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_tarjeta_storage(p_accion text,p_ruta text)
RETURNS boolean LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path=pg_catalog,public,auth,storage AS $$
DECLARE registro record; vinculado boolean:=false; contexto jsonb;
BEGIN
 IF auth.uid() IS NULL OR p_ruta IS NULL THEN RETURN false; END IF;
 -- Serializar limpieza/vinculacion. VOLATILE obtiene snapshot nuevo tras esperar.
 IF p_accion='ELIMINAR_HUERFANO' THEN
  PERFORM pg_advisory_xact_lock(hashtextextended('tarjeta:archivo:'||p_ruta,0));
 END IF;
 FOR registro IN SELECT e.id,e.id_usuario_registra,a AS archivo FROM public.tb_compensacion_evento e
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
  CROSS JOIN LATERAL jsonb_array_elements(e.evidencia) a
  WHERE t.categoria='TARJETA_TERCERO' AND a->>'bucket'='compensaciones-tarjetas-erroneas' AND a->>'path'=p_ruta
 LOOP
  vinculado:=true;
  IF p_accion='LEER' AND public.f_private_compensacion_tarjeta_archivo_valido(registro.archivo,registro.id_usuario_registra) THEN
   BEGIN
    PERFORM public.f_private_compensacion_evento_validar_alcance(registro.id,'CONSULTAR',false);
    RETURN true;
   EXCEPTION WHEN raise_exception THEN NULL;
   END;
  END IF;
 END LOOP;
 IF vinculado OR p_accion NOT IN('SUBIR','ELIMINAR_HUERFANO','LEER') THEN RETURN false; END IF;
 contexto:=public.f_private_compensacion_contexto('TARJETAS','REGISTRAR');
 RETURN split_part(p_ruta,'/',1)=auth.uid()::text
  AND p_ruta ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp)$';
EXCEPTION WHEN raise_exception THEN RETURN false;
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_tarjeta_storage(text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_private_compensacion_tarjeta_storage(text,text) TO authenticated;

DROP POLICY IF EXISTS compensaciones_tarjetas_insert ON storage.objects;
CREATE POLICY compensaciones_tarjetas_insert ON storage.objects FOR INSERT TO authenticated
WITH CHECK(bucket_id='compensaciones-tarjetas-erroneas' AND public.f_private_compensacion_tarjeta_storage('SUBIR',name));
DROP POLICY IF EXISTS compensaciones_tarjetas_select ON storage.objects;
CREATE POLICY compensaciones_tarjetas_select ON storage.objects FOR SELECT TO authenticated
USING(bucket_id='compensaciones-tarjetas-erroneas' AND public.f_private_compensacion_tarjeta_storage('LEER',name));
DROP POLICY IF EXISTS compensaciones_tarjetas_delete_orphan ON storage.objects;
CREATE POLICY compensaciones_tarjetas_delete_orphan ON storage.objects FOR DELETE TO authenticated
USING(bucket_id='compensaciones-tarjetas-erroneas' AND public.f_private_compensacion_tarjeta_storage('ELIMINAR_HUERFANO',name));

CREATE OR REPLACE FUNCTION public.f_post_compensacion_tarjeta_archivo_sustento(
  p_id bigint, p_evidencia jsonb, p_codigo_operacion text
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE;
  categoria text; op bigint; total integer; prueba jsonb;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'CONSULTAR',true);
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
  SELECT t.categoria INTO categoria FROM public.tb_compensacion_evento_tipo t WHERE t.id=ev.id_tipo_evento;
  IF categoria<>'TARJETA_TERCERO' OR categoria IS NULL THEN
    RAISE EXCEPTION 'Este registro no admite sustento de contacto o tarjeta'; END IF;
  IF ev.id_usuario_registra IS DISTINCT FROM (ctx->>'id_usuario')::bigint THEN
    RAISE EXCEPTION 'Solo el autor puede completar el sustento'; END IF;
  IF ev.estado_evento NOT IN('BORRADOR','PENDIENTE') THEN
    RAISE EXCEPTION 'Solo puedes completar registros pendientes o en borrador'; END IF;
  PERFORM 1 FROM public.tb_compensacion_periodo
    WHERE periodo=ev.periodo_imputacion AND estado_periodo='ABIERTO' FOR SHARE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'El periodo no esta abierto'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended('tarjeta:archivo:'||(p_evidencia->>'path'),0));
  PERFORM id FROM storage.objects WHERE bucket_id='compensaciones-tarjetas-erroneas' AND name=p_evidencia->>'path' FOR SHARE;
  IF NOT public.f_private_compensacion_tarjeta_archivo_valido(p_evidencia,ev.id_usuario_registra) THEN
    RAISE EXCEPTION 'Archivo de tarjeta inexistente, ajeno o con metadatos invalidos'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento otro CROSS JOIN LATERAL jsonb_array_elements(otro.evidencia) a
    WHERE otro.id<>ev.id AND a->>'bucket'=p_evidencia->>'bucket' AND a->>'path'=p_evidencia->>'path') THEN
    RAISE EXCEPTION 'El archivo ya esta vinculado a otro registro'; END IF;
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
  prueba:=p_evidencia||jsonb_build_object(
    'codigo_operacion',nullif(btrim(p_codigo_operacion),''),'id_usuario',(ctx->>'id_usuario')::bigint);
  IF EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e WHERE e->>'tipo' IN('SUSTENTO_ATC','IMAGEN_TARJETA')) THEN
    IF EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e
      WHERE e->>'tipo' IN('SUSTENTO_ATC','IMAGEN_TARJETA') AND e IS DISTINCT FROM prueba) THEN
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
      WHERE (e->>'tipo'='SUSTENTO_ATC' AND e->>'url' ~ '^https://[^[:space:]]+$' AND length(e->>'url')<=2000)
        OR public.f_private_compensacion_tarjeta_archivo_valido(e,ev.id_usuario_registra)) THEN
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


CREATE OR REPLACE FUNCTION public.f_post_compensacion_tarjeta_archivo_trazable(
 p_dni varchar,p_nombre varchar,p_fecha date,p_notas varchar,p_clave uuid,p_evidencia jsonb,p_codigo_operacion text DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE resultado jsonb;
BEGIN
 resultado:=public.f_post_compensacion_tarjeta_tercero(p_dni,p_nombre,p_fecha,p_notas,p_clave);
 PERFORM public.f_post_compensacion_tarjeta_archivo_sustento((resultado->>'id')::bigint,p_evidencia,p_codigo_operacion);
 RETURN resultado;
END; $$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_tarjeta_archivo_sustento(bigint,jsonb,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_tarjeta_archivo_trazable(varchar,varchar,date,varchar,uuid,jsonb,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_tarjeta_archivo_trazable(varchar,varchar,date,varchar,uuid,jsonb,text) TO authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_trazabilidad_validar(bigint) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_tarjeta_archivo_valido', 'f_private_compensacion_tarjeta_storage', 'f_post_compensacion_tarjeta_archivo_sustento', 'f_post_compensacion_tarjeta_archivo_trazable', 'f_private_compensacion_atc_trazabilidad_validar')
ORDER BY n.nspname, p.proname;
