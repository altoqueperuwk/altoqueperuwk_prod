-- Generado desde fuentes revisadas. Aplicar con ON_ERROR_STOP; requiere respaldos del destino.
BEGIN;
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

CREATE OR REPLACE FUNCTION public.f_private_compensacion_evento_contexto(
  p_id_tipo bigint, p_accion character varying
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_tipo public.tb_compensacion_evento_tipo%ROWTYPE; v_recurso varchar;
BEGIN
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id=p_id_tipo;
  IF v_tipo.id IS NULL THEN RAISE EXCEPTION 'El tipo de evento no existe'; END IF;
  -- La bandeja conjunta permite abrir el detalle; sus permisos no habilitan escritura.
  IF p_accion='CONSULTAR' THEN
    BEGIN
      RETURN public.f_private_compensacion_contexto('EVIDENCIAS','CONSULTAR');
    EXCEPTION WHEN raise_exception THEN
      NULL;
    END;
  END IF;
  IF v_tipo.categoria='LLAMADA' THEN
    RETURN public.f_private_compensacion_llamada_contexto(p_accion::text);
  END IF;
  v_recurso:=CASE v_tipo.categoria
    WHEN 'LLAMADA' THEN 'LLAMADAS' WHEN 'REFERIDO' THEN 'REFERIDOS'
    WHEN 'CALIFICACION' THEN 'CALIFICACIONES' WHEN 'TARJETA_TERCERO' THEN 'TARJETAS'
    WHEN 'OTRO' THEN 'BONO:'||v_tipo.codigo ELSE 'EVIDENCIAS' END;
  RETURN public.f_private_compensacion_contexto(v_recurso,p_accion);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_evento_validar_alcance(
  p_id_evento bigint,
  p_accion character varying,
  p_bloquear boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_periodo_bloqueado date;
BEGIN
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
    WHERE ev.id=p_id_evento AND t.categoria='LLAMADA') THEN
    v_contexto:=public.f_private_compensacion_llamada_contexto(p_accion);
  ELSE
    v_contexto := public.f_private_compensacion_evento_contexto(
      (SELECT id_tipo_evento FROM public.tb_compensacion_evento WHERE id=p_id_evento), p_accion);
  END IF;
  IF COALESCE(p_bloquear, false) THEN
    -- Mismo orden que Cierres: periodo antes del evento, evitando inversion de locks.
    SELECT periodo_imputacion INTO v_periodo_bloqueado
    FROM public.tb_compensacion_evento WHERE id=p_id_evento;
    PERFORM pe.id FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo=v_periodo_bloqueado ORDER BY pe.id FOR UPDATE;
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento
    FOR UPDATE;
    IF v_evento.periodo_imputacion IS DISTINCT FROM v_periodo_bloqueado THEN
      RAISE EXCEPTION 'El periodo del evento cambio durante la revision. Intente nuevamente';
    END IF;
  ELSE
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento;
  END IF;

  IF v_evento.id IS NULL THEN
    RAISE EXCEPTION 'El evento de compensacion no existe';
  END IF;

  IF upper(btrim(p_accion)) IN ('REGISTRAR','APROBAR') AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_tipo t WHERE t.id=v_evento.id_tipo_evento AND t.codigo='BONO_PUNTUALIDAD'
  ) THEN
    RAISE EXCEPTION 'El bono de puntualidad se calcula automaticamente desde Asistencia';
  END IF;

  -- Referidos: jefatura registra, la revision pertenece exclusivamente a administracion.
  -- Se aplica tambien a RPC genericas para impedir saltarse la pantalla especializada.
  IF upper(btrim(p_accion)) IN ('APROBAR','REVISAR')
     AND NOT COALESCE((v_contexto->>'es_super_admin')::boolean,false)
     AND EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo t
       WHERE t.id=v_evento.id_tipo_evento AND t.categoria='REFERIDO') THEN
    RAISE EXCEPTION 'Solo el administrador puede aprobar o rechazar referidos';
  END IF;

  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(
    v_contexto ->> 'id_colaborador',
    ''
  )::bigint;
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  IF v_alcance = 'PROPIO'
     AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_beneficiario
     AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_responsable THEN
    RAISE EXCEPTION 'Solo puede acceder a sus propios eventos';
  END IF;

  IF v_alcance = 'SEDE'
     AND v_evento.id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance
     AND v_evento.id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance
     AND NOT EXISTS (
       SELECT 1
       FROM public.tb_compensacion_asignacion a
       WHERE a.id_colaborador IN (
           v_evento.id_colaborador_beneficiario,
           v_evento.id_colaborador_responsable
         )
         AND a.id_sucursal = v_id_sucursal_alcance
         AND a.fecha_inicio <= v_evento.fecha_evento::date
         AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_evento.fecha_evento::date)
     ) THEN
    RAISE EXCEPTION 'El evento no pertenece a su sede autorizada';
  END IF;

  RETURN v_contexto || jsonb_build_object(
    'id_evento', v_evento.id,
    'estado_evento', v_evento.estado_evento
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_evento_tipo(
  p_id bigint DEFAULT NULL,
  p_categoria character varying DEFAULT NULL,
  p_busqueda character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL
)
RETURNS SETOF jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
BEGIN
  BEGIN
    v_contexto := public.f_private_compensacion_contexto(
      'CATALOGO_EVIDENCIAS',
      'CONSULTAR'
    );
  EXCEPTION
    WHEN raise_exception THEN
      v_contexto := public.f_private_compensacion_contexto(
        'CONFIGURACION',
        'CONSULTAR'
      );
  END;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', t.id,
    'codigo', t.codigo,
    'nombre', t.nombre,
    'categoria', t.categoria,
    'id_concepto', t.id_concepto,
    'concepto_codigo', c.codigo,
    'concepto_nombre', c.nombre,
    'requiere_beneficiario', t.requiere_beneficiario,
    'requiere_responsable', t.requiere_responsable,
    'requiere_cliente', t.requiere_cliente,
    'requiere_operacion', t.requiere_operacion,
    'configuracion', t.configuracion,
    'id_estado', t.id_estado,
    'estado_nombre', es.nombre,
    'fecha_registro', t.fecha_registro,
    'fecha_actualizacion', t.fecha_actualizacion
  )
  FROM public.tb_compensacion_evento_tipo t
  LEFT JOIN public.tb_compensacion_concepto c ON c.id = t.id_concepto
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_id_estado IS NULL OR t.id_estado = p_id_estado)
    AND (p_categoria IS NULL OR t.categoria = UPPER(TRIM(p_categoria)))
    AND (
      p_busqueda IS NULL
      OR t.codigo ILIKE '%' || TRIM(p_busqueda) || '%'
      OR t.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
    )
  ORDER BY t.categoria, t.nombre, t.id;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_evidencia_colaboradores()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb;
BEGIN
  ctx:=public.f_private_compensacion_contexto('CATALOGO_EVIDENCIAS','CONSULTAR');
  RETURN coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre_completo',c.nombre_completo,
    'numero_documento',c.numero_documento) ORDER BY c.nombre_completo,c.id)
    FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE ctx->>'alcance'='GLOBAL'
      OR (ctx->>'alcance'='PROPIO' AND c.id=(ctx->>'id_colaborador')::bigint)
      OR (ctx->>'alcance'='SEDE' AND EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
        JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
        WHERE a.id_colaborador=c.id AND a.id_sucursal=(ctx->>'id_sucursal_alcance')::bigint
          AND a.fecha_inicio<=CURRENT_DATE AND (a.fecha_fin IS NULL OR a.fecha_fin>=CURRENT_DATE)))
  ),'[]'::jsonb);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_evento(
  p_id bigint DEFAULT NULL,
  p_categoria character varying DEFAULT NULL,
  p_estado_evento character varying DEFAULT NULL,
  p_id_tipo_evento bigint DEFAULT NULL,
  p_id_colaborador bigint DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL,
  p_fecha_desde date DEFAULT NULL,
  p_fecha_hasta date DEFAULT NULL,
  p_busqueda character varying DEFAULT NULL,
  p_pagina integer DEFAULT 1,
  p_tamano_pagina integer DEFAULT 50
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_tamano integer := LEAST(GREATEST(COALESCE(p_tamano_pagina, 50), 1), 200);
  v_total bigint;
  v_items jsonb;
  v_resumen jsonb;
BEGIN
  IF p_categoria='LLAMADA' THEN
    v_contexto:=public.f_private_compensacion_llamada_contexto('CONSULTAR');
  ELSIF p_id IS NOT NULL THEN
    v_contexto:=public.f_private_compensacion_evento_contexto(
      (SELECT id_tipo_evento FROM public.tb_compensacion_evento WHERE id=p_id),'CONSULTAR');
  ELSIF p_id_tipo_evento IS NOT NULL THEN
    v_contexto:=public.f_private_compensacion_evento_contexto(p_id_tipo_evento,'CONSULTAR');
  ELSIF p_categoria IS NOT NULL THEN
    v_contexto:=public.f_private_compensacion_contexto((CASE upper(btrim(p_categoria))
      WHEN 'CALIFICACION' THEN 'CALIFICACIONES' WHEN 'TARJETA_TERCERO' THEN 'TARJETAS'
      WHEN 'REFERIDO' THEN 'REFERIDOS' ELSE 'EVIDENCIAS' END)::varchar,'CONSULTAR');
  ELSE
    v_contexto := public.f_private_compensacion_contexto('EVIDENCIAS', 'CONSULTAR');
  END IF;
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  WITH base AS (
    SELECT
      ev.*,
      te.codigo AS tipo_codigo,
      te.nombre AS tipo_nombre,
      te.categoria,
      co.codigo AS concepto_codigo,
      co.nombre AS concepto_nombre,
      cb.nombre_completo AS beneficiario_nombre,
      cb.numero_documento AS beneficiario_documento,
      cr.nombre_completo AS responsable_nombre,
      so.nombre AS sucursal_origen_nombre,
      sr.nombre AS sucursal_responsable_nombre,
      ur.nombre AS usuario_registra_nombre,
      COALESCE((
        SELECT jsonb_agg(to_jsonb(ref) ORDER BY ref.id)
        FROM public.tb_compensacion_evento_referencia ref
        WHERE ref.id_evento = ev.id
      ), '[]'::jsonb) AS referencias,
      COALESCE((
        SELECT jsonb_agg(
          to_jsonb(rev) || jsonb_build_object('usuario_revisor_nombre', uv.nombre)
          ORDER BY rev.numero_paso
        )
        FROM public.tb_compensacion_evento_revision rev
        JOIN public.tb_usuario uv ON uv.id = rev.id_usuario_revisor
        WHERE rev.id_evento = ev.id
      ), '[]'::jsonb) AS revisiones
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    LEFT JOIN public.tb_compensacion_concepto co ON co.id = te.id_concepto
    LEFT JOIN public.tb_compensacion_colaborador cb ON cb.id = ev.id_colaborador_beneficiario
    LEFT JOIN public.tb_compensacion_colaborador cr ON cr.id = ev.id_colaborador_responsable
    LEFT JOIN public.tb_sucursal so ON so.id = ev.id_sucursal_origen
    LEFT JOIN public.tb_sucursal sr ON sr.id = ev.id_sucursal_responsable
    JOIN public.tb_usuario ur ON ur.id = ev.id_usuario_registra
    WHERE te.categoria IN ('CALIFICACION', 'LLAMADA', 'TARJETA_TERCERO', 'REFERIDO', 'OTRO')
      AND (p_id IS NULL OR ev.id = p_id)
      AND (p_id_tipo_evento IS NULL OR ev.id_tipo_evento = p_id_tipo_evento)
      AND (p_categoria IS NULL OR te.categoria = UPPER(TRIM(p_categoria)))
      AND (p_estado_evento IS NULL OR ev.estado_evento = UPPER(TRIM(p_estado_evento)))
      AND (
        p_id_colaborador IS NULL
        OR ev.id_colaborador_beneficiario = p_id_colaborador
        OR ev.id_colaborador_responsable = p_id_colaborador
      )
      AND (
        p_id_sucursal IS NULL
        OR ev.id_sucursal_origen = p_id_sucursal
        OR ev.id_sucursal_responsable = p_id_sucursal
      )
      AND (p_fecha_desde IS NULL OR (ev.fecha_evento AT TIME ZONE 'America/Lima')::date >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR (ev.fecha_evento AT TIME ZONE 'America/Lima')::date <= p_fecha_hasta)
      AND (
        p_busqueda IS NULL
        OR te.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
        OR ev.titulo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR ev.descripcion ILIKE '%' || TRIM(p_busqueda) || '%'
        OR ev.datos->>'cliente_documento' ILIKE '%' || TRIM(p_busqueda) || '%'
        OR ev.datos->>'cliente_nombre' ILIKE '%' || TRIM(p_busqueda) || '%'
        OR cb.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR cb.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (
          v_alcance = 'PROPIO'
          AND v_id_colaborador_actor IN (
            ev.id_colaborador_beneficiario,
            ev.id_colaborador_responsable
          )
        )
        OR (
          v_alcance = 'SEDE'
          AND (
            v_id_sucursal_alcance IN (
              ev.id_sucursal_origen,
              ev.id_sucursal_responsable
            )
            OR EXISTS (
              SELECT 1
              FROM public.tb_compensacion_asignacion a
              WHERE a.id_colaborador IN (
                  ev.id_colaborador_beneficiario,
                  ev.id_colaborador_responsable
                )
                AND a.id_sucursal = v_id_sucursal_alcance
                AND a.fecha_inicio <= ev.fecha_evento::date
                AND (a.fecha_fin IS NULL OR a.fecha_fin >= ev.fecha_evento::date)
            )
          )
        )
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), resumen AS (
    SELECT jsonb_build_object(
      'borradores', COUNT(*) FILTER (WHERE estado_evento = 'BORRADOR'),
      'pendientes', COUNT(*) FILTER (WHERE estado_evento = 'PENDIENTE'),
      'aprobados', COUNT(*) FILTER (WHERE estado_evento = 'APROBADO'),
      'rechazados', COUNT(*) FILTER (WHERE estado_evento = 'RECHAZADO'),
      'anulados', COUNT(*) FILTER (WHERE estado_evento = 'ANULADO'),
      'importe_aprobado', COALESCE(SUM(importe_aprobado) FILTER (
        WHERE estado_evento IN ('APROBADO', 'LIQUIDADO')
      ), 0)
    ) AS datos
    FROM base
  ), pagina AS (
    SELECT * FROM base
    ORDER BY fecha_evento DESC, id DESC
    LIMIT v_tamano OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT conteo.total, resumen.datos,
         COALESCE(
           jsonb_agg(to_jsonb(pagina) ORDER BY pagina.fecha_evento DESC, pagina.id DESC)
             FILTER (WHERE pagina.id IS NOT NULL),
           '[]'::jsonb
         )
  INTO v_total, v_resumen, v_items
  FROM conteo
  CROSS JOIN resumen
  LEFT JOIN pagina ON true
  GROUP BY conteo.total, resumen.datos;

  RETURN jsonb_build_object(
    'items', COALESCE(v_items, '[]'::jsonb),
    'resumen', COALESCE(v_resumen, '{}'::jsonb),
    'total', COALESCE(v_total, 0),
    'pagina', v_pagina,
    'tamano_pagina', v_tamano,
    'total_paginas', CASE
      WHEN COALESCE(v_total, 0) = 0 THEN 0
      ELSE CEIL(v_total::numeric / v_tamano)::integer
    END
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento(
  p_id_tipo_evento bigint,
  p_fecha_evento timestamp with time zone,
  p_id_colaborador_beneficiario bigint DEFAULT NULL,
  p_id_colaborador_responsable bigint DEFAULT NULL,
  p_id_sucursal_origen bigint DEFAULT NULL,
  p_id_sucursal_responsable bigint DEFAULT NULL,
  p_periodo_imputacion date DEFAULT NULL,
  p_fuente character varying DEFAULT 'MANUAL',
  p_clave_origen character varying DEFAULT NULL,
  p_titulo character varying DEFAULT NULL,
  p_descripcion text DEFAULT NULL,
  p_datos jsonb DEFAULT '{}'::jsonb,
  p_evidencia jsonb DEFAULT '[]'::jsonb,
  p_referencias jsonb DEFAULT '[]'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_id_actor bigint;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_id_sucursal_origen bigint := p_id_sucursal_origen;
  v_id bigint;
  v_ref jsonb;
  v_tarifa_registro jsonb;
BEGIN
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id=p_id_tipo_evento AND categoria='LLAMADA') THEN
    v_contexto:=public.f_private_compensacion_llamada_contexto('REGISTRAR');
  ELSE
    v_contexto := public.f_private_compensacion_evento_contexto(p_id_tipo_evento, 'REGISTRAR');
  END IF;
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  SELECT t.* INTO v_tipo
  FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE t.id = p_id_tipo_evento
    AND UPPER(es.nombre) = 'ACTIVO';

  IF v_tipo.id IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento no existe o esta inactivo';
  END IF;

  IF v_tipo.codigo = 'BONO_PUNTUALIDAD' THEN
    RAISE EXCEPTION 'El bono de puntualidad se calcula automaticamente desde Asistencia; no se registra manualmente';
  END IF;

  IF v_tipo.categoria NOT IN ('CALIFICACION', 'LLAMADA', 'TARJETA_TERCERO', 'REFERIDO', 'OTRO') THEN
    RAISE EXCEPTION 'El tipo corresponde a otro flujo funcional';
  END IF;

  IF p_fecha_evento IS NULL THEN
    RAISE EXCEPTION 'La fecha del evento es obligatoria';
  END IF;

  IF v_tipo.requiere_beneficiario AND p_id_colaborador_beneficiario IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento requiere un colaborador beneficiario';
  END IF;

  IF v_tipo.requiere_responsable AND p_id_colaborador_responsable IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento requiere un colaborador responsable';
  END IF;

  IF p_id_colaborador_beneficiario IS NULL AND p_id_colaborador_responsable IS NULL THEN
    RAISE EXCEPTION 'Debe indicar al menos un colaborador vinculado';
  END IF;

  IF p_datos IS NULL OR jsonb_typeof(p_datos) <> 'object' THEN
    RAISE EXCEPTION 'Los datos deben enviarse como un objeto JSON';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia debe enviarse como un arreglo JSON';
  END IF;

  IF p_referencias IS NULL OR jsonb_typeof(p_referencias) <> 'array' THEN
    RAISE EXCEPTION 'Las referencias deben enviarse como un arreglo JSON';
  END IF;

  SELECT COALESCE(
    v_id_sucursal_origen,
    (
      SELECT a.id_sucursal
      FROM public.tb_compensacion_asignacion a
      WHERE a.id_colaborador = COALESCE(
          p_id_colaborador_beneficiario,
          p_id_colaborador_responsable
        )
        AND a.fecha_inicio <= p_fecha_evento::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin >= p_fecha_evento::date)
      ORDER BY a.fecha_inicio DESC, a.id DESC
      LIMIT 1
    )
  ) INTO v_id_sucursal_origen;

  IF v_alcance = 'PROPIO'
     AND v_id_colaborador_actor IS DISTINCT FROM p_id_colaborador_beneficiario
     AND v_id_colaborador_actor IS DISTINCT FROM p_id_colaborador_responsable THEN
    RAISE EXCEPTION 'Solo puede registrar eventos propios';
  END IF;

  IF v_alcance = 'SEDE' AND v_id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance
     AND p_id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance THEN
    RAISE EXCEPTION 'Solo puede registrar eventos de su sede autorizada';
  END IF;

  IF v_tipo.categoria='LLAMADA' THEN
    IF v_alcance='PROPIO' AND (p_id_colaborador_beneficiario IS DISTINCT FROM v_id_colaborador_actor
      OR (p_id_colaborador_responsable IS NOT NULL AND p_id_colaborador_responsable IS DISTINCT FROM v_id_colaborador_actor)) THEN
      RAISE EXCEPTION 'Solo puede registrar sus propias llamadas';
    END IF;
    IF v_alcance<>'GLOBAL' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE a.id_colaborador=p_id_colaborador_beneficiario AND a.id_sucursal=(v_contexto->>'id_sucursal_alcance')::bigint
        AND a.id_sucursal IS NOT DISTINCT FROM v_id_sucursal_origen
        AND (p_id_sucursal_responsable IS NULL OR p_id_sucursal_responsable=a.id_sucursal)
        AND a.fecha_inicio<=(p_fecha_evento AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(p_fecha_evento AT TIME ZONE 'America/Lima')::date)) THEN
      RAISE EXCEPTION 'Solo puede registrar llamadas de su sede';
    END IF;
  END IF;
  -- Sin tarifa no se registra una promesa de pago ambigua. No se publica nada.
  IF p_id_colaborador_beneficiario IS NOT NULL AND v_tipo.id_concepto IS NOT NULL THEN
    v_tarifa_registro := public.f_private_compensacion_evento_tarifa_registro(
      p_id_tipo_evento, p_id_colaborador_beneficiario, p_fecha_evento
    );
  END IF;

  INSERT INTO public.tb_compensacion_evento (
    id_tipo_evento, id_colaborador_beneficiario, id_colaborador_responsable,
    id_sucursal_origen, id_sucursal_responsable, fecha_evento,
    periodo_imputacion, fuente, clave_origen, titulo, descripcion,
    datos, evidencia, estado_evento, id_usuario_registra, criterios_validacion_snapshot
  ) VALUES (
    p_id_tipo_evento, p_id_colaborador_beneficiario, p_id_colaborador_responsable,
    v_id_sucursal_origen, p_id_sucursal_responsable, p_fecha_evento,
    COALESCE(p_periodo_imputacion, date_trunc('month', p_fecha_evento)::date),
    UPPER(TRIM(COALESCE(p_fuente, 'MANUAL'))), NULLIF(TRIM(p_clave_origen), ''),
    NULLIF(TRIM(p_titulo), ''), NULLIF(TRIM(p_descripcion), ''),
    p_datos, p_evidencia, 'BORRADOR', v_id_actor, COALESCE(v_tarifa_registro, '{}'::jsonb)
  ) RETURNING id INTO v_id;

  FOR v_ref IN SELECT value FROM jsonb_array_elements(p_referencias)
  LOOP
    IF jsonb_typeof(v_ref) <> 'object' THEN
      RAISE EXCEPTION 'Cada referencia debe ser un objeto JSON';
    END IF;

    INSERT INTO public.tb_compensacion_evento_referencia (
      id_evento, tipo_referencia, id_cliente, id_operacion,
      identificador_externo, datos_snapshot, id_usuario
    ) VALUES (
      v_id,
      UPPER(TRIM(COALESCE(v_ref ->> 'tipo_referencia', 'OTRA'))),
      NULLIF(v_ref ->> 'id_cliente', '')::bigint,
      NULLIF(v_ref ->> 'id_operacion', '')::bigint,
      NULLIF(TRIM(v_ref ->> 'identificador_externo'), ''),
      COALESCE(v_ref -> 'datos_snapshot', '{}'::jsonb),
      v_id_actor
    );
  END LOOP;

  RETURN jsonb_build_object(
    'id', v_id,
    'estado_evento', 'BORRADOR',
    'mensaje', 'Evento registrado como borrador'
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'La clave de origen o alguna referencia ya fue registrada';
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_llamada_contexto()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, auth
AS $$
DECLARE v_contexto jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('CATALOGO_EVIDENCIAS', 'CONSULTAR');
  RETURN jsonb_build_object(
    'id_usuario', (v_contexto->>'id_usuario')::bigint,
    'id_colaborador', NULLIF(v_contexto->>'id_colaborador','')::bigint,
    'puede_registrar', COALESCE((v_contexto->>'puede_registrar')::boolean,false),
    'puede_aprobar', COALESCE((v_contexto->>'puede_aprobar')::boolean,false),
    'puede_revisar', COALESCE((v_contexto->>'puede_revisar')::boolean,false)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_llamada(
  p_dni character varying, p_nombre character varying, p_clave uuid
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth SET timezone = 'America/Lima'
AS $$
DECLARE v_contexto jsonb; v_colaborador bigint; v_tipo bigint; v_evento jsonb;
  v_fecha timestamptz := now(); v_clave text; v_existente public.tb_compensacion_evento%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_llamada_contexto('REGISTRAR');
  v_colaborador := NULLIF(v_contexto->>'id_colaborador','')::bigint;
  IF v_colaborador IS NULL THEN
    RAISE EXCEPTION 'Tu usuario no tiene un colaborador activo asociado. Solicita que vinculen tu cuenta.';
  END IF;
  IF p_dni IS NULL OR btrim(p_dni) !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  IF p_nombre IS NULL OR length(btrim(p_nombre)) = 0 OR length(btrim(p_nombre)) > 200 THEN
    RAISE EXCEPTION 'Ingresa el nombre del cliente (máximo 200 caracteres)';
  END IF;
  IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro'; END IF;
  v_clave := 'LLAMADA:' || (v_contexto->>'id_usuario') || ':' || p_clave::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_clave,0));
  SELECT * INTO v_existente FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=v_clave;
  IF FOUND THEN
    IF v_existente.datos->>'cliente_documento' IS DISTINCT FROM btrim(p_dni)
       OR v_existente.datos->>'cliente_nombre' IS DISTINCT FROM btrim(p_nombre) THEN
      RAISE EXCEPTION 'La clave de registro ya corresponde a otra llamada';
    END IF;
    RETURN jsonb_build_object('id',v_existente.id,'estado_evento',v_existente.estado_evento);
  END IF;
  SELECT t.id INTO v_tipo FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE t.codigo='LLAMADA_CONTACTO' AND t.categoria='LLAMADA';
  IF v_tipo IS NULL THEN RAISE EXCEPTION 'El registro de llamadas no está habilitado'; END IF;
  v_evento := public.f_post_tb_compensacion_evento(
    p_id_tipo_evento => v_tipo, p_fecha_evento => v_fecha,
    p_id_colaborador_beneficiario => v_colaborador,
    p_periodo_imputacion => date_trunc('month',v_fecha AT TIME ZONE 'America/Lima')::date,
    p_clave_origen => v_clave::varchar,
    p_datos => jsonb_build_object('cliente_documento',btrim(p_dni),'cliente_nombre',btrim(p_nombre)),
    -- Sustento estructurado de captura, no prueba externa ni aprobación automática.
    p_evidencia => jsonb_build_array(jsonb_build_object('tipo','REGISTRO_LLAMADA',
      'documento',btrim(p_dni),'nombre',btrim(p_nombre),'fecha',v_fecha,
      'id_usuario_registra',(v_contexto->>'id_usuario')::bigint)),
    p_referencias => jsonb_build_array(jsonb_build_object('tipo_referencia','CLIENTE',
      'identificador_externo',btrim(p_dni),'datos_snapshot',jsonb_build_object('documento',btrim(p_dni),'nombre',btrim(p_nombre))))
  );
  -- Ambas funciones se ejecutan dentro de la misma transacción RPC.
  RETURN public.f_post_tb_compensacion_evento_enviar((v_evento->>'id')::bigint);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_tarjeta_tercero(
  p_dni character varying, p_nombre character varying, p_fecha date,
  p_notas character varying, p_clave uuid
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth SET timezone = 'America/Lima'
AS $$
DECLARE v_contexto jsonb; v_colaborador bigint; v_tipo bigint; v_evento jsonb;
  v_clave text; v_existente public.tb_compensacion_evento%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('TARJETAS', 'REGISTRAR');
  v_colaborador := NULLIF(v_contexto->>'id_colaborador','')::bigint;
  IF v_colaborador IS NULL THEN
    RAISE EXCEPTION 'Tu usuario no tiene un colaborador activo asociado. Solicita que vinculen tu cuenta.';
  END IF;
  IF p_dni IS NULL OR btrim(p_dni) !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  IF p_nombre IS NULL OR length(btrim(p_nombre)) NOT BETWEEN 1 AND 200 THEN
    RAISE EXCEPTION 'Ingresa el nombre del cliente (máximo 200 caracteres)';
  END IF;
  IF p_fecha IS NULL OR p_fecha > (now() AT TIME ZONE 'America/Lima')::date THEN
    RAISE EXCEPTION 'Ingresa una fecha de detección válida, no futura';
  END IF;
  IF length(COALESCE(p_notas,'')) > 2000 THEN RAISE EXCEPTION 'Las notas admiten máximo 2000 caracteres'; END IF;
  IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro'; END IF;
  v_clave := 'TARJETA_TERCERO:' || (v_contexto->>'id_usuario') || ':' || p_clave::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_clave,0));
  SELECT * INTO v_existente FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=v_clave;
  IF FOUND THEN
    IF v_existente.datos->>'cliente_documento' IS DISTINCT FROM btrim(p_dni)
       OR v_existente.datos->>'cliente_nombre' IS DISTINCT FROM btrim(p_nombre)
       OR v_existente.datos->>'fecha_detectada' IS DISTINCT FROM p_fecha::text
       OR COALESCE(v_existente.descripcion,'') IS DISTINCT FROM btrim(COALESCE(p_notas,'')) THEN
      RAISE EXCEPTION 'La clave de registro ya corresponde a otra tarjeta';
    END IF;
    RETURN jsonb_build_object('id',v_existente.id,'estado_evento',v_existente.estado_evento);
  END IF;
  SELECT t.id INTO v_tipo FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE t.codigo='SEGURIDAD_TARJETA' AND t.categoria='TARJETA_TERCERO';
  IF v_tipo IS NULL THEN RAISE EXCEPTION 'El registro de tarjetas no está habilitado'; END IF;
  v_evento := public.f_post_tb_compensacion_evento(
    p_id_tipo_evento => v_tipo,
    p_fecha_evento => p_fecha::timestamp AT TIME ZONE 'America/Lima',
    p_id_colaborador_beneficiario => v_colaborador,
    p_periodo_imputacion => date_trunc('month',p_fecha)::date,
    p_clave_origen => v_clave::varchar,
    p_descripcion => NULLIF(btrim(COALESCE(p_notas,'')),''),
    p_datos => jsonb_build_object('cliente_documento',btrim(p_dni),'cliente_nombre',btrim(p_nombre),'fecha_detectada',p_fecha),
    -- Registro declarado por el operador: no simula foto, tarjeta ni verificación externa.
    p_evidencia => jsonb_build_array(jsonb_build_object('tipo','REGISTRO_TARJETA_TERCERO',
      'documento',btrim(p_dni),'nombre',btrim(p_nombre),'fecha_detectada',p_fecha,
      'id_usuario_registra',(v_contexto->>'id_usuario')::bigint)),
    p_referencias => jsonb_build_array(jsonb_build_object('tipo_referencia','CLIENTE',
      'identificador_externo',btrim(p_dni),'datos_snapshot',jsonb_build_object('documento',btrim(p_dni),'nombre',btrim(p_nombre))))
  );
  RETURN public.f_post_tb_compensacion_evento_enviar((v_evento->>'id')::bigint);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificaciones(
  p_busqueda varchar DEFAULT NULL,p_id_asesor bigint DEFAULT NULL,p_estrellas integer DEFAULT NULL,
  p_estado varchar DEFAULT NULL,p_desde date DEFAULT NULL,p_hasta date DEFAULT NULL,
  p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_contexto jsonb; v_policy jsonb; v_configurar boolean; v_result jsonb;
  v_page integer:=greatest(coalesce(p_pagina,1),1); v_size integer:=least(greatest(coalesce(p_tamano,20),1),100);
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('CALIFICACIONES','CONSULTAR');
  IF p_estrellas IS NOT NULL AND p_estrellas NOT BETWEEN 1 AND 5 THEN RAISE EXCEPTION 'Estrellas entre 1 y 5'; END IF;
  IF p_desde>p_hasta THEN RAISE EXCEPTION 'Rango de fechas inválido'; END IF;
  SELECT coalesce(configuracion->'validez_calificacion','{"dni_obligatorio":true,"comentario_obligatorio":false,"asesor_obligatorio":false}'::jsonb)
    INTO v_policy FROM public.tb_compensacion_evento_tipo WHERE codigo='CALIFICACION_PRESENCIAL';
  v_configurar:=coalesce((v_contexto->>'es_super_admin')::boolean,false);
  WITH visibles AS MATERIALIZED (
    SELECT ev.*,cb.nombre_completo beneficiario_nombre,cb.numero_documento beneficiario_documento,
      so.nombre sucursal_origen_nombre,ur.nombre usuario_registra_nombre,
      te.codigo tipo_codigo,te.nombre tipo_nombre,te.categoria,co.nombre concepto_nombre,
      public.f_private_compensacion_calificacion_valida(ev.datos,ev.descripcion,ev.id_colaborador_beneficiario,
        ev.criterios_validacion_snapshot->'validez_calificacion') valida
    FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
    LEFT JOIN public.tb_compensacion_colaborador cb ON cb.id=ev.id_colaborador_beneficiario
    LEFT JOIN public.tb_sucursal so ON so.id=ev.id_sucursal_origen
    LEFT JOIN public.tb_compensacion_concepto co ON co.id=te.id_concepto
    JOIN public.tb_usuario ur ON ur.id=ev.id_usuario_registra
    WHERE te.codigo='CALIFICACION_PRESENCIAL'
      AND (v_contexto->>'alcance'='GLOBAL'
        OR (v_contexto->>'alcance'='PROPIO' AND (v_contexto->>'id_colaborador')::bigint IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable))
        OR (v_contexto->>'alcance'='SEDE' AND ((v_contexto->>'id_sucursal_alcance')::bigint IN(ev.id_sucursal_origen,ev.id_sucursal_responsable)
          OR EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a WHERE a.id_colaborador IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable)
            AND a.id_sucursal=(v_contexto->>'id_sucursal_alcance')::bigint
            AND a.fecha_inicio<=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date
            AND (a.fecha_fin IS NULL OR a.fecha_fin>=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date)))))
  ), asesores AS (
    SELECT DISTINCT id_colaborador_beneficiario id,beneficiario_nombre nombre FROM visibles WHERE id_colaborador_beneficiario IS NOT NULL
  ), filtradas AS MATERIALIZED (
    SELECT * FROM visibles WHERE (p_id_asesor IS NULL OR id_colaborador_beneficiario=p_id_asesor)
      AND (p_estrellas IS NULL OR datos->>'estrellas'=p_estrellas::text)
      AND (p_desde IS NULL OR (fecha_evento AT TIME ZONE 'America/Lima')::date>=p_desde)
      AND (p_hasta IS NULL OR (fecha_evento AT TIME ZONE 'America/Lima')::date<=p_hasta)
      AND (p_busqueda IS NULL OR beneficiario_nombre ILIKE '%'||btrim(p_busqueda)||'%'
        OR datos->>'cliente_documento' ILIKE '%'||btrim(p_busqueda)||'%' OR descripcion ILIKE '%'||btrim(p_busqueda)||'%')
      AND (p_estado IS NULL OR (p_estado='NO_VALIDA' AND NOT valida)
        OR (p_estado='APROBADO' AND estado_evento IN('APROBADO','LIQUIDADO')) OR estado_evento=p_estado)
  ), ranking AS (
    SELECT id_colaborador_beneficiario id,beneficiario_nombre nombre,count(*) cantidad FROM filtradas
    WHERE estado_evento IN('APROBADO','LIQUIDADO') GROUP BY id_colaborador_beneficiario,beneficiario_nombre
    ORDER BY cantidad DESC,beneficiario_nombre,id_colaborador_beneficiario LIMIT 10
  ), distribucion AS (
    SELECT s estrellas,count(f.id) cantidad FROM generate_series(1,5) s LEFT JOIN filtradas f ON f.datos->>'estrellas'=s::text GROUP BY s
  ), pagina AS (
    SELECT * FROM filtradas ORDER BY fecha_evento DESC,id DESC LIMIT v_size OFFSET (v_page-1)*v_size
  )
  SELECT jsonb_build_object(
    'politica',v_policy,'puede_configurar',v_configurar,
    'puede_administrar',coalesce((v_contexto->>'es_super_admin')::boolean,false),
    'asesores',coalesce((SELECT jsonb_agg(to_jsonb(a) ORDER BY nombre,id) FROM asesores a),'[]'::jsonb),
    'ranking',coalesce((SELECT jsonb_agg(to_jsonb(r) ORDER BY cantidad DESC,nombre,id) FROM ranking r),'[]'::jsonb),
    'distribucion',(SELECT jsonb_agg(to_jsonb(d) ORDER BY estrellas DESC) FROM distribucion d),
    'total',(SELECT count(*) FROM filtradas),'pagina',v_page,'tamano_pagina',v_size,
    'total_paginas',(SELECT ceil(count(*)::numeric/v_size)::integer FROM filtradas),
    'resumen',(SELECT jsonb_build_object('pendientes',count(*) FILTER(WHERE estado_evento='PENDIENTE'),
      'aprobados',count(*) FILTER(WHERE estado_evento IN('APROBADO','LIQUIDADO')),
      'no_validas',count(*) FILTER(WHERE NOT valida),
      'importe_aprobado',coalesce(sum(importe_aprobado) FILTER(WHERE estado_evento IN('APROBADO','LIQUIDADO')),0)) FROM filtradas),
    'items',coalesce((SELECT jsonb_agg(to_jsonb(p)||jsonb_build_object(
      'referencias',coalesce((SELECT jsonb_agg(to_jsonb(ref)) FROM public.tb_compensacion_evento_referencia ref WHERE ref.id_evento=p.id),'[]'::jsonb),
      'revisiones',coalesce((SELECT jsonb_agg(to_jsonb(rev)||jsonb_build_object('usuario_revisor_nombre',u.nombre) ORDER BY numero_paso)
        FROM public.tb_compensacion_evento_revision rev JOIN public.tb_usuario u ON u.id=rev.id_usuario_revisor WHERE rev.id_evento=p.id),'[]'::jsonb))
      ORDER BY p.fecha_evento DESC,p.id DESC) FROM pagina p),'[]'::jsonb)) INTO v_result;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_confirmar(p_evento bigint)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_ev public.tb_compensacion_evento%ROWTYPE; v_ref bigint; v_op public.tb_operacion_proceso%ROWTYPE;
BEGIN
 SELECT * INTO v_ev FROM public.tb_compensacion_evento WHERE id=p_evento;
 IF v_ev.estado_evento='RECHAZADO' THEN
   UPDATE public.tb_compensacion_referido SET estado_referido='RECHAZADO',fecha_actualizacion=now() WHERE id_evento=p_evento;
   RETURN;
 END IF;
 IF v_ev.estado_evento<>'APROBADO' THEN RAISE EXCEPTION 'El evento no esta aprobado'; END IF;
 IF v_ev.criterios_validacion_snapshot->>'tipo_calculo' IS DISTINCT FROM 'PORCENTAJE' THEN RAISE EXCEPTION 'La regla del referido debe ser porcentual'; END IF;
 v_ref:=public.f_private_compensacion_referido_validar(p_evento,v_ev.base_calculo,v_ev.cantidad);
 SELECT op.* INTO v_op FROM public.tb_operacion_proceso op JOIN public.tb_compensacion_evento_referencia er ON er.id_operacion=op.id WHERE er.id_evento=p_evento;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_evento=p_evento
   AND (ro.base_comision IS DISTINCT FROM v_ev.base_calculo OR ro.tasa_referido IS DISTINCT FROM v_ev.tarifa_aplicada
     OR ro.importe_comision IS DISTINCT FROM v_ev.importe_aprobado)) THEN
   RAISE EXCEPTION 'La comisión cambió respecto de su validación original; requiere un ajuste';
 END IF;
 INSERT INTO public.tb_compensacion_referido_operacion(id_referido,id_operacion,id_evento,fecha_operacion_snapshot,banco_snapshot,
   monto_operacion_snapshot,porcentaje_operacion_snapshot,base_comision,tasa_referido,importe_comision,id_usuario)
 VALUES(v_ref,v_op.id,p_evento,COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro),v_op.nombre_banco_cliente,
   v_op.monto_deposito_cliente,v_op.comision_servicio,v_ev.base_calculo,v_ev.tarifa_aplicada,v_ev.importe_aprobado,
   (public.f_private_compensacion_contexto('REFERIDOS','APROBAR')->>'id_usuario')::bigint)
 ON CONFLICT (id_operacion) DO NOTHING;
 UPDATE public.tb_compensacion_referido SET estado_referido='VALIDADO',fecha_actualizacion=now() WHERE id=v_ref AND id_evento=p_evento;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_referido(
  p_id bigint DEFAULT NULL,
  p_id_colaborador_referente bigint DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL,
  p_estado_referido character varying DEFAULT NULL,
  p_fecha_desde date DEFAULT NULL,
  p_fecha_hasta date DEFAULT NULL,
  p_busqueda character varying DEFAULT NULL,
  p_pagina integer DEFAULT 1,
  p_tamano_pagina integer DEFAULT 50
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_tamano integer := LEAST(GREATEST(COALESCE(p_tamano_pagina, 50), 1), 200);
  v_total bigint;
  v_items jsonb;
  v_resumen jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('REFERIDOS', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  WITH base AS (
    SELECT
      r.*,
      ev.estado_evento,
      ev.periodo_imputacion,
      ev.fecha_actualizacion AS version_evento,
      (ev.datos->'declaracion_referido'->>'monto')::numeric AS monto_declarado,
      ev.datos->'declaracion_referido'->>'banco' AS banco_declarado,
      CASE WHEN r.estado_referido='VALIDADO' THEN COALESCE((SELECT sum(ro.importe_comision)
        FROM public.tb_compensacion_referido_operacion ro JOIN public.tb_compensacion_evento e ON e.id=ro.id_evento
        WHERE ro.id_referido=r.id AND e.estado_evento IN ('APROBADO','LIQUIDADO')),0) ELSE ev.importe_aprobado END AS importe_aprobado,
      ev.id_regla_aplicada,
      ev.id_sucursal_origen,
      ev.id_usuario_registra,
      s.nombre AS sucursal_nombre,
      c.nombre_completo AS referente_nombre,
      c.numero_documento AS referente_documento,
      cl.nombre AS cliente_nombre_actual,
      cl.numero_documento AS cliente_documento_actual,
      (SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
        WHERE t.categoria='REFERIDO' AND e.datos->>'id_referido'=r.id::text AND e.estado_evento='PENDIENTE') AS efectivizaciones_pendientes,
      COALESCE((
        SELECT jsonb_agg(to_jsonb(ro) ORDER BY ro.fecha_operacion_snapshot, ro.id)
        FROM public.tb_compensacion_referido_operacion ro
        WHERE ro.id_referido = r.id
      ), '[]'::jsonb) AS operaciones
    FROM public.tb_compensacion_referido r
    JOIN public.tb_compensacion_evento ev ON ev.id = r.id_evento
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    JOIN public.tb_compensacion_colaborador c ON c.id = r.id_colaborador_referente
    JOIN public.tb_cliente cl ON cl.id = r.id_cliente
    LEFT JOIN public.tb_sucursal s ON s.id = ev.id_sucursal_origen
    WHERE te.categoria = 'REFERIDO'
      AND (p_id IS NULL OR r.id = p_id)
      AND (
        p_id_colaborador_referente IS NULL
        OR r.id_colaborador_referente = p_id_colaborador_referente
      )
      AND (p_id_sucursal IS NULL OR ev.id_sucursal_origen = p_id_sucursal)
      AND (
        p_estado_referido IS NULL
        OR r.estado_referido = UPPER(TRIM(p_estado_referido))
      )
      AND (p_fecha_desde IS NULL OR (r.fecha_referencia AT TIME ZONE 'America/Lima')::date >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR (r.fecha_referencia AT TIME ZONE 'America/Lima')::date <= p_fecha_hasta)
      AND (
        p_busqueda IS NULL
        OR r.nombre_referido_snapshot ILIKE '%' || TRIM(p_busqueda) || '%'
        OR r.documento_referido_snapshot ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (
          v_alcance = 'PROPIO'
          AND r.id_colaborador_referente = v_id_colaborador_actor
        )
        OR (
          v_alcance = 'SEDE'
          AND (
            ev.id_sucursal_origen = v_id_sucursal_alcance
            OR EXISTS (
              SELECT 1
              FROM public.tb_compensacion_asignacion a
              WHERE a.id_colaborador = r.id_colaborador_referente
                AND a.id_sucursal = v_id_sucursal_alcance
                AND a.fecha_inicio <= r.fecha_referencia::date
                AND (a.fecha_fin IS NULL OR a.fecha_fin >= r.fecha_referencia::date)
            )
          )
        )
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), resumen AS (
    SELECT jsonb_build_object(
      'pendientes', COUNT(*) FILTER (WHERE estado_referido = 'PENDIENTE'),
      'validados', COUNT(*) FILTER (WHERE estado_referido = 'VALIDADO'),
      'rechazados', COUNT(*) FILTER (WHERE estado_referido = 'RECHAZADO'),
      'anulados', COUNT(*) FILTER (WHERE estado_referido = 'ANULADO'),
      'efectivizaciones_pendientes', COALESCE(SUM(efectivizaciones_pendientes),0),
      'importe_validado', COALESCE(SUM(importe_aprobado) FILTER (
        WHERE estado_referido = 'VALIDADO'
      ), 0)
    ) AS datos
    FROM base
  ), pagina AS (
    SELECT * FROM base
    ORDER BY fecha_referencia DESC, id DESC
    LIMIT v_tamano OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT conteo.total, resumen.datos,
         COALESCE(
           jsonb_agg(to_jsonb(pagina) ORDER BY pagina.fecha_referencia DESC, pagina.id DESC)
             FILTER (WHERE pagina.id IS NOT NULL),
           '[]'::jsonb
         )
  INTO v_total, v_resumen, v_items
  FROM conteo
  CROSS JOIN resumen
  LEFT JOIN pagina ON true
  GROUP BY conteo.total, resumen.datos;

  RETURN jsonb_build_object(
    'items', COALESCE(v_items, '[]'::jsonb),
    'resumen', COALESCE(v_resumen, '{}'::jsonb),
    'total', COALESCE(v_total, 0),
    'pagina', v_pagina,
    'tamano_pagina', v_tamano,
    'total_paginas', CASE
      WHEN COALESCE(v_total, 0) = 0 THEN 0
      ELSE CEIL(v_total::numeric / v_tamano)::integer
    END
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_referido(
  p_id_tipo_evento bigint,
  p_id_cliente bigint,
  p_id_colaborador_referente bigint,
  p_fecha_referencia timestamp with time zone DEFAULT now(),
  p_observacion text DEFAULT NULL,
  p_evidencia jsonb DEFAULT '[]'::jsonb,
  p_clave_origen character varying DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_cliente public.tb_cliente%ROWTYPE;
  v_evento jsonb;
  v_id_evento bigint;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('REFERIDOS', 'REGISTRAR');
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT t.* INTO v_tipo
  FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE t.id = p_id_tipo_evento
    AND t.categoria = 'REFERIDO'
    AND UPPER(es.nombre) = 'ACTIVO';

  IF v_tipo.id IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento de referido no existe o esta inactivo';
  END IF;

  SELECT * INTO v_cliente
  FROM public.tb_cliente
  WHERE id = p_id_cliente;

  IF v_cliente.id IS NULL THEN
    RAISE EXCEPTION 'El cliente referido no existe';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_colaborador
    WHERE id = p_id_colaborador_referente
  ) THEN
    RAISE EXCEPTION 'El colaborador referente no existe';
  END IF;

  v_evento := public.f_post_tb_compensacion_evento(
    p_id_tipo_evento => p_id_tipo_evento,
    p_fecha_evento => COALESCE(p_fecha_referencia, now()),
    p_id_colaborador_beneficiario => p_id_colaborador_referente,
    p_periodo_imputacion => date_trunc(
      'month', COALESCE(p_fecha_referencia, now())
    )::date,
    p_fuente => 'CLIENTE',
    p_clave_origen => p_clave_origen,
    p_titulo => 'Referido: ' || COALESCE(v_cliente.nombre, v_cliente.numero_documento),
    p_descripcion => p_observacion,
    p_datos => jsonb_build_object(
      'id_cliente', v_cliente.id,
      'tipo_documento', v_cliente.tipo_documento,
      'numero_documento', v_cliente.numero_documento,
      'nombre', v_cliente.nombre
    ),
    p_evidencia => COALESCE(p_evidencia, '[]'::jsonb),
    p_referencias => jsonb_build_array(
      jsonb_build_object(
        'tipo_referencia', 'CLIENTE',
        'id_cliente', v_cliente.id,
        'datos_snapshot', jsonb_build_object(
          'tipo_documento', v_cliente.tipo_documento,
          'numero_documento', v_cliente.numero_documento,
          'nombre', v_cliente.nombre
        )
      )
    )
  );
  v_id_evento := (v_evento ->> 'id')::bigint;

  INSERT INTO public.tb_compensacion_referido (
    id_evento, id_cliente, id_colaborador_referente,
    nombre_referido_snapshot, documento_referido_snapshot,
    fecha_referencia, estado_referido, observacion, id_usuario
  ) VALUES (
    v_id_evento, v_cliente.id, p_id_colaborador_referente,
    COALESCE(NULLIF(TRIM(v_cliente.nombre), ''), v_cliente.numero_documento),
    v_cliente.numero_documento, COALESCE(p_fecha_referencia, now()),
    'PENDIENTE', NULLIF(TRIM(p_observacion), ''), v_id_actor
  ) RETURNING id INTO v_id;

  RETURN jsonb_build_object(
    'id', v_id,
    'id_evento', v_id_evento,
    'estado_referido', 'PENDIENTE',
    'estado_evento', 'BORRADOR',
    'mensaje', 'Referido registrado como borrador'
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'El cliente ya fue atribuido a un referente o la clave de origen esta duplicada';
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido(
  p_dni character varying, p_notas character varying, p_clave uuid
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path = public, auth SET timezone = 'America/Lima'
AS $$
DECLARE
  v_contexto jsonb; v_colaborador bigint; v_cliente bigint; v_tipo bigint;
  v_clave text; v_resultado jsonb; v_existente record;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('REFERIDOS','REGISTRAR');
  v_colaborador := NULLIF(v_contexto->>'id_colaborador','')::bigint;
  IF v_colaborador IS NULL THEN RAISE EXCEPTION 'Tu usuario no tiene un colaborador activo asociado'; END IF;
  IF p_dni IS NULL OR btrim(p_dni) !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  IF length(COALESCE(p_notas,'')) > 2000 THEN RAISE EXCEPTION 'Las notas admiten hasta 2000 caracteres'; END IF;
  IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro'; END IF;
  v_clave := 'REFERIDO:' || (v_contexto->>'id_usuario') || ':' || p_clave::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_clave,0));
  SELECT r.id,r.id_evento,r.documento_referido_snapshot,e.descripcion,e.estado_evento
  INTO v_existente FROM public.tb_compensacion_referido r
  JOIN public.tb_compensacion_evento e ON e.id=r.id_evento
  WHERE e.fuente='CLIENTE' AND e.clave_origen=v_clave;
  IF FOUND THEN
    IF v_existente.documento_referido_snapshot IS DISTINCT FROM btrim(p_dni)
      OR COALESCE(v_existente.descripcion,'') IS DISTINCT FROM btrim(COALESCE(p_notas,'')) THEN
      RAISE EXCEPTION 'La clave de registro corresponde a otro referido';
    END IF;
    RETURN jsonb_build_object('id',v_existente.id,'id_evento',v_existente.id_evento,'estado_evento',v_existente.estado_evento);
  END IF;
  SELECT id INTO v_cliente FROM public.tb_cliente
  WHERE tipo_documento=1 AND numero_documento=btrim(p_dni);
  IF v_cliente IS NULL THEN RAISE EXCEPTION 'El DNI debe pertenecer a un cliente registrado en Operaciones'; END IF;
  SELECT t.id INTO v_tipo FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  WHERE t.codigo='REFERIDO' AND t.categoria='REFERIDO';
  IF v_tipo IS NULL THEN RAISE EXCEPTION 'El registro de referidos no está habilitado'; END IF;
  v_resultado := public.f_post_tb_compensacion_referido(v_tipo,v_cliente,v_colaborador,now(),
    NULLIF(btrim(p_notas),''),jsonb_build_array(jsonb_build_object('tipo','DECLARACION_REFERIDO',
      'documento',btrim(p_dni),'fecha',now(),'id_usuario_registra',(v_contexto->>'id_usuario')::bigint)),v_clave::varchar);
  PERFORM public.f_post_tb_compensacion_evento_enviar((v_resultado->>'id_evento')::bigint);
  RETURN v_resultado || jsonb_build_object('estado_evento','PENDIENTE','mensaje','Referido guardado. Pendiente de validación.');
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_llamada_contexto(p_accion text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_actor public.tb_usuario%ROWTYPE; v_colaborador bigint; v_admin boolean; v_jefe boolean; v_base jsonb;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Se requiere una sesión autenticada'; END IF;
  SELECT u.* INTO v_actor FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado
    WHERE u.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO';
  IF v_actor.id IS NULL THEN RAISE EXCEPTION 'El usuario no tiene un perfil operativo activo'; END IF;
  -- Catálogo vigente: 1 Administrador, 3 Jefe de Tienda, 4 Atención al Cliente.
  v_admin:=coalesce(v_actor.flag_super_admin,false) OR coalesce(v_actor.id_rol=1,false); v_jefe:=coalesce(v_actor.id_rol=3,false);
  IF NOT v_admin AND NOT v_jefe AND coalesce(v_actor.id_rol,0)<>4 THEN RAISE EXCEPTION 'Su rol no tiene acceso a Llamadas'; END IF;
  IF p_accion IS NULL OR p_accion NOT IN('CONSULTAR','REGISTRAR','APROBAR','REVISAR')
    OR (p_accion IN('APROBAR','REVISAR') AND NOT (v_admin OR v_jefe)) THEN
    RAISE EXCEPTION 'No tiene permiso para % en Llamadas',p_accion;
  END IF;
  IF NOT v_admin AND v_actor.id_sucursal IS NULL THEN RAISE EXCEPTION 'El usuario debe tener una sede asignada'; END IF;
  v_base:=public.f_private_compensacion_contexto('LLAMADAS',p_accion::varchar);
  SELECT c.id INTO v_colaborador FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE c.id_usuario=v_actor.id ORDER BY c.id LIMIT 1;
  RETURN jsonb_build_object('id_usuario',v_actor.id,'id_sucursal_usuario',v_actor.id_sucursal,
    'id_colaborador',v_colaborador,'es_super_admin',v_admin,'recurso','LLAMADAS','accion',p_accion,
    'alcance',CASE WHEN v_admin THEN 'GLOBAL' WHEN v_jefe THEN 'SEDE' ELSE 'PROPIO' END,
    'id_sucursal_alcance',CASE WHEN NOT v_admin THEN v_actor.id_sucursal END,
    'puede_registrar',true,'puede_aprobar',v_admin OR v_jefe,'puede_revisar',v_admin OR v_jefe,
    'puede_elegir_colaborador',v_admin OR v_jefe);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificacion_asesores()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,pg_temp
AS $$
DECLARE ctx jsonb;
BEGIN
  ctx := public.f_private_compensacion_contexto('CALIFICACIONES','REGISTRAR');
  RETURN COALESCE((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre_completo,'sede',s.nombre) ORDER BY c.nombre_completo)
    FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    JOIN public.tb_usuario u ON u.id=c.id_usuario
    JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN LATERAL (SELECT a.id_sucursal FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado ae ON ae.id=a.id_estado AND upper(btrim(ae.nombre))='ACTIVO'
      WHERE a.id_colaborador=c.id AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1) a ON true
    JOIN public.tb_sucursal s ON s.id=a.id_sucursal
    WHERE c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
      AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date)
      AND (ctx->>'alcance'='GLOBAL' OR (ctx->>'alcance'='PROPIO' AND c.id=(ctx->>'id_colaborador')::bigint)
        OR (ctx->>'alcance'='SEDE' AND a.id_sucursal=(ctx->>'id_sucursal_alcance')::bigint))), '[]'::jsonb);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_calificacion_enlace(p_id_colaborador bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp
AS $$
DECLARE ctx jsonb; token text;
BEGIN
  ctx := public.f_private_compensacion_contexto('CALIFICACIONES','REGISTRAR');
  -- Bloqueo por persona: dos generaciones concurrentes no dejan dos enlaces activos.
  PERFORM 1 FROM public.tb_compensacion_colaborador WHERE id=p_id_colaborador FOR UPDATE;
  IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(public.f_get_compensacion_calificacion_asesores()) a
    WHERE (a->>'id')::bigint=p_id_colaborador) THEN
    RAISE EXCEPTION 'Colaborador no disponible en su alcance';
  END IF;
  -- No distribuir un QR que promete registrar sin configuración de compensación.
  PERFORM public.f_private_compensacion_evento_tarifa_registro(
    (SELECT id FROM public.tb_compensacion_evento_tipo WHERE codigo='CALIFICACION_PRESENCIAL'),p_id_colaborador,now());
  token := replace(gen_random_uuid()::text || gen_random_uuid()::text,'-','');
  UPDATE public.tb_compensacion_calificacion_enlace SET fecha_revocacion=now()
    WHERE id_colaborador=p_id_colaborador AND fecha_revocacion IS NULL;
  INSERT INTO public.tb_compensacion_calificacion_enlace(id_colaborador,token_hash,token_value,id_usuario_genera)
    VALUES(p_id_colaborador,sha256(convert_to(token,'UTF8')),token,(ctx->>'id_usuario')::bigint);
  RETURN jsonb_build_object('token',token);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_contexto()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_ctx jsonb; v_admin boolean;
BEGIN
 v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','CONSULTAR');
 v_admin:=COALESCE((v_ctx->>'es_super_admin')::boolean,false);
 RETURN jsonb_build_object('id_usuario',(v_ctx->>'id_usuario')::bigint,
   'id_colaborador',NULLIF(v_ctx->>'id_colaborador','')::bigint,
   'puede_registrar',COALESCE((v_ctx->>'puede_registrar')::boolean,false),
   'puede_aprobar',v_admin AND COALESCE((v_ctx->>'puede_aprobar')::boolean,false),
   'puede_revisar',v_admin AND COALESCE((v_ctx->>'puede_revisar')::boolean,false));
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_operaciones(
  p_id bigint DEFAULT NULL, p_dni varchar DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_ctx jsonb; v_ref public.tb_compensacion_referido%ROWTYPE;
 v_dni varchar; v_candidate jsonb; v_items jsonb;
BEGIN
 v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','CONSULTAR');
 IF NOT COALESCE((v_ctx->>'es_super_admin')::boolean,false) THEN
   RAISE EXCEPTION 'Solo el administrador puede consultar operaciones para validar referidos';
 END IF;
 IF p_id IS NOT NULL THEN
   SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id;
   IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
   PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'CONSULTAR',false);
   v_dni:=v_ref.documento_referido_snapshot;
   v_candidate:=public.f_get_compensacion_referido_operacion(p_id);
 ELSE
   v_dni:=btrim(p_dni);
 END IF;
 IF v_dni IS NULL OR v_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 digitos'; END IF;
 SELECT COALESCE(jsonb_agg(to_jsonb(q) ORDER BY q.fecha DESC,q.id DESC),'[]'::jsonb) INTO v_items FROM (
   SELECT op.id,op.tipo_servicio servicio,op.nombre_banco_cliente banco,
     op.monto_deposito_cliente monto,op.nombre_estado estado,op.comision_servicio porcentaje,
     COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) fecha,
     op.codigo_operacion_deposito_cliente codigo,
     COALESCE((v_candidate->>'id')::bigint=op.id,false) seleccionable,
     CASE WHEN (v_candidate->>'id')::bigint=op.id THEN 'Siguiente operacion elegible para validar'
       WHEN upper(btrim(op.nombre_estado)) IS DISTINCT FROM 'PAGADO' THEN 'No esta pagada; no acredita una efectivizacion completada'
       WHEN p_id IS NULL THEN 'Consulta informativa; registra o abre el referido para evaluar el bono'
       ELSE 'No es la siguiente operacion elegible: revisar tipo, tasa del 1% o vinculacion previa'
     END motivo
   FROM public.tb_operacion_proceso op
   WHERE op.dni_cliente=v_dni AND (p_id IS NULL OR op.id_cliente=v_ref.id_cliente)
     AND (p_id IS NOT NULL OR v_ctx->>'alcance'='GLOBAL' OR EXISTS (
       SELECT 1 FROM public.tb_usuario u WHERE u.id IN (op.id_usuario,op.id_usuario_gestor)
         AND ((v_ctx->>'alcance'='SEDE' AND u.id_sucursal=(v_ctx->>'id_sucursal_alcance')::bigint)
           OR (v_ctx->>'alcance'='PROPIO' AND u.id=(v_ctx->>'id_usuario')::bigint))
     ))
   ORDER BY COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) DESC,op.id DESC LIMIT 100
 ) q;
 RETURN jsonb_build_object('dni',v_dni,'items',v_items,'limite',100);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_declaracion(
  p_dni varchar, p_notas varchar, p_clave uuid, p_nombre varchar, p_monto numeric, p_id_banco bigint
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE
  v_resultado jsonb; v_banco varchar; v_declaracion jsonb; v_anterior jsonb;
BEGIN
  PERFORM public.f_private_compensacion_contexto('REFERIDOS','REGISTRAR');
  IF NULLIF(btrim(p_nombre),'') IS NULL OR length(btrim(p_nombre))>250 THEN
    RAISE EXCEPTION 'Ingresa el nombre del referido (hasta 250 caracteres)';
  END IF;
  IF p_monto IS NULL OR p_monto::text IN ('NaN','Infinity','-Infinity') OR p_monto<=0
    OR p_monto<>round(p_monto,2) OR p_monto>999999999999.99 THEN
    RAISE EXCEPTION 'Ingresa un monto mayor a cero, con hasta dos decimales';
  END IF;
  SELECT nombre INTO v_banco FROM public.tb_banco WHERE id=p_id_banco AND id_estado=1;
  IF v_banco IS NULL THEN RAISE EXCEPTION 'Selecciona un banco activo'; END IF;
  -- La función base serializa por usuario/clave y conserva la autorización y el estado pendiente.
  v_resultado := public.f_post_compensacion_referido(p_dni,p_notas,p_clave);
  v_declaracion := jsonb_build_object('nombre',btrim(p_nombre),'monto',p_monto,'id_banco',p_id_banco,'banco',v_banco);
  SELECT datos->'declaracion_referido' INTO v_anterior FROM public.tb_compensacion_evento
    WHERE id=(v_resultado->>'id_evento')::bigint FOR UPDATE;
  IF v_anterior IS NOT NULL THEN
    IF (v_anterior - 'banco') IS DISTINCT FROM (v_declaracion - 'banco') THEN
      RAISE EXCEPTION 'La clave de registro corresponde a otra declaración';
    END IF;
    RETURN v_resultado;
  END IF;
  UPDATE public.tb_compensacion_evento SET datos=COALESCE(datos,'{}'::jsonb)||jsonb_build_object('declaracion_referido',v_declaracion)
    WHERE id=(v_resultado->>'id_evento')::bigint AND estado_evento='PENDIENTE';
  IF NOT FOUND THEN RAISE EXCEPTION 'Solo se puede declarar un referido pendiente'; END IF;
  UPDATE public.tb_compensacion_referido SET nombre_referido_snapshot=btrim(p_nombre)
    WHERE id=(v_resultado->>'id')::bigint;
  RETURN v_resultado;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_revertir(
  p_id bigint, p_version timestamptz, p_motivo text
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE
 v_ctx jsonb; v_ref public.tb_compensacion_referido%ROWTYPE;
 v_event public.tb_compensacion_evento%ROWTYPE; v_ids bigint[]; v_actual bigint[]; v_actor bigint; v_count integer:=0;
BEGIN
 v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','REVISAR');
 IF NOT COALESCE((v_ctx->>'es_super_admin')::boolean,false) THEN RAISE EXCEPTION 'Solo el administrador puede revertir referidos'; END IF;
 IF NULLIF(btrim(p_motivo),'') IS NULL OR length(btrim(p_motivo))>2000 THEN RAISE EXCEPTION 'Indica el motivo de la reversión (hasta 2000 caracteres)'; END IF;
 v_actor:=(v_ctx->>'id_usuario')::bigint;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
 SELECT array_agg(id ORDER BY id) INTO v_ids FROM public.tb_compensacion_evento
 WHERE id=v_ref.id_evento OR datos->>'id_referido'=p_id::text;
 -- Orden compartido con Cierres y resoluciones: periodos -> eventos -> referido.
 PERFORM p.id FROM public.tb_compensacion_periodo p WHERE p.periodo IN
   (SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=ANY(v_ids)) ORDER BY p.id FOR UPDATE;
 PERFORM e.id FROM public.tb_compensacion_evento e WHERE id=ANY(v_ids) ORDER BY e.id FOR UPDATE;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
 SELECT array_agg(id ORDER BY id) INTO v_actual FROM public.tb_compensacion_evento
 WHERE id=v_ref.id_evento OR datos->>'id_referido'=p_id::text;
 IF v_actual IS DISTINCT FROM v_ids THEN RAISE EXCEPTION 'El referido cambió. Actualiza la lista e intenta nuevamente'; END IF;
 PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'REVISAR',false);
 SELECT * INTO v_event FROM public.tb_compensacion_evento WHERE id=v_ref.id_evento;
 IF p_version IS NULL OR p_version IS DISTINCT FROM v_event.fecha_actualizacion THEN RAISE EXCEPTION 'El referido cambió. Actualiza la lista e intenta nuevamente'; END IF;
 IF v_ref.estado_referido<>'VALIDADO' OR v_event.estado_evento<>'APROBADO' THEN RAISE EXCEPTION 'Solo se puede revertir un referido validado y no liquidado'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.id=ANY(v_ids) AND e.estado_evento='LIQUIDADO')
   OR EXISTS(SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_periodo p ON p.periodo=e.periodo_imputacion
     WHERE e.id=ANY(v_ids) AND p.estado_periodo IN ('APROBADO','CERRADO'))
   OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion_detalle d JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion
     WHERE d.id_evento=ANY(v_ids) AND l.estado_liquidacion NOT IN ('REEMPLAZADA','ANULADA')) THEN
   RAISE EXCEPTION 'El referido tiene una liquidación vigente o un periodo aprobado/cerrado; requiere un ajuste, no una reversión';
 END IF;
 FOR v_event IN SELECT * FROM public.tb_compensacion_evento WHERE id=ANY(v_ids) AND estado_evento='APROBADO' ORDER BY id LOOP
   INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
   SELECT v_event.id,COALESCE(max(numero_paso),0)+1,'ADMIN_REFERIDO_REVERSION','OBSERVADO',btrim(p_motivo),v_actor,
     jsonb_build_object('accion','REVERTIR_VALIDACION','anterior',to_jsonb(v_event),'nuevo_estado','PENDIENTE',
       'operaciones',COALESCE((SELECT jsonb_agg(to_jsonb(ro)) FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_evento=v_event.id),'[]'::jsonb))
   FROM public.tb_compensacion_evento_revision WHERE id_evento=v_event.id;
   UPDATE public.tb_compensacion_evento SET estado_evento='PENDIENTE',id_regla_aplicada=NULL,base_calculo=NULL,
     cantidad=NULL,tarifa_aplicada=NULL,importe_aprobado=NULL,fecha_actualizacion=clock_timestamp() WHERE id=v_event.id;
   v_count:=v_count+1;
 END LOOP;
 UPDATE public.tb_compensacion_referido SET estado_referido='PENDIENTE',fecha_actualizacion=clock_timestamp() WHERE id=p_id;
 RETURN jsonb_build_object('id',p_id,'estado_referido','PENDIENTE','validaciones_revertidas',v_count);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_puntualidad(p_periodo date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb; desde date; hasta date; items jsonb;
BEGIN
  IF p_periodo IS NULL THEN RAISE EXCEPTION 'Selecciona el mes'; END IF;
  ctx:=public.f_private_compensacion_contexto('BONO:BONO_PUNTUALIDAD','CONSULTAR');
  desde:=date_trunc('month',p_periodo)::date;
  hasta:=(desde+interval '1 month - 1 day')::date;
  WITH asignados AS (
    SELECT DISTINCT ON(c.id) c.id,c.nombre_completo,c.numero_documento,ca.nombre cargo,s.nombre sede
    FROM public.tb_compensacion_colaborador c
    JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(e.nombre)='ACTIVO'
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
    JOIN public.tb_sucursal s ON s.id=a.id_sucursal
    WHERE a.fecha_inicio<=hasta AND (a.fecha_fin IS NULL OR a.fecha_fin>=desde)
      AND (ctx->>'alcance'='GLOBAL'
        OR (ctx->>'alcance'='PROPIO' AND c.id=NULLIF(ctx->>'id_colaborador','')::bigint)
        OR (ctx->>'alcance'='SEDE' AND a.id_sucursal=NULLIF(ctx->>'id_sucursal_alcance','')::bigint))
    ORDER BY c.id,a.fecha_inicio DESC,a.id DESC
  )
  SELECT COALESCE(jsonb_agg(public.f_private_compensacion_puntualidad_mes(desde,id)||jsonb_build_object(
    'nombre',nombre_completo,'documento',numero_documento,'cargo',cargo,'sede',sede) ORDER BY nombre_completo),'[]'::jsonb)
    INTO items FROM asignados;
  RETURN jsonb_build_object('periodo',desde,'items',items,'tolerancia_minutos',5);
END;
$$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_evento_contexto(bigint,character varying) FROM PUBLIC,anon,authenticated;

REVOKE ALL ON FUNCTION public.f_get_compensacion_evidencia_colaboradores() FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.f_get_compensacion_evidencia_colaboradores() TO authenticated;

-- ============================================================================
-- COMPENSACIONES - ALINEACION ENTRE NAVEGACION Y PERMISOS
-- ============================================================================
-- Proposito:
--   Alinear tb_permiso_menu con los menus principales actuales de
--   Compensaciones. Las siete categorias se registran como raices, al mismo
--   nivel que los menus principales; sus pantallas quedan como hojas.
--
-- Seguridad y compatibilidad:
--   - Conserva los IDs de rutas que ya existen y, por tanto, sus asignaciones.
--   - Convierte el permiso historico general de Evidencias en permisos
--     equivalentes para sus pantallas, sin ampliar el acceso funcional.
--   - No asigna permisos nuevos a usuarios que no tuvieran el permiso general.
--   - No elimina registros: el contenedor historico y la ruta generica de
--     Otros bonos quedan inactivos para mantener trazabilidad.
--   - Debe revisarse y probarse en desarrollo antes de ejecutar en produccion.
-- ============================================================================


DO $$
DECLARE
  v_id_estado_activo bigint;
  v_id_estado_inactivo bigint;
  v_id_grupo_compensaciones bigint;
  v_id_grupo bigint;
  v_id_menu bigint;
  v_id_otros_actividades bigint;
  v_count integer;
  v_permisos_copiados integer := 0;
  v_migrar_evidencias boolean := false;
  v_group record;
  v_item record;
  v_bonus record;
BEGIN
  SELECT e.id INTO v_id_estado_activo
  FROM public.tb_estado e
  WHERE UPPER(TRIM(e.nombre)) = 'ACTIVO'
  ORDER BY e.id
  LIMIT 1;

  SELECT e.id INTO v_id_estado_inactivo
  FROM public.tb_estado e
  WHERE UPPER(TRIM(e.nombre)) IN ('INACTIVO', 'INACTIVA')
  ORDER BY e.id
  LIMIT 1;

  IF v_id_estado_activo IS NULL OR v_id_estado_inactivo IS NULL THEN
    RAISE EXCEPTION 'Se requieren los estados ACTIVO e INACTIVO para alinear el catalogo de menus';
  END IF;

  SELECT COUNT(*)::integer, MIN(pm.id)
  INTO v_count, v_id_grupo_compensaciones
  FROM public.tb_permiso_menu pm
  WHERE pm.id_padre IS NULL
    AND pm.ruta IS NULL
    AND UPPER(TRIM(pm.nombre)) = 'COMPENSACIONES';

  IF v_count > 1 THEN
    RAISE EXCEPTION 'Hay mas de un menu principal Compensaciones; se requiere resolver la duplicidad antes de migrar';
  END IF;
  SELECT EXISTS(SELECT 1 FROM public.tb_permiso_menu
    WHERE id=v_id_grupo_compensaciones AND id_estado=v_id_estado_activo)
  INTO v_migrar_evidencias;

  -- Las categorias deben ser raices unicas y no pueden apropiarse de otro modulo.
  FOR v_group IN
    SELECT groups.nombre, groups.icono, groups.orden
    FROM (VALUES
      ('Vista general', 'bar-chart', 60),
      ('Personal', 'users', 61),
      ('Gestión comercial', 'briefcase', 62),
      ('Control', 'shield', 64),
      ('Liquidaciones', 'coins-stacked', 65),
      ('Gestión de bonos', 'sliders', 66)
    ) AS groups(nombre, icono, orden)
    UNION ALL
    SELECT 'Innovación y redes', 'star', 63
    WHERE EXISTS (
      SELECT 1
      FROM public.tb_compensacion_evento_tipo t
      JOIN public.tb_estado e ON e.id = t.id_estado
      WHERE t.categoria = 'OTRO'
        AND t.codigo IN ('PROPUESTA_INNOVACION', 'TIKTOK_LIVE', 'VIDEO_VIRAL')
        AND UPPER(TRIM(e.nombre)) = 'ACTIVO'
    )
    ORDER BY orden
  LOOP
    SELECT COUNT(*)::integer, MIN(pm.id)
    INTO v_count, v_id_grupo
    FROM public.tb_permiso_menu pm
    WHERE pm.id_padre IS NULL
      AND pm.ruta IS NULL
      AND UPPER(TRIM(pm.nombre)) = UPPER(TRIM(v_group.nombre));

    IF v_count > 1 THEN
      RAISE EXCEPTION 'Hay mas de un menu principal llamado "%"', v_group.nombre;
    END IF;

    IF v_id_grupo IS NOT NULL AND EXISTS (
      SELECT 1
      FROM public.tb_permiso_menu child
      WHERE child.id_padre = v_id_grupo
        AND (child.ruta IS NULL OR child.ruta NOT LIKE '/compensaciones/%')
    ) THEN
      RAISE EXCEPTION 'El menu "%" ya contiene opciones de otro modulo; no se mezclaran permisos', v_group.nombre;
    END IF;

    IF v_id_grupo IS NULL THEN
      INSERT INTO public.tb_permiso_menu (
        nombre, id_padre, ruta, icono, orden, id_estado, id_usuario
      ) VALUES (
        v_group.nombre, NULL, NULL, v_group.icono, v_group.orden, v_id_estado_activo, NULL
      ) RETURNING id INTO v_id_grupo;
    ELSE
      UPDATE public.tb_permiso_menu
      SET nombre = v_group.nombre,
          icono = v_group.icono,
          orden = v_group.orden,
          id_estado = v_id_estado_activo
      WHERE id = v_id_grupo;
    END IF;
  END LOOP;

  -- Crea una categoria separada para tipos nuevos que aun no tienen agrupacion UX.
  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id = t.id_estado
    WHERE t.categoria = 'OTRO'
      AND t.codigo <> 'META_AREA'
      AND UPPER(TRIM(e.nombre)) = 'ACTIVO'
      AND t.codigo NOT IN (
        'BONO_PUNTUALIDAD', 'COLABORADOR_MES_ATENCIONES', 'LIDERAZGO_SUBORDINADO',
        'RECUPERACION_CLIENTE', 'REPORTE_ABANDONO', 'META_SEDE_SAFETYPAY',
        'PROPUESTA_INNOVACION', 'TIKTOK_LIVE', 'VIDEO_VIRAL', 'ALERTA_TEMPRANA'
      )
  ) THEN
    SELECT COUNT(*)::integer, MIN(pm.id)
    INTO v_count, v_id_otros_actividades
    FROM public.tb_permiso_menu pm
    WHERE pm.id_padre IS NULL
      AND pm.ruta IS NULL
      AND UPPER(TRIM(pm.nombre)) = 'OTRAS ACTIVIDADES';

    IF v_count > 1 THEN
      RAISE EXCEPTION 'Hay mas de un menu principal llamado "Otras actividades"';
    END IF;
    IF v_id_otros_actividades IS NOT NULL AND EXISTS (
      SELECT 1 FROM public.tb_permiso_menu child
      WHERE child.id_padre = v_id_otros_actividades
        AND (child.ruta IS NULL OR child.ruta NOT LIKE '/compensaciones/%')
    ) THEN
      RAISE EXCEPTION 'El menu "Otras actividades" ya contiene opciones de otro modulo';
    END IF;
    IF v_id_otros_actividades IS NULL THEN
      INSERT INTO public.tb_permiso_menu (
        nombre, id_padre, ruta, icono, orden, id_estado, id_usuario
      ) VALUES (
        'Otras actividades', NULL, NULL, 'activity', 67, v_id_estado_activo, NULL
      ) RETURNING id INTO v_id_otros_actividades;
    ELSE
      UPDATE public.tb_permiso_menu
      SET icono = 'activity', orden = 67, id_estado = v_id_estado_activo
      WHERE id = v_id_otros_actividades;
    END IF;
  END IF;

  -- Rutas estaticas: las existentes se actualizan por ruta para preservar sus IDs.
  FOR v_item IN
    SELECT *
    FROM (VALUES
      ('Vista general', 'Resumen', '/compensaciones/resumen', 'bar-chart', 10),
      ('Personal', 'Colaboradores', '/compensaciones/colaboradores', 'users', 10),
      ('Personal', 'Asistencia', '/compensaciones/asistencia', 'activity', 20),
      ('Personal', 'Calificaciones', '/compensaciones/calificaciones', 'star', 30),
      ('Gestión comercial', 'Llamadas', '/compensaciones/llamadas', 'phone', 10),
      ('Gestión comercial', 'Referidos', '/compensaciones/referidos', 'users', 20),
      ('Gestión comercial', 'Tarjetas erróneas', '/compensaciones/tarjetas-erroneas', 'credit-card', 30),
      ('Control', 'Incidencias', '/compensaciones/incidencias', 'alert-circle', 10),
      ('Control', 'Todos los registros', '/compensaciones/evidencias', 'file-text', 30),
      ('Liquidaciones', 'Liquidaciones', '/compensaciones/liquidaciones', 'coins-stacked', 10),
      ('Liquidaciones', 'Cierres', '/compensaciones/cierres', 'shield', 20),
      ('Gestión de bonos', 'Configuración', '/compensaciones/configuracion', 'settings', 10),
      ('Gestión de bonos', 'Reportes', '/compensaciones/reportes', 'bar-chart', 20)
    ) AS items(grupo, nombre, ruta, icono, orden)
  LOOP
    SELECT pm.id INTO v_id_grupo
    FROM public.tb_permiso_menu pm
    WHERE pm.id_padre IS NULL
      AND pm.ruta IS NULL
      AND UPPER(TRIM(pm.nombre)) = UPPER(TRIM(v_item.grupo))
    ORDER BY pm.id
    LIMIT 1;

    SELECT COUNT(*)::integer, MIN(pm.id)
    INTO v_count, v_id_menu
    FROM public.tb_permiso_menu pm
    WHERE pm.ruta = v_item.ruta;

    IF v_count > 1 THEN
      RAISE EXCEPTION 'La ruta "%" esta duplicada en tb_permiso_menu', v_item.ruta;
    END IF;

    IF v_id_menu IS NULL THEN
      INSERT INTO public.tb_permiso_menu (
        nombre, id_padre, ruta, icono, orden, id_estado, id_usuario
      ) VALUES (
        v_item.nombre, v_id_grupo, v_item.ruta, v_item.icono, v_item.orden, v_id_estado_activo, NULL
      );
    ELSE
      UPDATE public.tb_permiso_menu
      SET nombre = v_item.nombre,
          id_padre = v_id_grupo,
          icono = v_item.icono,
          orden = v_item.orden,
          id_estado = v_id_estado_activo
      WHERE id = v_id_menu;
    END IF;
  END LOOP;

  -- Tipos de bono activos: cada pantalla tiene su permiso de ruta propio.
  FOR v_bonus IN
    SELECT
      t.codigo,
      CASE t.codigo
        WHEN 'BONO_PUNTUALIDAD' THEN 'Puntualidad'
        WHEN 'COLABORADOR_MES_ATENCIONES' THEN 'Colaborador del mes'
        WHEN 'LIDERAZGO_SUBORDINADO' THEN 'Equipo puntual'
        WHEN 'RECUPERACION_CLIENTE' THEN 'Clientes recuperados'
        WHEN 'REPORTE_ABANDONO' THEN 'Abandono comercial'
        WHEN 'META_SEDE_SAFETYPAY' THEN 'Meta SafetyPay'
        WHEN 'PROPUESTA_INNOVACION' THEN 'Ideas de mejora'
        WHEN 'TIKTOK_LIVE' THEN 'TikTok Live'
        WHEN 'VIDEO_VIRAL' THEN 'Videos virales'
        WHEN 'ALERTA_TEMPRANA' THEN 'Alertas tempranas'
        ELSE t.nombre END AS nombre,
      CASE t.codigo
        WHEN 'BONO_PUNTUALIDAD' THEN 'Personal'
        WHEN 'COLABORADOR_MES_ATENCIONES' THEN 'Personal'
        WHEN 'LIDERAZGO_SUBORDINADO' THEN 'Personal'
        WHEN 'RECUPERACION_CLIENTE' THEN 'Gestión comercial'
        WHEN 'REPORTE_ABANDONO' THEN 'Gestión comercial'
        WHEN 'META_SEDE_SAFETYPAY' THEN 'Gestión comercial'
        WHEN 'PROPUESTA_INNOVACION' THEN 'Innovación y redes'
        WHEN 'TIKTOK_LIVE' THEN 'Innovación y redes'
        WHEN 'VIDEO_VIRAL' THEN 'Innovación y redes'
        WHEN 'ALERTA_TEMPRANA' THEN 'Control'
        ELSE 'Otras actividades'
      END AS grupo,
      '/compensaciones/otros-bonos/' || LOWER(t.codigo) AS ruta,
      CASE t.codigo
        WHEN 'BONO_PUNTUALIDAD' THEN 40 WHEN 'COLABORADOR_MES_ATENCIONES' THEN 50 WHEN 'LIDERAZGO_SUBORDINADO' THEN 60
        WHEN 'RECUPERACION_CLIENTE' THEN 40 WHEN 'REPORTE_ABANDONO' THEN 50 WHEN 'META_SEDE_SAFETYPAY' THEN 60
        WHEN 'PROPUESTA_INNOVACION' THEN 10 WHEN 'TIKTOK_LIVE' THEN 20 WHEN 'VIDEO_VIRAL' THEN 30
        WHEN 'ALERTA_TEMPRANA' THEN 20 ELSE 100 END AS orden
    FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id = t.id_estado
    WHERE t.categoria = 'OTRO'
      AND t.codigo <> 'META_AREA'
      AND UPPER(TRIM(e.nombre)) = 'ACTIVO'
    ORDER BY t.nombre, t.codigo
  LOOP
    IF v_bonus.codigo !~ '^[A-Za-z0-9_-]+$' THEN
      RAISE EXCEPTION 'El codigo de bono "%" no puede convertirse de forma segura en ruta de menu', v_bonus.codigo;
    END IF;

    SELECT pm.id INTO v_id_grupo
    FROM public.tb_permiso_menu pm
    WHERE pm.id_padre IS NULL
      AND pm.ruta IS NULL
      AND UPPER(TRIM(pm.nombre)) = UPPER(TRIM(v_bonus.grupo))
    ORDER BY pm.id
    LIMIT 1;

    IF v_id_grupo IS NULL AND v_bonus.grupo = 'Otras actividades' THEN
      INSERT INTO public.tb_permiso_menu (
        nombre, id_padre, ruta, icono, orden, id_estado, id_usuario
      ) VALUES (
        'Otras actividades', NULL, NULL, 'activity', 67, v_id_estado_activo, NULL
      ) RETURNING id INTO v_id_grupo;
      v_id_otros_actividades := v_id_grupo;
    END IF;
    IF v_id_grupo IS NULL THEN
      RAISE EXCEPTION 'No se encontro el grupo de menu "%" para el bono "%"', v_bonus.grupo, v_bonus.codigo;
    END IF;

    SELECT COUNT(*)::integer, MIN(pm.id)
    INTO v_count, v_id_menu
    FROM public.tb_permiso_menu pm
    WHERE pm.ruta = v_bonus.ruta;

    IF v_count > 1 THEN
      RAISE EXCEPTION 'La ruta dinamica "%" esta duplicada en tb_permiso_menu', v_bonus.ruta;
    END IF;

    IF v_id_menu IS NULL THEN
      INSERT INTO public.tb_permiso_menu (
        nombre, id_padre, ruta, icono, orden, id_estado, id_usuario
      ) VALUES (
        v_bonus.nombre, v_id_grupo, v_bonus.ruta, 'coins-stacked', v_bonus.orden, v_id_estado_activo, NULL
      );
    ELSE
      UPDATE public.tb_permiso_menu
      SET nombre = v_bonus.nombre,
          id_padre = v_id_grupo,
          icono = 'coins-stacked',
          orden = v_bonus.orden,
          id_estado = v_id_estado_activo
      WHERE id = v_id_menu;
    END IF;
  END LOOP;

  -- Retira del acceso activo tipos que ya no están publicados como OTRO activo.
  UPDATE public.tb_permiso_menu pm
  SET id_estado = v_id_estado_inactivo
  WHERE pm.ruta LIKE '/compensaciones/otros-bonos/%'
    AND pm.id_estado = v_id_estado_activo
    AND NOT EXISTS (
      SELECT 1
      FROM public.tb_compensacion_evento_tipo t
      JOIN public.tb_estado e ON e.id = t.id_estado
      WHERE '/compensaciones/otros-bonos/' || LOWER(t.codigo) = pm.ruta
        AND t.categoria = 'OTRO'
        AND t.codigo <> 'META_AREA'
        AND UPPER(TRIM(e.nombre)) = 'ACTIVO'
    );

  -- Conserva opciones antiguas no clasificadas, sin borrarlas ni dejarlas aisladas.
  IF v_id_grupo_compensaciones IS NOT NULL THEN
    IF EXISTS (
      SELECT 1 FROM public.tb_permiso_menu child
      WHERE child.id_padre = v_id_grupo_compensaciones
        AND child.ruta IS NULL
        AND child.id_estado = v_id_estado_activo
    ) THEN
      RAISE EXCEPTION 'Compensaciones contiene subgrupos activos; revisar antes de migrar a un arbol de dos niveles';
    END IF;

    IF EXISTS (
      SELECT 1 FROM public.tb_permiso_menu child
      WHERE child.id_padre = v_id_grupo_compensaciones
        AND child.ruta IS NOT NULL
        AND child.ruta <> '/compensaciones/otros-bonos'
        AND child.id_estado = v_id_estado_activo
    ) THEN
      SELECT COUNT(*)::integer, MIN(pm.id)
      INTO v_count, v_id_otros_actividades
      FROM public.tb_permiso_menu pm
      WHERE pm.id_padre IS NULL
        AND pm.ruta IS NULL
        AND UPPER(TRIM(pm.nombre)) = 'OTRAS ACTIVIDADES';

      IF v_count > 1 THEN
        RAISE EXCEPTION 'Hay mas de un menu principal llamado "Otras actividades"';
      END IF;
      IF v_id_otros_actividades IS NOT NULL AND EXISTS (
        SELECT 1 FROM public.tb_permiso_menu child
        WHERE child.id_padre = v_id_otros_actividades
          AND (child.ruta IS NULL OR child.ruta NOT LIKE '/compensaciones/%')
      ) THEN
        RAISE EXCEPTION 'El menu "Otras actividades" ya contiene opciones de otro modulo';
      END IF;
      IF v_id_otros_actividades IS NULL THEN
        INSERT INTO public.tb_permiso_menu (
          nombre, id_padre, ruta, icono, orden, id_estado, id_usuario
        ) VALUES (
          'Otras actividades', NULL, NULL, 'activity', 67, v_id_estado_activo, NULL
        ) RETURNING id INTO v_id_otros_actividades;
      END IF;

      UPDATE public.tb_permiso_menu child
      SET id_padre = v_id_otros_actividades,
          orden = 100 + child.orden
      WHERE child.id_padre = v_id_grupo_compensaciones
        AND child.ruta IS NOT NULL
        AND child.ruta <> '/compensaciones/otros-bonos'
        AND child.id_estado = v_id_estado_activo;
    END IF;
  END IF;

  -- Replica permisos generales anteriores a sus nuevas pantallas equivalentes.
  -- El contenido autorizado se mantiene igual; ahora queda explicito por opcion.
  INSERT INTO public.tb_permiso_usuario (
    id_usuario, id_permiso_menu, id_estado, id_usuario_registra
  )
  SELECT DISTINCT
    source_permission.id_usuario,
    target_menu.id,
    source_permission.id_estado,
    source_permission.id_usuario_registra
  FROM public.tb_permiso_usuario source_permission
  JOIN public.tb_permiso_menu source_menu
    ON source_menu.id = source_permission.id_permiso_menu
  JOIN public.tb_permiso_menu target_menu
    ON target_menu.id_estado = v_id_estado_activo
   AND (
     (
       source_menu.ruta = '/compensaciones/evidencias'
       AND v_migrar_evidencias
       AND (
         target_menu.ruta IN (
           '/compensaciones/calificaciones',
           '/compensaciones/llamadas',
           '/compensaciones/tarjetas-erroneas',
           '/compensaciones/referidos'
         )
         OR target_menu.ruta LIKE '/compensaciones/otros-bonos/%'
       )
     )
     OR (
       source_menu.ruta = '/compensaciones/otros-bonos'
       AND source_menu.id_estado = v_id_estado_activo
       AND target_menu.ruta LIKE '/compensaciones/otros-bonos/%'
     )
   )
  WHERE source_permission.id_estado = v_id_estado_activo
    AND source_menu.ruta IN ('/compensaciones/evidencias', '/compensaciones/otros-bonos')
  ON CONFLICT (id_usuario, id_permiso_menu) DO NOTHING;
  GET DIAGNOSTICS v_permisos_copiados = ROW_COUNT;

  -- El permiso generico deja de ser una opcion visible; sus asignaciones quedan
  -- preservadas en las rutas dinamicas creadas arriba.
  SELECT COUNT(*)::integer INTO v_count
  FROM public.tb_permiso_menu pm
  WHERE pm.ruta = '/compensaciones/otros-bonos';
  IF v_count > 1 THEN
    RAISE EXCEPTION 'La ruta generica /compensaciones/otros-bonos esta duplicada';
  END IF;
  UPDATE public.tb_permiso_menu
  SET id_estado = v_id_estado_inactivo
  WHERE ruta = '/compensaciones/otros-bonos';

  IF v_id_grupo_compensaciones IS NOT NULL THEN
    UPDATE public.tb_permiso_menu
    SET id_estado = v_id_estado_inactivo
    WHERE id = v_id_grupo_compensaciones;
  END IF;

  UPDATE public.tb_permiso_menu group_menu
  SET id_estado = v_id_estado_inactivo
  WHERE group_menu.id_padre IS NULL
    AND group_menu.ruta IS NULL
    AND UPPER(TRIM(group_menu.nombre)) = 'OTRAS ACTIVIDADES'
    AND group_menu.id_estado = v_id_estado_activo
    AND NOT EXISTS (
      SELECT 1 FROM public.tb_permiso_menu child
      WHERE child.id_padre = group_menu.id
        AND child.id_estado = v_id_estado_activo
    );

  UPDATE public.tb_permiso_menu group_menu
  SET id_estado = v_id_estado_inactivo
  WHERE group_menu.id_padre IS NULL
    AND group_menu.ruta IS NULL
    AND UPPER(TRIM(group_menu.nombre)) = 'INNOVACIÓN Y REDES'
    AND group_menu.id_estado = v_id_estado_activo
    AND NOT EXISTS (
      SELECT 1 FROM public.tb_permiso_menu child
      WHERE child.id_padre = group_menu.id
        AND child.id_estado = v_id_estado_activo
    );

  RAISE NOTICE 'Catalogo de Compensaciones alineado. Permisos generales migrados a opciones explicitas: %', v_permisos_copiados;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_navegacion_x_usuario(
  p_id_usuario bigint
)
RETURNS jsonb
LANGUAGE plpgsql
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
  v_id_estado_activo bigint;
BEGIN
  SELECT e.id INTO v_id_estado_activo
  FROM public.tb_estado e
  WHERE UPPER(e.nombre) = 'ACTIVO'
  ORDER BY e.id
  LIMIT 1;

  SELECT jsonb_build_object(
           'id', u.id,
           'nombre', u.nombre,
           'email', u.email,
           'flag_super_admin', u.flag_super_admin
         ),
         COALESCE(u.flag_super_admin, false),
         (u.id_rol = 3 AND NOT COALESCE(u.flag_super_admin, false))
  INTO v_usuario, v_es_super_admin, v_es_jefe_tienda
  FROM public.tb_usuario u
  WHERE u.id = p_id_usuario;

  IF v_usuario IS NULL OR v_usuario = '{}'::jsonb THEN
    RETURN jsonb_build_object(
      'usuario', NULL,
      'menus', '[]'::jsonb,
      'rutas_permitidas', '[]'::jsonb,
      'nombres_permitidos', '[]'::jsonb
    );
  END IF;

  IF v_es_super_admin THEN
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden, pm.id), NULL),
           array_remove(array_agg(pm.ruta ORDER BY pm.orden, pm.id), NULL)
    INTO v_nombres, v_rutas
    FROM public.tb_permiso_menu pm
    WHERE pm.id_estado = v_id_estado_activo;
  ELSE
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden, pm.id), NULL),
           array_remove(array_agg(pm.ruta ORDER BY pm.orden, pm.id), NULL)
    INTO v_nombres, v_rutas
    FROM public.tb_permiso_menu pm
    LEFT JOIN public.tb_permiso_usuario pu
      ON pu.id_permiso_menu = pm.id
     AND pu.id_usuario = p_id_usuario
     AND pu.id_estado = v_id_estado_activo
    WHERE pm.id_estado = v_id_estado_activo
      AND (
        pu.id IS NOT NULL
        OR (v_es_jefe_tienda AND pm.ruta = '/sistema/permiso-usuario')
      );
  END IF;

  WITH permitted AS (
    SELECT DISTINCT pm.*
    FROM public.tb_permiso_menu pm
    WHERE pm.id_estado = v_id_estado_activo
      AND (
        v_es_super_admin
        OR EXISTS (
          SELECT 1
          FROM public.tb_permiso_usuario pu
          WHERE pu.id_usuario = p_id_usuario
            AND pu.id_permiso_menu = pm.id
            AND pu.id_estado = v_id_estado_activo
        )
        OR (v_es_jefe_tienda AND pm.ruta = '/sistema/permiso-usuario')
        OR EXISTS (
          SELECT 1
          FROM public.tb_permiso_menu child
          WHERE child.id_padre = pm.id
            AND child.id_estado = v_id_estado_activo
            AND (
              EXISTS (
                SELECT 1
                FROM public.tb_permiso_usuario pu
                WHERE pu.id_usuario = p_id_usuario
                  AND pu.id_permiso_menu = child.id
                  AND pu.id_estado = v_id_estado_activo
              )
              OR (v_es_jefe_tienda AND child.ruta = '/sistema/permiso-usuario')
            )
        )
      )
  ),
  roots AS (
    SELECT p.*
    FROM permitted p
    WHERE p.id_padre IS NULL
    ORDER BY p.orden, p.id
  )
  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'id', r.id,
        'nombre', r.nombre,
        'ruta', r.ruta,
        'icono', r.icono,
        'orden', r.orden,
        'children', COALESCE((
          SELECT jsonb_agg(
            jsonb_build_object(
              'id', c.id,
              'nombre', c.nombre,
              'ruta', c.ruta,
              'icono', c.icono,
              'orden', c.orden
            )
            ORDER BY c.orden, c.id
          )
          FROM permitted c
          WHERE c.id_padre = r.id
        ), '[]'::jsonb)
      )
      ORDER BY r.orden, r.id
    ),
    '[]'::jsonb
  )
  INTO v_menus
  FROM roots r;

  RETURN jsonb_build_object(
    'usuario', v_usuario,
    'menus', COALESCE(v_menus, '[]'::jsonb),
    'rutas_permitidas', to_jsonb(COALESCE(v_rutas, ARRAY[]::text[])),
    'nombres_permitidos', to_jsonb(COALESCE(v_nombres, ARRAY[]::text[]))
  );
END;
$$;


SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_get_tb_navegacion_x_usuario')
ORDER BY n.nspname, p.proname;


-- Validacion posterior a 41.compensaciones_menu_permisos_alineacion.sql.
-- Solo lee; interrumpe con excepcion si la navegacion o sus permisos no coinciden.

DO $$
DECLARE
  v_id_estado_activo bigint;
  v_id_estado_inactivo bigint;
  v_item record;
BEGIN
  SELECT id INTO v_id_estado_activo
  FROM public.tb_estado
  WHERE UPPER(TRIM(nombre)) = 'ACTIVO'
  ORDER BY id
  LIMIT 1;
  SELECT id INTO v_id_estado_inactivo
  FROM public.tb_estado
  WHERE UPPER(TRIM(nombre)) IN ('INACTIVO', 'INACTIVA')
  ORDER BY id
  LIMIT 1;

  IF v_id_estado_activo IS NULL OR v_id_estado_inactivo IS NULL THEN
    RAISE EXCEPTION 'Faltan estados requeridos para validar el menu';
  END IF;

  FOR v_item IN
    SELECT * FROM (VALUES
      ('Vista general', '/compensaciones/resumen'),
      ('Personal', '/compensaciones/colaboradores'),
      ('Personal', '/compensaciones/asistencia'),
      ('Personal', '/compensaciones/calificaciones'),
      ('Gestión comercial', '/compensaciones/llamadas'),
      ('Gestión comercial', '/compensaciones/referidos'),
      ('Gestión comercial', '/compensaciones/tarjetas-erroneas'),
      ('Control', '/compensaciones/incidencias'),
      ('Control', '/compensaciones/evidencias'),
      ('Liquidaciones', '/compensaciones/liquidaciones'),
      ('Liquidaciones', '/compensaciones/cierres'),
      ('Gestión de bonos', '/compensaciones/configuracion'),
      ('Gestión de bonos', '/compensaciones/reportes')
    ) AS expected(group_name, route)
  LOOP
    IF NOT EXISTS (
      SELECT 1
      FROM public.tb_permiso_menu child
      JOIN public.tb_permiso_menu parent ON parent.id = child.id_padre
      WHERE child.ruta = v_item.route
        AND child.id_estado = v_id_estado_activo
        AND parent.id_padre IS NULL
        AND parent.ruta IS NULL
        AND parent.id_estado = v_id_estado_activo
        AND parent.nombre = v_item.group_name
    ) THEN
      RAISE EXCEPTION 'Falta la ruta activa % debajo del menu %', v_item.route, v_item.group_name;
    END IF;
  END LOOP;

  IF EXISTS (
    SELECT 1
    FROM public.tb_permiso_menu
    WHERE id_estado = v_id_estado_activo
      AND ruta LIKE '/compensaciones/%'
    GROUP BY ruta
    HAVING COUNT(*) > 1
  ) THEN
    RAISE EXCEPTION 'Hay rutas de Compensaciones duplicadas y activas';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_permiso_menu
    WHERE id_padre IS NULL
      AND ruta IS NULL
      AND UPPER(TRIM(nombre)) = 'COMPENSACIONES'
      AND id_estado = v_id_estado_activo
  ) THEN
    RAISE EXCEPTION 'El contenedor antiguo Compensaciones sigue activo';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_permiso_menu
    WHERE ruta = '/compensaciones/otros-bonos'
      AND id_estado = v_id_estado_activo
  ) THEN
    RAISE EXCEPTION 'La ruta generica Otros bonos sigue activa junto con las opciones explicitas';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id = t.id_estado
    WHERE t.categoria = 'OTRO'
      AND t.codigo <> 'META_AREA'
      AND UPPER(TRIM(e.nombre)) = 'ACTIVO'
      AND NOT EXISTS (
        SELECT 1 FROM public.tb_permiso_menu pm
        WHERE pm.ruta = '/compensaciones/otros-bonos/' || LOWER(t.codigo)
          AND pm.id_estado = v_id_estado_activo
      )
  ) THEN
    RAISE EXCEPTION 'Falta una opcion activa de Otros bonos en el catalogo de permisos';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id = t.id_estado
    LEFT JOIN public.tb_permiso_menu pm
      ON pm.ruta = '/compensaciones/otros-bonos/' || LOWER(t.codigo)
     AND pm.id_estado = v_id_estado_activo
    LEFT JOIN public.tb_permiso_menu parent ON parent.id = pm.id_padre
    WHERE t.categoria = 'OTRO'
      AND t.codigo <> 'META_AREA'
      AND UPPER(TRIM(e.nombre)) = 'ACTIVO'
      AND (
        pm.id IS NULL
        OR parent.nombre <> CASE t.codigo
          WHEN 'BONO_PUNTUALIDAD' THEN 'Personal'
          WHEN 'COLABORADOR_MES_ATENCIONES' THEN 'Personal'
          WHEN 'LIDERAZGO_SUBORDINADO' THEN 'Personal'
          WHEN 'RECUPERACION_CLIENTE' THEN 'Gestión comercial'
          WHEN 'REPORTE_ABANDONO' THEN 'Gestión comercial'
          WHEN 'META_SEDE_SAFETYPAY' THEN 'Gestión comercial'
          WHEN 'PROPUESTA_INNOVACION' THEN 'Innovación y redes'
          WHEN 'TIKTOK_LIVE' THEN 'Innovación y redes'
          WHEN 'VIDEO_VIRAL' THEN 'Innovación y redes'
          WHEN 'ALERTA_TEMPRANA' THEN 'Control'
          ELSE 'Otras actividades'
        END
      )
  ) THEN
    RAISE EXCEPTION 'Una opcion de bono esta asignada a un menu principal incorrecto';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_permiso_menu pm
    WHERE pm.ruta LIKE '/compensaciones/otros-bonos/%'
      AND pm.id_estado = v_id_estado_activo
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_compensacion_evento_tipo t
        JOIN public.tb_estado e ON e.id = t.id_estado
        WHERE '/compensaciones/otros-bonos/' || LOWER(t.codigo) = pm.ruta
          AND t.categoria = 'OTRO'
          AND t.codigo <> 'META_AREA'
          AND UPPER(TRIM(e.nombre)) = 'ACTIVO'
      )
  ) THEN
    RAISE EXCEPTION 'Hay una ruta de bono activa que no corresponde a un tipo publicado';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_permiso_menu parent
    JOIN public.tb_estado e ON e.id = parent.id_estado
    WHERE parent.id_padre IS NULL
      AND parent.ruta IS NULL
      AND parent.nombre IN ('Innovación y redes', 'Otras actividades')
      AND UPPER(TRIM(e.nombre)) = 'ACTIVO'
      AND NOT EXISTS (
        SELECT 1 FROM public.tb_permiso_menu child
        JOIN public.tb_estado child_state ON child_state.id = child.id_estado
        WHERE child.id_padre = parent.id
          AND UPPER(TRIM(child_state.nombre)) = 'ACTIVO'
      )
  ) THEN
    RAISE EXCEPTION 'Hay una categoria de Compensaciones vacia y activa';
  END IF;
END;
$$;

SELECT
  parent.nombre AS menu_principal,
  COUNT(child.id)::integer AS opciones,
  (COUNT(child.id) FILTER (WHERE child.ruta IS NOT NULL))::integer AS pantallas
FROM public.tb_permiso_menu parent
LEFT JOIN public.tb_permiso_menu child ON child.id_padre = parent.id
JOIN public.tb_estado estado ON estado.id = parent.id_estado
WHERE parent.id_padre IS NULL
  AND parent.ruta IS NULL
  AND UPPER(TRIM(estado.nombre)) = 'ACTIVO'
  AND parent.nombre IN (
    'Vista general', 'Personal', 'Gestión comercial', 'Innovación y redes',
    'Control', 'Liquidaciones', 'Gestión de bonos', 'Otras actividades'
  )
GROUP BY parent.id, parent.nombre, parent.orden
ORDER BY parent.orden, parent.nombre;


NOTIFY pgrst, 'reload schema';
COMMIT;
