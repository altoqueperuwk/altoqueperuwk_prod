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
