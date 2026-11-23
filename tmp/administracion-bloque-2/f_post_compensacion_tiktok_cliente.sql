CREATE OR REPLACE FUNCTION public.f_post_compensacion_tiktok_cliente(p_documento text, p_nombre text, p_tipo_documento bigint, p_celular text, p_id_comunidad bigint, p_evidencia jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; usuario bigint; cliente jsonb; tipo bigint; col bigint; sede bigint; evento bigint;
BEGIN
 ctx:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','REGISTRAR');
 usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
 col:=(ctx->>'id_colaborador')::bigint;
 IF col IS NULL THEN RAISE EXCEPTION 'No tienes colaborador activo'; END IF;
 IF p_evidencia->>'tipo' IS DISTINCT FROM 'IMAGEN_TIKTOK' OR p_evidencia->>'bucket' IS DISTINCT FROM 'compensaciones-tiktok-live'
   OR NOT coalesce(public.f_private_compensacion_tiktok_storage('SUBIR',p_evidencia->>'path'),false)
   OR NOT EXISTS(SELECT 1 FROM storage.objects o WHERE o.bucket_id=p_evidencia->>'bucket' AND o.name=p_evidencia->>'path'
     AND o.metadata->>'mimetype' IN('image/jpeg','image/png','image/webp')
     AND (o.metadata->>'size')::numeric BETWEEN 1 AND 5242880) THEN
   RAISE EXCEPTION 'Adjunta una captura de evidencia propia de TikTok Live (hasta 5 MB)'; END IF;
 SELECT t.id INTO tipo FROM public.tb_compensacion_evento_tipo t JOIN public.tb_estado e ON e.id=t.id_estado
   WHERE t.codigo='TIKTOK_LIVE' AND upper(btrim(e.nombre))='ACTIVO';
 IF tipo IS NULL THEN RAISE EXCEPTION 'TikTok Live no disponible'; END IF;
 SELECT a.id_sucursal INTO sede FROM public.tb_compensacion_asignacion a JOIN public.tb_estado e ON e.id=a.id_estado
   WHERE a.id_colaborador=col AND upper(btrim(e.nombre))='ACTIVO'
     AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
   ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
 IF sede IS NULL THEN RAISE EXCEPTION 'No tienes asignación vigente'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=usuario AND id_rol=6) THEN
  cliente:=public.f_private_compensacion_marketing_cliente_crear(p_documento,p_nombre,p_tipo_documento,p_celular,p_id_comunidad);
 ELSE cliente:=public.f_post_compensacion_cliente_nuevo(p_documento,p_nombre,p_tipo_documento,p_celular,p_id_comunidad); END IF;
 INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,datos,evidencia,estado_evento,id_usuario_registra)
 VALUES(tipo,col,sede,(cliente->>'fecha_registro')::timestamptz,date_trunc('month',(cliente->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date,
   'CLIENTE','TIKTOK_REGISTRO:'||(cliente->>'id'),'Registro TikTok Live',jsonb_build_object('flujo','TIKTOK_CLIENTE_NUEVO_7_DIAS'),jsonb_build_array(p_evidencia),'PENDIENTE',usuario) RETURNING id INTO evento;
 INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_cliente,id_usuario)
   VALUES(evento,'CLIENTE',(cliente->>'id')::bigint,usuario);
 RETURN cliente||jsonb_build_object('id_evento',evento);
END;
$function$
