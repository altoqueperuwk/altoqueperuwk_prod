-- 109. Equipo operativo de Jefatura por asignaciones vigentes de la misma sede.
-- Corrige el helper de SQL82 que aun exigia tb_compensacion_equipo_liderazgo.
-- Conserva las comprobaciones de contexto/permiso de cada RPC consumidora.
-- No crea relaciones de equipo ni cambia asignaciones, tarifas o liderazgo calculado.
BEGIN;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_equipo_visible(
  p_contexto jsonb, p_colaborador bigint, p_fecha date, p_incluir_propio boolean DEFAULT true
) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER
SET search_path=pg_catalog,public AS $equipo$
  WITH actor AS (
    SELECT u.id,c.id colaborador
    FROM public.tb_usuario u
    LEFT JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
    WHERE u.id=(p_contexto->>'id_usuario')::bigint
      AND u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false)
  ), fecha AS (
    SELECT coalesce(p_fecha,(now() AT TIME ZONE 'America/Lima')::date) dia
  ), asignaciones AS (
    -- Elegir la ultima asignacion vigente antes de comparar sede/cargo: un
    -- traslado o cambio de cargo no debe rescatar una asignacion anterior.
    SELECT DISTINCT ON (a.id_colaborador) a.id_colaborador,a.id_sucursal,a.id_cargo
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    CROSS JOIN fecha f
    WHERE f.dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
      AND a.id_colaborador IN ((p_contexto->>'id_colaborador')::bigint,p_colaborador)
    ORDER BY a.id_colaborador,a.fecha_inicio DESC,a.id DESC
  )
  SELECT CASE WHEN NOT EXISTS(SELECT 1 FROM actor) THEN true ELSE coalesce(
    (coalesce(p_incluir_propio,false) AND p_colaborador=(p_contexto->>'id_colaborador')::bigint)
    OR EXISTS (
      SELECT 1 FROM actor j
      JOIN public.tb_compensacion_colaborador jefe ON jefe.id=j.colaborador
        AND jefe.id=(p_contexto->>'id_colaborador')::bigint
      JOIN public.tb_estado ej ON ej.id=jefe.id_estado AND upper(btrim(ej.nombre))='ACTIVO'
      JOIN public.tb_usuario uj ON uj.id=j.id
      JOIN public.tb_estado euj ON euj.id=uj.id_estado AND upper(btrim(euj.nombre))='ACTIVO'
      JOIN asignaciones aj ON aj.id_colaborador=jefe.id
      JOIN public.tb_compensacion_cargo cj ON cj.id=aj.id_cargo AND cj.codigo='JEFE_TIENDA'
      JOIN public.tb_estado ecj ON ecj.id=cj.id_estado AND upper(btrim(ecj.nombre))='ACTIVO'
      JOIN asignaciones ac ON ac.id_sucursal=aj.id_sucursal AND ac.id_colaborador=p_colaborador
      JOIN public.tb_compensacion_colaborador c ON c.id=ac.id_colaborador AND c.id<>jefe.id
      JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
      JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol NOT IN(1,3) AND NOT coalesce(u.flag_super_admin,false)
      JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_compensacion_cargo ca ON ca.id=ac.id_cargo AND ca.codigo<>'JEFE_TIENDA'
      JOIN public.tb_estado eca ON eca.id=ca.id_estado AND upper(btrim(eca.nombre))='ACTIVO'
      CROSS JOIN fecha f
      WHERE aj.id_sucursal=(p_contexto->>'id_sucursal_alcance')::bigint
        AND f.dia BETWEEN jefe.fecha_ingreso AND coalesce(jefe.fecha_cese,'infinity'::date)
        AND f.dia BETWEEN c.fecha_ingreso AND coalesce(c.fecha_cese,'infinity'::date)
    ),false) END;
$equipo$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_equipo_visible(jsonb,bigint,date,boolean) FROM PUBLIC,anon,authenticated;
COMMIT;

-- DROP informativo; no ejecutar el resultado al instalar.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_equipo_visible')
ORDER BY n.nspname,p.proname;
