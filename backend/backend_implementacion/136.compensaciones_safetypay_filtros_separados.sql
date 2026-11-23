BEGIN;

-- Lectura exclusiva para SafetyPay con filtros separados. No cambia cuota,
-- revisión, permisos, importes ni cálculos; conserva el panel existente.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_atc_safetypay_panel_filtros(
  p_mes date,
  p_documento text DEFAULT '',
  p_nombre_cliente text DEFAULT '',
  p_colaborador text DEFAULT '',
  p_banco text DEFAULT '',
  p_codigo text DEFAULT '',
  p_duplicados boolean DEFAULT false,
  p_pagina integer DEFAULT 1,
  p_tamano integer DEFAULT 20,
  p_desde date DEFAULT NULL,
  p_hasta date DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; asignacion public.tb_compensacion_asignacion%ROWTYPE; sede text; resultado jsonb;
  inicio date:=date_trunc('month',p_mes)::date; fin date:=(date_trunc('month',p_mes)+interval '1 month - 1 day')::date; meta jsonb;
  chats jsonb; revision_chats boolean:=false; estado_bono text;
BEGIN
  IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Consulta o paginacion invalida'; END IF;
  IF p_desde IS NOT NULL AND p_hasta IS NOT NULL AND p_desde>p_hasta THEN
    RAISE EXCEPTION 'La fecha Desde no puede ser posterior a Hasta'; END IF;
  ctx:=public.f_private_compensacion_safetypay_panel_contexto();
  SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE a.id_colaborador=(ctx->>'id_colaborador')::bigint AND (ctx->>'alcance'<>'SEDE' OR a.id_sucursal=(ctx->>'id_sucursal_alcance')::bigint) AND a.fecha_inicio<=fin AND (a.fecha_fin IS NULL OR a.fecha_fin>=fin)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  SELECT s.nombre INTO sede FROM public.tb_sucursal s WHERE s.id=asignacion.id_sucursal;
  IF ctx->>'alcance'='GLOBAL' THEN sede:='Todas las Sedes'; END IF;
  IF ctx->>'alcance'<>'GLOBAL' AND asignacion.id IS NOT NULL THEN meta:=public.f_private_compensacion_meta_evaluar(asignacion.id_plan,asignacion.id_sucursal,inicio); END IF;
  IF ctx->>'alcance'='SEDE' AND EXISTS(SELECT 1 FROM public.tb_compensacion_cargo WHERE id=asignacion.id_cargo AND codigo='JEFE_TIENDA') THEN
    chats:=public.f_private_compensacion_meta_sede_chats(asignacion.id_sucursal,inicio);
    SELECT EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento AND t.codigo='META_SEDE_SAFETYPAY'
      WHERE ev.id_colaborador_beneficiario=asignacion.id_colaborador AND ev.periodo_imputacion=inicio
        AND ev.estado_evento IN('APROBADO','LIQUIDADO')
        AND ev.criterios_validacion_snapshot#>>'{revision_meta_jefatura,sin_chats_descuidados}'='true'
        AND (ev.criterios_validacion_snapshot->>'id_asignacion')::bigint=asignacion.id) INTO revision_chats;
    estado_bono:=CASE WHEN (chats->>'confirmados')::bigint>0 THEN 'NO_APLICA'
      WHEN (chats->>'pendientes')::bigint>0 THEN 'EN_REVISION'
      WHEN meta->>'porcentaje' IS NULL THEN 'POR_EVALUAR'
      WHEN (meta->>'porcentaje')::numeric<100 THEN 'META_PENDIENTE'
      WHEN revision_chats THEN 'HABILITADO' ELSE 'PENDIENTE_REVISION_CHATS' END;
  END IF;
  WITH base AS MATERIALIZED (SELECT * FROM public.f_private_compensacion_atc_safetypay_filas(inicio)),
  filtradas AS (SELECT * FROM base b WHERE (coalesce(p_banco,'')='' OR b.banco=p_banco)
    AND (p_desde IS NULL OR (b.fecha AT TIME ZONE 'America/Lima')::date>=p_desde)
    AND (p_hasta IS NULL OR (b.fecha AT TIME ZONE 'America/Lima')::date<=p_hasta)
    AND (coalesce(p_codigo,'')='' OR b.codigo=p_codigo) AND (NOT coalesce(p_duplicados,false) OR b.duplicado)
    AND (coalesce(btrim(p_documento),'')='' OR (regexp_replace(btrim(p_documento),'[^0-9]','','g')<>'' AND regexp_replace(coalesce(b.documento,''),'[^0-9]','','g')=regexp_replace(btrim(p_documento),'[^0-9]','','g')))
    AND (coalesce(btrim(p_nombre_cliente),'')='' OR lower(coalesce(b.cliente,'')) LIKE '%'||lower(btrim(p_nombre_cliente))||'%')
    AND (coalesce(btrim(p_colaborador),'')='' OR lower(coalesce(b.colaborador,'')) LIKE '%'||lower(btrim(p_colaborador))||'%'
      OR (regexp_replace(btrim(p_colaborador),'[^0-9]','','g')<>'' AND regexp_replace(coalesce(b.colaborador,''),'[^0-9]','','g')=regexp_replace(btrim(p_colaborador),'[^0-9]','','g')))),
  pagina AS (SELECT * FROM filtradas ORDER BY fecha DESC,id DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
  SELECT jsonb_build_object('sede',sede,'mes',inicio,'alcance',ctx->>'alcance',
    'estado',CASE WHEN ctx->>'alcance'<>'GLOBAL' AND asignacion.id IS NULL THEN 'SIN_ASIGNACION' ELSE 'OK' END,
    'meta',jsonb_build_object('objetivo',meta->'valor_meta','acumulado',meta->'acumulado','porcentaje',meta->'porcentaje',
      'operaciones',meta->'operaciones','heredada',meta->'meta_heredada','periodo_origen',meta->'periodo_origen'),
    'resumen',jsonb_build_object('codigos',(SELECT count(*) FROM base),'monto_registrado',(SELECT coalesce(sum(monto),0) FROM base),
      'duplicados',(SELECT count(*) FROM base WHERE duplicado),'sin_codigo_cliente',(SELECT count(*) FROM base WHERE codigo_cliente IS NULL)),
    'bancos',coalesce((SELECT jsonb_agg(to_jsonb(x) ORDER BY x.monto DESC,x.nombre) FROM (SELECT banco nombre,sum(monto) monto,count(*) cantidad FROM base GROUP BY banco) x),'[]'::jsonb),
    'codigos',coalesce((SELECT jsonb_agg(to_jsonb(x) ORDER BY x.monto DESC,x.nombre) FROM (SELECT codigo nombre,sum(monto) monto,count(*) cantidad FROM base GROUP BY codigo) x),'[]'::jsonb),
    'ranking',coalesce((SELECT jsonb_agg(to_jsonb(x) ORDER BY x.cantidad DESC,x.nombre) FROM (SELECT colaborador nombre,count(*) cantidad,sum(monto) monto FROM base GROUP BY colaborador) x),'[]'::jsonb),
    'items',coalesce((SELECT jsonb_agg(to_jsonb(p)||jsonb_build_object(
      'id_comunidad',op.id_comunidad,'tipo_documento',coalesce(cl.tipo_documento,CASE WHEN length(op.dni_cliente)=9 THEN 2 ELSE 1 END),
      'puede_modificar',op.id_usuario=(ctx->>'id_usuario')::bigint AND upper(btrim(op.nombre_estado))='PENDIENTE'
        AND op.fecha_pagado IS NULL AND lower(btrim(coalesce(nullif(op.ruta_destino,''),op.ruta_origen)))='safetypay'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=op.id)
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_caja m WHERE m.id_operacion_proceso=op.id AND (m.id_caja_cierre IS NOT NULL OR upper(m.tipo_movimiento)='SALIDA'))
      ) ORDER BY p.fecha DESC,p.id DESC) FROM pagina p JOIN public.tb_operacion_proceso op ON op.id=p.id
        LEFT JOIN public.tb_cliente cl ON cl.id=op.id_cliente),'[]'::jsonb),
    'total',(SELECT count(*) FROM filtradas),'pagina',p_pagina,'tamano',p_tamano) INTO resultado;
  RETURN resultado||jsonb_build_object('bono_jefatura',CASE WHEN chats IS NOT NULL THEN
    chats||jsonb_build_object('estado',estado_bono,'revision_confirmada',revision_chats) ELSE NULL END);
END;
$$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_atc_safetypay_panel_filtros(date,text,text,text,text,text,boolean,integer,integer,date,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_atc_safetypay_panel_filtros(date,text,text,text,text,text,boolean,integer,integer,date,date) TO authenticated;
NOTIFY pgrst,'reload schema';

COMMIT;

-- Generador informativo: no ejecuta los DROP resultantes.
SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_get_compensacion_atc_safetypay_panel_filtros')
ORDER BY n.nspname, p.proname;
