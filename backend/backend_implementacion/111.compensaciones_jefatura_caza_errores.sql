-- SQL111: accesos y captura de Caza de Errores para Jefatura.
-- Aplicar despues de SQL110. No crea permisos para roles fuera de Jefatura.

CREATE TABLE IF NOT EXISTS public.tb_compensacion_caza_errores_vinculo (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_evento_origen bigint NOT NULL REFERENCES public.tb_compensacion_evento(id),
  id_evento_consecuencia bigint NOT NULL REFERENCES public.tb_compensacion_evento(id),
  tipo_consecuencia varchar(30) NOT NULL CHECK (tipo_consecuencia IN ('COMISION_JEFE','PENALIDAD_JEFE')),
  id_usuario_registra bigint NOT NULL REFERENCES public.tb_usuario(id),
  fecha_registro timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT tb_compensacion_caza_errores_vinculo_uk UNIQUE(id_evento_origen,tipo_consecuencia),
  CONSTRAINT tb_compensacion_caza_errores_consecuencia_uk UNIQUE(id_evento_consecuencia),
  CONSTRAINT tb_compensacion_caza_errores_distinto_ck CHECK (id_evento_origen<>id_evento_consecuencia)
);
CREATE INDEX IF NOT EXISTS idx_compensacion_caza_errores_origen
  ON public.tb_compensacion_caza_errores_vinculo(id_evento_origen,tipo_consecuencia);
ALTER TABLE public.tb_compensacion_caza_errores_vinculo ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tb_compensacion_caza_errores_vinculo FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_jefatura_ruta_permitida(p_ruta text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
SET search_path TO 'pg_catalog'
AS $function$
  SELECT coalesce(p_ruta NOT LIKE '/compensaciones/%' OR p_ruta=ANY(ARRAY[
    '/compensaciones/resumen','/compensaciones/colaboradores','/compensaciones/asistencia','/compensaciones/calificaciones',
    '/compensaciones/llamadas','/compensaciones/atenciones','/compensaciones/referidos','/compensaciones/auditoria-activa',
    '/compensaciones/auditoria-activa/mal-flujo-safetypay','/compensaciones/auditoria-activa/conversacion-proceso',
    '/compensaciones/auditoria-activa/error-registro',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/tiktok_live'
  ]::text[]),false);
$function$;

DO $$
DECLARE
  v_admin bigint;
  v_estado_activo bigint;
  v_padre bigint;
  v_menu bigint;
  v_jefe record;
  v_item record;
BEGIN
  SELECT u.id INTO v_admin
  FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  WHERE u.auth_user_id=auth.uid() AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))
  LIMIT 1;
  IF v_admin IS NULL THEN RAISE EXCEPTION 'SQL111 requiere una sesion administrativa activa'; END IF;

  SELECT id INTO v_estado_activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1;
  SELECT id,id_padre INTO v_menu,v_padre FROM public.tb_permiso_menu WHERE ruta='/compensaciones/auditoria-activa' ORDER BY id LIMIT 1;
  IF v_estado_activo IS NULL OR v_menu IS NULL THEN
    RAISE EXCEPTION 'Debe existir Auditoria Activa y el estado ACTIVO antes de aplicar SQL111';
  END IF;

  FOR v_item IN SELECT * FROM (VALUES
    ('Mal Flujo SafetyPay','/compensaciones/auditoria-activa/mal-flujo-safetypay','activity',10),
    ('Conversación / Proceso al Aire','/compensaciones/auditoria-activa/conversacion-proceso','activity',20),
    ('Error en Registro Manual o Código','/compensaciones/auditoria-activa/error-registro','activity',30)
  ) AS x(nombre,ruta,icono,orden)
  LOOP
    SELECT id INTO v_menu FROM public.tb_permiso_menu WHERE ruta=v_item.ruta ORDER BY id LIMIT 1;
    IF v_menu IS NULL THEN
      INSERT INTO public.tb_permiso_menu(nombre,id_padre,ruta,icono,orden,id_estado,id_usuario)
      VALUES(v_item.nombre,v_padre,v_item.ruta,v_item.icono,v_item.orden,v_estado_activo,v_admin)
      RETURNING id INTO v_menu;
    ELSE
      UPDATE public.tb_permiso_menu SET nombre=v_item.nombre,id_padre=v_padre,icono=v_item.icono,
        orden=v_item.orden,id_estado=v_estado_activo,id_usuario=v_admin WHERE id=v_menu;
    END IF;
  END LOOP;

  -- Cada acceso queda como permiso independiente para jefes con Auditoria Activa vigente.
  FOR v_jefe IN
    SELECT DISTINCT u.id
    FROM public.tb_usuario u
    JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    WHERE u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false)
      AND EXISTS(
        SELECT 1 FROM public.tb_permiso_usuario pu
        JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
        JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
        WHERE pu.id_usuario=u.id AND pm.ruta='/compensaciones/auditoria-activa'
      )
  LOOP
    FOR v_item IN SELECT id,ruta FROM public.tb_permiso_menu
      WHERE ruta IN('/compensaciones/auditoria-activa/mal-flujo-safetypay',
        '/compensaciones/auditoria-activa/conversacion-proceso','/compensaciones/auditoria-activa/error-registro')
    LOOP
      IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu
        JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
        WHERE pu.id_usuario=v_jefe.id AND pu.id_permiso_menu=v_item.id) THEN
        PERFORM public.f_post_tb_permiso_usuario(v_jefe.id,v_item.id,v_estado_activo,v_admin);
      END IF;
    END LOOP;
  END LOOP;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_caza_errores(
  p_ruta text,
  p_id_tipo_evento bigint,
  p_id_penalidad_tipo bigint,
  p_id_colaborador_responsable bigint,
  p_fecha_evento timestamptz,
  p_motivo text,
  p_titulo text,
  p_evidencia jsonb,
  p_referencias jsonb,
  p_clave_origen text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,auth
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_usuario bigint;
  v_id_colaborador bigint;
  v_codigo text;
  v_codigos text[];
  v_id_cliente bigint;
  v_documento text;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_resultado jsonb;
  v_id_evento bigint;
  v_id_comision bigint;
  v_numero_paso integer;
BEGIN
  IF p_ruta NOT IN(
    '/compensaciones/auditoria-activa/mal-flujo-safetypay',
    '/compensaciones/auditoria-activa/conversacion-proceso',
    '/compensaciones/auditoria-activa/error-registro'
  ) THEN RAISE EXCEPTION 'La opcion de Caza de Errores no es valida'; END IF;

  v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');
  IF (v_contexto->>'alcance')<>'SEDE' THEN RAISE EXCEPTION 'Solo Jefatura puede registrar Caza de Errores'; END IF;
  v_id_usuario:=(v_contexto->>'id_usuario')::bigint;
  v_id_colaborador:=(v_contexto->>'id_colaborador')::bigint;
  IF NOT EXISTS(
    SELECT 1 FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_id_usuario AND pm.ruta=p_ruta
  ) THEN RAISE EXCEPTION 'No tiene permiso para esta opcion de registro'; END IF;

  v_codigos:=CASE p_ruta
    WHEN '/compensaciones/auditoria-activa/mal-flujo-safetypay' THEN ARRAY['ATC_MAL_FLUJO']::text[]
    WHEN '/compensaciones/auditoria-activa/conversacion-proceso' THEN ARRAY['ATC_ABANDONO_CHAT','ATC_PROCESO_AIRE']::text[]
    WHEN '/compensaciones/auditoria-activa/error-registro' THEN ARRAY['ATC_ERROR_DATOS','ATC_ERROR_REGISTRO']::text[]
  END;
  SELECT pt.codigo INTO v_codigo
  FROM public.tb_compensacion_penalidad_tipo pt
  JOIN public.tb_estado ep ON ep.id=pt.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
  WHERE pt.id=p_id_penalidad_tipo AND pt.codigo=ANY(v_codigos) AND pt.monto_bono_reportante IS NOT NULL;
  IF v_codigo IS NULL THEN RAISE EXCEPTION 'El concepto no corresponde a la opcion o fecha seleccionada'; END IF;

  SELECT t.* INTO v_tipo FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado et ON et.id=t.id_estado AND upper(btrim(et.nombre))='ACTIVO'
  WHERE t.id=p_id_tipo_evento AND t.codigo='AUDITORIA_ACTIVA';
  IF v_tipo.id IS NULL THEN RAISE EXCEPTION 'El reporte debe ser de Auditoria Activa'; END IF;

  IF jsonb_typeof(p_referencias)<>'array' THEN RAISE EXCEPTION 'Debe incluir la referencia validada del cliente'; END IF;
  SELECT nullif(r->>'id_cliente','')::bigint, nullif(btrim(r->>'identificador_externo'),'')
    INTO v_id_cliente,v_documento
  FROM jsonb_array_elements(p_referencias) r
  WHERE r->>'tipo_referencia'='CLIENTE' LIMIT 1;
  IF v_id_cliente IS NULL OR v_documento !~ '^[0-9]{8}$' OR NOT EXISTS(
    SELECT 1 FROM public.tb_cliente c JOIN public.tb_estado ec ON ec.id=c.id_estado
    WHERE c.id=v_id_cliente AND c.numero_documento=v_documento AND upper(btrim(ec.nombre))='ACTIVO'
  ) THEN RAISE EXCEPTION 'El DNI debe pertenecer a un cliente registrado y activo'; END IF;
  IF p_fecha_evento IS NULL OR coalesce(length(btrim(p_motivo)),0)<5
     OR coalesce(length(btrim(p_titulo)),0)=0 OR coalesce(length(btrim(p_clave_origen)),0)=0 THEN
    RAISE EXCEPTION 'Completa observaciones, fecha y clave del reporte';
  END IF;
  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia)<>'array' OR NOT EXISTS(
    SELECT 1 FROM jsonb_array_elements(p_evidencia) e WHERE e->>'url' ~ '^https://[^[:space:]]+$'
  ) THEN RAISE EXCEPTION 'Adjunta evidencia con un enlace HTTPS valido'; END IF;
  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,p_id_colaborador_responsable,(p_fecha_evento AT TIME ZONE 'America/Lima')::date,false)
     OR p_id_colaborador_responsable=v_id_colaborador THEN
    RAISE EXCEPTION 'Selecciona un colaborador ATC vigente de tu sede';
  END IF;

  SELECT * INTO v_penalidad FROM public.tb_compensacion_penalidad_tipo WHERE id=p_id_penalidad_tipo;
  v_resultado:=public.f_post_tb_compensacion_incidencia(
    p_id_tipo_evento,p_id_penalidad_tipo,p_id_colaborador_responsable,p_fecha_evento,p_motivo,
    v_id_colaborador,p_titulo::varchar,p_evidencia,p_referencias,p_clave_origen::varchar,'MANUAL'
  );
  v_id_evento:=(v_resultado->>'id')::bigint;
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=v_id_evento FOR UPDATE;
  UPDATE public.tb_compensacion_evento
  SET datos=datos||jsonb_build_object(
    'flujo','CAZA_ERRORES_V1','ruta_captura',p_ruta,'codigo_concepto',v_codigo,
    'penalidad_tipo_snapshot',coalesce(datos->'penalidad_tipo_snapshot','{}'::jsonb)||jsonb_build_object('monto_bono_reportante',0)
  )
  WHERE id=v_id_evento;

  -- La comisión es una decisión administrativa y un evento económico independiente.
  IF coalesce(v_penalidad.monto_bono_reportante,0)>0 AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v
    WHERE v.id_evento_origen=v_id_evento AND v.tipo_consecuencia='COMISION_JEFE'
  ) THEN
    INSERT INTO public.tb_compensacion_evento(
      id_tipo_evento,id_colaborador_beneficiario,id_colaborador_responsable,
      id_sucursal_origen,id_sucursal_responsable,id_penalidad_tipo,
      fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,
      estado_evento,id_usuario_registra
    ) VALUES(
      v_evento.id_tipo_evento,v_id_colaborador,v_id_colaborador,
      v_evento.id_sucursal_origen,v_evento.id_sucursal_responsable,v_penalidad.id,
      v_evento.fecha_evento,v_evento.periodo_imputacion,'MANUAL','CAZA_COMISION:'||v_id_evento::text,
      'Comisión de Auditoría Activa','Comisión prevista por el hallazgo '||v_id_evento::text,
      jsonb_build_object('flujo','CAZA_ERRORES_V1','consecuencia','COMISION_JEFE','id_evento_origen',v_id_evento,
        'penalidad_tipo_snapshot',to_jsonb(v_penalidad)||jsonb_build_object(
          'codigo','COMISION_AUDITORIA_ACTIVA','nombre','Comisión de Auditoría Activa',
          'monto_referencia',0,'monto_bono_reportante',v_penalidad.monto_bono_reportante,'requiere_respuesta',false)),
      v_evento.evidencia,'BORRADOR',v_id_usuario
    ) RETURNING id INTO v_id_comision;
    INSERT INTO public.tb_compensacion_caza_errores_vinculo(
      id_evento_origen,id_evento_consecuencia,tipo_consecuencia,id_usuario_registra
    ) VALUES(v_id_evento,v_id_comision,'COMISION_JEFE',v_id_usuario);
    SELECT coalesce(max(numero_paso),0)+1 INTO v_numero_paso
      FROM public.tb_compensacion_evento_revision WHERE id_evento=v_id_comision;
    INSERT INTO public.tb_compensacion_evento_revision(
      id_evento,numero_paso,etapa,decision,id_usuario_revisor,datos_decision
    ) VALUES(v_id_comision,v_numero_paso,'REPORTE','BORRADOR',v_id_usuario,
      jsonb_build_object('id_evento_origen',v_id_evento,'tipo_consecuencia','COMISION_JEFE'));
  END IF;
  RETURN v_resultado;
END;
$function$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_caza_errores(text,bigint,bigint,bigint,timestamptz,text,text,jsonb,jsonb,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_caza_errores(text,bigint,bigint,bigint,timestamptz,text,text,jsonb,jsonb,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_caza_errores_enviar(p_ruta text,p_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,auth
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_usuario bigint;
  v_codigo text;
  v_codigo_evento text;
  v_resultado jsonb;
  v_hijo bigint;
  v_paso integer;
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');
  v_id_usuario:=(v_contexto->>'id_usuario')::bigint;
  IF p_ruta NOT IN('/compensaciones/auditoria-activa/mal-flujo-safetypay','/compensaciones/auditoria-activa/conversacion-proceso','/compensaciones/auditoria-activa/error-registro')
     OR NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
       JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
       WHERE pu.id_usuario=v_id_usuario AND pm.ruta=p_ruta) THEN
    RAISE EXCEPTION 'No tiene permiso para enviar esta opcion';
  END IF;
  SELECT pt.codigo,te.codigo INTO v_codigo,v_codigo_evento
  FROM public.tb_compensacion_evento ev
  JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
  JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
  WHERE ev.id=p_id AND ev.id_usuario_registra=v_id_usuario AND ev.estado_evento='BORRADOR';
  IF v_codigo_evento IS DISTINCT FROM 'AUDITORIA_ACTIVA' THEN RAISE EXCEPTION 'El borrador no corresponde a un hallazgo propio de Caza de Errores'; END IF;
  IF NOT ((p_ruta='/compensaciones/auditoria-activa/mal-flujo-safetypay' AND v_codigo='ATC_MAL_FLUJO')
      OR (p_ruta='/compensaciones/auditoria-activa/conversacion-proceso' AND v_codigo IN('ATC_ABANDONO_CHAT','ATC_PROCESO_AIRE'))
      OR (p_ruta='/compensaciones/auditoria-activa/error-registro' AND v_codigo IN('ATC_ERROR_DATOS','ATC_ERROR_REGISTRO'))) THEN
    RAISE EXCEPTION 'El concepto del borrador no corresponde a esta ruta';
  END IF;
  v_resultado:=public.f_post_tb_compensacion_incidencia_enviar(p_id,NULL);
  SELECT id_evento_consecuencia INTO v_hijo FROM public.tb_compensacion_caza_errores_vinculo
    WHERE id_evento_origen=p_id AND tipo_consecuencia='COMISION_JEFE';
  IF v_hijo IS NOT NULL THEN
    UPDATE public.tb_compensacion_evento SET estado_evento='PENDIENTE',fecha_actualizacion=now() WHERE id=v_hijo AND estado_evento='BORRADOR';
    SELECT coalesce(max(numero_paso),0)+1 INTO v_paso FROM public.tb_compensacion_evento_revision WHERE id_evento=v_hijo;
    INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,id_usuario_revisor,datos_decision)
    VALUES(v_hijo,v_paso,'REPORTE','ENVIADO',v_id_usuario,jsonb_build_object('id_evento_origen',p_id,'tipo_consecuencia','COMISION_JEFE'));
  END IF;
  RETURN v_resultado;
END;
$function$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_caza_errores_enviar(text,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_caza_errores_enviar(text,bigint) TO authenticated;

-- Administracion puede vincular una penalidad propia de Jefatura al hallazgo;
-- queda como evento independiente y pendiente de decision administrativa.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_caza_errores_penalidad_jefe(
  p_id_evento_origen bigint,p_codigo_penalidad text,p_motivo text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,auth
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_usuario bigint;
  v_origen public.tb_compensacion_evento%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_id_evento bigint;
  v_paso integer;
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');
  v_id_usuario:=(v_contexto->>'id_usuario')::bigint;
  IF NOT EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.id=v_id_usuario AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))) THEN
    RAISE EXCEPTION 'Solo Administración puede vincular una penalidad de Jefatura';
  END IF;
  IF nullif(btrim(p_motivo),'') IS NULL OR length(btrim(p_motivo))<10 THEN
    RAISE EXCEPTION 'Explica por qué corresponde la penalidad de Jefatura (mínimo 10 caracteres)';
  END IF;
  SELECT * INTO v_origen FROM public.tb_compensacion_evento e
  WHERE e.id=p_id_evento_origen AND e.estado_evento IN('PENDIENTE','APROBADO')
    AND e.datos->>'flujo'='CAZA_ERRORES_V1' FOR UPDATE;
  IF v_origen.id IS NULL OR v_origen.id_colaborador_beneficiario IS NULL THEN
    RAISE EXCEPTION 'El hallazgo no tiene un Jefe de Sede reportante válido';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_caza_errores_vinculo v
    WHERE v.id_evento_origen=p_id_evento_origen AND v.tipo_consecuencia='PENALIDAD_JEFE') THEN
    RAISE EXCEPTION 'Este hallazgo ya tiene una penalidad de Jefatura vinculada';
  END IF;
  SELECT p.* INTO v_penalidad
  FROM public.tb_compensacion_asignacion a
  JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
  JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
  CROSS JOIN LATERAL public.f_private_compensacion_penalidades_fecha(a.id_plan,(v_origen.fecha_evento AT TIME ZONE 'America/Lima')::date) p
  WHERE a.id_colaborador=v_origen.id_colaborador_beneficiario
    AND a.fecha_inicio<=(v_origen.fecha_evento AT TIME ZONE 'America/Lima')::date
    AND (a.fecha_fin IS NULL OR a.fecha_fin>=(v_origen.fecha_evento AT TIME ZONE 'America/Lima')::date)
    AND p.codigo=p_codigo_penalidad
    AND p.codigo=ANY(ARRAY['JEFE_ERROR_SUPERVISION','JEFE_ABANDONO_SOLIDARIO','JEFE_QUEJA_TARDIA','JEFE_UNIFORME','JEFE_ERROR_CUADRO','JEFE_INDISCIPLINA']::text[])
  ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  IF v_penalidad.id IS NULL THEN RAISE EXCEPTION 'La penalidad no está configurada para la asignación vigente del Jefe'; END IF;

  INSERT INTO public.tb_compensacion_evento(
    id_tipo_evento,id_colaborador_beneficiario,id_colaborador_responsable,
    id_sucursal_origen,id_sucursal_responsable,id_penalidad_tipo,
    fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,
    estado_evento,id_usuario_registra
  ) VALUES(
    v_origen.id_tipo_evento,NULL,v_origen.id_colaborador_beneficiario,
    v_origen.id_sucursal_origen,v_origen.id_sucursal_origen,v_penalidad.id,
    v_origen.fecha_evento,v_origen.periodo_imputacion,'MANUAL','CAZA_PENALIDAD_JEFE:'||p_id_evento_origen::text,
    v_penalidad.nombre,btrim(p_motivo),
    jsonb_build_object('flujo','CAZA_ERRORES_V1','consecuencia','PENALIDAD_JEFE','id_evento_origen',p_id_evento_origen,
      'penalidad_tipo_snapshot',to_jsonb(v_penalidad)),v_origen.evidencia,'PENDIENTE',v_origen.id_usuario_registra
  ) RETURNING id INTO v_id_evento;
  INSERT INTO public.tb_compensacion_caza_errores_vinculo(
    id_evento_origen,id_evento_consecuencia,tipo_consecuencia,id_usuario_registra
  ) VALUES(p_id_evento_origen,v_id_evento,'PENALIDAD_JEFE',v_id_usuario);
  INSERT INTO public.tb_compensacion_evento_referencia(
    id_evento,tipo_referencia,id_cliente,id_operacion,identificador_externo,datos_snapshot,id_usuario
  ) SELECT v_id_evento,tipo_referencia,id_cliente,id_operacion,identificador_externo,datos_snapshot,v_id_usuario
    FROM public.tb_compensacion_evento_referencia WHERE id_evento=p_id_evento_origen;
  SELECT coalesce(max(numero_paso),0)+1 INTO v_paso FROM public.tb_compensacion_evento_revision WHERE id_evento=v_id_evento;
  INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,id_usuario_revisor,comentario,datos_decision)
  VALUES(v_id_evento,v_paso,'REPORTE','ENVIADO',v_id_usuario,btrim(p_motivo),
    jsonb_build_object('id_evento_origen',p_id_evento_origen,'tipo_consecuencia','PENALIDAD_JEFE'));
  RETURN jsonb_build_object('id',v_id_evento,'id_evento_origen',p_id_evento_origen,'estado_evento','PENDIENTE');
END;
$function$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_caza_errores_penalidad_jefe(bigint,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_caza_errores_penalidad_jefe(bigint,text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_caza_errores_consecuencias(p_id_evento_origen bigint)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path=public,auth
AS $function$
DECLARE v_contexto jsonb; v_actor bigint; v_colaborador bigint; v_admin boolean;
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','CONSULTAR');
  v_actor:=(v_contexto->>'id_usuario')::bigint;
  v_colaborador:=nullif(v_contexto->>'id_colaborador','')::bigint;
  v_admin:=coalesce((v_contexto->>'es_super_admin')::boolean,false);
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.id=p_id_evento_origen
    AND e.datos->>'flujo'='CAZA_ERRORES_V1'
    AND (v_admin OR e.id_usuario_registra=v_actor
      OR e.id_colaborador_beneficiario=v_colaborador OR e.id_colaborador_responsable=v_colaborador)) THEN
    RAISE EXCEPTION 'No tiene acceso a las consecuencias de este hallazgo';
  END IF;
  RETURN coalesce((SELECT jsonb_agg(jsonb_build_object('tipo',v.tipo_consecuencia,'id',e.id,'codigo',p.codigo,
    'concepto',CASE WHEN v.tipo_consecuencia='COMISION_JEFE' THEN 'Comisión de Auditoría Activa' ELSE p.nombre END,
    'estado',e.estado_evento,'importe_aprobado',CASE WHEN v.tipo_consecuencia='COMISION_JEFE'
      THEN (e.criterios_validacion_snapshot->>'importe_bono_reportante')::numeric ELSE e.importe_aprobado END) ORDER BY v.id)
    FROM public.tb_compensacion_caza_errores_vinculo v
    JOIN public.tb_compensacion_evento e ON e.id=v.id_evento_consecuencia
    JOIN public.tb_compensacion_penalidad_tipo p ON p.id=e.id_penalidad_tipo
    WHERE v.id_evento_origen=p_id_evento_origen
      AND (v_admin OR e.id_colaborador_beneficiario=v_colaborador OR e.id_colaborador_responsable=v_colaborador)),'[]'::jsonb);
END;
$function$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_caza_errores_consecuencias(bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_caza_errores_consecuencias(bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_caza_errores_personal()
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path=public,auth
AS $function$
DECLARE v_contexto jsonb; v_colaborador bigint;
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
  v_colaborador:=nullif(v_contexto->>'id_colaborador','')::bigint;
  IF v_colaborador IS NULL THEN RAISE EXCEPTION 'No se encontró la ficha del colaborador'; END IF;
  RETURN coalesce((SELECT jsonb_agg(jsonb_build_object(
    'id',h.id,'tipo_consecuencia',v.tipo_consecuencia,'concepto',CASE WHEN v.tipo_consecuencia='COMISION_JEFE' THEN 'Comisión de Auditoría Activa' ELSE p.nombre END,
    'concepto_origen',o.titulo,'fecha_evento',h.fecha_evento,'estado',h.estado_evento,
    'importe',CASE WHEN h.estado_evento IN('APROBADO','LIQUIDADO') THEN CASE WHEN v.tipo_consecuencia='COMISION_JEFE'
      THEN coalesce((h.criterios_validacion_snapshot->>'importe_bono_reportante')::numeric,0) ELSE h.importe_aprobado END ELSE NULL END,
    'id_evento_origen',o.id) ORDER BY h.fecha_evento DESC,h.id DESC)
    FROM public.tb_compensacion_caza_errores_vinculo v
    JOIN public.tb_compensacion_evento o ON o.id=v.id_evento_origen
    JOIN public.tb_compensacion_evento h ON h.id=v.id_evento_consecuencia
    JOIN public.tb_compensacion_penalidad_tipo p ON p.id=h.id_penalidad_tipo
    WHERE h.estado_evento<>'BORRADOR'
      AND (h.id_colaborador_beneficiario=v_colaborador OR h.id_colaborador_responsable=v_colaborador)),'[]'::jsonb);
END;
$function$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_caza_errores_personal() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_caza_errores_personal() TO authenticated;

NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_private_compensacion_jefatura_ruta_permitida','f_post_compensacion_caza_errores','f_post_compensacion_caza_errores_enviar','f_post_compensacion_caza_errores_penalidad_jefe','f_get_compensacion_caza_errores_consecuencias','f_get_compensacion_caza_errores_personal')
ORDER BY n.nspname,p.proname;
