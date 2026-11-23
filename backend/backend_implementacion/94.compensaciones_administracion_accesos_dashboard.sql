-- Administracion bloque 1: lectura operativa global, sin mutaciones ni importes personales.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_administracion_panel(
 p_mes date,p_sede bigint DEFAULT NULL,p_rol bigint DEFAULT NULL,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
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
END; $$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_administracion_panel(date,bigint,bigint,integer,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_administracion_panel(date,bigint,bigint,integer,integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_get_tb_navegacion_x_usuario(p_id_usuario bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_es_super_admin boolean := false;
  v_es_jefe_tienda boolean := false;
  v_usuario jsonb := '{}'::jsonb;
  v_nombres text[];
  v_rutas text[];
  v_menus jsonb := '[]'::jsonb;
BEGIN
  IF p_id_usuario IS NULL OR (
    coalesce(auth.role(), '') <> 'service_role'
    AND NOT EXISTS (
      SELECT 1 FROM public.tb_usuario actor
      JOIN public.tb_estado estado ON estado.id=actor.id_estado AND upper(btrim(estado.nombre))='ACTIVO'
      WHERE actor.id=p_id_usuario
        AND (actor.auth_user_id=auth.uid() OR lower(actor.email)=lower(coalesce(auth.jwt()->>'email','')))
    )
  ) THEN
    RAISE EXCEPTION 'Solo puedes consultar la navegación de tu propia sesión';
  END IF;

  SELECT jsonb_build_object('id',u.id,'nombre',u.nombre,'email',u.email,'flag_super_admin',u.flag_super_admin),
    coalesce(u.flag_super_admin,false),(u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false))
  INTO v_usuario,v_es_super_admin,v_es_jefe_tienda
  FROM public.tb_usuario u WHERE u.id=p_id_usuario;
  IF v_usuario='{}'::jsonb THEN RETURN jsonb_build_object('usuario',NULL,'menus','[]'::jsonb,'rutas_permitidas','[]'::jsonb,'nombres_permitidos','[]'::jsonb); END IF;

  -- Rama exclusiva ATC: permisos por ID/ruta, sin expandir por nombre compartido.
  -- Los aliases URL se resuelven antes de cargar la pagina antigua en frontend.
  IF NOT v_es_super_admin AND EXISTS (
    SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol IN(1,2,4,6)
  ) THEN
    WITH permitidos AS (
      SELECT pm.* FROM public.tb_permiso_menu pm
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE (pm.ruta IS NULL OR (pm.ruta<>'/atencion/mi-enlace-qr'
        AND (CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=1) THEN true WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=6)
        THEN public.f_private_compensacion_marketing_ruta_permitida(pm.ruta::text)
        WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=2)
        THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
        ELSE public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) END)))
        AND EXISTS (SELECT 1 FROM public.tb_permiso_usuario pu
          JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
          WHERE pu.id_usuario=p_id_usuario AND pu.id_permiso_menu=pm.id)
    ), visibles AS (
      SELECT p.* FROM permitidos p
      UNION
      SELECT pm.* FROM public.tb_permiso_menu pm
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pm.ruta IS NULL AND EXISTS(SELECT 1 FROM permitidos c WHERE c.id_padre=pm.id)
    )
    SELECT coalesce(jsonb_agg(jsonb_build_object('id',r.id,'nombre',r.nombre,'ruta',r.ruta,
      'icono',r.icono,'orden',r.orden,'children',coalesce((
        SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre,'ruta',c.ruta,
          'icono',c.icono,'orden',c.orden) ORDER BY c.orden,c.id)
        FROM visibles c WHERE c.id_padre=r.id),'[]'::jsonb)) ORDER BY r.orden,r.id),'[]'::jsonb)
    INTO v_menus FROM visibles r WHERE r.id_padre IS NULL;
    SELECT array_agg(pm.nombre ORDER BY pm.orden,pm.id),array_agg(pm.ruta ORDER BY pm.orden,pm.id)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pm.ruta<>'/atencion/mi-enlace-qr'
      AND (CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=6)
        THEN public.f_private_compensacion_marketing_ruta_permitida(pm.ruta::text)
        WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=2)
        THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
        ELSE public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) END)
      AND EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu
        JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
        WHERE pu.id_usuario=p_id_usuario AND pu.id_permiso_menu=pm.id);
    RETURN jsonb_build_object('usuario',v_usuario,'menus',v_menus,
      'rutas_permitidas',to_jsonb(coalesce(v_rutas,ARRAY[]::text[])),
      'nombres_permitidos',to_jsonb(coalesce(v_nombres,ARRAY[]::text[])));
  END IF;

  IF v_es_super_admin THEN
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden,pm.id),NULL),array_remove(array_agg(pm.ruta ORDER BY pm.orden,pm.id),NULL)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO');
  ELSE
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden,pm.id),NULL),array_remove(array_agg(pm.ruta ORDER BY pm.orden,pm.id),NULL)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    LEFT JOIN public.tb_permiso_usuario pu ON pu.id_permiso_menu=pm.id AND pu.id_usuario=p_id_usuario
      AND pu.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
      AND (pu.id IS NOT NULL OR (v_es_jefe_tienda AND pm.ruta='/sistema/permiso-usuario'));
  END IF;

  WITH permitidos AS (
    SELECT DISTINCT pm.* FROM public.tb_permiso_menu pm
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
      AND (v_es_super_admin OR pm.nombre=ANY(coalesce(v_nombres,ARRAY[]::text[])) OR pm.id IN (
        SELECT child.id_padre FROM public.tb_permiso_menu child
        WHERE child.nombre=ANY(coalesce(v_nombres,ARRAY[]::text[])) AND child.id_padre IS NOT NULL))
  ), raices AS (SELECT p.* FROM permitidos p WHERE p.id_padre IS NULL)
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',r.id,'nombre',r.nombre,'ruta',r.ruta,'icono',r.icono,'orden',r.orden,
    'children',coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre,'ruta',c.ruta,'icono',c.icono,'orden',c.orden)
      ORDER BY c.orden,c.id) FROM permitidos c WHERE c.id_padre=r.id),'[]'::jsonb)) ORDER BY r.orden,r.id),'[]'::jsonb)
  INTO v_menus FROM raices r;
  RETURN jsonb_build_object('usuario',v_usuario,'menus',coalesce(v_menus,'[]'::jsonb),
    'rutas_permitidas',to_jsonb(coalesce(v_rutas,ARRAY[]::text[])),
    'nombres_permitidos',to_jsonb(coalesce(v_nombres,ARRAY[]::text[])));
END;
$function$
;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_get_compensacion_administracion_panel','f_get_tb_navegacion_x_usuario') ORDER BY n.nspname,p.proname;
