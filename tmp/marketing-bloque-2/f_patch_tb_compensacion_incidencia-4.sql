CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_incidencia(p_id bigint, p_titulo character varying DEFAULT NULL::character varying, p_motivo text DEFAULT NULL::text, p_evidencia jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_estado character varying;
BEGIN
  v_contexto := public.f_private_compensacion_incidencia_validar_alcance(
    p_id, 'EDITAR', true
  );
  SELECT estado_evento INTO v_estado
  FROM public.tb_compensacion_evento WHERE id = p_id;

  IF v_estado <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se pueden editar incidencias en borrador';
  END IF;

  IF p_motivo IS NOT NULL AND NULLIF(TRIM(p_motivo), '') IS NULL THEN
    RAISE EXCEPTION 'El motivo no puede estar vacio';
  END IF;

  IF p_evidencia IS NOT NULL AND jsonb_typeof(p_evidencia) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia debe ser un arreglo JSON';
  END IF;

  UPDATE public.tb_compensacion_evento
  SET titulo = CASE
        WHEN p_titulo IS NULL THEN titulo
        ELSE COALESCE(NULLIF(TRIM(p_titulo), ''), titulo)
      END,
      descripcion = CASE
        WHEN p_motivo IS NULL THEN descripcion
        ELSE TRIM(p_motivo)
      END,
      evidencia = COALESCE(p_evidencia, evidencia),
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT to_jsonb(ev)
    FROM public.tb_compensacion_evento ev
    WHERE ev.id = p_id
  );
END;
$function$
