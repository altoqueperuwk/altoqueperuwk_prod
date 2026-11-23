CREATE OR REPLACE FUNCTION public.f_post_compensacion_calificacion_publica(p_token text, p_clave uuid, p_estrellas integer, p_dni text, p_comentario text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
DECLARE l public.tb_compensacion_calificacion_enlace%ROWTYPE; previo public.tb_compensacion_calificacion_envio%ROWTYPE;
  info jsonb; huella bytea; tipo bigint; actor bigint; sede bigint; evento bigint; captura jsonb;
  fecha timestamptz:=now(); periodo date:=(date_trunc('month',now() AT TIME ZONE 'America/Lima'))::date;
BEGIN
  info:=public.f_get_compensacion_calificacion_publica(p_token);
  IF p_clave IS NULL OR p_estrellas IS NULL OR p_estrellas NOT BETWEEN 1 AND 5 THEN RAISE EXCEPTION 'Calificación inválida'; END IF;
  p_dni:=btrim(coalesce(p_dni,'')); p_comentario:=btrim(coalesce(p_comentario,''));
  IF length(p_comentario)>1000 OR (p_dni<>'' AND p_dni !~ '^[0-9]{8}$')
    OR (coalesce((info#>>'{politica,dni_obligatorio}')::boolean,true) AND p_dni='')
    OR (coalesce((info#>>'{politica,comentario_obligatorio}')::boolean,false) AND p_comentario='') THEN
    RAISE EXCEPTION 'Revisa el DNI y comentario';
  END IF;
  SELECT * INTO l FROM public.tb_compensacion_calificacion_enlace
    WHERE token_hash=sha256(convert_to(p_token,'UTF8')) FOR UPDATE;
  IF l.id IS NULL OR l.fecha_revocacion IS NOT NULL OR l.fecha_expiracion<=now() THEN
    RAISE EXCEPTION 'Enlace no disponible';
  END IF;
  -- Revalidar tras esperar un bloqueo: la regeneración puede haber revocado el enlace.
  info:=public.f_get_compensacion_calificacion_publica(p_token);
  huella:=sha256(convert_to(jsonb_build_array(p_estrellas,p_dni,p_comentario)::text,'UTF8'));
  SELECT * INTO previo FROM public.tb_compensacion_calificacion_envio WHERE id_enlace=l.id AND clave=p_clave;
  IF FOUND THEN
    IF previo.contenido_hash<>huella THEN RAISE EXCEPTION 'Identificador de envío reutilizado'; END IF;
    RETURN jsonb_build_object('recibido',true);
  END IF;
  IF (SELECT count(*) FROM public.tb_compensacion_calificacion_envio WHERE id_enlace=l.id
      AND fecha_registro>now()-interval '1 hour')>=60 THEN RAISE EXCEPTION 'Límite de envíos alcanzado'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo=date_trunc('month',fecha AT TIME ZONE 'America/Lima')::date AND pe.estado_periodo='CERRADO') THEN
    RAISE EXCEPTION 'El periodo está cerrado';
  END IF;
  SELECT id INTO tipo FROM public.tb_compensacion_evento_tipo WHERE codigo=CASE WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario
    WHERE c.id=l.id_colaborador AND u.id_rol=2) THEN 'REGISTRO_PRESENCIAL' ELSE 'CALIFICACION_PRESENCIAL' END;
  SELECT id_usuario INTO actor FROM public.tb_compensacion_colaborador WHERE id=l.id_colaborador;
  SELECT (public.f_private_compensacion_evento_tarifa_registro(tipo,l.id_colaborador,fecha)) INTO captura;
  SELECT id_sucursal INTO sede FROM public.tb_compensacion_asignacion WHERE id=(captura->>'id_asignacion_registro')::bigint;
  -- El usuario vinculado es el custodio interno, NO una sesión del cliente.
  -- El origen CLIENTE y los metadatos distinguen al autor externo del generador.
  INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_colaborador_responsable,
    id_sucursal_origen,id_sucursal_responsable,fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,
    descripcion,datos,evidencia,estado_evento,id_usuario_registra,criterios_validacion_snapshot)
  VALUES(tipo,l.id_colaborador,l.id_colaborador,sede,sede,fecha,periodo,'CLIENTE','CALIFICACION:'||l.id||':'||p_clave,
    'Calificación del cliente',nullif(p_comentario,''),jsonb_build_object('estrellas',p_estrellas,
      'cliente_documento',p_dni,'origen','FORMULARIO_PUBLICO','autor_externo',true,
      'id_enlace',l.id,'id_usuario_genera_enlace',l.id_usuario_genera),
    jsonb_build_array(jsonb_build_object('tipo','FORMULARIO_PUBLICO','fecha',fecha)),
    'PENDIENTE',actor,captura) RETURNING id INTO evento;
  INSERT INTO public.tb_compensacion_calificacion_envio(id_enlace,clave,contenido_hash,id_evento)
    VALUES(l.id,p_clave,huella,evento);
  RETURN jsonb_build_object('recibido',true);
END;
$function$
