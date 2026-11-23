CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_cierre_reabrir(p_id_periodo bigint, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_cierre public.tb_compensacion_cierre%ROWTYPE;
  v_motivo text := NULLIF(TRIM(p_motivo), '');
BEGIN
  IF v_motivo IS NULL THEN
    RAISE EXCEPTION 'El motivo de reapertura es obligatorio';
  END IF;

  v_contexto := public.f_private_compensacion_validar_periodo(
    p_id_periodo,
    'CIERRES',
    'CERRAR',
    ARRAY['CERRADO']::character varying[],
    true,
    true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_cierre
  FROM public.tb_compensacion_cierre
  WHERE id_periodo = p_id_periodo
    AND estado_cierre = 'VIGENTE'
  FOR UPDATE;

  IF v_cierre.id IS NULL THEN
    RAISE EXCEPTION 'El periodo no tiene un cierre vigente';
  END IF;

  PERFORM 1
  FROM public.tb_compensacion_liquidacion l
  WHERE l.id_periodo = p_id_periodo
    AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA')
  FOR UPDATE;

  UPDATE public.tb_compensacion_evento ev
  SET estado_evento = 'APROBADO',
      fecha_actualizacion = now()
  WHERE ev.estado_evento = 'LIQUIDADO'
    AND EXISTS (
      SELECT 1
      FROM public.tb_compensacion_cierre_liquidacion cl
      JOIN public.tb_compensacion_liquidacion_detalle d
        ON d.id_liquidacion = cl.id_liquidacion
      WHERE cl.id_cierre = v_cierre.id
        AND d.id_evento = ev.id
    );

  UPDATE public.tb_compensacion_ajuste a
  SET estado_ajuste = 'APROBADO',
      fecha_actualizacion = now()
  WHERE a.estado_ajuste = 'APLICADO'
    AND EXISTS (
      SELECT 1
      FROM public.tb_compensacion_cierre_liquidacion cl
      JOIN public.tb_compensacion_liquidacion_detalle d
        ON d.id_liquidacion = cl.id_liquidacion
      WHERE cl.id_cierre = v_cierre.id
        AND d.tipo_origen = 'AJUSTE'
        AND d.clave_origen = 'AJUSTE:' || a.id
    );

  UPDATE public.tb_compensacion_cierre
  SET estado_cierre = 'REVERTIDO',
      motivo_reapertura = v_motivo,
      id_usuario_revierte = v_id_actor,
      fecha_reversion = now()
  WHERE id = v_cierre.id;

  UPDATE public.tb_compensacion_periodo
  SET estado_periodo = 'REABIERTO',
      fecha_aprobacion = NULL,
      fecha_cierre = NULL,
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id_periodo;

  RETURN jsonb_build_object(
    'id_periodo', p_id_periodo,
    'id_cierre_revertido', v_cierre.id,
    'numero_version_revertida', v_cierre.numero_version,
    'estado_periodo', 'REABIERTO',
    'motivo', v_motivo,
    'mensaje', 'Periodo reabierto; el snapshot anterior permanece auditable'
  );
END;
$function$
