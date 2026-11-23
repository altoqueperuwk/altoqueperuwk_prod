CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_evento(p_id bigint, p_titulo character varying DEFAULT NULL::character varying, p_descripcion text DEFAULT NULL::text, p_datos jsonb DEFAULT NULL::jsonb, p_evidencia jsonb DEFAULT NULL::jsonb, p_periodo_imputacion date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id, 'EDITAR', true
  );

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;

  IF v_evento.estado_evento <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se pueden editar eventos en borrador';
  END IF;

  IF p_datos IS NOT NULL AND jsonb_typeof(p_datos) <> 'object' THEN
    RAISE EXCEPTION 'Los datos deben enviarse como un objeto JSON';
  END IF;

  IF p_evidencia IS NOT NULL AND jsonb_typeof(p_evidencia) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia debe enviarse como un arreglo JSON';
  END IF;

  UPDATE public.tb_compensacion_evento
  SET titulo = CASE WHEN p_titulo IS NULL THEN titulo ELSE NULLIF(TRIM(p_titulo), '') END,
      descripcion = CASE WHEN p_descripcion IS NULL THEN descripcion ELSE NULLIF(TRIM(p_descripcion), '') END,
      datos = COALESCE(p_datos, datos),
      evidencia = COALESCE(p_evidencia, evidencia),
      periodo_imputacion = COALESCE(p_periodo_imputacion, periodo_imputacion),
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (SELECT to_jsonb(ev) FROM public.tb_compensacion_evento ev WHERE ev.id = p_id);
END;
$function$
