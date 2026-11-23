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

BEGIN;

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

COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_get_tb_navegacion_x_usuario')
ORDER BY n.nspname, p.proname;
