CREATE OR REPLACE FUNCTION public.f_private_compensacion_innovacion_actor(p_evento tb_compensacion_evento, p_contexto jsonb, p_accion character varying)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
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
$function$
