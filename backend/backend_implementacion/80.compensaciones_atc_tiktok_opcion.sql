-- Bloque ATC 2, 02/11/2026. Aplicar después de 73; conserva 55/58 y sus datos.
-- TikTok Live vuelve a ser una opción específica con permiso exacto.
-- No modifica tablas, importes, pagos, casos ni permisos de otros perfiles.
-- No ejecutar contra producción sin preflight y respaldo de funciones/ACL.
BEGIN;
DO $auth$
BEGIN
  IF NOT EXISTS(SELECT 1 FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado
    WHERE u.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO'
      AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))) THEN
    RAISE EXCEPTION 'Se requiere un administrador activo autenticado';
  END IF;
END;
$auth$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_ruta_permitida(p_ruta text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=public
AS $$
  SELECT COALESCE((p_ruta NOT LIKE '/compensaciones/%' AND p_ruta<>'/compensaciones')
    OR p_ruta = ANY(ARRAY[
    '/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/calificaciones',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/referidos',
    '/compensaciones/llamadas','/compensaciones/tarjetas-erroneas','/compensaciones/atenciones',
    '/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/tiktok_live'
  ]::text[]), false);
$$;

-- Actualización acotada y fail-closed del contexto instalado: no reemplaza ramas
-- de jefatura/facturación con una copia histórica ni altera su alcance/ACL.
DO $context$
DECLARE definicion text; anterior text := $old$IF v_recurso='BONO:TIKTOK_LIVE' THEN
      v_ruta := '/compensaciones/atenciones';
    END IF;$old$;
BEGIN
  SELECT pg_get_functiondef('public.f_private_compensacion_contexto(character varying,character varying)'::regprocedure) INTO definicion;
  IF strpos(definicion,'ATC_LIVE_OPCION_80')>0 THEN RETURN; END IF;
  IF (length(definicion)-length(replace(definicion,anterior,'')))/length(anterior)<>1
    OR strpos(definicion,'f_private_compensacion_atc_ruta_permitida')=0 THEN
    RAISE EXCEPTION 'Contrato de contexto distinto de 73: revisar antes de aplicar 80';
  END IF;
  definicion:=replace(definicion,anterior,'-- ATC_LIVE_OPCION_80: conserva la ruta exacta BONO:TIKTOK_LIVE.');
  EXECUTE definicion;
END;
$context$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_ruta_permitida(text) FROM PUBLIC,anon,authenticated;
DO $permissions$
DECLARE activo bigint; actor bigint; destino bigint; usuario record; existente bigint;
BEGIN
  LOCK TABLE public.tb_usuario,public.tb_permiso_menu,public.tb_permiso_usuario IN SHARE ROW EXCLUSIVE MODE;
  SELECT u.id INTO STRICT actor FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado
    WHERE u.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO' AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false));
  SELECT id INTO STRICT activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO';
  SELECT pm.id INTO STRICT destino FROM public.tb_permiso_menu pm
    JOIN public.tb_permiso_menu padre ON padre.id=pm.id_padre AND padre.id_estado=activo AND padre.ruta IS NULL
    WHERE pm.ruta='/compensaciones/otros-bonos/tiktok_live' AND pm.id_estado=activo;
  -- El alta LIVE reutiliza el maestro de Registro de Clientes. Solo usuarios
  -- ATC ya habilitados para ese registro reciben este acceso; no alta masiva.
  FOR usuario IN SELECT u.id FROM public.tb_usuario u WHERE u.id_rol=4 AND u.id_estado=activo
    AND NOT coalesce(u.flag_super_admin,false) AND EXISTS(
      SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      WHERE pu.id_usuario=u.id AND pu.id_estado=activo AND pm.id_estado=activo AND pm.ruta='/compensaciones/atenciones')
    ORDER BY u.id
  LOOP
    SELECT pu.id INTO existente FROM public.tb_permiso_usuario pu WHERE pu.id_usuario=usuario.id AND pu.id_permiso_menu=destino;
    IF existente IS NULL THEN
      PERFORM public.f_post_tb_permiso_usuario(usuario.id,destino,activo,actor);
    ELSIF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario WHERE id=existente AND id_estado=activo) THEN
      PERFORM public.f_patch_tb_permiso_usuario(existente,p_id_estado=>activo,p_id_usuario_registra=>actor);
    END IF;
  END LOOP;
END;
$permissions$;
NOTIFY pgrst,'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_atc_ruta_permitida','f_private_compensacion_contexto')
ORDER BY n.nspname, p.proname;
