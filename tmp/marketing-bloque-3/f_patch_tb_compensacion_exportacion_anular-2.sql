CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_exportacion_anular(p_id_exportacion bigint, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_exportacion public.tb_compensacion_exportacion%ROWTYPE;
  v_contexto jsonb;
  v_id_usuario bigint;
  v_alcance text;
BEGIN
  SELECT * INTO v_exportacion
  FROM public.tb_compensacion_exportacion
  WHERE id = p_id_exportacion
  FOR UPDATE;

  IF v_exportacion.id IS NULL THEN
    RAISE EXCEPTION 'La exportacion no existe';
  END IF;
  IF BTRIM(COALESCE(p_motivo, '')) = '' THEN
    RAISE EXCEPTION 'El motivo de anulacion es obligatorio';
  END IF;

  v_contexto := public.f_private_compensacion_reporte_contexto(
    v_exportacion.id_periodo,
    'EDITAR',
    NULLIF(v_exportacion.filtros ->> 'id_sucursal', '')::bigint,
    NULLIF(v_exportacion.filtros ->> 'id_colaborador', '')::bigint
  );
  v_id_usuario := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';

  IF v_alcance <> 'GLOBAL' AND v_exportacion.id_usuario <> v_id_usuario THEN
    RAISE EXCEPTION 'Solo puede anular sus propias exportaciones';
  END IF;
  IF v_exportacion.estado_exportacion = 'ANULADA' THEN
    RETURN to_jsonb(v_exportacion) || jsonb_build_object('actualizado', false);
  END IF;

  UPDATE public.tb_compensacion_exportacion
  SET estado_exportacion = 'ANULADA',
      id_usuario_anula = v_id_usuario,
      fecha_anulacion = now(),
      motivo_anulacion = BTRIM(p_motivo)
  WHERE id = p_id_exportacion
  RETURNING * INTO v_exportacion;

  RETURN to_jsonb(v_exportacion) || jsonb_build_object('actualizado', true);
END;
$function$
