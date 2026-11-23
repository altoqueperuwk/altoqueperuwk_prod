-- Ejecutar después de 27. No concede INSERT público sobre tablas de negocio.
BEGIN;

CREATE TABLE IF NOT EXISTS public.tb_compensacion_calificacion_enlace (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
  token_hash bytea NOT NULL UNIQUE,
  id_usuario_genera bigint NOT NULL REFERENCES public.tb_usuario(id),
  fecha_creacion timestamptz NOT NULL DEFAULT now(),
  fecha_revocacion timestamptz,
  fecha_expiracion timestamptz NOT NULL DEFAULT now() + interval '1 year'
);
-- Recuperación del enlace propio: columna privada, sin SELECT directo para clientes.
-- Los enlaces anteriores (solo hash) se reemplazan una vez al abrir Mi enlace y QR.
ALTER TABLE public.tb_compensacion_calificacion_enlace ADD COLUMN IF NOT EXISTS token_value text
  CHECK (token_value IS NULL OR (token_value ~ '^[a-f0-9]{64}$'
    AND sha256(convert_to(token_value,'UTF8'))=token_hash));
CREATE UNIQUE INDEX IF NOT EXISTS ux_calificacion_enlace_activo
  ON public.tb_compensacion_calificacion_enlace(id_colaborador) WHERE fecha_revocacion IS NULL;
ALTER TABLE public.tb_compensacion_calificacion_enlace ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tb_compensacion_calificacion_enlace FROM PUBLIC, anon, authenticated;

CREATE TABLE IF NOT EXISTS public.tb_compensacion_calificacion_envio (
  id_enlace bigint NOT NULL REFERENCES public.tb_compensacion_calificacion_enlace(id),
  clave uuid NOT NULL,
  contenido_hash bytea NOT NULL,
  id_evento bigint NOT NULL UNIQUE REFERENCES public.tb_compensacion_evento(id),
  fecha_registro timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(id_enlace, clave)
);
ALTER TABLE public.tb_compensacion_calificacion_envio ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tb_compensacion_calificacion_envio FROM PUBLIC, anon, authenticated;

-- Presupuesto global por enlace (persistente, serializado con el enlace).
CREATE INDEX IF NOT EXISTS ix_calificacion_envio_fecha
  ON public.tb_compensacion_calificacion_envio(id_enlace, fecha_registro);

CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificacion_asesores()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,pg_temp
AS $$
DECLARE ctx jsonb;
BEGIN
  ctx := public.f_private_compensacion_contexto('CALIFICACIONES','REGISTRAR');
  RETURN COALESCE((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre_completo,'sede',s.nombre) ORDER BY c.nombre_completo)
    FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    JOIN public.tb_usuario u ON u.id=c.id_usuario
    JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN LATERAL (SELECT a.id_sucursal FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado ae ON ae.id=a.id_estado AND upper(btrim(ae.nombre))='ACTIVO'
      WHERE a.id_colaborador=c.id AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1) a ON true
    JOIN public.tb_sucursal s ON s.id=a.id_sucursal
    WHERE c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
      AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date)
      AND (ctx->>'alcance'='GLOBAL' OR (ctx->>'alcance'='PROPIO' AND c.id=(ctx->>'id_colaborador')::bigint)
        OR (ctx->>'alcance'='SEDE' AND a.id_sucursal=(ctx->>'id_sucursal_alcance')::bigint))), '[]'::jsonb);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_calificacion_enlace(p_id_colaborador bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp
AS $$
DECLARE ctx jsonb; token text;
BEGIN
  ctx := public.f_private_compensacion_contexto('CALIFICACIONES','REGISTRAR');
  -- Bloqueo por persona: dos generaciones concurrentes no dejan dos enlaces activos.
  PERFORM 1 FROM public.tb_compensacion_colaborador WHERE id=p_id_colaborador FOR UPDATE;
  IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(public.f_get_compensacion_calificacion_asesores()) a
    WHERE (a->>'id')::bigint=p_id_colaborador) THEN
    RAISE EXCEPTION 'Colaborador no disponible en su alcance';
  END IF;
  -- No distribuir un QR que promete registrar sin configuración de compensación.
  PERFORM public.f_private_compensacion_evento_tarifa_registro(
    (SELECT id FROM public.tb_compensacion_evento_tipo WHERE codigo='CALIFICACION_PRESENCIAL'),p_id_colaborador,now());
  token := replace(gen_random_uuid()::text || gen_random_uuid()::text,'-','');
  UPDATE public.tb_compensacion_calificacion_enlace SET fecha_revocacion=now()
    WHERE id_colaborador=p_id_colaborador AND fecha_revocacion IS NULL;
  INSERT INTO public.tb_compensacion_calificacion_enlace(id_colaborador,token_hash,token_value,id_usuario_genera)
    VALUES(p_id_colaborador,sha256(convert_to(token,'UTF8')),token,(ctx->>'id_usuario')::bigint);
  RETURN jsonb_build_object('token',token);
END;
$$;

-- Autorización propia independiente de EVIDENCIAS: no permite elegir otra persona.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_calificacion_propia()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public,pg_temp
AS $$
  SELECT jsonb_build_object('id_colaborador',c.id,'id_usuario',u.id,'asesor',c.nombre_completo,'sede',s.nombre)
  FROM public.tb_usuario u
  JOIN public.tb_estado ue ON ue.id=u.id_estado AND upper(btrim(ue.nombre))='ACTIVO'
  JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
  JOIN public.tb_estado ce ON ce.id=c.id_estado AND upper(btrim(ce.nombre))='ACTIVO'
  JOIN LATERAL (SELECT a.id_cargo,a.id_sucursal FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ae ON ae.id=a.id_estado AND upper(btrim(ae.nombre))='ACTIVO'
    WHERE a.id_colaborador=c.id AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1) a ON true
  JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo IN('ATENCION_CLIENTE','JEFE_TIENDA')
  JOIN public.tb_estado cae ON cae.id=ca.id_estado AND upper(btrim(cae.nombre))='ACTIVO'
  JOIN public.tb_sucursal s ON s.id=a.id_sucursal
  WHERE u.auth_user_id=auth.uid() AND c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
    AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date);
$$;

-- Consulta sin escrituras para decidir si mostrar el menú.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificacion_propia_contexto()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public,pg_temp
AS $$
  SELECT public.f_private_compensacion_calificacion_propia()-'id_colaborador'-'id_usuario';
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_calificacion_propia(p_regenerar boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp
AS $$
DECLARE ctx jsonb; enlace public.tb_compensacion_calificacion_enlace%ROWTYPE; token text;
BEGIN
  ctx:=public.f_private_compensacion_calificacion_propia();
  IF ctx IS NULL THEN RAISE EXCEPTION 'Solo asesores activos de Atención al Cliente pueden acceder a su enlace'; END IF;
  PERFORM 1 FROM public.tb_compensacion_colaborador WHERE id=(ctx->>'id_colaborador')::bigint FOR UPDATE;
  ctx:=public.f_private_compensacion_calificacion_propia();
  IF ctx IS NULL THEN RAISE EXCEPTION 'Asesor no disponible'; END IF;
  SELECT * INTO enlace FROM public.tb_compensacion_calificacion_enlace
    WHERE id_colaborador=(ctx->>'id_colaborador')::bigint AND fecha_revocacion IS NULL;
  IF coalesce(p_regenerar,false) OR enlace.id IS NULL OR enlace.fecha_expiracion<=now() OR enlace.token_value IS NULL THEN
    token:=replace(gen_random_uuid()::text||gen_random_uuid()::text,'-','');
    UPDATE public.tb_compensacion_calificacion_enlace SET fecha_revocacion=now()
      WHERE id_colaborador=(ctx->>'id_colaborador')::bigint AND fecha_revocacion IS NULL;
    INSERT INTO public.tb_compensacion_calificacion_enlace(id_colaborador,token_hash,token_value,id_usuario_genera)
      VALUES((ctx->>'id_colaborador')::bigint,sha256(convert_to(token,'UTF8')),token,(ctx->>'id_usuario')::bigint)
      RETURNING * INTO enlace;
  END IF;
  RETURN (ctx-'id_colaborador'-'id_usuario')||jsonb_build_object('token',enlace.token_value,'expira',enlace.fecha_expiracion);
END;
$$;

-- Solo el servidor puede resolver tokens. La respuesta nunca expone IDs ni datos laborales.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificacion_publica(p_token text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,pg_temp
AS $$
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
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_calificacion_publica(
  p_token text,p_clave uuid,p_estrellas integer,p_dni text,p_comentario text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp
AS $$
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
  SELECT id INTO tipo FROM public.tb_compensacion_evento_tipo WHERE codigo='CALIFICACION_PRESENCIAL';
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
$$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_calificacion_asesores() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_calificacion_propia() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_calificacion_propia_contexto() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_calificacion_propia(boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_calificacion_propia_contexto() TO authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_calificacion_propia(boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_calificacion_enlace(bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_calificacion_publica(text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_calificacion_publica(text,uuid,integer,text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_calificacion_asesores() TO authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_calificacion_enlace(bigint) TO authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_calificacion_publica(text) TO service_role;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_calificacion_publica(text,uuid,integer,text,text) TO service_role;
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_get_compensacion_calificacion_asesores','f_post_compensacion_calificacion_enlace',
  'f_private_compensacion_calificacion_propia','f_get_compensacion_calificacion_propia_contexto','f_post_compensacion_calificacion_propia',
  'f_get_compensacion_calificacion_publica','f_post_compensacion_calificacion_publica')
ORDER BY n.nspname,p.proname;

-- Inventario de firmas afectadas por Jefatura; no ejecuta DROP.
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_private_compensacion_calificacion_propia') ORDER BY n.nspname,p.proname;
