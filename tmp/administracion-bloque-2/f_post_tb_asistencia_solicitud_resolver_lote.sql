CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_solicitud_resolver_lote(p_ids bigint[], p_decision character varying, p_motivo_resolucion text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_id bigint;
  v_resultados jsonb := '[]'::jsonb;
  v_total integer;
BEGIN
  IF p_ids IS NULL OR cardinality(p_ids) = 0 THEN
    RAISE EXCEPTION 'Debe seleccionar al menos una solicitud';
  END IF;

  IF cardinality(p_ids) > 100 THEN
    RAISE EXCEPTION 'Solo se pueden resolver hasta 100 solicitudes por lote';
  END IF;

  SELECT COUNT(DISTINCT id) INTO v_total
  FROM unnest(p_ids) AS ids(id);

  IF v_total <> cardinality(p_ids) THEN
    RAISE EXCEPTION 'La seleccion contiene solicitudes duplicadas';
  END IF;

  FOR v_id IN
    SELECT id
    FROM unnest(p_ids) AS solicitudes(id)
    ORDER BY id
  LOOP
    v_resultados := v_resultados || jsonb_build_array(
      public.f_post_tb_asistencia_solicitud_resolver(
        v_id,
        p_decision,
        p_motivo_resolucion
      )
    );
  END LOOP;

  RETURN jsonb_build_object(
    'total_resueltas', jsonb_array_length(v_resultados),
    'decision', UPPER(TRIM(p_decision)),
    'resultados', v_resultados
  );
END;
$function$
