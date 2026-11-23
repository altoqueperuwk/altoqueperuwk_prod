CREATE OR REPLACE FUNCTION public.f_get_compensacion_administracion_panel(p_mes date, p_sede bigint DEFAULT NULL::bigint, p_rol bigint DEFAULT NULL::bigint, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; actor bigint; col bigint; rutas text[]; mes date; resultado jsonb;
BEGIN
 ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN RAISE EXCEPTION 'Consulta exclusiva de Administracion'; END IF;
 actor:=(ctx->>'id_usuario')::bigint;col:=nullif(ctx->>'id_colaborador','')::bigint;
 SELECT coalesce(array_agg(r),'{}'::text[]) INTO rutas FROM jsonb_array_elements_text(public.f_get_tb_navegacion_x_usuario(actor)->'rutas_permitidas') r;
 IF NOT '/compensaciones/resumen'=ANY(rutas) THEN RAISE EXCEPTION 'Dashboard no asignado'; END IF;
 IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Periodo o paginacion invalidos'; END IF;
 IF p_sede IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.tb_sucursal s JOIN public.tb_estado es ON es.id=s.id_estado AND upper(btrim(es.nombre))='ACTIVO' WHERE s.id=p_sede) THEN RAISE EXCEPTION 'Sede invalida'; END IF;
 IF p_rol IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.tb_rol r JOIN public.tb_estado es ON es.id=r.id_estado AND upper(btrim(es.nombre))='ACTIVO' WHERE r.id=p_rol) THEN RAISE EXCEPTION 'Rol invalido'; END IF;
 mes:=date_trunc('month',p_mes)::date;
 WITH eventos_base AS MATERIALIZED(
  SELECT e.id,e.id_usuario_registra,e.id_colaborador_beneficiario,e.id_colaborador_responsable,
   t.nombre tipo,u.id_rol,coalesce(a.id_sucursal,e.id_sucursal_origen,u.id_sucursal) id_sede,
   CASE WHEN e.id_penalidad_tipo IS NOT NULL THEN '/compensaciones/incidencias'
    WHEN t.codigo IN('CALIFICACION_PRESENCIAL','REGISTRO_PRESENCIAL') THEN '/compensaciones/calificaciones'
    WHEN t.codigo IN('AUDITORIA_ACTIVA','DETECCION_ERROR_PAGO','OPERACION_EXTRA','DETECCION_ERROR_MANUAL') THEN '/compensaciones/auditoria-activa'
    WHEN t.categoria='LLAMADA' THEN '/compensaciones/llamadas'
    WHEN t.categoria='REFERIDO' THEN '/compensaciones/referidos'
    WHEN t.categoria='TARJETA_TERCERO' THEN '/compensaciones/tarjetas-erroneas'
    WHEN t.codigo='RECUPERACION_CLIENTE' AND NOT '/compensaciones/otros-bonos/video_viral'=ANY(rutas) THEN '/compensaciones/otros-bonos/recuperacion_cliente'
    WHEN t.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE') THEN '/compensaciones/otros-bonos/video_viral'
    WHEN t.categoria='OTRO' THEN '/compensaciones/otros-bonos/'||lower(t.codigo)
    ELSE '/compensaciones/evidencias' END destino,
   e.id_usuario_registra=actor OR coalesce(col IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable),false) otro
  FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
  LEFT JOIN public.tb_compensacion_colaborador c ON c.id=CASE WHEN e.id_penalidad_tipo IS NOT NULL THEN e.id_colaborador_responsable ELSE coalesce(e.id_colaborador_beneficiario,e.id_colaborador_responsable) END
  LEFT JOIN public.tb_usuario u ON u.id=c.id_usuario
  LEFT JOIN LATERAL(SELECT ax.id_sucursal FROM public.tb_compensacion_asignacion ax
   WHERE ax.id_colaborador=c.id AND (e.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN ax.fecha_inicio AND coalesce(ax.fecha_fin,'infinity'::date)
   ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1) a ON true
  WHERE e.estado_evento='PENDIENTE' AND e.periodo_imputacion=mes
   -- Alta LIVE en seguimiento no equivale a una solicitud de aprobacion manual.
   AND e.datos->>'flujo' IS DISTINCT FROM 'TIKTOK_CLIENTE_NUEVO_7_DIAS'
 ), eventos AS MATERIALIZED(
  SELECT e.*,CASE WHEN e.destino=ANY(rutas) THEN e.destino ELSE '/compensaciones/evidencias' END enlace
  FROM eventos_base e WHERE (e.destino=ANY(rutas) OR '/compensaciones/evidencias'=ANY(rutas))
   AND (p_sede IS NULL OR e.id_sede=p_sede) AND (p_rol IS NULL OR e.id_rol=p_rol)
 ), asistencia AS MATERIALIZED(
  SELECT so.id,coalesce(a.id_sucursal,u.id_sucursal) id_sede,u.id_rol,
    so.id_usuario_solicita=actor OR so.id_colaborador=col otro
  FROM public.tb_asistencia_solicitud so JOIN public.tb_asistencia_jornada j ON j.id=so.id_jornada
  JOIN public.tb_compensacion_colaborador c ON c.id=so.id_colaborador LEFT JOIN public.tb_usuario u ON u.id=c.id_usuario
  LEFT JOIN public.tb_compensacion_asignacion a ON a.id=j.id_asignacion
  WHERE '/compensaciones/asistencia'=ANY(rutas) AND so.estado_solicitud='PENDIENTE' AND j.fecha>=mes AND j.fecha<(mes+interval '1 month')::date
   AND (p_sede IS NULL OR coalesce(a.id_sucursal,u.id_sucursal)=p_sede) AND (p_rol IS NULL OR u.id_rol=p_rol)
 ), liquidaciones AS MATERIALIZED(
  SELECT l.id,u.id_rol,coalesce(a.id_sucursal,u.id_sucursal) id_sede,l.id_usuario_calcula=actor otro
  FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo pe ON pe.id=l.id_periodo AND pe.periodo=mes
  JOIN public.tb_compensacion_colaborador c ON c.id=l.id_colaborador LEFT JOIN public.tb_usuario u ON u.id=c.id_usuario
  LEFT JOIN LATERAL(SELECT ax.id_sucursal FROM public.tb_compensacion_asignacion ax WHERE ax.id_colaborador=c.id
   AND ax.fecha_inicio<=(mes+interval '1 month - 1 day')::date AND coalesce(ax.fecha_fin,'infinity'::date)>=mes
   ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1) a ON true
  WHERE '/compensaciones/liquidaciones'=ANY(rutas) AND l.estado_liquidacion IN('CALCULADA','EN_REVISION','OBSERVADA')
   AND (p_sede IS NULL OR coalesce(a.id_sucursal,u.id_sucursal)=p_sede) AND (p_rol IS NULL OR u.id_rol=p_rol)
 ), tareas AS(
  SELECT tipo,id_rol,id_sede,enlace destino,count(*) pendientes,count(*) FILTER(WHERE otro) otro_revisor FROM eventos GROUP BY tipo,id_rol,id_sede,enlace
  UNION ALL SELECT 'Correcciones de Asistencia',id_rol,id_sede,'/compensaciones/asistencia',count(*),count(*) FILTER(WHERE otro) FROM asistencia GROUP BY id_rol,id_sede
  UNION ALL SELECT 'Liquidaciones por Revisar',id_rol,id_sede,'/compensaciones/liquidaciones',count(*),count(*) FILTER(WHERE otro) FROM liquidaciones GROUP BY id_rol,id_sede
 ), pagina AS(SELECT * FROM tareas ORDER BY pendientes DESC,tipo,id_rol NULLS LAST,id_sede NULLS LAST LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('ambito','GLOBAL','periodo',jsonb_build_object('mes',mes,'estado',coalesce((SELECT estado_periodo FROM public.tb_compensacion_periodo WHERE periodo=mes),'SIN_ABRIR')),
 'catalogos',jsonb_build_object('sedes',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',s.id,'nombre',s.nombre) ORDER BY s.nombre),'[]') FROM public.tb_sucursal s JOIN public.tb_estado es ON es.id=s.id_estado AND upper(btrim(es.nombre))='ACTIVO'),
 'roles',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',r.id,'nombre',r.nombre) ORDER BY r.nombre),'[]') FROM public.tb_rol r JOIN public.tb_estado es ON es.id=r.id_estado AND upper(btrim(es.nombre))='ACTIVO')),
 'kpis',jsonb_build_object('eventos_pendientes',(SELECT count(*) FROM eventos),
  'correcciones_pendientes',CASE WHEN '/compensaciones/asistencia'=ANY(rutas) THEN (SELECT count(*) FROM asistencia) END,
  'liquidaciones_pendientes',CASE WHEN '/compensaciones/liquidaciones'=ANY(rutas) THEN (SELECT count(*) FROM liquidaciones) END,
  'otro_revisor',(SELECT count(*) FROM eventos WHERE otro)+(SELECT count(*) FROM asistencia WHERE otro)+(SELECT count(*) FROM liquidaciones WHERE otro)),
 'items',coalesce((SELECT jsonb_agg(jsonb_build_object('id',tipo||':'||coalesce(id_rol::text,'0')||':'||coalesce(id_sede::text,'0'),'tipo',tipo,'rol',coalesce(r.nombre,'Sin Rol'),'sede',coalesce(s.nombre,'Sin Sede'),
  'pendientes',p.pendientes,'otro_revisor',p.otro_revisor,'destino',p.destino) ORDER BY p.pendientes DESC,p.tipo,p.id_rol NULLS LAST,p.id_sede NULLS LAST) FROM pagina p LEFT JOIN public.tb_rol r ON r.id=p.id_rol LEFT JOIN public.tb_sucursal s ON s.id=p.id_sede),'[]'),
 'total',(SELECT count(*) FROM tareas),'total_paginas',(SELECT greatest(1,ceil(count(*)::numeric/p_tamano)) FROM tareas)) INTO resultado;
 RETURN resultado;
END; $function$
