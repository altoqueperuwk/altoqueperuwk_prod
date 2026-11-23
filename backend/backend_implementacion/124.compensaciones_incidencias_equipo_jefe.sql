-- 124. Incidencias del equipo para el Jefe de Sede (Paquete K).
-- Solo agrega funciones de Compensaciones. No modifica nada de /operaciones ni funciones existentes.
-- 1) Operaciones recientes de un cliente por DNI/codigo (solo lectura) para adjuntar a una incidencia.
-- 2) Listado unico Enviadas/Recibidas del equipo del Jefe.
-- 3) Conformidad o descargo del Jefe sobre una incidencia recibida (no aprueba: aprueba Administracion).
BEGIN;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_operaciones_cliente(p_documento text,p_codigo text DEFAULT NULL,p_limite integer DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth'
AS $function$
DECLARE ctx jsonb; doc text:=btrim(coalesce(p_documento,'')); cod text:=nullif(btrim(coalesce(p_codigo,'')),''); lim integer:=least(greatest(coalesce(p_limite,20),1),50); cliente_id bigint; cliente_nombre text; items jsonb;
BEGIN
  ctx:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');
  IF (ctx->>'alcance') NOT IN('SEDE','GLOBAL') THEN RAISE EXCEPTION 'No tiene alcance para consultar operaciones de clientes'; END IF;
  IF doc !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 digitos'; END IF;
  SELECT c.id,nullif(btrim(c.nombre),'') INTO cliente_id,cliente_nombre
  FROM public.tb_cliente c JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  WHERE c.numero_documento=doc ORDER BY c.id LIMIT 1;
  IF cliente_id IS NULL THEN RAISE EXCEPTION 'El DNI no pertenece a un cliente registrado y activo'; END IF;
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',x.id,'tipo',x.tipo,'codigo',x.codigo,'monto',x.monto,'fecha',x.fecha,'estado',x.estado) ORDER BY x.fecha DESC,x.id DESC),'[]')
  INTO items FROM (
    SELECT o.id,
      CASE WHEN upper(regexp_replace(btrim(o.tipo_servicio),'[^a-zA-Z0-9]+','_','g'))='EFECTIVIZACION' THEN 'Efectivización' ELSE 'Pago de Deuda' END tipo,
      nullif(btrim(o.codigo_operacion_deposito_cliente),'') codigo,o.monto_deposito_cliente monto,
      coalesce(o.fecha_deposito_cliente,o.fecha_registro) fecha,nullif(btrim(o.nombre_estado),'') estado
    FROM public.tb_operacion_proceso o
    WHERE o.id_operacion_padre IS NULL AND btrim(o.dni_cliente)=doc
      AND upper(regexp_replace(btrim(o.tipo_servicio),'[^a-zA-Z0-9]+','_','g')) IN('EFECTIVIZACION','PAGO_DEUDA','PAGO_DE_DEUDA')
      AND (cod IS NULL OR o.codigo_operacion_deposito_cliente ILIKE '%'||cod||'%')
    ORDER BY coalesce(o.fecha_deposito_cliente,o.fecha_registro) DESC,o.id DESC LIMIT lim
  ) x;
  RETURN jsonb_build_object('documento',doc,'id_cliente',cliente_id,'cliente',cliente_nombre,'items',items);
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_equipo_incidencias(p_direccion text DEFAULT NULL,p_estado text DEFAULT NULL,p_fecha_desde date DEFAULT NULL,p_fecha_hasta date DEFAULT NULL,p_busqueda text DEFAULT NULL,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth'
AS $function$
DECLARE ctx jsonb; usuario bigint; colaborador bigint; dir text:=upper(nullif(btrim(coalesce(p_direccion,'')),''));
  pagina integer:=greatest(coalesce(p_pagina,1),1); tamano integer:=least(greatest(coalesce(p_tamano,20),1),100); total bigint; items jsonb; resumen jsonb;
BEGIN
  IF dir IS NOT NULL AND dir NOT IN('ENVIADAS','RECIBIDAS') THEN RAISE EXCEPTION 'La direccion debe ser ENVIADAS o RECIBIDAS'; END IF;
  ctx:=public.f_private_compensacion_contexto('INCIDENCIAS','CONSULTAR');
  IF (ctx->>'alcance')<>'SEDE' THEN RAISE EXCEPTION 'Esta consulta corresponde a Jefatura de sede'; END IF;
  usuario:=(ctx->>'id_usuario')::bigint; colaborador:=nullif(ctx->>'id_colaborador','')::bigint;
  WITH todo AS (
    SELECT ev.*,te.codigo tipo_evento_codigo,te.nombre tipo_evento_nombre,te.categoria,
      coalesce(ev.datos->'penalidad_tipo_snapshot'->>'codigo',pt.codigo) penalidad_codigo,
      coalesce(ev.datos->'penalidad_tipo_snapshot'->>'nombre',pt.nombre) penalidad_nombre,
      coalesce((ev.criterios_validacion_snapshot->>'importe_descuento')::numeric,(ev.datos->'penalidad_tipo_snapshot'->>'monto_referencia')::numeric,pt.monto_referencia) monto_referencia,
      coalesce((ev.criterios_validacion_snapshot->>'importe_bono_reportante')::numeric,
        CASE WHEN ev.datos->'penalidad_tipo_snapshot' ? 'monto_bono_reportante' THEN (ev.datos->'penalidad_tipo_snapshot'->>'monto_bono_reportante')::numeric ELSE pt.monto_bono_reportante END) monto_bono_reportante,
      coalesce((ev.datos->'penalidad_tipo_snapshot'->>'requiere_respuesta')::boolean,pt.requiere_respuesta) requiere_respuesta,
      reportante.nombre_completo reportante_nombre,reportante.numero_documento reportante_documento,
      responsable.nombre_completo responsable_nombre,responsable.numero_documento responsable_documento,
      so.nombre sucursal_origen_nombre,sr.nombre sucursal_responsable_nombre,ur.nombre usuario_registra_nombre,
      CASE WHEN ev.id_usuario_registra=usuario THEN 'ENVIADAS' ELSE 'RECIBIDAS' END direccion,
      coalesce((SELECT jsonb_agg(to_jsonb(ref) ORDER BY ref.id) FROM public.tb_compensacion_evento_referencia ref WHERE ref.id_evento=ev.id),'[]'::jsonb) referencias,
      coalesce((SELECT jsonb_agg(to_jsonb(rev)||jsonb_build_object('usuario_revisor_nombre',uv.nombre) ORDER BY rev.numero_paso)
        FROM public.tb_compensacion_evento_revision rev JOIN public.tb_usuario uv ON uv.id=rev.id_usuario_revisor WHERE rev.id_evento=ev.id),'[]'::jsonb) revisiones
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
    JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
    LEFT JOIN public.tb_compensacion_colaborador reportante ON reportante.id=ev.id_colaborador_beneficiario
    JOIN public.tb_compensacion_colaborador responsable ON responsable.id=ev.id_colaborador_responsable
    LEFT JOIN public.tb_sucursal so ON so.id=ev.id_sucursal_origen
    LEFT JOIN public.tb_sucursal sr ON sr.id=ev.id_sucursal_responsable
    JOIN public.tb_usuario ur ON ur.id=ev.id_usuario_registra
    WHERE te.codigo IN('REPORTE_PENALIDAD','AUDITORIA_ACTIVA')
      AND coalesce(ev.datos->>'consecuencia','')=''
      AND coalesce(ev.datos->'penalidad_tipo_snapshot'->>'codigo',pt.codigo)<>'ATC_FRAUDE_DIGITAL'
      AND (p_fecha_desde IS NULL OR (ev.fecha_evento AT TIME ZONE 'America/Lima')::date>=p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR (ev.fecha_evento AT TIME ZONE 'America/Lima')::date<=p_fecha_hasta)
      AND (
        ev.id_usuario_registra=usuario
        OR (ev.id_colaborador_responsable IS DISTINCT FROM colaborador
            AND public.f_private_compensacion_equipo_visible(ctx,ev.id_colaborador_responsable,(ev.fecha_evento AT TIME ZONE 'America/Lima')::date,false))
      )
  ), base AS (
    SELECT * FROM todo WHERE (dir IS NULL OR direccion=dir)
      AND (nullif(btrim(coalesce(p_estado,'')),'') IS NULL OR estado_evento=upper(btrim(p_estado)))
      AND (nullif(btrim(coalesce(p_busqueda,'')),'') IS NULL OR titulo ILIKE '%'||btrim(p_busqueda)||'%' OR descripcion ILIKE '%'||btrim(p_busqueda)||'%'
        OR penalidad_nombre ILIKE '%'||btrim(p_busqueda)||'%' OR responsable_nombre ILIKE '%'||btrim(p_busqueda)||'%' OR responsable_documento ILIKE '%'||btrim(p_busqueda)||'%')
  ), pag AS (SELECT * FROM base ORDER BY fecha_evento DESC,id DESC LIMIT tamano OFFSET (pagina-1)*tamano)
  SELECT (SELECT count(*) FROM base),
    jsonb_build_object(
      'recibidas_pendientes',(SELECT count(*) FROM todo WHERE direccion='RECIBIDAS' AND estado_evento='PENDIENTE'),
      'enviadas_pendientes',(SELECT count(*) FROM todo WHERE direccion='ENVIADAS' AND estado_evento='PENDIENTE'),
      'aprobadas',(SELECT count(*) FROM todo WHERE estado_evento IN('APROBADO','LIQUIDADO')),
      'rechazadas',(SELECT count(*) FROM todo WHERE estado_evento='RECHAZADO')),
    coalesce((SELECT jsonb_agg(to_jsonb(pag) ORDER BY pag.fecha_evento DESC,pag.id DESC) FROM pag),'[]'::jsonb)
  INTO total,resumen,items;
  RETURN jsonb_build_object('items',items,'resumen',resumen,'total',total,'pagina',pagina,'tamano_pagina',tamano,
    'total_paginas',CASE WHEN total=0 THEN 0 ELSE ceil(total::numeric/tamano)::integer END);
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_equipo_incidencia_respuesta(p_id bigint,p_postura text,p_comentario text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth'
AS $function$
DECLARE ctx jsonb; usuario bigint; colaborador bigint; ev public.tb_compensacion_evento%ROWTYPE; texto text:=btrim(coalesce(p_comentario,''));
BEGIN
  ctx:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');
  IF (ctx->>'alcance')<>'SEDE' THEN RAISE EXCEPTION 'Esta respuesta corresponde a Jefatura de sede'; END IF;
  usuario:=(ctx->>'id_usuario')::bigint; colaborador:=nullif(ctx->>'id_colaborador','')::bigint;
  IF p_postura IS NULL OR p_postura NOT IN('CONFORME','DESCARGO') THEN RAISE EXCEPTION 'La postura debe ser CONFORME o DESCARGO'; END IF;
  IF length(texto)<10 THEN RAISE EXCEPTION 'Explica tu respuesta con al menos 10 caracteres'; END IF;
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'La incidencia no existe'; END IF;
  IF ev.estado_evento<>'PENDIENTE' THEN RAISE EXCEPTION 'Solo se responde una incidencia pendiente'; END IF;
  IF ev.id_usuario_registra=usuario OR ev.id_colaborador_responsable IS NOT DISTINCT FROM colaborador
     OR NOT public.f_private_compensacion_equipo_visible(ctx,ev.id_colaborador_responsable,(ev.fecha_evento AT TIME ZONE 'America/Lima')::date,false) THEN
    RAISE EXCEPTION 'Esta incidencia no esta dirigida a tu equipo';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=ev.periodo_imputacion AND estado_periodo='CERRADO') THEN
    RAISE EXCEPTION 'El periodo esta cerrado';
  END IF;
  UPDATE public.tb_compensacion_evento
  SET datos=datos||jsonb_build_object('respuesta_jefe_sede',jsonb_build_object('postura',p_postura,'comentario',texto,'id_usuario',usuario,'fecha',now()))
  WHERE id=ev.id;
  RETURN jsonb_build_object('id',ev.id,'postura',p_postura,'estado_evento',ev.estado_evento);
END;
$function$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_operaciones_cliente(text,text,integer),
  public.f_get_compensacion_equipo_incidencias(text,text,date,date,text,integer,integer),
  public.f_post_compensacion_equipo_incidencia_respuesta(bigint,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_operaciones_cliente(text,text,integer),
  public.f_get_compensacion_equipo_incidencias(text,text,date,date,text,integer,integer),
  public.f_post_compensacion_equipo_incidencia_respuesta(bigint,text,text) TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;

-- DROP informativo; no ejecutar el resultado al instalar.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_get_compensacion_operaciones_cliente','f_get_compensacion_equipo_incidencias','f_post_compensacion_equipo_incidencia_respuesta')
ORDER BY n.nspname,p.proname;
