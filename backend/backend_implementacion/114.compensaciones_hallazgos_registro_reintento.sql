-- SQL114. Posterior a SQL113. Corrige alta de comision en borrador y reenvio idempotente.
-- Sin cambios de tablas, restricciones, tarifas ni permisos. El historial inicia en ENVIADO.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_caza_errores(
  p_ruta text,
  p_id_tipo_evento bigint,
  p_id_penalidad_tipo bigint,
  p_id_colaborador_responsable bigint,
  p_fecha_evento timestamptz,
  p_motivo text,
  p_titulo text,
  p_evidencia jsonb,
  p_referencias jsonb,
  p_clave_origen text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,auth
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_usuario bigint;
  v_id_colaborador bigint;
  v_codigo text;
  v_codigos text[];
  v_id_cliente bigint;
  v_documento text;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_resultado jsonb;
  v_id_evento bigint;
  v_id_comision bigint;
BEGIN
  IF p_ruta NOT IN(
    '/compensaciones/mal-flujo-safetypay',
    '/compensaciones/conversacion-al-aire',
    '/compensaciones/error-registro-codigo'
  ) THEN RAISE EXCEPTION 'La opcion de Caza de Errores no es valida'; END IF;

  v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');
  IF (v_contexto->>'alcance')<>'SEDE' THEN RAISE EXCEPTION 'Solo Jefatura puede registrar Caza de Errores'; END IF;
  v_id_usuario:=(v_contexto->>'id_usuario')::bigint;
  v_id_colaborador:=(v_contexto->>'id_colaborador')::bigint;
  IF NOT EXISTS(
    SELECT 1 FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_id_usuario AND pm.ruta=p_ruta
  ) THEN RAISE EXCEPTION 'No tiene permiso para esta opcion de registro'; END IF;

  v_codigos:=CASE p_ruta
    WHEN '/compensaciones/mal-flujo-safetypay' THEN ARRAY['ATC_MAL_FLUJO']::text[]
    WHEN '/compensaciones/conversacion-al-aire' THEN ARRAY['ATC_ABANDONO_CHAT','ATC_PROCESO_AIRE']::text[]
    WHEN '/compensaciones/error-registro-codigo' THEN ARRAY['ATC_ERROR_DATOS','ATC_ERROR_REGISTRO']::text[]
  END;
  SELECT pt.codigo INTO v_codigo
  FROM public.tb_compensacion_penalidad_tipo pt
  JOIN public.tb_estado ep ON ep.id=pt.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
  WHERE pt.id=p_id_penalidad_tipo AND pt.codigo=ANY(v_codigos) AND pt.monto_bono_reportante IS NOT NULL;
  IF v_codigo IS NULL THEN RAISE EXCEPTION 'El concepto no corresponde a la opcion o fecha seleccionada'; END IF;

  SELECT t.* INTO v_tipo FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado et ON et.id=t.id_estado AND upper(btrim(et.nombre))='ACTIVO'
  WHERE t.id=p_id_tipo_evento AND t.codigo='AUDITORIA_ACTIVA';
  IF v_tipo.id IS NULL THEN RAISE EXCEPTION 'El reporte debe ser de Auditoria Activa'; END IF;

  IF jsonb_typeof(p_referencias)<>'array' THEN RAISE EXCEPTION 'Debe incluir la referencia validada del cliente'; END IF;
  SELECT nullif(r->>'id_cliente','')::bigint, nullif(btrim(r->>'identificador_externo'),'')
    INTO v_id_cliente,v_documento
  FROM jsonb_array_elements(p_referencias) r
  WHERE r->>'tipo_referencia'='CLIENTE' LIMIT 1;
  IF v_id_cliente IS NULL OR v_documento !~ '^[0-9]{8}$' OR NOT EXISTS(
    SELECT 1 FROM public.tb_cliente c JOIN public.tb_estado ec ON ec.id=c.id_estado
    WHERE c.id=v_id_cliente AND c.numero_documento=v_documento AND upper(btrim(ec.nombre))='ACTIVO'
  ) THEN RAISE EXCEPTION 'El DNI debe pertenecer a un cliente registrado y activo'; END IF;
  IF p_fecha_evento IS NULL OR coalesce(length(btrim(p_motivo)),0)<5
     OR coalesce(length(btrim(p_titulo)),0)=0 OR coalesce(length(btrim(p_clave_origen)),0)=0 THEN
    RAISE EXCEPTION 'Completa observaciones, fecha y clave del reporte';
  END IF;
  -- Concepto, observaciones y Notas sustentan la captura; adjuntos opcionales.
  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia)<>'array' THEN
    RAISE EXCEPTION 'La evidencia debe ser un arreglo JSON';
  END IF;
  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,p_id_colaborador_responsable,(p_fecha_evento AT TIME ZONE 'America/Lima')::date,false)
     OR p_id_colaborador_responsable=v_id_colaborador THEN
    RAISE EXCEPTION 'Selecciona un colaborador ATC vigente de tu sede';
  END IF;

  SELECT * INTO v_penalidad FROM public.tb_compensacion_penalidad_tipo WHERE id=p_id_penalidad_tipo;
  v_resultado:=public.f_post_tb_compensacion_incidencia(
    p_id_tipo_evento,p_id_penalidad_tipo,p_id_colaborador_responsable,p_fecha_evento,p_motivo,
    v_id_colaborador,p_titulo::varchar,p_evidencia,p_referencias,p_clave_origen::varchar,'MANUAL'
  );
  v_id_evento:=(v_resultado->>'id')::bigint;
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=v_id_evento FOR UPDATE;
  UPDATE public.tb_compensacion_evento
  SET datos=datos||jsonb_build_object(
    'flujo','CAZA_ERRORES_V1','ruta_captura',p_ruta,'codigo_concepto',v_codigo,
    'penalidad_tipo_snapshot',coalesce(datos->'penalidad_tipo_snapshot','{}'::jsonb)||jsonb_build_object('monto_bono_reportante',0)
  )
  WHERE id=v_id_evento;

  -- La comisión es una decisión administrativa y un evento económico independiente.
  IF coalesce(v_penalidad.monto_bono_reportante,0)>0 AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v
    WHERE v.id_evento_origen=v_id_evento AND v.tipo_consecuencia='COMISION_JEFE'
  ) THEN
    INSERT INTO public.tb_compensacion_evento(
      id_tipo_evento,id_colaborador_beneficiario,id_colaborador_responsable,
      id_sucursal_origen,id_sucursal_responsable,id_penalidad_tipo,
      fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,
      estado_evento,id_usuario_registra
    ) VALUES(
      v_evento.id_tipo_evento,v_id_colaborador,v_id_colaborador,
      v_evento.id_sucursal_origen,v_evento.id_sucursal_responsable,v_penalidad.id,
      v_evento.fecha_evento,v_evento.periodo_imputacion,'MANUAL','CAZA_COMISION:'||v_id_evento::text,
      'Comisión de Auditoría Activa','Comisión prevista por el hallazgo '||v_id_evento::text,
      jsonb_build_object('flujo','CAZA_ERRORES_V1','consecuencia','COMISION_JEFE','id_evento_origen',v_id_evento,
        'penalidad_tipo_snapshot',to_jsonb(v_penalidad)||jsonb_build_object(
          'codigo','COMISION_AUDITORIA_ACTIVA','nombre','Comisión de Auditoría Activa',
          'monto_referencia',0,'monto_bono_reportante',v_penalidad.monto_bono_reportante,'requiere_respuesta',false)),
      v_evento.evidencia,'BORRADOR',v_id_usuario
    ) RETURNING id INTO v_id_comision;
    INSERT INTO public.tb_compensacion_caza_errores_vinculo(
      id_evento_origen,id_evento_consecuencia,tipo_consecuencia,id_usuario_registra
    ) VALUES(v_id_evento,v_id_comision,'COMISION_JEFE',v_id_usuario);
    -- El borrador no es una decision de revision; ENVIADO se registra al enviar.
  END IF;
  RETURN v_resultado;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_caza_errores_enviar(p_ruta text,p_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,auth
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_usuario bigint;
  v_codigo text;
  v_codigo_evento text;
  v_resultado jsonb;
  v_hijo bigint;
  v_paso integer;
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');
  v_id_usuario:=(v_contexto->>'id_usuario')::bigint;
  IF p_ruta NOT IN('/compensaciones/mal-flujo-safetypay','/compensaciones/conversacion-al-aire','/compensaciones/error-registro-codigo')
     OR NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
       JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
       WHERE pu.id_usuario=v_id_usuario AND pm.ruta=p_ruta) THEN
    RAISE EXCEPTION 'No tiene permiso para enviar esta opcion';
  END IF;
  -- Orden de bloqueo compartido: periodo antes que evento.
  PERFORM public.f_private_compensacion_incidencia_validar_alcance(p_id,'REGISTRAR',true);
  SELECT pt.codigo,te.codigo INTO v_codigo,v_codigo_evento
  FROM public.tb_compensacion_evento ev
  JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
  JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
  WHERE ev.id=p_id AND ev.id_usuario_registra=v_id_usuario AND ev.estado_evento IN('BORRADOR','PENDIENTE')
  FOR UPDATE OF ev;
  IF v_codigo_evento IS DISTINCT FROM 'AUDITORIA_ACTIVA' THEN RAISE EXCEPTION 'El borrador no corresponde a un hallazgo propio de Caza de Errores'; END IF;
  IF NOT ((p_ruta='/compensaciones/mal-flujo-safetypay' AND v_codigo='ATC_MAL_FLUJO')
      OR (p_ruta='/compensaciones/conversacion-al-aire' AND v_codigo IN('ATC_ABANDONO_CHAT','ATC_PROCESO_AIRE'))
      OR (p_ruta='/compensaciones/error-registro-codigo' AND v_codigo IN('ATC_ERROR_DATOS','ATC_ERROR_REGISTRO'))) THEN
    RAISE EXCEPTION 'El concepto del borrador no corresponde a esta ruta';
  END IF;
  v_resultado:=public.f_post_tb_compensacion_incidencia_enviar(p_id,NULL);
  SELECT id_evento_consecuencia INTO v_hijo FROM public.tb_compensacion_caza_errores_vinculo
    WHERE id_evento_origen=p_id AND tipo_consecuencia='COMISION_JEFE';
  IF v_hijo IS NOT NULL THEN
    UPDATE public.tb_compensacion_evento SET estado_evento='PENDIENTE',fecha_actualizacion=now() WHERE id=v_hijo AND estado_evento='BORRADOR';
    -- Un reintento sobre PENDIENTE no agrega otro paso ENVIADO.
    IF FOUND THEN
    SELECT coalesce(max(numero_paso),0)+1 INTO v_paso FROM public.tb_compensacion_evento_revision WHERE id_evento=v_hijo;
    INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,id_usuario_revisor,datos_decision)
    VALUES(v_hijo,v_paso,'REPORTE','ENVIADO',v_id_usuario,jsonb_build_object('id_evento_origen',p_id,'tipo_consecuencia','COMISION_JEFE'));
    END IF;
  END IF;
  RETURN v_resultado;
END;
$function$;

NOTIFY pgrst,'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
 pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_post_compensacion_caza_errores','f_post_compensacion_caza_errores_enviar')
ORDER BY n.nspname,p.proname;
