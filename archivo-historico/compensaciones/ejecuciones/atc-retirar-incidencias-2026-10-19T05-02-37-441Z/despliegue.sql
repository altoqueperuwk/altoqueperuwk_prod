-- Produccion: respaldo previo y contexto auth.uid() de administrador activo. No ejecutar automaticamente.
BEGIN;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_ruta_permitida(p_ruta text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=public
AS $$
  SELECT COALESCE(p_ruta NOT LIKE '/compensaciones/%' OR p_ruta = ANY(ARRAY[
    '/compensaciones/resumen','/compensaciones/colaboradores','/compensaciones/asistencia',
    '/compensaciones/calificaciones','/compensaciones/otros-bonos/bono_puntualidad',
    '/compensaciones/otros-bonos/colaborador_mes_atenciones','/compensaciones/llamadas',
    '/compensaciones/referidos','/compensaciones/tarjetas-erroneas','/compensaciones/atenciones',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/otros-bonos/propuesta_innovacion',
    '/compensaciones/otros-bonos/tiktok_live',
    '/compensaciones/evidencias','/compensaciones/liquidaciones'
  ]::text[]), false);
$$;
-- ATC: Incidencias deja de ser una pantalla del asesor por decisión funcional.
-- Aplicar primero la función f_private_compensacion_atc_ruta_permitida de 01
-- actualizada (sin /compensaciones/incidencias). No ejecutar 01 completo para
-- este despliegue. La función de contexto existente en 20 aplica esa política.
-- Requiere sesión administrativa activa. Respaldar función y permisos antes.
-- No borra eventos, penalidades ni descuentos; conserva IDs e historial.
DO $$
DECLARE
  actor bigint;
  inactive bigint;
  permission record;
BEGIN
  SELECT u.id INTO actor FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  WHERE u.auth_user_id=auth.uid() AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false));
  IF actor IS NULL THEN RAISE EXCEPTION 'Retirar Incidencias de ATC requiere una sesion administrativa activa'; END IF;
  IF public.f_private_compensacion_atc_ruta_permitida('/compensaciones/incidencias') THEN
    RAISE EXCEPTION 'Actualizar primero la politica ATC del archivo 01';
  END IF;
  SELECT id INTO inactive FROM public.tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1;
  IF inactive IS NULL THEN RAISE EXCEPTION 'No existe estado INACTIVO'; END IF;
  FOR permission IN
    SELECT pu.id FROM public.tb_permiso_usuario pu
    JOIN public.tb_usuario u ON u.id=pu.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu AND pm.ruta='/compensaciones/incidencias'
    JOIN public.tb_estado e ON e.id=pu.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    ORDER BY pu.id FOR UPDATE OF pu
  LOOP
    PERFORM public.f_patch_tb_permiso_usuario(permission.id,p_id_estado=>inactive,p_id_usuario_registra=>actor);
  END LOOP;
END;
$$;

-- Sin ALTER TABLE, DROP COLUMN ni cambios de funciones en este archivo.
-- El trigger existente conserva la auditoría de permisos desactivados.

NOTIFY pgrst,'reload schema';
COMMIT;
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE p.proname IN ('f_private_compensacion_atc_ruta_permitida') ORDER BY n.nspname,p.proname;
