CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_evento_tipo(p_id bigint, p_codigo character varying DEFAULT NULL::character varying, p_nombre character varying DEFAULT NULL::character varying, p_categoria character varying DEFAULT NULL::character varying, p_id_concepto bigint DEFAULT NULL::bigint, p_limpiar_concepto boolean DEFAULT false, p_requiere_beneficiario boolean DEFAULT NULL::boolean, p_requiere_responsable boolean DEFAULT NULL::boolean, p_requiere_cliente boolean DEFAULT NULL::boolean, p_requiere_operacion boolean DEFAULT NULL::boolean, p_configuracion jsonb DEFAULT NULL::jsonb, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF NOT EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id = p_id) THEN
    RAISE EXCEPTION 'El tipo de evento no existe';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento
    WHERE id_tipo_evento = p_id
      AND estado_evento IN ('PENDIENTE', 'APROBADO', 'LIQUIDADO')
  ) THEN
    RAISE EXCEPTION 'No se puede editar un tipo usado por eventos enviados o valorizados';
  END IF;

  IF p_configuracion IS NOT NULL AND jsonb_typeof(p_configuracion) <> 'object' THEN
    RAISE EXCEPTION 'La configuracion debe ser un objeto JSON';
  END IF;

  IF p_id_concepto IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_concepto WHERE id = p_id_concepto
  ) THEN
    RAISE EXCEPTION 'El concepto seleccionado no existe';
  END IF;

  UPDATE public.tb_compensacion_evento_tipo
  SET codigo = CASE WHEN p_codigo IS NULL THEN codigo ELSE UPPER(TRIM(p_codigo)) END,
      nombre = CASE WHEN p_nombre IS NULL THEN nombre ELSE TRIM(p_nombre) END,
      categoria = CASE WHEN p_categoria IS NULL THEN categoria ELSE UPPER(TRIM(p_categoria)) END,
      id_concepto = CASE
        WHEN COALESCE(p_limpiar_concepto, false) THEN NULL
        ELSE COALESCE(p_id_concepto, id_concepto)
      END,
      requiere_beneficiario = COALESCE(p_requiere_beneficiario, requiere_beneficiario),
      requiere_responsable = COALESCE(p_requiere_responsable, requiere_responsable),
      requiere_cliente = COALESCE(p_requiere_cliente, requiere_cliente),
      requiere_operacion = COALESCE(p_requiere_operacion, requiere_operacion),
      configuracion = COALESCE(p_configuracion, configuracion),
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (SELECT to_jsonb(t) FROM public.tb_compensacion_evento_tipo t WHERE t.id = p_id);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe un tipo de evento con ese codigo';
END;
$function$
