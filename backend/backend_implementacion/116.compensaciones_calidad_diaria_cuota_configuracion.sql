-- SQL116. Cuota diaria de calidad por sede desde la configuracion de metas.
-- Aplicar despues de SQL115. Solo reemplaza f_get_compensacion_calidad_diaria:
-- la cuota ya no se deduce del nombre de la sede (LINCE/NORTE/SUR), se lee de
-- tb_compensacion_meta_sede con los indicadores CALIDAD_MENSAJES_DIA y
-- CALIDAD_RESPUESTAS_DIA (unidad UNIDAD), por plan, sede y mes, con herencia de
-- la ultima cuota conocida (mismo criterio que f_private_compensacion_meta_evaluar).
-- Sin ALTER TABLE: la tabla y sus funciones de guardado de metas ya aceptan cualquier indicador.
-- Sin cuota configurada la sede queda "Cuota por definir"; el control sigue siendo
-- informativo y no concede ni anula el bono de Meta de Sede.
-- f_put_compensacion_calidad_diaria no cambia: toma la cuota de este catalogo.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_calidad_diaria(p_fecha date)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; miembros jsonb; filas jsonb;
BEGIN
 ctx:=public.f_private_compensacion_contexto('BONO:META_SEDE_SAFETYPAY','CONSULTAR');
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) AND NOT EXISTS(
   SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=3
 ) THEN RAISE EXCEPTION 'Control exclusivo de Jefatura y Administracion'; END IF;
 IF p_fecha IS NULL THEN RAISE EXCEPTION 'Fecha obligatoria'; END IF;
 WITH personas AS (
   SELECT c.id,c.nombre_completo nombre,a.id_sucursal,s.nombre sede,q.meta_mensajes,q.meta_respuestas
   FROM public.tb_compensacion_colaborador c
   JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
   JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
   JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
   JOIN LATERAL (SELECT aa.* FROM public.tb_compensacion_asignacion aa JOIN public.tb_estado ea ON ea.id=aa.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
     WHERE aa.id_colaborador=c.id AND p_fecha BETWEEN aa.fecha_inicio AND coalesce(aa.fecha_fin,'infinity'::date)
     ORDER BY aa.fecha_inicio DESC,aa.id DESC LIMIT 1) a ON true
   JOIN public.tb_sucursal s ON s.id=a.id_sucursal
   JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
   CROSS JOIN LATERAL (SELECT
     (SELECT round(m.valor_meta)::integer FROM public.tb_compensacion_meta_sede m
       JOIN public.tb_compensacion_plan_version pv ON pv.id=m.id_plan_version
       JOIN public.tb_estado em ON em.id=m.id_estado AND upper(btrim(em.nombre))='ACTIVO'
       WHERE pv.id_plan=a.id_plan AND pv.estado_version IN('BORRADOR','PUBLICADA') AND m.id_sucursal=a.id_sucursal
         AND m.codigo_indicador='CALIDAD_MENSAJES_DIA' AND m.unidad='UNIDAD' AND m.periodo<=date_trunc('month',p_fecha)::date
       ORDER BY m.periodo DESC,(pv.estado_version='BORRADOR') DESC,pv.numero_version DESC,m.id DESC LIMIT 1) meta_mensajes,
     (SELECT round(m.valor_meta)::integer FROM public.tb_compensacion_meta_sede m
       JOIN public.tb_compensacion_plan_version pv ON pv.id=m.id_plan_version
       JOIN public.tb_estado em ON em.id=m.id_estado AND upper(btrim(em.nombre))='ACTIVO'
       WHERE pv.id_plan=a.id_plan AND pv.estado_version IN('BORRADOR','PUBLICADA') AND m.id_sucursal=a.id_sucursal
         AND m.codigo_indicador='CALIDAD_RESPUESTAS_DIA' AND m.unidad='UNIDAD' AND m.periodo<=date_trunc('month',p_fecha)::date
       ORDER BY m.periodo DESC,(pv.estado_version='BORRADOR') DESC,pv.numero_version DESC,m.id DESC LIMIT 1) meta_respuestas
   ) q
   WHERE p_fecha BETWEEN c.fecha_ingreso AND coalesce(c.fecha_cese,'infinity'::date)
     AND (coalesce((ctx->>'es_super_admin')::boolean,false) OR public.f_private_compensacion_equipo_visible(ctx,c.id,p_fecha,false))
 ) SELECT coalesce(jsonb_agg(to_jsonb(p) ORDER BY nombre),'[]') INTO miembros FROM personas p;
 SELECT coalesce(jsonb_agg(to_jsonb(d)-'historial' || jsonb_build_object('nombre',m->>'nombre','sede',m->>'sede',
   'cumple',CASE WHEN d.meta_mensajes IS NULL OR d.meta_respuestas IS NULL THEN NULL ELSE d.calidad_conforme AND d.mensajes>=d.meta_mensajes AND d.respuestas>=d.meta_respuestas END)
   ORDER BY m->>'nombre'),'[]') INTO filas
 FROM public.tb_compensacion_calidad_diaria d JOIN jsonb_array_elements(miembros) m ON (m->>'id')::bigint=d.id_colaborador
 WHERE d.fecha=p_fecha;
 RETURN jsonb_build_object('miembros',miembros,'items',filas,'fuente','CAPTURA_MANUAL_AUDITADA','margen_aplicado',0);
END $$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_calidad_diaria(date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_calidad_diaria(date) TO authenticated;

-- DROP informativo; no ejecutar el resultado al instalar.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_get_compensacion_calidad_diaria')
ORDER BY n.nspname,p.proname;
