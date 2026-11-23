-- ATC objetivo (README/00-contrato-transversal, 2026-10-31).
-- Aplicacion PENDIENTE. No ejecutar 01/20/35/41/51 completos.
-- Instalar despues de 42/49/60/61 y 51; este es el override ATC vigente.
-- Conserva firmas, JSON, ramas de otros roles y motores. No crea RPC cliente.
-- Sin accesos GLOBAL, DDL de tablas ni cambios de catalogos compartidos.
-- Preflight en staging: contrastar pg_get_functiondef/proacl con 20/35/51 locales;
-- abortar ante drift no revisado. Respaldar definiciones, ACL y permisos/historial.
-- Ejecutar como propietario de funciones con JWT de administrador ACTIVO (auth.uid).
-- Transaccion atomica e idempotente. No ejecutar sobre BD/remota sin validacion.
-- Alias URL: frontend redirige solo con destino canonico en rutas_permitidas.
-- Liquidaciones?vista=bonos-descuentos NO obtiene permiso LIQUIDACIONES.
BEGIN;
DO $$
BEGIN
  IF NOT EXISTS(SELECT 1 FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado
    WHERE u.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO'
      AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))) THEN
    RAISE EXCEPTION 'La alineacion ATC requiere un administrador activo autenticado';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_ruta_permitida(p_ruta text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=public
AS $$
  SELECT COALESCE((p_ruta NOT LIKE '/compensaciones/%' AND p_ruta<>'/compensaciones')
    OR p_ruta = ANY(ARRAY[
    '/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/calificaciones',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/referidos',
    '/compensaciones/llamadas','/compensaciones/tarjetas-erroneas','/compensaciones/atenciones',
    '/compensaciones/otros-bonos/propuesta_innovacion'
  ]::text[]), false);
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_contexto(
  p_recurso character varying,
  p_accion character varying
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor public.tb_usuario%ROWTYPE;
  v_id_colaborador bigint;
  v_es_super_admin boolean := false;
  v_permitido boolean := false;
  v_ruta text;
  v_jefe boolean;
  v_alias_atc boolean := false;
  v_capacidades jsonb;
  v_es_evidencia boolean;
  v_recurso character varying := UPPER(TRIM(COALESCE(p_recurso, '')));
  v_accion character varying := UPPER(TRIM(COALESCE(p_accion, '')));
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Se requiere una sesion autenticada';
  END IF;

  SELECT u.*
  INTO v_actor
  FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id = u.id_estado
  WHERE u.auth_user_id = auth.uid()
    AND UPPER(e.nombre) = 'ACTIVO'
  LIMIT 1;

  IF v_actor.id IS NULL THEN
    RAISE EXCEPTION 'El usuario autenticado no tiene un perfil operativo activo';
  END IF;

  SELECT c.id
  INTO v_id_colaborador
  FROM public.tb_compensacion_colaborador c
  JOIN public.tb_estado e ON e.id = c.id_estado
  WHERE c.id_usuario = v_actor.id
    AND UPPER(e.nombre) = 'ACTIVO'
  LIMIT 1;

  -- Mantener la misma semantica administrativa del sistema actual:
  -- el rol Administrador (id_rol = 1) tambien tiene alcance global aunque
  -- su flag_super_admin no haya sido marcado de forma individual.
  v_es_super_admin := COALESCE(v_actor.flag_super_admin, false)
    OR v_actor.id_rol = 1;
  v_es_evidencia := v_recurso IN ('EVIDENCIAS','CATALOGO_EVIDENCIAS','LLAMADAS','REFERIDOS','CALIFICACIONES','TARJETAS','AUDITORIA')
    OR (v_recurso LIKE 'BONO:%' AND EXISTS (
      SELECT 1 FROM public.tb_compensacion_evento_tipo t
      JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE t.categoria='OTRO' AND t.codigo=substring(v_recurso FROM 6) AND t.codigo<>'META_AREA'));
  IF (v_recurso NOT IN('RESUMEN','MIS_BONOS','COLABORADORES','ASISTENCIA','INCIDENCIAS','LIQUIDACIONES','CIERRES','CONFIGURACION','REPORTES') AND NOT v_es_evidencia)
    OR v_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR','REVISAR','APROBAR','PAGAR','CERRAR','CONFIGURAR') THEN
    RAISE EXCEPTION 'Recurso o acción de compensaciones inválido';
  END IF;
  IF NOT v_es_super_admin AND v_actor.id_rol=3 AND v_actor.id_sucursal IS NULL THEN
    RAISE EXCEPTION 'El jefe de sede debe tener una sede asignada';
  END IF;

  IF v_es_super_admin THEN
    RETURN jsonb_build_object(
      'id_usuario', v_actor.id,
      'id_sucursal_usuario', v_actor.id_sucursal,
      'id_colaborador', v_id_colaborador,
      'es_super_admin', true,
      'recurso', v_recurso,
      'accion', v_accion,
      'alcance', 'GLOBAL',
      'id_sucursal_alcance', NULL,
      'puede_consultar',true,'puede_registrar',true,'puede_editar',true,
      'puede_revisar',true,'puede_aprobar',true,'puede_pagar',true,'puede_cerrar',true,'puede_configurar',true
    );
  END IF;

  IF v_recurso='LIQUIDACIONES' THEN RAISE EXCEPTION 'Liquidaciones es exclusiva de administracion'; END IF;
  IF v_actor.id_rol=3 AND v_recurso IN('CIERRES','CONFIGURACION','REPORTES') THEN
    RAISE EXCEPTION 'La administracion de planillas, cierres y configuracion no corresponde a Jefatura';
  END IF;
  v_ruta := CASE v_recurso
    WHEN 'RESUMEN' THEN '/compensaciones/resumen'
    WHEN 'MIS_BONOS' THEN '/compensaciones/mis-bonos-descuentos'
    WHEN 'COLABORADORES' THEN '/compensaciones/colaboradores'
    WHEN 'ASISTENCIA' THEN '/compensaciones/asistencia'
    WHEN 'EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'CATALOGO_EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'LLAMADAS' THEN '/compensaciones/llamadas'
    WHEN 'REFERIDOS' THEN '/compensaciones/referidos'
    WHEN 'CALIFICACIONES' THEN '/compensaciones/calificaciones'
    WHEN 'TARJETAS' THEN '/compensaciones/tarjetas-erroneas'
    WHEN 'INCIDENCIAS' THEN '/compensaciones/incidencias'
    WHEN 'AUDITORIA' THEN '/compensaciones/auditoria-activa'
    WHEN 'LIQUIDACIONES' THEN '/compensaciones/liquidaciones'
    WHEN 'CIERRES' THEN '/compensaciones/cierres'
    WHEN 'CONFIGURACION' THEN '/compensaciones/configuracion'
    WHEN 'REPORTES' THEN '/compensaciones/reportes'
    ELSE CASE WHEN v_recurso LIKE 'BONO:%' THEN '/compensaciones/otros-bonos/'||lower(substring(v_recurso FROM 6)) END END;
  IF v_ruta IS NULL THEN RAISE EXCEPTION 'Recurso de compensaciones inválido: %',v_recurso; END IF;
  -- Alias internos de lectura: la antigua asignacion nunca es autoridad.
  -- Colaboradores y EVIDENCIAS NO son aliases: siguen denegados a ATC.
  IF v_actor.id_rol=4 THEN
    IF v_id_colaborador IS NULL OR NOT EXISTS (
      SELECT 1 FROM public.tb_compensacion_colaborador c
      JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
      JOIN public.tb_estado ec ON ec.id=ca.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
      WHERE c.id=v_id_colaborador AND c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
        AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date)
        AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
    ) THEN RAISE EXCEPTION 'ATC requiere colaborador y asignacion vigentes'; END IF;
    v_alias_atc := v_recurso IN ('MIS_BONOS','BONO:BONO_PUNTUALIDAD',
      'BONO:LIDERAZGO_SUBORDINADO','BONO:COLABORADOR_MES_ATENCIONES');
    IF v_alias_atc THEN
      IF v_accion<>'CONSULTAR' THEN RAISE EXCEPTION 'Alias ATC exclusivo de lectura propia'; END IF;
      v_ruta := '/compensaciones/resumen';
    END IF;
    -- La URL legacy LIVE es alias; el recurso conserva captura/edicion propias
    -- con evidencia en Todos los Registros y permiso canonico para toda accion.
    IF v_recurso='BONO:TIKTOK_LIVE' THEN
      v_ruta := '/compensaciones/atenciones';
    END IF;
  END IF;
  IF v_actor.id_rol=3 AND NOT public.f_private_compensacion_jefatura_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La opcion no corresponde a las responsabilidades de Jefatura';
  END IF;
  IF v_actor.id_rol=5 AND NOT public.f_private_compensacion_facturacion_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La opcion no corresponde a las responsabilidades de Facturacion';
  END IF;
  -- El catálogo es una dependencia de las capturas específicas, no una entrada
  -- a Todos los Registros. Resolverlo desde una ruta vigente realmente asignada.
  IF v_actor.id_rol=4 AND v_recurso='CATALOGO_EVIDENCIAS' AND v_accion='CONSULTAR' THEN
    SELECT pm.ruta INTO v_ruta FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_actor.id AND public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text)
      AND (pm.ruta IN('/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/calificaciones','/compensaciones/tarjetas-erroneas')
        OR pm.ruta LIKE '/compensaciones/otros-bonos/%')
    ORDER BY pm.id LIMIT 1;
    IF v_ruta IS NULL THEN RAISE EXCEPTION 'No tiene acceso a los catalogos de capturas ATC'; END IF;
  END IF;
  IF v_actor.id_rol=4 AND NOT public.f_private_compensacion_atc_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La ruta de Compensaciones no corresponde al perfil Atencion al Cliente';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_actor.id AND (pm.ruta=v_ruta OR (
      v_recurso='CATALOGO_EVIDENCIAS' AND (
        pm.ruta IN('/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/calificaciones','/compensaciones/tarjetas-erroneas')
        OR pm.ruta LIKE '/compensaciones/otros-bonos/%')))
  ) THEN RAISE EXCEPTION 'No tiene acceso a la opción de Sistema: %',v_ruta; END IF;

  -- Sistema controla la entrada al módulo; el perfil controla acciones y alcance.
  -- No se requiere una segunda fila en tb_compensacion_acceso.
  v_jefe := coalesce(v_actor.id_rol=3,false);
  v_capacidades := jsonb_build_object(
    'puede_consultar',true,
    'puede_registrar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS'),
    'puede_editar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS'),
    'puede_revisar',v_jefe AND (v_es_evidencia OR v_recurso='INCIDENCIAS'),
    'puede_aprobar',v_jefe AND (v_es_evidencia OR v_recurso IN('INCIDENCIAS','ASISTENCIA')),
    'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  IF v_actor.id_rol=4 THEN
    -- Consulta no equivale a registro: premios automaticos, calificaciones y bandeja conjunta son solo lectura.
    v_capacidades := v_capacidades || jsonb_build_object(
      'puede_registrar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_editar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false
    );
  END IF;
  IF v_alias_atc THEN
    v_capacidades := jsonb_build_object('puede_consultar',true,'puede_registrar',false,
      'puede_editar',false,'puede_revisar',false,'puede_aprobar',false,
      'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  IF v_actor.id_rol=5 THEN
    v_capacidades:=v_capacidades||jsonb_build_object(
      'puede_registrar',v_recurso IN('ASISTENCIA','INCIDENCIAS','REFERIDOS','AUDITORIA','BONO:PROPUESTA_INNOVACION'),
      'puede_editar',v_recurso IN('ASISTENCIA','INCIDENCIAS','REFERIDOS','AUDITORIA','BONO:PROPUESTA_INNOVACION'),
      'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  v_permitido := coalesce((v_capacidades->>('puede_'||lower(v_accion)))::boolean,false);

  IF NOT COALESCE(v_permitido, false) THEN
    RAISE EXCEPTION
      'No tiene permiso para la accion % en el recurso %',
      v_accion,
      v_recurso;
  END IF;

  RETURN jsonb_build_object(
    'id_usuario', v_actor.id,
    'id_sucursal_usuario', v_actor.id_sucursal,
    'id_colaborador', v_id_colaborador,
    'es_super_admin', false,
    'recurso', v_recurso,
    'accion', v_accion,
    'alcance', CASE WHEN v_jefe AND v_recurso<>'MIS_BONOS' THEN 'SEDE' ELSE 'PROPIO' END,
    'id_sucursal_alcance', CASE WHEN v_jefe AND v_recurso<>'MIS_BONOS' THEN v_actor.id_sucursal END
  ) || v_capacidades;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_calificacion_propia()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public,pg_temp
AS $$
  SELECT jsonb_build_object('id_colaborador',c.id,'id_usuario',u.id,'asesor',c.nombre_completo,'sede',s.nombre)
  FROM public.tb_usuario u
  JOIN public.tb_estado ue ON ue.id=u.id_estado AND upper(btrim(ue.nombre))='ACTIVO'
  JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
  JOIN public.tb_estado ce ON ce.id=c.id_estado AND upper(btrim(ce.nombre))='ACTIVO'
  JOIN LATERAL (SELECT a.id_cargo,a.id_sucursal FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ae ON ae.id=a.id_estado AND upper(btrim(ae.nombre))='ACTIVO'
    WHERE a.id_colaborador=c.id AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1) a ON true
  JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo IN('ATENCION_CLIENTE','JEFE_TIENDA')
  JOIN public.tb_estado cae ON cae.id=ca.id_estado AND upper(btrim(cae.nombre))='ACTIVO'
  JOIN public.tb_sucursal s ON s.id=a.id_sucursal
  WHERE u.auth_user_id=auth.uid() AND c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
    -- Solo ATC: Mi Enlace y QR depende de Calificaciones, no del permiso legacy.
    AND (u.id_rol<>4 OR coalesce(u.flag_super_admin,false) OR EXISTS (
      SELECT 1 FROM public.tb_permiso_usuario pu
      JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu AND pm.ruta='/compensaciones/calificaciones'
      JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=u.id))
    AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date);
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_navegacion_x_usuario(p_id_usuario bigint)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_es_super_admin boolean := false;
  v_es_jefe_tienda boolean := false;
  v_usuario jsonb := '{}'::jsonb;
  v_nombres text[];
  v_rutas text[];
  v_menus jsonb := '[]'::jsonb;
BEGIN
  IF p_id_usuario IS NULL OR (
    coalesce(auth.role(), '') <> 'service_role'
    AND NOT EXISTS (
      SELECT 1 FROM public.tb_usuario actor
      JOIN public.tb_estado estado ON estado.id=actor.id_estado AND upper(btrim(estado.nombre))='ACTIVO'
      WHERE actor.id=p_id_usuario
        AND (actor.auth_user_id=auth.uid() OR lower(actor.email)=lower(coalesce(auth.jwt()->>'email','')))
    )
  ) THEN
    RAISE EXCEPTION 'Solo puedes consultar la navegación de tu propia sesión';
  END IF;

  SELECT jsonb_build_object('id',u.id,'nombre',u.nombre,'email',u.email,'flag_super_admin',u.flag_super_admin),
    coalesce(u.flag_super_admin,false),(u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false))
  INTO v_usuario,v_es_super_admin,v_es_jefe_tienda
  FROM public.tb_usuario u WHERE u.id=p_id_usuario;
  IF v_usuario='{}'::jsonb THEN RETURN jsonb_build_object('usuario',NULL,'menus','[]'::jsonb,'rutas_permitidas','[]'::jsonb,'nombres_permitidos','[]'::jsonb); END IF;

  -- Rama exclusiva ATC: permisos por ID/ruta, sin expandir por nombre compartido.
  -- Los aliases URL se resuelven antes de cargar la pagina antigua en frontend.
  IF NOT v_es_super_admin AND EXISTS (
    SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=4
  ) THEN
    WITH permitidos AS (
      SELECT pm.* FROM public.tb_permiso_menu pm
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE (pm.ruta IS NULL OR (pm.ruta<>'/atencion/mi-enlace-qr'
        AND public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text)))
        AND EXISTS (SELECT 1 FROM public.tb_permiso_usuario pu
          JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
          WHERE pu.id_usuario=p_id_usuario AND pu.id_permiso_menu=pm.id)
    ), visibles AS (
      SELECT p.* FROM permitidos p
      UNION
      SELECT pm.* FROM public.tb_permiso_menu pm
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pm.ruta IS NULL AND EXISTS(SELECT 1 FROM permitidos c WHERE c.id_padre=pm.id)
    )
    SELECT coalesce(jsonb_agg(jsonb_build_object('id',r.id,'nombre',r.nombre,'ruta',r.ruta,
      'icono',r.icono,'orden',r.orden,'children',coalesce((
        SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre,'ruta',c.ruta,
          'icono',c.icono,'orden',c.orden) ORDER BY c.orden,c.id)
        FROM visibles c WHERE c.id_padre=r.id),'[]'::jsonb)) ORDER BY r.orden,r.id),'[]'::jsonb)
    INTO v_menus FROM visibles r WHERE r.id_padre IS NULL;
    SELECT array_agg(pm.nombre ORDER BY pm.orden,pm.id),array_agg(pm.ruta ORDER BY pm.orden,pm.id)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pm.ruta<>'/atencion/mi-enlace-qr'
      AND public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text)
      AND EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu
        JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
        WHERE pu.id_usuario=p_id_usuario AND pu.id_permiso_menu=pm.id);
    RETURN jsonb_build_object('usuario',v_usuario,'menus',v_menus,
      'rutas_permitidas',to_jsonb(coalesce(v_rutas,ARRAY[]::text[])),
      'nombres_permitidos',to_jsonb(coalesce(v_nombres,ARRAY[]::text[])));
  END IF;

  IF v_es_super_admin THEN
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden,pm.id),NULL),array_remove(array_agg(pm.ruta ORDER BY pm.orden,pm.id),NULL)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO');
  ELSE
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden,pm.id),NULL),array_remove(array_agg(pm.ruta ORDER BY pm.orden,pm.id),NULL)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    LEFT JOIN public.tb_permiso_usuario pu ON pu.id_permiso_menu=pm.id AND pu.id_usuario=p_id_usuario
      AND pu.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
      AND (pu.id IS NOT NULL OR (v_es_jefe_tienda AND pm.ruta='/sistema/permiso-usuario'));
  END IF;

  WITH permitidos AS (
    SELECT DISTINCT pm.* FROM public.tb_permiso_menu pm
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
      AND (v_es_super_admin OR pm.nombre=ANY(coalesce(v_nombres,ARRAY[]::text[])) OR pm.id IN (
        SELECT child.id_padre FROM public.tb_permiso_menu child
        WHERE child.nombre=ANY(coalesce(v_nombres,ARRAY[]::text[])) AND child.id_padre IS NOT NULL))
  ), raices AS (SELECT p.* FROM permitidos p WHERE p.id_padre IS NULL)
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',r.id,'nombre',r.nombre,'ruta',r.ruta,'icono',r.icono,'orden',r.orden,
    'children',coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre,'ruta',c.ruta,'icono',c.icono,'orden',c.orden)
      ORDER BY c.orden,c.id) FROM permitidos c WHERE c.id_padre=r.id),'[]'::jsonb)) ORDER BY r.orden,r.id),'[]'::jsonb)
  INTO v_menus FROM raices r;
  RETURN jsonb_build_object('usuario',v_usuario,'menus',coalesce(v_menus,'[]'::jsonb),
    'rutas_permitidas',to_jsonb(coalesce(v_rutas,ARRAY[]::text[])),
    'nombres_permitidos',to_jsonb(coalesce(v_nombres,ARRAY[]::text[])));
END;
$$;
-- Helpers privados: ninguna llamada directa desde cliente/anonimo.
REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_ruta_permitida(text),
  public.f_private_compensacion_contexto(character varying,character varying),
  public.f_private_compensacion_calificacion_propia() FROM PUBLIC,anon,authenticated;
-- Misma superficie de navegacion que 51, sin ampliar otros contratos.
REVOKE ALL ON FUNCTION public.f_get_tb_navegacion_x_usuario(bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_navegacion_x_usuario(bigint) TO authenticated,service_role;

-- Conceder las nueve opciones SOLO a ATC activos previamente habilitados en
-- Compensaciones. No alta masiva por rol: quien no tenia acceso no recibe ninguno.
-- Retirar asignaciones legacy tambien en cuentas inactivas, sin borrar historial.
DO $$
DECLARE
  actor bigint; activo bigint; inactivo bigint; usuario record; opcion record;
  existente bigint; cantidad integer;
  canonicas text[] := ARRAY[
    '/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/calificaciones',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/referidos',
    '/compensaciones/llamadas','/compensaciones/tarjetas-erroneas','/compensaciones/atenciones',
    '/compensaciones/otros-bonos/propuesta_innovacion'];
BEGIN
  -- Evitar altas/reactivaciones concurrentes y cambios de rol/catalogo a mitad del ajuste.
  LOCK TABLE public.tb_usuario,public.tb_permiso_menu,public.tb_permiso_usuario
    IN SHARE ROW EXCLUSIVE MODE;
  SELECT u.id INTO STRICT actor FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE u.auth_user_id=auth.uid() AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false));
  SELECT e.id INTO STRICT activo FROM public.tb_estado e WHERE upper(btrim(e.nombre))='ACTIVO';
  SELECT e.id INTO STRICT inactivo FROM public.tb_estado e WHERE upper(btrim(e.nombre))='INACTIVO';
  -- No crear ni reactivar menus globales: exigir catalogo previo y padres activos.
  SELECT count(*) INTO cantidad FROM unnest(canonicas) AS requerida(ruta)
    WHERE (SELECT count(*) FROM public.tb_permiso_menu pm
      WHERE pm.ruta=requerida.ruta AND pm.id_estado=activo)=1;
  IF cantidad<>9 THEN RAISE EXCEPTION 'Se requieren nueve rutas canonicas unicas y activas; no se modifica el catalogo'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_permiso_menu pm
    LEFT JOIN public.tb_permiso_menu padre ON padre.id=pm.id_padre
    WHERE pm.ruta=ANY(canonicas) AND pm.id_estado=activo AND
      (padre.id IS NULL OR padre.id_estado<>activo OR padre.id_padre IS NOT NULL OR padre.ruta IS NOT NULL)) THEN
    RAISE EXCEPTION 'Las nueve opciones requieren contenedores raiz activos sin ruta (contrato 41)';
  END IF;
  FOR usuario IN
    SELECT u.id FROM public.tb_usuario u WHERE u.id_rol=4 AND u.id_estado=activo
      AND NOT coalesce(u.flag_super_admin,false) AND EXISTS (
        SELECT 1 FROM public.tb_permiso_usuario pu
        JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
        WHERE pu.id_usuario=u.id AND pu.id_estado=activo AND pm.id_estado=activo
          AND (pm.ruta LIKE '/compensaciones/%' OR pm.ruta='/compensaciones'))
    ORDER BY u.id
  LOOP
    FOR opcion IN SELECT pm.id FROM public.tb_permiso_menu pm
      WHERE pm.ruta=ANY(canonicas) AND pm.id_estado=activo ORDER BY pm.id
    LOOP
      SELECT pu.id INTO existente FROM public.tb_permiso_usuario pu
        WHERE pu.id_usuario=usuario.id AND pu.id_permiso_menu=opcion.id;
      IF existente IS NULL THEN
        PERFORM public.f_post_tb_permiso_usuario(usuario.id,opcion.id,activo,actor);
      ELSIF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario WHERE id=existente AND id_estado=activo) THEN
        PERFORM public.f_patch_tb_permiso_usuario(existente,p_id_estado=>activo,p_id_usuario_registra=>actor);
      END IF;
    END LOOP;
  END LOOP;
  FOR opcion IN
    SELECT pu.id FROM public.tb_permiso_usuario pu
    JOIN public.tb_usuario u ON u.id=pu.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    WHERE pu.id_estado=activo AND (
      ((pm.ruta LIKE '/compensaciones/%' OR pm.ruta='/compensaciones') AND NOT pm.ruta=ANY(canonicas))
      OR pm.ruta='/atencion/mi-enlace-qr') ORDER BY pu.id
  LOOP
    PERFORM public.f_patch_tb_permiso_usuario(opcion.id,p_id_estado=>inactivo,p_id_usuario_registra=>actor);
  END LOOP;
END;
$$;
NOTIFY pgrst,'reload schema';
COMMIT;

-- Solo GENERA sentencias para respaldo/revision; NO ejecutarlas como instalacion.
-- CREATE OR REPLACE conserva dependencias/ACL; sin DROP FUNCTION ejecutado.
SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_atc_ruta_permitida',
  'f_private_compensacion_contexto','f_private_compensacion_calificacion_propia',
  'f_get_tb_navegacion_x_usuario')
ORDER BY n.nspname, p.proname;
