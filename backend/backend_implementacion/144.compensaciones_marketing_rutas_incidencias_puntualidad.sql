-- 144. Marketing (rol 6): habilita en la lista blanca de rutas de Compensaciones las opciones
--   /compensaciones/incidencias (lectura propia) y /compensaciones/otros-bonos/bono_puntualidad (Puntualidad y Disciplina).
-- Antes de este SQL, f_private_compensacion_marketing_ruta_permitida (SQL 92) las excluia y rutas_permitidas del servidor
-- nunca las devolvia al perfil Marketing aunque tb_permiso_usuario las tuviera asignadas. Solo amplia la lista blanca:
-- no asigna menus a nadie (cada usuario sigue necesitando su permiso en tb_permiso_usuario) y no cambia importes ni datos.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_ruta_permitida(p_ruta text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
 SELECT CASE WHEN p_ruta IS NULL THEN false
 WHEN split_part(split_part(rtrim(p_ruta,'/'),'?',1),'#',1) IN('/sistema','/reportes','/dashboard')
   OR p_ruta LIKE '/sistema/%' OR p_ruta LIKE '/reportes/%' THEN false
 WHEN p_ruta='/compensaciones' OR p_ruta LIKE '/compensaciones/%' THEN split_part(split_part(rtrim(p_ruta,'/'),'?',1),'#',1)
   IN('/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/mis-bonos-descuentos','/compensaciones/referidos','/compensaciones/otros-bonos/tiktok_live','/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/video_viral','/compensaciones/otros-bonos/recuperacion_cliente','/compensaciones/otros-bonos/alerta_temprana',
   '/compensaciones/incidencias','/compensaciones/otros-bonos/bono_puntualidad')
 ELSE true END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_ruta_permitida(text) FROM PUBLIC,anon,authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
