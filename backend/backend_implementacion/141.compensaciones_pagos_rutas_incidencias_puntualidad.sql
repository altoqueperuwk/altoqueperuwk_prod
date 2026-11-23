-- 141. Pagos (rol 2): habilita en la lista blanca de rutas de Compensaciones las opciones
--   /compensaciones/incidencias (lectura) y /compensaciones/otros-bonos/bono_puntualidad (Puntualidad y Disciplina).
-- Antes de este SQL, f_private_compensacion_pagos_ruta_permitida las excluia y rutas_permitidas del servidor nunca las devolvia
-- al perfil Pagos aunque tb_permiso_usuario las tuviera asignadas. Solo amplia la lista blanca: no asigna menus a nadie
-- (cada usuario sigue necesitando su permiso en tb_permiso_usuario) y no cambia importes, estados ni datos.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_ruta_permitida(p_ruta text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
 SELECT CASE WHEN p_ruta IS NULL THEN false
 WHEN p_ruta='/sistema' OR p_ruta LIKE '/sistema/%' THEN false
 WHEN p_ruta LIKE '/compensaciones/%' THEN split_part(split_part(rtrim(p_ruta,'/'), '?',1),'#',1)
 IN('/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/mis-bonos-descuentos','/compensaciones/atenciones','/compensaciones/referidos',
 '/compensaciones/calificaciones','/compensaciones/auditoria-activa','/compensaciones/otros-bonos/tiktok_live',
 '/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/reporte_abandono',
 '/compensaciones/incidencias','/compensaciones/otros-bonos/bono_puntualidad')
 ELSE true END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_pagos_ruta_permitida(text) FROM PUBLIC,anon,authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
