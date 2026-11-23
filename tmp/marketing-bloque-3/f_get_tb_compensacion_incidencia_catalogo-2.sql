CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_incidencia_catalogo(p_id_colaborador_responsable bigint DEFAULT NULL::bigint, p_fecha_evento date DEFAULT CURRENT_DATE)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_fecha date := COALESCE(p_fecha_evento, CURRENT_DATE);
  v_tipos jsonb;
  v_reportantes jsonb;
  v_responsables jsonb;
  v_penalidades jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('INCIDENCIAS', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', t.id,
    'codigo', t.codigo,
    'nombre', t.nombre,
    'categoria', t.categoria,
    'requiere_cliente', t.requiere_cliente,
    'requiere_operacion', t.requiere_operacion
  ) ORDER BY t.categoria, t.nombre), '[]'::jsonb)
  INTO v_tipos
  FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado et ON et.id = t.id_estado
  WHERE t.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND (v_alcance<>'SEDE' OR t.codigo IN('REPORTE_PENALIDAD','AUDITORIA_ACTIVA'))
    AND (NOT EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=5 AND NOT coalesce(u.flag_super_admin,false)) OR t.codigo='REPORTE_PENALIDAD')
    AND UPPER(et.nombre) = 'ACTIVO';

  WITH vigentes AS (
    SELECT DISTINCT ON (a.id_colaborador)
      a.id_colaborador, a.id_sucursal, a.id_cargo
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ea ON ea.id = a.id_estado
    WHERE a.fecha_inicio <= v_fecha
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
      AND UPPER(ea.nombre) = 'ACTIVO'
    ORDER BY a.id_colaborador, a.fecha_inicio DESC, a.id DESC
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', c.id,
    'nombre', c.nombre_completo,
    'documento', c.numero_documento,
    'id_sucursal', v.id_sucursal,
    'sucursal', s.nombre
  ) ORDER BY c.nombre_completo), '[]'::jsonb)
  INTO v_reportantes
  FROM vigentes v
  JOIN public.tb_compensacion_colaborador c ON c.id = v.id_colaborador
  JOIN public.tb_estado ec ON ec.id = c.id_estado
  JOIN public.tb_sucursal s ON s.id = v.id_sucursal
  WHERE UPPER(ec.nombre) = 'ACTIVO'
    AND (v_alcance<>'SEDE' OR c.id=v_id_colaborador_actor)
    AND (
      v_alcance = 'GLOBAL'
      OR (v_alcance = 'SEDE' AND v.id_sucursal = v_id_sucursal_alcance)
      OR (v_alcance = 'PROPIO' AND c.id = v_id_colaborador_actor)
    );

  WITH vigentes AS (
    SELECT DISTINCT ON (a.id_colaborador)
      a.id_colaborador, a.id_sucursal, a.id_cargo
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ea ON ea.id = a.id_estado
    WHERE a.fecha_inicio <= v_fecha
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
      AND UPPER(ea.nombre) = 'ACTIVO'
    ORDER BY a.id_colaborador, a.fecha_inicio DESC, a.id DESC
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', c.id,
    'nombre', c.nombre_completo,
    'documento', c.numero_documento,
    'id_sucursal', v.id_sucursal,
    'sucursal', s.nombre
  ) ORDER BY c.nombre_completo), '[]'::jsonb)
  INTO v_responsables
  FROM vigentes v
  JOIN public.tb_compensacion_colaborador c ON c.id = v.id_colaborador
  JOIN public.tb_estado ec ON ec.id = c.id_estado
  JOIN public.tb_sucursal s ON s.id = v.id_sucursal
  WHERE UPPER(ec.nombre) = 'ACTIVO'
    AND public.f_private_compensacion_equipo_visible(v_contexto,c.id,v_fecha,false)
    AND (v_alcance<>'SEDE' OR (v.id_sucursal=v_id_sucursal_alcance AND (c.id=v_id_colaborador_actor
      OR EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.id=c.id_usuario AND u.id_rol NOT IN (1,3)))));

  IF p_id_colaborador_responsable IS NOT NULL AND NOT public.f_private_compensacion_equipo_visible(v_contexto,p_id_colaborador_responsable,v_fecha,false) THEN
    RAISE EXCEPTION 'El responsable no pertenece a su equipo vigente';
  END IF;
  WITH asignacion_responsable AS (
    SELECT a.id_cargo, a.id_plan
    FROM public.tb_compensacion_asignacion a
    WHERE a.id_colaborador = p_id_colaborador_responsable
      AND a.fecha_inicio <= v_fecha
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
    ORDER BY a.fecha_inicio DESC, a.id DESC
    LIMIT 1
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', pt.id,
    'codigo', pt.codigo,
    'nombre', pt.nombre,
    'descripcion', pt.descripcion,
    'monto_referencia', pt.monto_referencia,
    'monto_bono_reportante', pt.monto_bono_reportante,
    'requiere_respuesta', pt.requiere_respuesta
  ) ORDER BY pt.nombre), '[]'::jsonb)
  INTO v_penalidades
  FROM asignacion_responsable ar
  JOIN LATERAL public.f_private_compensacion_penalidades_fecha(ar.id_plan, v_fecha) pt
    ON (pt.id_cargo IS NULL OR pt.id_cargo = ar.id_cargo)
  JOIN public.tb_estado ep ON ep.id = pt.id_estado
  WHERE UPPER(ep.nombre) = 'ACTIVO'
    AND (NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=5 AND NOT coalesce(flag_super_admin,false))
      OR public.f_private_compensacion_facturacion_concepto_operativo(pt.codigo));

  RETURN jsonb_build_object(
    'tipos', v_tipos,
    'reportantes', v_reportantes,
    'responsables', v_responsables,
    'penalidades', v_penalidades
  );
END;
$function$
