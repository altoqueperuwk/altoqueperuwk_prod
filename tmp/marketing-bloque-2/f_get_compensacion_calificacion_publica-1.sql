CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificacion_publica(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE resultado jsonb;
BEGIN
  IF p_token IS NULL OR p_token !~ '^[a-f0-9]{64}$' THEN RAISE EXCEPTION 'Enlace no disponible'; END IF;
  SELECT jsonb_build_object('asesor',c.nombre_completo,'sede',s.nombre,
    'politica',coalesce(t.configuracion->'validez_calificacion',
      '{"dni_obligatorio":true,"comentario_obligatorio":false,"asesor_obligatorio":true}'::jsonb)) INTO resultado
  FROM public.tb_compensacion_calificacion_enlace l
  JOIN public.tb_compensacion_colaborador c ON c.id=l.id_colaborador
  JOIN public.tb_estado ce ON ce.id=c.id_estado AND upper(btrim(ce.nombre))='ACTIVO'
  JOIN public.tb_usuario u ON u.id=c.id_usuario
  JOIN public.tb_estado ue ON ue.id=u.id_estado AND upper(btrim(ue.nombre))='ACTIVO'
  JOIN LATERAL (SELECT a.id_sucursal FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ae ON ae.id=a.id_estado AND upper(btrim(ae.nombre))='ACTIVO'
    WHERE a.id_colaborador=c.id AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1) a ON true
  JOIN public.tb_sucursal s ON s.id=a.id_sucursal
  JOIN public.tb_compensacion_evento_tipo t ON t.codigo='CALIFICACION_PRESENCIAL'
  JOIN public.tb_estado te ON te.id=t.id_estado AND upper(btrim(te.nombre))='ACTIVO'
  WHERE l.token_hash=sha256(convert_to(p_token,'UTF8')) AND l.fecha_revocacion IS NULL AND l.fecha_expiracion>now()
    AND c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
    AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date);
  IF resultado IS NULL THEN RAISE EXCEPTION 'Enlace no disponible'; END IF;
  RETURN resultado;
END;
$function$
