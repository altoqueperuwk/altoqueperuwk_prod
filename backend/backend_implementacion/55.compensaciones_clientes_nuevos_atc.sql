-- Registro nuevo y efectivizacion: reutiliza tb_cliente y la fuente economica de 30.
-- Dependencias: 02, 03, 44, 57 y 58 (instalar todo el bloque antes de consultar).
-- Estados calculados en vivo; no cambia tablas ni pagos.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_cliente_nuevo_usuario()
RETURNS bigint LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb;
BEGIN
  ctx:=public.f_private_compensacion_atencion_contexto();
  -- 44 valida sesion y permiso de Atenciones; aqui se limita el perfil de
  -- captura y se exige colaborador activo tambien para los consumidores 56/58.
  IF NOT coalesce((ctx->>'puede_registrar')::boolean,false) OR coalesce((ctx->>'es_admin')::boolean,false)
    OR NOT EXISTS (
      SELECT 1 FROM public.tb_usuario u
      JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
      JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
      WHERE u.id=(ctx->>'id_usuario')::bigint AND u.auth_user_id=auth.uid()
        AND NOT coalesce(u.flag_super_admin,false)
        AND (u.id_rol=4 OR (u.id_rol=3 AND EXISTS (
          SELECT 1 FROM public.tb_compensacion_asignacion a
          JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
          JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
          JOIN public.tb_estado ect ON ect.id=ca.id_estado AND upper(btrim(ect.nombre))='ACTIVO'
          WHERE a.id_colaborador=c.id
            AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
        )))
    ) THEN
    RAISE EXCEPTION 'Registro exclusivo de ATC o Jefe de Tienda con colaborador activo'; END IF;
  RETURN (ctx->>'id_usuario')::bigint;
END;
$$;

DROP FUNCTION IF EXISTS public.f_get_compensacion_cliente_nuevo_validar(text,bigint);
CREATE OR REPLACE FUNCTION public.f_get_compensacion_cliente_nuevo_validar(p_documento text,p_tipo_documento bigint DEFAULT 1,p_id_excluir bigint DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
BEGIN
  PERFORM public.f_private_compensacion_cliente_nuevo_usuario();
  IF p_id_excluir IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.tb_cliente WHERE id=p_id_excluir AND id_usuario=public.f_private_compensacion_cliente_nuevo_usuario()) THEN RAISE EXCEPTION 'Cliente no disponible'; END IF;
  IF p_tipo_documento NOT IN(1,2) OR p_tipo_documento IS NULL OR p_documento IS NULL
    OR (p_tipo_documento=1 AND p_documento !~ '^[0-9]{8}$') OR (p_tipo_documento=2 AND p_documento !~ '^[0-9]{9}$') THEN
    RAISE EXCEPTION 'Documento invalido'; END IF;
  RETURN jsonb_build_object('existe',
    EXISTS(SELECT 1 FROM public.tb_cliente WHERE tipo_documento=p_tipo_documento AND numero_documento=p_documento AND (p_id_excluir IS NULL OR id<>p_id_excluir))
    OR EXISTS(SELECT 1 FROM public.tb_cliente_his WHERE tipo_documento=p_tipo_documento AND numero_documento=p_documento AND (p_id_excluir IS NULL OR id<>p_id_excluir))
    -- Operaciones anteriores sin cliente maestro tambien prueban historia.
    -- El contrato DNI8/CE9 permite determinar el tipo de este snapshot legacy.
    OR EXISTS(SELECT 1 FROM public.tb_operacion_proceso o
      WHERE regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g')=p_documento
        AND (p_id_excluir IS NULL OR o.id_cliente IS DISTINCT FROM p_id_excluir)));
END;
$$;

DROP FUNCTION IF EXISTS public.f_post_compensacion_cliente_nuevo(text,text,bigint,text);
CREATE OR REPLACE FUNCTION public.f_post_compensacion_cliente_nuevo(p_documento text,p_nombre text,p_tipo_documento bigint DEFAULT 1,p_celular text DEFAULT NULL,p_id_comunidad bigint DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE usuario bigint; activo bigint; nuevo public.tb_cliente%ROWTYPE;
BEGIN
  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
  PERFORM public.f_get_compensacion_cliente_nuevo_validar(p_documento,p_tipo_documento);
  IF coalesce(length(btrim(p_nombre)),0)<3 OR length(btrim(p_nombre))>200 THEN RAISE EXCEPTION 'Ingresa el nombre completo (3 a 200 caracteres)'; END IF;
  IF coalesce(p_celular,'')<>'' AND p_celular !~ '^[0-9]{9}$' THEN RAISE EXCEPTION 'El celular requiere 9 digitos'; END IF;
  IF p_id_comunidad IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.tb_comunidad co JOIN public.tb_estado e ON e.id=co.id_estado WHERE co.id=p_id_comunidad AND upper(e.nombre)='ACTIVO') THEN RAISE EXCEPTION 'Comunidad no disponible'; END IF;
  -- Mismo orden que 56. Serializa tambien escritores legacy sin advisory lock.
  SET LOCAL lock_timeout='3s';
  LOCK TABLE public.tb_operacion_proceso IN SHARE MODE;
  LOCK TABLE public.tb_cliente IN SHARE ROW EXCLUSIVE MODE;
  PERFORM pg_advisory_xact_lock(hashtextextended('cliente-nuevo:'||p_tipo_documento||':'||p_documento,0));
  IF (public.f_get_compensacion_cliente_nuevo_validar(p_documento,p_tipo_documento)->>'existe')::boolean THEN
    RAISE EXCEPTION 'El cliente ya existe. No corresponde un nuevo registro ni cambiar su creador'; END IF;
  SELECT id INTO activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1;
  IF activo IS NULL THEN RAISE EXCEPTION 'Falta configurar el estado Activo'; END IF;
  INSERT INTO public.tb_cliente(tipo_documento,numero_documento,nombre,celular,id_comunidad,id_estado,id_usuario)
    VALUES(p_tipo_documento,p_documento,btrim(p_nombre),nullif(p_celular,'')::bigint,p_id_comunidad,activo,usuario) RETURNING * INTO nuevo;
  RETURN jsonb_build_object('id',nuevo.id,'fecha_registro',nuevo.fecha_registro,'vence',nuevo.fecha_registro+interval '168 hours','estado','ESPERANDO_OPERACION');
EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'El cliente ya existe. No corresponde un nuevo registro';
END;
$$;

DROP FUNCTION IF EXISTS public.f_get_compensacion_clientes_nuevos(date,integer,integer);
CREATE OR REPLACE FUNCTION public.f_get_compensacion_clientes_nuevos(p_mes date,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20,
  p_tipo_documento bigint DEFAULT NULL,p_documento text DEFAULT '',p_estado text DEFAULT '',p_desde date DEFAULT NULL,p_hasta date DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE usuario bigint; resultado jsonb;
BEGIN
  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
  IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Consulta o paginacion invalida'; END IF;
  IF p_tipo_documento IS NOT NULL AND p_tipo_documento NOT IN(1,2) THEN RAISE EXCEPTION 'Tipo de documento invalido'; END IF;
  IF coalesce(p_estado,'') NOT IN('','ESPERANDO_OPERACION','OPERACION_PENDIENTE','BONO_HABILITADO','BLOQUEADO','EN_REVISION') THEN RAISE EXCEPTION 'Estado invalido'; END IF;
  IF p_desde IS NOT NULL AND p_hasta IS NOT NULL AND p_desde>p_hasta THEN RAISE EXCEPTION 'Desde no puede ser posterior a Hasta'; END IF;
  WITH live AS MATERIALIZED (
    SELECT j FROM public.f_private_compensacion_tiktok_clientes(
      (SELECT id FROM public.tb_compensacion_colaborador WHERE id_usuario=usuario)) j
  ), clientes AS MATERIALIZED (
    SELECT c.id,c.nombre,c.numero_documento documento,c.tipo_documento,c.celular,c.id_comunidad,c.fecha_registro,
      now()<=c.fecha_registro+interval '168 hours' AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id_cliente=c.id OR regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g')=c.numero_documento) puede_editar,
      c.fecha_registro+interval '168 hours' vence,
      CASE WHEN canal.es_live AND live.j IS NULL THEN 'EN_REVISION'
        WHEN live.j IS NOT NULL THEN live.j->>'estado'
        WHEN pagada.id IS NOT NULL AND bono.id_regla IS NULL THEN 'EN_REVISION'
        WHEN pagada.id IS NOT NULL THEN 'BONO_HABILITADO'
        WHEN EXISTS(SELECT 1 FROM public.tb_operacion_proceso x
          WHERE x.id_cliente=c.id AND x.fecha_pagado IS NULL AND upper(btrim(x.nombre_estado))='PAGADO'
            AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(x.id)->>'es_final')::boolean) THEN 'EN_REVISION'
        WHEN now()>c.fecha_registro+interval '168 hours' THEN 'BLOQUEADO'
        WHEN pendiente.id IS NOT NULL THEN 'OPERACION_PENDIENTE' ELSE 'ESPERANDO_OPERACION' END estado,
      coalesce(pagada.codigo_operacion_deposito_cliente,pendiente.codigo_operacion_deposito_cliente) operacion,
      coalesce(pagada.id,pendiente.id) id_operacion,
      coalesce(pagada.tipo_servicio,pendiente.tipo_servicio) servicio,
      coalesce(pagada.monto_deposito_cliente,pendiente.monto_deposito_cliente) monto,
      coalesce(pagada.estado_operacion,pendiente.estado_operacion,'Sin operación') estado_operacion,
      pagada.fecha_efectiva,
      CASE WHEN live.j IS NOT NULL THEN (live.j->>'ganancia')::numeric
        WHEN canal.es_live THEN NULL WHEN pagada.id IS NULL THEN 0::numeric ELSE bono.ganancia END ganancia,
      CASE WHEN canal.es_live THEN 'TIKTOK_LIVE' ELSE 'GENERAL' END canal,
      CASE WHEN canal.es_live THEN (live.j->>'id_regla')::bigint ELSE bono.id_regla END id_regla
    FROM public.tb_cliente c
    LEFT JOIN live ON (live.j->>'id')::bigint=c.id
    CROSS JOIN LATERAL (SELECT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=ev.id AND ref.id_cliente=c.id
      JOIN public.tb_compensacion_colaborador col ON col.id=ev.id_colaborador_beneficiario AND col.id_usuario=c.id_usuario
      WHERE ev.fuente='CLIENTE' AND ev.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS'
    ) es_live) canal
    LEFT JOIN LATERAL (
      SELECT op.*,(public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz fecha_efectiva,
        public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'estado' estado_operacion
      FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
        AND upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
      ORDER BY (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz,op.id LIMIT 1
    ) pagada ON true
    LEFT JOIN LATERAL (
      SELECT op.*,public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'estado' estado_operacion
      FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'es_final')::boolean
        AND NOT (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
        AND op.fecha_registro BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
      ORDER BY op.fecha_registro,op.id LIMIT 1
    ) pendiente ON true
    LEFT JOIN LATERAL (
      SELECT r.id id_regla,round(least(
        CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100
          ELSE coalesce(r.monto,0) END,
        coalesce(r.tope_importe,CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100
          ELSE coalesce(r.monto,0) END)),2) ganancia
      FROM public.tb_compensacion_colaborador col
      JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=col.id
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      CROSS JOIN LATERAL public.f_private_compensacion_reglas_fecha(a.id_plan,(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date) r
      JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto
      JOIN public.tb_estado er ON er.id=r.id_estado AND upper(btrim(er.nombre))='ACTIVO'
      WHERE pagada.id IS NOT NULL AND col.id_usuario=usuario
        AND a.fecha_inicio<=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date)
        AND co.codigo='COMISION_REGISTRO_EFECTIVIZACION'
        AND r.configuracion->>'fuente_operacion'='CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'
        AND (r.id_cargo IS NULL OR r.id_cargo=a.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=a.id_sucursal)
        AND r.tipo_calculo IN('FIJO','POR_UNIDAD','PORCENTAJE')
        AND (r.valor_minimo IS NULL OR greatest(coalesce(pagada.monto_deposito_cliente,0),0)>=r.valor_minimo)
        AND (r.valor_maximo IS NULL OR greatest(coalesce(pagada.monto_deposito_cliente,0),0)<=r.valor_maximo)
      ORDER BY ((r.id_cargo IS NOT NULL)::integer+(r.id_sucursal IS NOT NULL)::integer) DESC,r.prioridad DESC,r.id DESC
      LIMIT 1
    ) bono ON true
    WHERE c.id_usuario=usuario AND (c.fecha_registro AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
      AND (c.fecha_registro AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
  ), filtradas AS(SELECT * FROM clientes c WHERE (p_tipo_documento IS NULL OR c.tipo_documento=p_tipo_documento)
    AND (coalesce(btrim(p_documento),'')='' OR strpos(c.documento,btrim(p_documento))>0
      OR strpos(lower(coalesce(c.nombre,'')),lower(btrim(p_documento)))>0)
    AND (coalesce(p_estado,'')='' OR c.estado=p_estado)
    AND (p_desde IS NULL OR (c.fecha_registro AT TIME ZONE 'America/Lima')::date>=p_desde)
    AND (p_hasta IS NULL OR (c.fecha_registro AT TIME ZONE 'America/Lima')::date<=p_hasta)),
  pagina AS(SELECT * FROM filtradas ORDER BY fecha_registro DESC,id DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
  SELECT jsonb_build_object('asOf',now(),'dataState',CASE WHEN EXISTS(SELECT 1 FROM clientes WHERE estado='EN_REVISION') THEN 'partial' ELSE 'complete' END,
    'en_revision',(SELECT count(*) FROM clientes WHERE estado='EN_REVISION'),'items',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY fecha_registro DESC,id DESC) FROM pagina p),'[]'::jsonb),
    'total_comision',(SELECT coalesce(sum(ganancia),0) FROM clientes WHERE estado='BONO_HABILITADO'),
    'total',(SELECT count(*) FROM filtradas),'habilitados',(SELECT count(*) FROM clientes WHERE estado='BONO_HABILITADO'),
    'esperando',(SELECT count(*) FROM clientes WHERE estado IN('ESPERANDO_OPERACION','OPERACION_PENDIENTE')),
    'bloqueados',(SELECT count(*) FROM clientes WHERE estado='BLOQUEADO')) INTO resultado;
  RETURN resultado;
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_cliente_nuevo_usuario() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_cliente_nuevo_validar(text,bigint,bigint),public.f_post_compensacion_cliente_nuevo(text,text,bigint,text,bigint),public.f_get_compensacion_clientes_nuevos(date,integer,integer,bigint,text,text,date,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_cliente_nuevo_validar(text,bigint,bigint),public.f_post_compensacion_cliente_nuevo(text,text,bigint,text,bigint),public.f_get_compensacion_clientes_nuevos(date,integer,integer,bigint,text,text,date,date) TO authenticated;
NOTIFY pgrst,'reload schema';

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_get_compensacion_cliente_nuevo_validar','f_post_compensacion_cliente_nuevo','f_get_compensacion_clientes_nuevos')
ORDER BY n.nspname,p.proname;
