'use strict';
const fs=require('node:fs'),path=require('node:path');
const base=path.join(__dirname,'../backend/backend_implementacion');
const extract=(file,name)=>{const s=fs.readFileSync(path.join(base,file),'utf8');const start=s.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'(');if(start<0)throw Error(name);const end=s.indexOf('$$;',s.indexOf('AS $$',start));if(end<0)throw Error(name);return s.slice(start,end+3);};
let team=extract('72.compensaciones_liderazgo_seguimiento.sql','f_private_compensacion_liderazgo_equipo');
team=team.replace('greatest(l.inicio,j.inicio_laboral,a.fecha_inicio,c.fecha_ingreso)','greatest(l.inicio,j.inicio_laboral,a.fecha_inicio,c.fecha_ingreso,eq.fecha_desde)')
 .replace('least(j.fecha_fin,j.fecha_cese,a.fecha_fin,c.fecha_cese)','least(j.fecha_fin,j.fecha_cese,a.fecha_fin,c.fecha_cese,eq.fecha_hasta)')
 .replace('JOIN jefe j ON j.id_sucursal=a.id_sucursal',`JOIN public.tb_compensacion_equipo_liderazgo eq ON eq.id_subordinado=c.id AND eq.id_jefe=p_id_jefe
  CROSS JOIN jefe j`)
 .replace('WHERE c.id<>p_id_jefe AND',`WHERE eq.fecha_desde<=l.corte AND (eq.fecha_hasta IS NULL OR eq.fecha_hasta>=l.corte)
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_equipo_liderazgo posterior
      WHERE posterior.id_subordinado=eq.id_subordinado AND posterior.fecha_desde>eq.fecha_desde AND posterior.fecha_desde<=l.corte)
    AND EXISTS(SELECT 1 FROM public.tb_estado ec WHERE ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO')
    AND c.id<>p_id_jefe AND`);
let follow=extract('72.compensaciones_liderazgo_seguimiento.sql','f_private_compensacion_liderazgo_seguimiento').replaceAll('No hay ATC con asignacion laboral vigente en la sede del jefe para la fecha evaluada','No hay ATC con asignacion explicita al equipo y vigencia laboral para la fecha evaluada');
let innovation=extract('81.compensaciones_atc_innovacion_registro.sql','f_post_compensacion_atc_innovacion_registrar')
 .replace('id_rol=4 AND auth_user_id=auth.uid()','id_rol IN(3,4) AND auth_user_id=auth.uid()')
 .replace('Esta captura corresponde al colaborador ATC autenticado','Esta captura corresponde al colaborador ATC o Jefatura autenticado');
innovation=innovation.replace("  SELECT t.id INTO STRICT tipo",`  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=3)
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
      JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE a.id_colaborador=colaborador AND a.fecha_inicio<=p_fecha AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_fecha)) THEN
    RAISE EXCEPTION 'No tienes asignación de Jefatura para la fecha de la propuesta'; END IF;
  SELECT t.id INTO STRICT tipo`);
let listing=extract('58.compensaciones_tiktok_clientes_seguimiento.sql','f_get_compensacion_tiktok_clientes');
listing=listing.replace("     AND ((j->>'fecha_registro')",`     AND public.f_private_compensacion_equipo_visible(ctx,(j->>'id_colaborador')::bigint,
       ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date)
     AND ((j->>'fecha_registro')`);
let storage=extract('45.compensaciones_tiktok_evidencia_storage.sql','f_private_compensacion_tiktok_storage');
storage=storage.replace("      AND evidencia.item->>'path'=p_ruta\n      AND (",`      AND evidencia.item->>'path'=p_ruta
      AND public.f_private_compensacion_equipo_visible(v_contexto,ev.id_colaborador_beneficiario,
        (ev.fecha_evento AT TIME ZONE 'America/Lima')::date)
      AND (`);
// CRLF sources are normalized before replacement where whitespace matters.
if(!storage.includes('f_private_compensacion_equipo_visible')) {
 storage=storage.replace(/AND evidencia.item->>'path'=p_ruta\s+AND \(/,`AND evidencia.item->>'path'=p_ruta
      AND public.f_private_compensacion_equipo_visible(v_contexto,ev.id_colaborador_beneficiario,
        (ev.fecha_evento AT TIME ZONE 'America/Lima')::date)
      AND (`);
}
for(const [name,s,marker] of [['team',team,'eq.fecha_desde'],['innovation',innovation,"id_rol IN(3,4)"],['list',listing,'f_private_compensacion_equipo_visible'],['storage',storage,'f_private_compensacion_equipo_visible']])if(!s.includes(marker))throw Error(name);
let duties=extract('63.compensaciones_jefatura.sql','f_get_compensacion_jefatura');
duties=duties.replace('WHERE u.id_rol=4 AND u.id_sucursal=sede)',`WHERE u.id_rol=4 AND public.f_private_compensacion_equipo_visible(ctx,
     (SELECT c.id FROM public.tb_compensacion_colaborador c WHERE c.id_usuario=u.id),referencia,false))`)
 .replace("AND e.id_colaborador_beneficiario IS DISTINCT FROM col AND e.id_usuario_registra",`AND public.f_private_compensacion_equipo_visible(ctx,e.id_colaborador_beneficiario,
         (e.fecha_evento AT TIME ZONE 'America/Lima')::date,false)
       AND e.id_colaborador_responsable IS DISTINCT FROM col
       AND e.id_colaborador_beneficiario IS DISTINCT FROM col AND e.id_usuario_registra`)
 .replace("WHERE a.id_sucursal=sede AND s.estado_solicitud='PENDIENTE'",`WHERE public.f_private_compensacion_equipo_visible(ctx,a.id_colaborador,j.fecha,false)
       AND s.id_usuario_solicita IS DISTINCT FROM (ctx->>'id_usuario')::bigint AND s.estado_solicitud='PENDIENTE'`);
const parts=[team,follow,innovation,listing,storage,duties];
const names=parts.map(s=>s.match(/FUNCTION public\.(\w+)/)[1]);
const grants=`REVOKE ALL ON FUNCTION public.f_private_compensacion_liderazgo_equipo(date,bigint,date) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liderazgo_seguimiento(date,bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_atc_innovacion_registrar(date,text,text,uuid,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_atc_innovacion_registrar(date,text,text,uuid,boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date) TO authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_storage(character varying,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_private_compensacion_tiktok_storage(character varying,text) TO authenticated;`;
fs.writeFileSync(path.join(base,'85.compensaciones_jefatura_bonos_propios.sql'),`-- Bloque 3 Jefatura. Aplicar despues de SQL84. Sin DDL, tarifas nuevas ni pagos.
-- Conserva mes fuente y calculo por unidad de SQL29; seguimiento diario provisional.
-- La captura atomica conserva el nombre de RPC por compatibilidad con ATC.
${parts.join('\n\n')}\n${grants}
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN (${names.map(n=>"'"+n+"'").join(',')})
ORDER BY n.nspname,p.proname;
`);
console.log('SQL85: '+names.length+' funciones');
