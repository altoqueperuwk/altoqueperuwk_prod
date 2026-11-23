-- Facturacion: PDF pagina 4, consulta propia y responsabilidades. Sin tablas nuevas ni publicacion de matriz.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_ruta_permitida(p_ruta text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
 SELECT coalesce(p_ruta NOT LIKE '/compensaciones/%' OR p_ruta=ANY(ARRAY['/compensaciones/resumen','/compensaciones/colaboradores','/compensaciones/asistencia','/compensaciones/referidos','/compensaciones/incidencias','/compensaciones/evidencias','/compensaciones/auditoria-activa','/compensaciones/mis-bonos-descuentos','/compensaciones/otros-bonos/bono_puntualidad','/compensaciones/otros-bonos/propuesta_innovacion' ]::text[]),false);
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_facturacion_ruta_permitida(text) FROM PUBLIC,anon,authenticated;
CREATE OR REPLACE FUNCTION public.f_get_compensacion_facturacion(p_mes date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; sede bigint; col bigint; asignacion public.tb_compensacion_asignacion%ROWTYPE; version public.tb_compensacion_plan_version%ROWTYPE;
 rutas jsonb; reglas jsonb; penalidades jsonb; mes date:=date_trunc('month',p_mes)::date;
 referencia date; efectiva bigint;
BEGIN
 IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona el periodo'; END IF;
 ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 IF NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=5 AND NOT coalesce(flag_super_admin,false))
   THEN RAISE EXCEPTION 'Consulta exclusiva de Facturacion'; END IF;
 sede:=(ctx->>'id_sucursal_usuario')::bigint; col:=nullif(ctx->>'id_colaborador','')::bigint;
 referencia:=least((mes+interval '1 month - 1 day')::date,(now() AT TIME ZONE 'America/Lima')::date);
 SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='FACTURACION'
 JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
 WHERE a.id_colaborador=col AND a.fecha_inicio<mes+interval '1 month'
   AND (a.fecha_fin IS NULL OR a.fecha_fin>=mes) ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
 -- La configuracion efectiva es la fuente vigente del motor aunque su version
 -- de origen permanezca BORRADOR; no se modifica ni se publica esa version.
 sede:=asignacion.id_sucursal;
 SELECT ce.id_plan_version_origen INTO efectiva FROM public.tb_compensacion_configuracion_efectiva ce
 WHERE ce.id_plan=asignacion.id_plan AND ce.fecha_desde<=referencia ORDER BY ce.fecha_desde DESC,ce.id DESC LIMIT 1;
 IF efectiva IS NOT NULL THEN
   SELECT * INTO version FROM public.tb_compensacion_plan_version WHERE id=efectiva;
 ELSE
   SELECT v.* INTO version FROM public.tb_compensacion_plan_version v WHERE v.id_plan=asignacion.id_plan
     AND v.fecha_inicio<mes+interval '1 month' AND (v.fecha_fin IS NULL OR v.fecha_fin>=mes)
   ORDER BY (v.estado_version='PUBLICADA') DESC,v.numero_version DESC,v.id DESC LIMIT 1;
 END IF;
 SELECT coalesce(jsonb_agg(DISTINCT pm.ruta),'[]') INTO rutas FROM public.tb_permiso_usuario pu
 JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
 JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
 JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
 WHERE pu.id_usuario=(ctx->>'id_usuario')::bigint AND public.f_private_compensacion_facturacion_ruta_permitida(pm.ruta);
 SELECT coalesce(jsonb_agg(to_jsonb(r)),'[]') INTO reglas FROM (
   SELECT DISTINCT ON(co.codigo) co.codigo,co.nombre,r.tipo_calculo,r.monto,r.porcentaje,r.configuracion
   FROM (
     SELECT r.* FROM public.f_private_compensacion_reglas_colaborador_fecha(asignacion.id_plan,referencia,col) r
     WHERE efectiva IS NOT NULL OR version.estado_version='PUBLICADA'
     UNION ALL SELECT r.* FROM public.tb_compensacion_regla r
     WHERE efectiva IS NULL AND version.estado_version IS DISTINCT FROM 'PUBLICADA' AND r.id_plan_version=version.id
   ) r JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto
   JOIN public.tb_estado e ON e.id=r.id_estado AND upper(btrim(e.nombre))='ACTIVO'
   WHERE (r.id_cargo IS NULL OR r.id_cargo=asignacion.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=sede)
   ORDER BY co.codigo,((r.id_cargo IS NOT NULL)::int+(r.id_sucursal IS NOT NULL)::int) DESC,r.prioridad DESC,r.id DESC
 ) r;
 SELECT coalesce(jsonb_agg(jsonb_build_object('codigo',p.codigo,'nombre',p.nombre,'monto',p.monto_referencia,'configuracion',p.configuracion)),'[]')
 INTO penalidades FROM (
   SELECT p.* FROM public.f_private_compensacion_penalidades_fecha(asignacion.id_plan,referencia) p
   WHERE efectiva IS NOT NULL OR version.estado_version='PUBLICADA'
   UNION ALL SELECT p.* FROM public.tb_compensacion_penalidad_tipo p
   WHERE efectiva IS NULL AND version.estado_version IS DISTINCT FROM 'PUBLICADA' AND p.id_plan_version=version.id
 ) p WHERE p.id_cargo=asignacion.id_cargo;
 RETURN jsonb_build_object('mes',mes,'sede',(SELECT nombre FROM public.tb_sucursal WHERE id=sede),'id_colaborador',col,
   'estado',CASE WHEN asignacion.id IS NULL THEN 'SIN_ASIGNACION' WHEN efectiva IS NULL AND version.estado_version IS DISTINCT FROM 'PUBLICADA' THEN 'MATRIZ_PENDIENTE' ELSE 'OK' END,
   'estado_matriz',CASE WHEN efectiva IS NOT NULL THEN 'CONFIGURACION_EFECTIVA' ELSE version.estado_version END,'rutas',rutas,'reglas',reglas,'penalidades',penalidades,
   'auditorias_pendientes',(SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
     WHERE e.id_colaborador_beneficiario=col AND e.periodo_imputacion=mes AND e.estado_evento='PENDIENTE' AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA')),
   'registros_propios',(SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
     WHERE e.id_colaborador_beneficiario=col AND e.periodo_imputacion=mes AND e.estado_evento<>'ANULADO' AND t.codigo IN('PROPUESTA_INNOVACION','REFERIDO')),
   'incidencias_propias',(SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
     WHERE e.id_colaborador_responsable=col AND e.periodo_imputacion=mes AND e.estado_evento='PENDIENTE' AND t.categoria='PENALIDAD'));
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_facturacion(date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_facturacion(date) TO authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_private_compensacion_facturacion_ruta_permitida','f_get_compensacion_facturacion') ORDER BY n.nspname,p.proname;
