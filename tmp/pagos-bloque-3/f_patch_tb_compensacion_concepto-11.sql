CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_concepto(p_id bigint, p_codigo character varying DEFAULT NULL::character varying, p_nombre character varying DEFAULT NULL::character varying, p_categoria character varying DEFAULT NULL::character varying, p_naturaleza character varying DEFAULT NULL::character varying, p_unidad character varying DEFAULT NULL::character varying, p_requiere_evidencia boolean DEFAULT NULL::boolean, p_requiere_aprobacion boolean DEFAULT NULL::boolean, p_permite_excepcion boolean DEFAULT NULL::boolean, p_orden integer DEFAULT NULL::integer, p_id_estado bigint DEFAULT NULL::bigint)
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

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_concepto WHERE id = p_id
  ) THEN
    RAISE EXCEPTION 'El concepto no existe';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM (
      SELECT r.id_plan_version
      FROM public.tb_compensacion_regla r
      WHERE r.id_concepto = p_id

      UNION ALL

      SELECT t.id_plan_version
      FROM public.tb_compensacion_penalidad_tipo t
      WHERE t.id_concepto_descuento = p_id
         OR t.id_concepto_bono_reportante = p_id
    ) uso
    JOIN public.tb_compensacion_plan_version pv
      ON pv.id = uso.id_plan_version
    WHERE pv.estado_version IN ('PUBLICADA', 'RETIRADA')
  ) THEN
    RAISE EXCEPTION 'No se puede editar un concepto utilizado por configuraciones publicadas';
  END IF;

  UPDATE public.tb_compensacion_concepto
  SET codigo = CASE WHEN p_codigo IS NULL THEN codigo ELSE UPPER(TRIM(p_codigo)) END,
      nombre = CASE WHEN p_nombre IS NULL THEN nombre ELSE TRIM(p_nombre) END,
      categoria = CASE WHEN p_categoria IS NULL THEN categoria ELSE UPPER(TRIM(p_categoria)) END,
      naturaleza = CASE WHEN p_naturaleza IS NULL THEN naturaleza ELSE UPPER(TRIM(p_naturaleza)) END,
      unidad = CASE WHEN p_unidad IS NULL THEN unidad ELSE UPPER(TRIM(p_unidad)) END,
      requiere_evidencia = COALESCE(p_requiere_evidencia, requiere_evidencia),
      requiere_aprobacion = COALESCE(p_requiere_aprobacion, requiere_aprobacion),
      permite_excepcion = COALESCE(p_permite_excepcion, permite_excepcion),
      orden = COALESCE(p_orden, orden),
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT to_jsonb(c)
    FROM public.tb_compensacion_concepto c
    WHERE c.id = p_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe un concepto con ese codigo';
END;
$function$
