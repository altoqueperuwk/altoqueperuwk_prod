-- 125. Incidencias del equipo: filtros por DNI (cliente o colaborador) y codigo de operacion, y busqueda por nombre del cliente.
-- Reemplaza solo f_get_compensacion_equipo_incidencias (SQL 124); no toca nada de /operaciones.
BEGIN;
DROP FUNCTION IF EXISTS public.f_get_compensacion_equipo_incidencias(text,text,date,date,text,integer,integer);

CREATE OR REPLACE FUNCTION public.f_get_compensacion_equipo_incidencias(p_direccion text DEFAULT NULL,p_estado text DEFAULT NULL,p_fecha_desde date DEFAULT NULL,p_fecha_hasta date DEFAULT NULL,p_busqueda text DEFAULT NULL,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20,p_dni text DEFAULT NULL,p_codigo text DEFAULT NULL)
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
      AND (nullif(btrim(coalesce(p_dni,'')),'') IS NULL OR responsable_documento ILIKE '%'||btrim(p_dni)||'%'
        OR EXISTS(SELECT 1 FROM jsonb_array_elements(referencias) r WHERE r->>'tipo_referencia'='CLIENTE' AND coalesce(r->>'identificador_externo',r->'datos_snapshot'->>'documento') ILIKE '%'||btrim(p_dni)||'%'))
      AND (nullif(btrim(coalesce(p_codigo,'')),'') IS NULL
        OR EXISTS(SELECT 1 FROM jsonb_array_elements(referencias) r WHERE r->>'tipo_referencia'='OPERACION' AND r->'datos_snapshot'->>'codigo' ILIKE '%'||btrim(p_codigo)||'%'))
      AND (nullif(btrim(coalesce(p_busqueda,'')),'') IS NULL OR titulo ILIKE '%'||btrim(p_busqueda)||'%' OR descripcion ILIKE '%'||btrim(p_busqueda)||'%'
        OR penalidad_nombre ILIKE '%'||btrim(p_busqueda)||'%'
        OR EXISTS(SELECT 1 FROM jsonb_array_elements(referencias) r WHERE r->'datos_snapshot'->>'nombre' ILIKE '%'||btrim(p_busqueda)||'%') OR responsable_nombre ILIKE '%'||btrim(p_busqueda)||'%' OR responsable_documento ILIKE '%'||btrim(p_busqueda)||'%')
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

REVOKE ALL ON FUNCTION public.f_get_compensacion_equipo_incidencias(text,text,date,date,text,integer,integer,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_equipo_incidencias(text,text,date,date,text,integer,integer,text,text) TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;

-- DROP informativo; no ejecutar el resultado al instalar.
SELECT 'DROP FUNCTION IF EXISTS public.f_get_compensacion_equipo_incidencias(text,text,date,date,text,integer,integer,text,text);' AS drop_statement;
