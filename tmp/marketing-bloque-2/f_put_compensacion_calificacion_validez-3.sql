CREATE OR REPLACE FUNCTION public.f_put_compensacion_calificacion_validez(p_dni_obligatorio boolean, p_comentario_obligatorio boolean, p_asesor_obligatorio boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_contexto jsonb; v_policy jsonb;
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('CONFIGURACION','CONFIGURAR');
  IF p_dni_obligatorio IS NULL OR p_comentario_obligatorio IS NULL OR p_asesor_obligatorio IS NULL THEN
    RAISE EXCEPTION 'Indica los tres requisitos de validez';
  END IF;
  v_policy:=jsonb_build_object('dni_obligatorio',p_dni_obligatorio,
    'comentario_obligatorio',p_comentario_obligatorio,'asesor_obligatorio',p_asesor_obligatorio);
  UPDATE public.tb_compensacion_evento_tipo SET configuracion=configuracion||jsonb_build_object('validez_calificacion',v_policy),
    id_usuario=(v_contexto->>'id_usuario')::bigint,fecha_actualizacion=now()
    WHERE codigo='CALIFICACION_PRESENCIAL';
  IF NOT FOUND THEN RAISE EXCEPTION 'No está habilitada la calificación presencial'; END IF;
  RETURN v_policy;
END;
$function$
