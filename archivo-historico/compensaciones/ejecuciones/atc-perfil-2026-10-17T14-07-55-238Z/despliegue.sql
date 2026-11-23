-- Requiere respaldo y contexto auth.uid() de administrador autorizado. No aplicar automaticamente en produccion.
BEGIN;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_ruta_permitida(p_ruta text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=public
AS $$
  SELECT COALESCE(p_ruta NOT LIKE '/compensaciones/%' OR p_ruta = ANY(ARRAY[
    '/compensaciones/resumen','/compensaciones/colaboradores','/compensaciones/asistencia',
    '/compensaciones/calificaciones','/compensaciones/otros-bonos/bono_puntualidad',
    '/compensaciones/otros-bonos/colaborador_mes_atenciones','/compensaciones/llamadas',
    '/compensaciones/referidos','/compensaciones/tarjetas-erroneas',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/otros-bonos/propuesta_innovacion',
    '/compensaciones/otros-bonos/tiktok_live','/compensaciones/incidencias',
    '/compensaciones/evidencias','/compensaciones/liquidaciones'
  ]::text[]), false);
$$;

CREATE OR REPLACE FUNCTION public.f_private_permiso_usuario_atc_validar(p_id_usuario bigint, p_ids_menu bigint[])
RETURNS void LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.tb_usuario u JOIN public.tb_permiso_menu pm ON pm.id=ANY(p_ids_menu)
    WHERE u.id=p_id_usuario AND u.id_rol=4 AND NOT COALESCE(u.flag_super_admin,false)
      AND pm.ruta LIKE '/compensaciones/%'
      AND NOT public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text)
  ) THEN RAISE EXCEPTION 'La ruta de Compensaciones no corresponde al perfil Atencion al Cliente'; END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_permiso_usuario(
  p_id_usuario bigint,
  p_id_permiso_menu bigint,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario_registra bigint DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_id bigint;
  v_actor public.tb_usuario%ROWTYPE;
  v_target public.tb_usuario%ROWTYPE;
  v_usuario_registra bigint := p_id_usuario_registra;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Se requiere una sesion autenticada para asignar permisos'; END IF;
  IF auth.uid() IS NOT NULL THEN
    SELECT u.* INTO v_actor
    FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id = u.id_estado
    WHERE UPPER(e.nombre) = 'ACTIVO'
      AND (
        u.auth_user_id = auth.uid()
        OR (u.auth_user_id IS NULL AND LOWER(u.email) = LOWER(auth.jwt() ->> 'email'))
      )
    ORDER BY (u.auth_user_id = auth.uid()) DESC
    LIMIT 1;

    IF v_actor.id IS NULL THEN
      RAISE EXCEPTION 'No se pudo validar el usuario autenticado';
    END IF;
    IF p_id_usuario_registra IS NOT NULL AND p_id_usuario_registra <> v_actor.id THEN
      RAISE EXCEPTION 'El usuario que registra el permiso no coincide con la sesion';
    END IF;
    v_usuario_registra := v_actor.id;
    IF NOT COALESCE(v_actor.flag_super_admin,false) AND COALESCE(v_actor.id_rol,0) NOT IN(1,3) THEN
      RAISE EXCEPTION 'Solo el administrador o un jefe autorizado puede asignar permisos';
    END IF;

    IF v_actor.id_rol = 3 AND NOT COALESCE(v_actor.flag_super_admin, false) THEN
      SELECT * INTO v_target FROM public.tb_usuario WHERE id = p_id_usuario;
      IF v_target.id IS NULL
         OR v_target.id_rol <> 4
         OR v_target.id_sucursal IS DISTINCT FROM v_actor.id_sucursal THEN
        RAISE EXCEPTION 'El Jefe de Tienda solo puede asignar permisos a usuarios de Atencion al Cliente de su propia sucursal';
      END IF;
      IF NOT EXISTS (
        SELECT 1
        FROM public.tb_permiso_menu pm
        JOIN public.tb_estado em ON em.id = pm.id_estado
        WHERE pm.id = p_id_permiso_menu
          AND pm.ruta IN('/operaciones/pagodeuda','/operaciones/linkpago','/operaciones/pos','/atencion/cliente')
          AND UPPER(em.nombre) = 'ACTIVO'
          AND NOT EXISTS (
            SELECT 1
            FROM public.tb_permiso_menu child
            JOIN public.tb_estado ec ON ec.id = child.id_estado
            WHERE child.id_padre = pm.id AND UPPER(ec.nombre) = 'ACTIVO'
          )
      ) THEN
        RAISE EXCEPTION 'Solo puede asignar permisos de menus activos';
      END IF;
    END IF;
  END IF;

  IF EXISTS(SELECT 1 FROM public.tb_estado WHERE id=COALESCE(p_id_estado,(SELECT id FROM public.tb_estado WHERE upper(nombre)='ACTIVO' LIMIT 1)) AND upper(nombre)='ACTIVO') THEN
    PERFORM public.f_private_permiso_usuario_atc_validar(p_id_usuario,ARRAY[p_id_permiso_menu]);
  END IF;

  INSERT INTO public.tb_permiso_usuario (
    id_usuario, id_permiso_menu, id_estado, id_usuario_registra
  )
  VALUES (
    p_id_usuario,
    p_id_permiso_menu,
    COALESCE(p_id_estado, (SELECT id FROM public.tb_estado WHERE nombre ILIKE 'activo' LIMIT 1)),
    v_usuario_registra
  )
  RETURNING id INTO v_id;

  RETURN (
    SELECT x
    FROM public.f_get_tb_permiso_usuario(p_id := v_id) AS x
    LIMIT 1
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_patch_tb_permiso_usuario(
  p_id bigint,
  p_id_usuario bigint DEFAULT NULL,
  p_id_permiso_menu bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario_registra bigint DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_actor public.tb_usuario%ROWTYPE;
  v_current public.tb_permiso_usuario%ROWTYPE;
  v_current_target public.tb_usuario%ROWTYPE;
  v_target public.tb_usuario%ROWTYPE;
  v_target_id bigint;
  v_usuario_registra bigint := p_id_usuario_registra;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Se requiere una sesion autenticada para asignar permisos'; END IF;
  IF auth.uid() IS NOT NULL THEN
    SELECT u.* INTO v_actor
    FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id = u.id_estado
    WHERE UPPER(e.nombre) = 'ACTIVO'
      AND (
        u.auth_user_id = auth.uid()
        OR (u.auth_user_id IS NULL AND LOWER(u.email) = LOWER(auth.jwt() ->> 'email'))
      )
    ORDER BY (u.auth_user_id = auth.uid()) DESC
    LIMIT 1;

    IF v_actor.id IS NULL THEN
      RAISE EXCEPTION 'No se pudo validar el usuario autenticado';
    END IF;
    IF p_id_usuario_registra IS NOT NULL AND p_id_usuario_registra <> v_actor.id THEN
      RAISE EXCEPTION 'El usuario que registra el permiso no coincide con la sesion';
    END IF;
    v_usuario_registra := v_actor.id;
    IF NOT COALESCE(v_actor.flag_super_admin,false) AND COALESCE(v_actor.id_rol,0) NOT IN(1,3) THEN
      RAISE EXCEPTION 'Solo el administrador o un jefe autorizado puede asignar permisos';
    END IF;

    IF v_actor.id_rol = 3 AND NOT COALESCE(v_actor.flag_super_admin, false) THEN
      SELECT * INTO v_current FROM public.tb_permiso_usuario WHERE id = p_id;
      IF v_current.id IS NULL THEN
        RAISE EXCEPTION 'El permiso de usuario no existe';
      END IF;
      IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_menu pm WHERE pm.id=v_current.id_permiso_menu
        AND pm.ruta IN('/operaciones/pagodeuda','/operaciones/linkpago','/operaciones/pos','/atencion/cliente')) THEN
        RAISE EXCEPTION 'El jefe solo puede cambiar las rutas delegadas de su sede';
      END IF;
      SELECT * INTO v_current_target FROM public.tb_usuario WHERE id = v_current.id_usuario;
      IF v_current_target.id IS NULL
         OR v_current_target.id_rol <> 4
         OR v_current_target.id_sucursal IS DISTINCT FROM v_actor.id_sucursal THEN
        RAISE EXCEPTION 'El Jefe de Tienda solo puede modificar permisos de usuarios de su propia sucursal';
      END IF;
      v_target_id := COALESCE(p_id_usuario, v_current.id_usuario);
      SELECT * INTO v_target FROM public.tb_usuario WHERE id = v_target_id;
      IF v_target.id IS NULL
         OR v_target.id_rol <> 4
         OR v_target.id_sucursal IS DISTINCT FROM v_actor.id_sucursal THEN
        RAISE EXCEPTION 'El Jefe de Tienda solo puede actualizar permisos de usuarios de Atencion al Cliente de su propia sucursal';
      END IF;
      IF p_id_permiso_menu IS NOT NULL AND NOT EXISTS (
        SELECT 1
        FROM public.tb_permiso_menu pm
        JOIN public.tb_estado em ON em.id = pm.id_estado
        WHERE pm.id = p_id_permiso_menu
          AND pm.ruta IN('/operaciones/pagodeuda','/operaciones/linkpago','/operaciones/pos','/atencion/cliente')
          AND UPPER(em.nombre) = 'ACTIVO'
          AND NOT EXISTS (
            SELECT 1
            FROM public.tb_permiso_menu child
            JOIN public.tb_estado ec ON ec.id = child.id_estado
            WHERE child.id_padre = pm.id AND UPPER(ec.nombre) = 'ACTIVO'
          )
      ) THEN
        RAISE EXCEPTION 'Solo puede asignar permisos de menus activos';
      END IF;
    END IF;
  END IF;

  -- Tambien comprueba reactivaciones y cambios de usuario/menu; desactivar sigue permitido.
  SELECT * INTO v_current FROM public.tb_permiso_usuario WHERE id=p_id FOR UPDATE;
  IF EXISTS(SELECT 1 FROM public.tb_estado WHERE id=COALESCE(p_id_estado,v_current.id_estado) AND upper(nombre)='ACTIVO') THEN
    PERFORM public.f_private_permiso_usuario_atc_validar(COALESCE(p_id_usuario,v_current.id_usuario),ARRAY[COALESCE(p_id_permiso_menu,v_current.id_permiso_menu)]);
  END IF;

  UPDATE public.tb_permiso_usuario
  SET id_usuario = COALESCE(p_id_usuario, id_usuario),
      id_permiso_menu = COALESCE(p_id_permiso_menu, id_permiso_menu),
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario_registra = COALESCE(v_usuario_registra, id_usuario_registra)
  WHERE id = p_id;

  RETURN (
    SELECT x
    FROM public.f_get_tb_permiso_usuario(p_id := p_id) AS x
    LIMIT 1
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_put_tb_permiso_usuario_lote(
  p_id_usuario bigint,
  p_ids_permiso_menu bigint[],
  p_id_usuario_registra bigint DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_count integer := 0;
  v_estado_activo_id bigint;
  v_actor public.tb_usuario%ROWTYPE;
  v_target public.tb_usuario%ROWTYPE;
  v_usuario_registra bigint := p_id_usuario_registra;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Se requiere una sesion autenticada para asignar permisos';
  END IF;
  IF auth.uid() IS NOT NULL THEN
    SELECT u.* INTO v_actor
    FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id = u.id_estado
    WHERE UPPER(e.nombre) = 'ACTIVO'
      AND (
        u.auth_user_id = auth.uid()
        OR (u.auth_user_id IS NULL AND LOWER(u.email) = LOWER(auth.jwt() ->> 'email'))
      )
    ORDER BY (u.auth_user_id = auth.uid()) DESC
    LIMIT 1;

    IF v_actor.id IS NULL THEN
      RAISE EXCEPTION 'No se pudo validar el usuario autenticado';
    END IF;
    IF p_id_usuario_registra IS NOT NULL AND p_id_usuario_registra <> v_actor.id THEN
      RAISE EXCEPTION 'El usuario que registra los permisos no coincide con la sesion';
    END IF;
    v_usuario_registra := v_actor.id;

    IF NOT COALESCE(v_actor.flag_super_admin,false) AND COALESCE(v_actor.id_rol,0) NOT IN (1,3) THEN
      RAISE EXCEPTION 'Solo el administrador o un jefe autorizado puede asignar permisos';
    END IF;

    IF v_actor.id_rol = 3 AND NOT COALESCE(v_actor.flag_super_admin, false) THEN
      SELECT * INTO v_target FROM public.tb_usuario WHERE id = p_id_usuario;
      IF v_target.id IS NULL
         OR v_target.id_rol <> 4
         OR v_target.id_sucursal IS DISTINCT FROM v_actor.id_sucursal THEN
        RAISE EXCEPTION 'El Jefe de Tienda solo puede administrar permisos de usuarios de Atencion al Cliente de su propia sucursal';
      END IF;
    END IF;
  END IF;

  SELECT id
  INTO v_estado_activo_id
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'ACTIVO'
  LIMIT 1;

  v_estado_activo_id := COALESCE(v_estado_activo_id, 1);

  -- Serializa asignaciones del mismo usuario y valida antes de reemplazar.
  PERFORM id FROM public.tb_usuario WHERE id=p_id_usuario FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'El usuario destino no existe'; END IF;
  PERFORM public.f_private_permiso_usuario_atc_validar(p_id_usuario,p_ids_permiso_menu);
  IF EXISTS (
    SELECT 1 FROM unnest(p_ids_permiso_menu) requested(id)
    WHERE requested.id IS NULL OR NOT EXISTS (
      SELECT 1 FROM public.tb_permiso_menu pm WHERE pm.id=requested.id AND pm.id_estado=v_estado_activo_id
        AND pm.ruta IS NOT NULL
        AND NOT EXISTS(SELECT 1 FROM public.tb_permiso_menu child WHERE child.id_padre=pm.id AND child.id_estado=v_estado_activo_id))
  ) THEN RAISE EXCEPTION 'Solo se pueden asignar rutas activas del catalogo'; END IF;

  IF v_actor.id_rol=3 AND NOT COALESCE(v_actor.flag_super_admin,false) AND EXISTS (
    SELECT 1 FROM public.tb_permiso_menu pm WHERE pm.id_estado=v_estado_activo_id
      AND pm.ruta IS NOT NULL
      AND pm.ruta NOT IN('/operaciones/pagodeuda','/operaciones/linkpago','/operaciones/pos','/atencion/cliente')
      AND (coalesce(pm.id=ANY(p_ids_permiso_menu),false) IS DISTINCT FROM EXISTS(
        SELECT 1 FROM public.tb_permiso_usuario pu
        WHERE pu.id_usuario=p_id_usuario AND pu.id_permiso_menu=pm.id AND pu.id_estado=v_estado_activo_id))
  ) THEN RAISE EXCEPTION 'El jefe solo puede cambiar las rutas delegadas de su sede'; END IF;

  DELETE FROM public.tb_permiso_usuario
  WHERE id_usuario = p_id_usuario;

  IF p_ids_permiso_menu IS NOT NULL AND array_length(p_ids_permiso_menu, 1) > 0 THEN
    INSERT INTO public.tb_permiso_usuario (
      id_usuario,
      id_permiso_menu,
      id_estado,
      id_usuario_registra
    )
    SELECT DISTINCT
      p_id_usuario,
      pm.id,
      v_estado_activo_id,
      v_usuario_registra
    FROM public.tb_permiso_menu pm
    WHERE pm.id = ANY(p_ids_permiso_menu)
      AND pm.id_estado = v_estado_activo_id
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_permiso_menu child
        WHERE child.id_padre = pm.id
          AND child.id_estado = v_estado_activo_id
      );

    GET DIAGNOSTICS v_count = ROW_COUNT;
  END IF;

  RETURN jsonb_build_object(
    'id_usuario', p_id_usuario,
    'permisos_asignados', v_count
  );
END;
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
  v_es_evidencia := v_recurso IN ('EVIDENCIAS','CATALOGO_EVIDENCIAS','LLAMADAS','REFERIDOS','CALIFICACIONES','TARJETAS')
    OR (v_recurso LIKE 'BONO:%' AND EXISTS (
      SELECT 1 FROM public.tb_compensacion_evento_tipo t
      JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE t.categoria='OTRO' AND t.codigo=substring(v_recurso FROM 6) AND t.codigo<>'META_AREA'));
  IF (v_recurso NOT IN('RESUMEN','COLABORADORES','ASISTENCIA','INCIDENCIAS','LIQUIDACIONES','CIERRES','CONFIGURACION','REPORTES') AND NOT v_es_evidencia)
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

  v_ruta := CASE v_recurso
    WHEN 'RESUMEN' THEN '/compensaciones/resumen'
    WHEN 'COLABORADORES' THEN '/compensaciones/colaboradores'
    WHEN 'ASISTENCIA' THEN '/compensaciones/asistencia'
    WHEN 'EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'CATALOGO_EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'LLAMADAS' THEN '/compensaciones/llamadas'
    WHEN 'REFERIDOS' THEN '/compensaciones/referidos'
    WHEN 'CALIFICACIONES' THEN '/compensaciones/calificaciones'
    WHEN 'TARJETAS' THEN '/compensaciones/tarjetas-erroneas'
    WHEN 'INCIDENCIAS' THEN '/compensaciones/incidencias'
    WHEN 'LIQUIDACIONES' THEN '/compensaciones/liquidaciones'
    WHEN 'CIERRES' THEN '/compensaciones/cierres'
    WHEN 'CONFIGURACION' THEN '/compensaciones/configuracion'
    WHEN 'REPORTES' THEN '/compensaciones/reportes'
    ELSE CASE WHEN v_recurso LIKE 'BONO:%' THEN '/compensaciones/otros-bonos/'||lower(substring(v_recurso FROM 6)) END END;
  IF v_ruta IS NULL THEN RAISE EXCEPTION 'Recurso de compensaciones inválido: %',v_recurso; END IF;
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
    'puede_registrar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS') OR (v_jefe AND v_recurso='COLABORADORES'),
    'puede_editar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS') OR (v_jefe AND v_recurso='COLABORADORES'),
    'puede_revisar',v_jefe AND (v_es_evidencia OR v_recurso='INCIDENCIAS'),
    'puede_aprobar',v_jefe AND (v_es_evidencia OR v_recurso='INCIDENCIAS'),
    'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  IF v_actor.id_rol=4 THEN
    -- Consulta no equivale a registro: premios automaticos, calificaciones y bandeja conjunta son solo lectura.
    v_capacidades := v_capacidades || jsonb_build_object(
      'puede_registrar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_editar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false
    );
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
    'alcance', CASE WHEN v_jefe THEN 'SEDE' ELSE 'PROPIO' END,
    'id_sucursal_alcance', CASE WHEN v_jefe THEN v_actor.id_sucursal END
  ) || v_capacidades;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_tarjeta_contexto()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb;
BEGIN
  ctx := public.f_private_compensacion_contexto('TARJETAS','CONSULTAR');
  RETURN jsonb_build_object(
    'id_usuario',(ctx->>'id_usuario')::bigint,
    'id_colaborador',NULLIF(ctx->>'id_colaborador','')::bigint,
    'puede_registrar',COALESCE((ctx->>'puede_registrar')::boolean,false),
    'puede_aprobar',COALESCE((ctx->>'puede_aprobar')::boolean,false),
    'puede_revisar',COALESCE((ctx->>'puede_revisar')::boolean,false)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_ruta_permitida(text) FROM PUBLIC,anon,authenticated;

REVOKE ALL ON FUNCTION public.f_private_permiso_usuario_atc_validar(bigint,bigint[]) FROM PUBLIC,anon,authenticated;

REVOKE ALL ON FUNCTION public.f_get_compensacion_tarjeta_contexto() FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tarjeta_contexto() TO authenticated;

-- ATC: retirar unicamente asignaciones ajenas al perfil, sin conceder rutas nuevas.
-- Ejecutar despues de las funciones ATC de 01 y 20, dentro de una transaccion.
-- Requiere contexto auth.uid() de un administrador activo autorizado para el despliegue.
-- Conservar respaldo de permisos/historial y de las funciones antes de aplicar.
DO $$
DECLARE
  actor bigint;
  inactive bigint;
  permission record;
BEGIN
  SELECT u.id INTO actor FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id=u.id_estado AND upper(e.nombre)='ACTIVO'
    WHERE u.auth_user_id=auth.uid() AND (u.id_rol=1 OR COALESCE(u.flag_super_admin,false));
  IF actor IS NULL THEN RAISE EXCEPTION 'La migracion ATC requiere una sesion administrativa activa'; END IF;
  SELECT id INTO inactive FROM public.tb_estado WHERE upper(nombre)='INACTIVO' ORDER BY id LIMIT 1;
  IF inactive IS NULL THEN RAISE EXCEPTION 'No existe estado INACTIVO para conservar las asignaciones'; END IF;
  FOR permission IN
    SELECT pu.id FROM public.tb_permiso_usuario pu
    JOIN public.tb_usuario u ON u.id=pu.id_usuario AND u.id_rol=4 AND NOT COALESCE(u.flag_super_admin,false)
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado e ON e.id=pu.id_estado AND upper(e.nombre)='ACTIVO'
    WHERE pm.ruta LIKE '/compensaciones/%'
      AND NOT public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text)
    ORDER BY pu.id FOR UPDATE OF pu
  LOOP
    PERFORM public.f_patch_tb_permiso_usuario(permission.id,p_id_estado=>inactive,p_id_usuario_registra=>actor);
  END LOOP;
END;
$$;

-- No modifica tablas ni definiciones de funciones. Historial mediante el trigger existente.

NOTIFY pgrst,'reload schema';
COMMIT;
