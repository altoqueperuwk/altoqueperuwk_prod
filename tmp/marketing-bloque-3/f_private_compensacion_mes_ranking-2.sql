CREATE OR REPLACE FUNCTION public.f_private_compensacion_mes_ranking(p_mes date, p_criterio text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE resultado jsonb; BEGIN
 IF p_mes IS NULL OR p_mes<>date_trunc('month',p_mes)::date OR p_criterio NOT IN('ATENCIONES','CALIFICACIONES') OR p_criterio IS NULL THEN RAISE EXCEPTION 'Criterio o mes inválido'; END IF;
 WITH equipo AS (
 SELECT DISTINCT ON(c.id) c.id,c.nombre_completo,a.id_sucursal,
 public.f_private_compensacion_puntualidad_mes(p_mes,c.id) puntualidad
 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4
 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
 JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
 WHERE a.fecha_inicio<p_mes+interval '1 month' AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_mes)
 AND c.fecha_ingreso<p_mes+interval '1 month' AND (c.fecha_cese IS NULL OR c.fecha_cese>=p_mes)
 ORDER BY c.id,a.fecha_inicio DESC,a.id DESC
 ), fuente AS (
 SELECT eq.*,
 (SELECT count(*) FROM public.tb_compensacion_pancake_conversacion pc WHERE pc.periodo=p_mes AND pc.id_colaborador=eq.id AND pc.efectiva) atenciones,
 (SELECT count(*) FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
 WHERE te.codigo='CALIFICACION_PRESENCIAL' AND ev.id_colaborador_beneficiario=eq.id AND ev.periodo_imputacion=p_mes
 AND ev.estado_evento IN('APROBADO','LIQUIDADO')
 AND public.f_private_compensacion_calificacion_valida(ev.datos,ev.descripcion,eq.id,ev.criterios_validacion_snapshot->'validez_calificacion')
 AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia ref
 CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(ref.id_operacion) op
 WHERE ref.id_evento=ev.id AND ref.tipo_referencia='OPERACION' AND (op->>'pagada')::boolean)) estrellas,
 (SELECT count(DISTINCT coalesce(op->>'raiz',op->>'id')) FROM public.tb_compensacion_evento ev
 JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
 JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=ev.id AND ref.tipo_referencia='OPERACION'
 CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(ref.id_operacion) op
 WHERE te.codigo='CALIFICACION_PRESENCIAL' AND ev.id_colaborador_beneficiario=eq.id AND ev.periodo_imputacion=p_mes
 AND ev.estado_evento IN('APROBADO','LIQUIDADO') AND (op->>'pagada')::boolean
 AND public.f_private_compensacion_calificacion_valida(ev.datos,ev.descripcion,eq.id,ev.criterios_validacion_snapshot->'validez_calificacion')) presenciales,
 EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_identidad pi WHERE pi.periodo=p_mes AND pi.id_colaborador=eq.id) vinculada
 FROM equipo eq
 ), orden AS (
 SELECT id,dense_rank() OVER(ORDER BY CASE WHEN p_criterio='ATENCIONES' THEN atenciones ELSE estrellas END DESC,
 CASE WHEN p_criterio='CALIFICACIONES' THEN presenciales ELSE 0 END DESC) puesto
 FROM fuente WHERE puntualidad->>'estado'='CONSERVA' AND CASE WHEN p_criterio='ATENCIONES' THEN atenciones ELSE estrellas END>0
 ) SELECT jsonb_build_object('periodo',p_mes,'criterio',p_criterio,'bolsa_centimos',10000,
 'revision_fuente',(SELECT revision FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes),
 'certificada',EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes AND certificacion IS NOT NULL),
 'estado',CASE WHEN p_criterio='ATENCIONES' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes) THEN 'SIN_FUENTE'
 WHEN count(*)=0 OR bool_or((p_criterio='ATENCIONES' AND NOT vinculada) OR coalesce(puntualidad->>'estado','SIN_DATOS') NOT IN('CONSERVA','PERDIDO'))
 OR (p_criterio='ATENCIONES' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes AND certificacion IS NOT NULL)) THEN 'EN_REVISION'
 WHEN count(*) FILTER(WHERE o.puesto=1)=0 THEN 'SIN_CANDIDATOS' ELSE 'LISTO' END,
 'candidatos',coalesce(jsonb_agg(jsonb_build_object('id_colaborador',f.id,'nombre',f.nombre_completo,'id_sucursal',f.id_sucursal,
 'atenciones',atenciones,'calificaciones',estrellas,'presenciales',presenciales,'puntualidad',puntualidad,'puesto',o.puesto)
 ORDER BY f.id),'[]')) INTO resultado FROM fuente f LEFT JOIN orden o ON o.id=f.id;
 RETURN resultado||jsonb_build_object('version',md5(resultado::text));
END $function$
