-- Instalar junto con las funciones afectadas de 27, despues del motor 30.
-- Sin BD remota, DDL de tablas ni modificacion de pagos/liquidaciones historicas.
BEGIN;

-- No instalar sobre un resolver que todavia paga por aprobar solamente.
DO $contrato$
DECLARE f regprocedure:=to_regprocedure('public.f_post_tb_compensacion_evento_resolver(bigint,character varying,text,numeric,numeric)');
BEGIN
  IF f IS NULL OR strpos(pg_get_functiondef(f),'innovacion_aprobacion')=0
    OR strpos(pg_get_functiondef(f),'f_private_compensacion_innovacion_comprobada')=0
    OR strpos(pg_get_functiondef(f),'innovacion_economia')=0 THEN
    RAISE EXCEPTION 'Instale las funciones de Innovacion actualizadas de 27 junto con 77';
  END IF;
END;
$contrato$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_innovacion_actor(
  p_evento public.tb_compensacion_evento, p_contexto jsonb, p_accion varchar
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE
  actor bigint := (p_contexto->>'id_usuario')::bigint;
  colaborador bigint := (p_contexto->>'id_colaborador')::bigint;
BEGIN
  IF actor IS NULL THEN RAISE EXCEPTION 'Identidad no valida'; END IF;
  IF upper(p_accion)='CONSULTAR' AND NOT COALESCE((p_contexto->>'es_super_admin')::boolean,false)
    AND (colaborador IS NULL OR p_evento.id_colaborador_beneficiario IS DISTINCT FROM colaborador) THEN
    RAISE EXCEPTION 'Solo puede consultar sus propias propuestas';
  END IF;
  IF upper(p_accion) IN ('APROBAR','REGISTRAR') THEN
    IF NULLIF(btrim(p_evento.titulo),'') IS NULL OR NULLIF(btrim(p_evento.descripcion),'') IS NULL THEN
      RAISE EXCEPTION 'La propuesta requiere titulo y descripcion';
    END IF;
  END IF;
  IF upper(p_accion) IN ('APROBAR','REVISAR') THEN
    IF NOT COALESCE((p_contexto->>'es_super_admin')::boolean,false) THEN
      RAISE EXCEPTION 'Solo Administracion puede evaluar la implementacion';
    END IF;
    IF actor=p_evento.id_usuario_registra OR EXISTS (
      SELECT 1 FROM public.tb_compensacion_colaborador c
      WHERE c.id IN (p_evento.id_colaborador_beneficiario,p_evento.id_colaborador_responsable) AND c.id_usuario=actor
    ) THEN RAISE EXCEPTION 'Se requiere un revisor independiente'; END IF;
  ELSIF upper(p_accion) IN ('REGISTRAR','EDITAR','ANULAR') THEN
    IF colaborador IS NULL OR p_evento.id_colaborador_beneficiario IS DISTINCT FROM colaborador
      OR p_evento.id_usuario_registra IS DISTINCT FROM actor THEN
      RAISE EXCEPTION 'Solo puede modificar su propia propuesta';
    END IF;
  END IF;
  IF upper(p_accion)<>'CONSULTAR' AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=p_evento.periodo_imputacion
      AND estado_periodo IN ('APROBADO','CERRADO')
  ) THEN RAISE EXCEPTION 'El periodo esta bloqueado; corresponde un ajuste auditado'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_innovacion_comprobada(p_id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public,pg_temp AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento e
    JOIN public.tb_compensacion_evento_revision r ON r.id_evento=e.id AND r.etapa='IMPLEMENTACION'
      AND r.decision='APROBADO' AND r.datos_decision=e.criterios_validacion_snapshot->'innovacion_implementacion'
    WHERE e.id=p_id AND r.id_usuario_revisor<>e.id_usuario_registra
      AND NOT EXISTS (SELECT 1 FROM public.tb_compensacion_colaborador c
        WHERE c.id IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable) AND c.id_usuario=r.id_usuario_revisor)
      AND r.datos_decision->>'politica'='INNOVACION_IMPLEMENTADA_V1'
      AND NULLIF(btrim(r.datos_decision->>'evidencia'),'') IS NOT NULL
      AND NULLIF(btrim(r.datos_decision->>'motivo'),'') IS NOT NULL
      AND NULLIF(r.datos_decision->>'fecha','') IS NOT NULL
      AND r.datos_decision->>'id_usuario'=r.id_usuario_revisor::text
  );
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_innovacion_distinta(p_id bigint)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE e public.tb_compensacion_evento%ROWTYPE; huella text;
BEGIN
  SELECT * INTO STRICT e FROM public.tb_compensacion_evento WHERE id=p_id;
  IF NULLIF(btrim(e.titulo),'') IS NULL OR NULLIF(btrim(e.descripcion),'') IS NULL THEN
    RAISE EXCEPTION 'La propuesta requiere titulo y descripcion';
  END IF;
  huella:=lower(regexp_replace(btrim(e.titulo)||' '||btrim(e.descripcion),'[[:space:]]+',' ','g'));
  -- Una misma idea no se paga de nuevo en otro periodo o mediante otra solicitud.
  PERFORM pg_advisory_xact_lock(hashtextextended('innovacion:'||huella,0));
  IF EXISTS (SELECT 1 FROM public.tb_compensacion_evento otra
    JOIN public.tb_compensacion_evento_tipo t ON t.id=otra.id_tipo_evento AND t.codigo='PROPUESTA_INNOVACION'
    WHERE otra.id<>p_id AND otra.estado_evento IN('APROBADO','LIQUIDADO')
      AND (otra.importe_aprobado>0 OR public.f_private_compensacion_innovacion_comprobada(otra.id))
      AND lower(regexp_replace(btrim(otra.titulo)||' '||btrim(otra.descripcion),'[[:space:]]+',' ','g'))=huella
  ) THEN RAISE EXCEPTION 'La misma idea ya tiene un bono reconocido'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_innovacion_implementacion(p_id bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE ctx jsonb; e public.tb_compensacion_evento%ROWTYPE; independiente boolean;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'CONSULTAR',false);
  SELECT * INTO STRICT e FROM public.tb_compensacion_evento WHERE id=p_id;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento AND codigo='PROPUESTA_INNOVACION') THEN
    RAISE EXCEPTION 'No corresponde a una propuesta de innovacion';
  END IF;
  independiente:=(ctx->>'id_usuario')::bigint<>e.id_usuario_registra AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_colaborador WHERE id IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable)
      AND id_usuario=(ctx->>'id_usuario')::bigint);
  RETURN jsonb_build_object('version',e.fecha_actualizacion,
    'comprobada',public.f_private_compensacion_innovacion_comprobada(p_id),
    'constancia',e.criterios_validacion_snapshot->'innovacion_implementacion',
    'economia',e.criterios_validacion_snapshot->'innovacion_economia',
    'puede_revisar',COALESCE((ctx->>'es_super_admin')::boolean,false) AND independiente,
    'bloqueado',e.estado_evento='LIQUIDADO' OR EXISTS(SELECT 1 FROM public.tb_compensacion_periodo
      WHERE periodo=e.periodo_imputacion AND estado_periodo IN('APROBADO','CERRADO')));
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_innovacion_implementar(
  p_id bigint, p_version timestamptz, p_fecha date, p_evidencia text, p_motivo text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
DECLARE ctx jsonb; e public.tb_compensacion_evento%ROWTYPE; prueba jsonb; resultado jsonb;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'APROBAR',true);
  SELECT * INTO STRICT e FROM public.tb_compensacion_evento WHERE id=p_id;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento AND codigo='PROPUESTA_INNOVACION') THEN
    RAISE EXCEPTION 'No corresponde a una propuesta de innovacion';
  END IF;
  PERFORM public.f_private_compensacion_innovacion_actor(e,ctx,'APROBAR');
  IF e.estado_evento<>'APROBADO' THEN RAISE EXCEPTION 'Primero debe aprobarse la propuesta'; END IF;
  IF p_fecha IS NULL OR p_fecha<(e.fecha_evento AT TIME ZONE 'America/Lima')::date
    OR p_fecha>(clock_timestamp() AT TIME ZONE 'America/Lima')::date THEN
    RAISE EXCEPTION 'Indique una fecha de implementacion valida';
  END IF;
  IF NULLIF(btrim(p_evidencia),'') IS NULL OR NULLIF(btrim(p_motivo),'') IS NULL THEN
    RAISE EXCEPTION 'La implementacion requiere evidencia y motivo';
  END IF;
  -- Reintento exacto: devuelve el mismo resultado sin crear otra revision ni bono.
  IF public.f_private_compensacion_innovacion_comprobada(p_id) THEN
    prueba:=e.criterios_validacion_snapshot->'innovacion_implementacion';
    IF prueba->>'fecha'=p_fecha::text AND prueba->>'evidencia'=btrim(p_evidencia)
      AND prueba->>'motivo'=btrim(p_motivo) AND prueba->>'id_usuario'=ctx->>'id_usuario' THEN
      RETURN jsonb_build_object('id',p_id,'importe_aprobado',e.importe_aprobado,'comprobada',true,
        'economia',e.criterios_validacion_snapshot->'innovacion_economia');
    END IF;
    RAISE EXCEPTION 'La implementacion ya fue comprobada; no se puede sobrescribir';
  END IF;
  IF p_version IS NULL OR p_version IS DISTINCT FROM e.fecha_actualizacion THEN
    RAISE EXCEPTION 'La propuesta cambio; vuelva a abrir el detalle';
  END IF;
  prueba:=jsonb_build_object('politica','INNOVACION_IMPLEMENTADA_V1','fecha',p_fecha,
    'evidencia',btrim(p_evidencia),'motivo',btrim(p_motivo),'id_usuario',(ctx->>'id_usuario')::bigint,
    'fecha_revision',clock_timestamp());
  INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
    SELECT p_id,COALESCE(MAX(numero_paso),0)+1,'IMPLEMENTACION','APROBADO',btrim(p_motivo),
      (ctx->>'id_usuario')::bigint,prueba FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
  UPDATE public.tb_compensacion_evento SET criterios_validacion_snapshot=criterios_validacion_snapshot ||
    jsonb_build_object('innovacion_implementacion',prueba),
    evidencia=evidencia || jsonb_build_array(jsonb_build_object('tipo','IMPLEMENTACION_INNOVACION','descripcion',btrim(p_evidencia),'fecha',p_fecha)),
    estado_evento='PENDIENTE' WHERE id=p_id;
  -- Reutiliza tarifa, regla, tope de Jefatura y auditoria del resolver existente.
  resultado:=public.f_post_tb_compensacion_evento_resolver(p_id,'APROBADO',p_motivo,0,1);
  -- El resolver valida la regla y aplica sus topes. Cero/parcial no deshace la
  -- constancia real ni autoriza completar el premio mediante otra solicitud.
  RETURN resultado || jsonb_build_object('comprobada',true,'economia',
    (SELECT criterios_validacion_snapshot->'innovacion_economia' FROM public.tb_compensacion_evento WHERE id=p_id));
END;
$$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_innovacion_actor(public.tb_compensacion_evento,jsonb,varchar),
 public.f_private_compensacion_innovacion_comprobada(bigint),public.f_private_compensacion_innovacion_distinta(bigint),
 public.f_get_compensacion_innovacion_implementacion(bigint),
 public.f_post_compensacion_innovacion_implementar(bigint,timestamptz,date,text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_innovacion_implementacion(bigint),
 public.f_post_compensacion_innovacion_implementar(bigint,timestamptz,date,text,text) TO authenticated;

-- Adaptador verificable: una unica condicion en el CTE existente, sin copiar el motor.
DO $adaptador$
DECLARE f regprocedure:=to_regprocedure('public.f_private_compensacion_liquidacion_simular(bigint,bigint)');
  definicion text;
  anterior text:=$anterior$WHERE te.categoria NOT IN ('PENALIDAD', 'AUDITORIA_PAGO')$anterior$;
  condicion text:=$condicion$AND (te.codigo<>'PROPUESTA_INNOVACION' OR public.f_private_compensacion_innovacion_comprobada(ev.id))$condicion$;
BEGIN
  IF f IS NULL THEN RAISE EXCEPTION 'Instale primero el motor 30'; END IF;
  definicion:=pg_get_functiondef(f);
  IF strpos(definicion,condicion)>0 THEN RETURN; END IF;
  IF (length(definicion)-length(replace(definicion,anterior,'')))/length(anterior)<>1
    OR strpos(definicion,'detalle_eventos AS (')=0
    OR strpos(definicion,'''importe aprobado del evento''')=0
    OR strpos(definicion,'ev.criterios_validacion_snapshot')=0 THEN
    RAISE EXCEPTION 'Contrato del motor desconocido: revisar adaptador de Innovacion';
  END IF;
  EXECUTE replace(definicion,anterior,anterior||E'\n    '||condicion);
END;
$adaptador$;
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_innovacion_actor','f_private_compensacion_innovacion_comprobada',
 'f_private_compensacion_innovacion_distinta','f_get_compensacion_innovacion_implementacion',
 'f_post_compensacion_innovacion_implementar','f_private_compensacion_liquidacion_simular')
ORDER BY n.nspname,p.proname;
