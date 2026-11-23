CREATE OR REPLACE FUNCTION public.f_private_compensacion_innovacion_comprobada(p_id bigint)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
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
$function$
