-- 142. Control de Pagos: lectura del Jefe Superior (pedido A-1).
-- f_get_compensacion_pagos_control permite ahora que el cargo activo JEFE_SUPERIOR_PAGOS consulte a otro colaborador de Pagos
-- (los demas perfiles de Pagos siguen limitados a si mismos: 'Consulta exclusiva de tus controles'), devuelve es_jefe_superior y,
-- para el Jefe Superior, la lista colaboradores con todo el equipo activo de Pagos. puede_descargo solo es true sobre las
-- incidencias propias. Firma y demas campos sin cambios. NO modifica funciones de escritura (voucher, cuadre, descargo).
BEGIN;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_pagos_control(p_mes date, p_colaborador bigint DEFAULT NULL::bigint, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20, p_inc_pagina integer DEFAULT 1)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; col bigint; mes date; resultado jsonb; admin boolean; jefe boolean:=false; propio bigint;
BEGIN
 ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 IF coalesce((ctx->>'es_super_admin')::boolean,false) THEN PERFORM public.f_private_compensacion_contexto('AUDITORIA','CONSULTAR'); END IF;admin:=coalesce((ctx->>'es_super_admin')::boolean,false);
 col:=coalesce(p_colaborador,(ctx->>'id_colaborador')::bigint);mes:=date_trunc('month',p_mes)::date;
 propio:=(ctx->>'id_colaborador')::bigint;
 IF NOT admin THEN
  jefe:=(public.f_private_compensacion_pagos_perfil(propio)->>'codigo')='JEFE_SUPERIOR_PAGOS';
  IF col IS DISTINCT FROM propio AND NOT jefe THEN RAISE EXCEPTION 'Consulta exclusiva de tus controles'; END IF;
 END IF;
 IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_inc_pagina IS NULL OR p_inc_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Periodo o paginacion invalida'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2 WHERE c.id=col) THEN
  IF NOT admin OR p_colaborador IS NOT NULL THEN RAISE EXCEPTION 'Selecciona un colaborador de Pagos'; END IF;
  col:=NULL;
 END IF;
 WITH fuentes AS MATERIALIZED(SELECT d FROM public.f_private_compensacion_pagos_fuentes(col,mes) d),
 pagina AS(SELECT d FROM fuentes ORDER BY (d->>'fecha')::timestamptz DESC,(d->>'id')::bigint DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('id_colaborador',col,'es_admin',admin,'es_jefe_superior',jefe,'mes',mes,'plazo_horas',48,
 'total',(SELECT count(*) FROM fuentes),'total_paginas',(SELECT greatest(1,ceil(count(*)::numeric/p_tamano)) FROM fuentes),
 'items',coalesce((SELECT jsonb_agg(d) FROM pagina),'[]'),
 'resumen',public.f_private_compensacion_pagos_cuadre_fuente(col,mes),
 'incidencias_paginas',(SELECT greatest(1,ceil(count(*)::numeric/p_tamano)) FROM public.tb_compensacion_evento ex WHERE ex.id_colaborador_responsable=col AND ex.id_penalidad_tipo IS NOT NULL AND ex.periodo_imputacion=mes AND ex.estado_evento NOT IN('BORRADOR','ANULADO')),
 'colaboradores',coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre_completo) ORDER BY c.nombre_completo)
  FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2
  WHERE (admin OR jefe OR c.id=col) AND EXISTS(SELECT 1 FROM public.tb_estado e WHERE e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO')),'[]'),
 'incidencias',coalesce((SELECT jsonb_agg(jsonb_build_object('id',e.id,'concepto',pt.nombre,'fecha',e.fecha_evento,'estado',e.estado_evento,
  'motivo',e.descripcion,'importe',CASE WHEN e.estado_evento IN('APROBADO','LIQUIDADO') THEN e.importe_aprobado END,
  'puede_descargo',NOT admin AND col IS NOT DISTINCT FROM propio AND e.estado_evento='PENDIENTE' AND pt.requiere_respuesta AND NOT EXISTS(
   SELECT 1 FROM public.tb_compensacion_evento_revision r WHERE r.id_evento=e.id AND r.etapa='DESCARGO'
    AND r.numero_paso>coalesce((SELECT max(numero_paso) FROM public.tb_compensacion_evento_revision re WHERE re.id_evento=e.id AND re.decision='ENVIADO'),0))) ORDER BY e.fecha_evento DESC,e.id DESC)
  FROM (SELECT ex.* FROM public.tb_compensacion_evento ex WHERE ex.id_colaborador_responsable=col AND ex.id_penalidad_tipo IS NOT NULL AND ex.periodo_imputacion=mes AND ex.estado_evento NOT IN('BORRADOR','ANULADO') ORDER BY ex.fecha_evento DESC,ex.id DESC LIMIT p_tamano OFFSET (p_inc_pagina::bigint-1)*p_tamano) e JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=e.id_penalidad_tipo
  WHERE e.id_colaborador_responsable=col AND e.periodo_imputacion=mes AND e.estado_evento NOT IN('BORRADOR','ANULADO')),'[]'),
 'cuadre',coalesce((SELECT jsonb_build_object('estado',CASE WHEN e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_pagos_evento_vigente(e.id) AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo pe ON pe.id=l.id_periodo WHERE l.id_colaborador=col AND pe.periodo=mes AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')) THEN 'EN_REVISION' ELSE e.estado_evento END,
 'importe',CASE WHEN e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_pagos_evento_vigente(e.id) AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo pe ON pe.id=l.id_periodo WHERE l.id_colaborador=col AND pe.periodo=mes AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')) THEN NULL ELSE e.importe_aprobado END,'motivo',e.descripcion)
  FROM public.tb_compensacion_evento e WHERE e.clave_origen='PAGOS_CUADRE:'||col||':'||mes ORDER BY e.id DESC LIMIT 1),'{}')) INTO resultado;
 RETURN resultado;
END; 
$function$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_pagos_control(date,bigint,integer,integer,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_pagos_control(date,bigint,integer,integer,integer) TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;
