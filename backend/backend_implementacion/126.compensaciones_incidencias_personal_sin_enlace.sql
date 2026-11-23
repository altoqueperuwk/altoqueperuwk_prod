-- 126. Uniforme e Indisciplina de Jefatura sin enlace de evidencia obligatorio. Aplicar despues de SQL125.
-- Reutiliza la excepcion de evidencia de SQL112 para los eventos con solicitud_jefatura_personal.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_caza_errores_sin_evidencia(p_id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento e
    WHERE e.id=p_id AND e.datos->>'flujo'='CAZA_ERRORES_V1'
      AND EXISTS (
        SELECT 1 FROM public.tb_compensacion_evento o
        WHERE o.datos->>'flujo'='CAZA_ERRORES_V1'
          AND o.datos->>'ruta_captura' IN (
            '/compensaciones/auditoria-activa/mal-flujo-safetypay',
            '/compensaciones/auditoria-activa/conversacion-proceso',
            '/compensaciones/auditoria-activa/error-registro'
          ) AND (o.id=e.id OR EXISTS (
            SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v
            WHERE v.id_evento_origen=o.id AND v.id_evento_consecuencia=e.id
          ))
      )
  ) OR EXISTS (
    -- Uniforme e Indisciplina registrados por Jefatura tampoco exigen enlace.
    SELECT 1 FROM public.tb_compensacion_evento e
    WHERE e.id=p_id AND e.datos ? 'solicitud_jefatura_personal'
  );
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_caza_errores_sin_evidencia(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_jefatura_incidencia_personal(
  p_id_responsable bigint, p_id_penalidad_tipo bigint, p_concepto character varying,
  p_fecha_evento timestamptz, p_motivo text, p_evidencia jsonb, p_clave uuid,
  p_enviar boolean DEFAULT true
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE
  ctx jsonb; actor bigint; tipo bigint; clave text; solicitud jsonb; evento public.tb_compensacion_evento%ROWTYPE;
  resultado jsonb;
BEGIN
  ctx:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');
  actor:=(ctx->>'id_usuario')::bigint;
  IF NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=3 AND NOT coalesce(flag_super_admin,false)) THEN
    RAISE EXCEPTION 'Este registro corresponde exclusivamente a Jefatura';
  END IF;
  IF p_clave IS NULL OR p_concepto IS NULL OR p_concepto NOT IN('UNIFORME','INDISCIPLINA')
    OR p_fecha_evento IS NULL OR nullif(btrim(p_motivo),'') IS NULL THEN
    RAISE EXCEPTION 'Clave, concepto, fecha y motivo obligatorios';
  END IF;
  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia)<>'array' THEN RAISE EXCEPTION 'Evidencia invalida'; END IF;
  IF NOT public.f_private_compensacion_equipo_visible(ctx,p_id_responsable,(p_fecha_evento AT TIME ZONE 'America/Lima')::date,false) THEN
    RAISE EXCEPTION 'El responsable no pertenece a su equipo vigente';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_penalidad_tipo WHERE id=p_id_penalidad_tipo AND upper(codigo) LIKE '%'||p_concepto||'%') THEN
    RAISE EXCEPTION 'La penalidad no corresponde al concepto';
  END IF;
  clave:='JEFATURA_PERSONAL:'||actor::text||':'||p_clave::text;
  solicitud:=jsonb_build_object('responsable',p_id_responsable,'penalidad',p_id_penalidad_tipo,'concepto',p_concepto,
    'fecha',extract(epoch from p_fecha_evento),'motivo',btrim(p_motivo),'evidencia',p_evidencia);
  PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
  SELECT * INTO evento FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=clave AND id_usuario_registra=actor FOR UPDATE;
  IF evento.id IS NOT NULL THEN
    IF evento.datos->'solicitud_jefatura_personal' IS DISTINCT FROM solicitud THEN
      RAISE EXCEPTION 'La clave ya pertenece a otro contenido; consulta el reporte registrado';
    END IF;
  ELSE
    SELECT t.id INTO tipo FROM public.tb_compensacion_evento_tipo t JOIN public.tb_estado e ON e.id=t.id_estado
      WHERE t.codigo='REPORTE_PENALIDAD' AND upper(btrim(e.nombre))='ACTIVO' ORDER BY t.id LIMIT 1;
    IF tipo IS NULL THEN RAISE EXCEPTION 'El reporte personal no esta habilitado'; END IF;
    resultado:=public.f_post_tb_compensacion_incidencia(tipo,p_id_penalidad_tipo,p_id_responsable,p_fecha_evento,
      btrim(p_motivo),(ctx->>'id_colaborador')::bigint,NULL,p_evidencia,'[]'::jsonb,clave,'MANUAL');
    UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('solicitud_jefatura_personal',solicitud)
      WHERE id=(resultado->>'id')::bigint RETURNING * INTO evento;
  END IF;
  IF coalesce(p_enviar,true) AND evento.estado_evento='BORRADOR' THEN
    PERFORM public.f_post_tb_compensacion_incidencia_enviar(evento.id,NULL);
    SELECT * INTO evento FROM public.tb_compensacion_evento WHERE id=evento.id;
  END IF;
  RETURN jsonb_build_object('id',evento.id,'estado_evento',evento.estado_evento);
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_jefatura_incidencia_personal(bigint,bigint,character varying,timestamptz,text,jsonb,uuid,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_jefatura_incidencia_personal(bigint,bigint,character varying,timestamptz,text,jsonb,uuid,boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_jefatura_incidencia_personal(bigint,bigint,character varying,timestamptz,text,jsonb,uuid,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_jefatura_incidencia_personal(bigint,bigint,character varying,timestamptz,text,jsonb,uuid,boolean) TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
