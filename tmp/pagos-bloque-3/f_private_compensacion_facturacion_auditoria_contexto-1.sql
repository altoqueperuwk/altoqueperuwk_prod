CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_contexto(p_accion character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; rol bigint; asignacion bigint; admin boolean;
BEGIN
  ctx:=public.f_private_compensacion_contexto('AUDITORIA',p_accion);
  SELECT id_rol INTO rol FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint;
  admin:=rol=1 OR coalesce((ctx->>'es_super_admin')::boolean,false);
  IF admin THEN
    IF ctx->>'alcance'<>'GLOBAL' THEN RAISE EXCEPTION 'Administracion requiere alcance global'; END IF;
  ELSE
    IF rol IS DISTINCT FROM 5 OR ctx->>'alcance' IS DISTINCT FROM 'PROPIO'
      OR p_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR') THEN
      RAISE EXCEPTION 'Solo Facturacion registra sus reportes; solo administracion los revisa';
    END IF;
    SELECT a.id INTO asignacion FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='FACTURACION'
    JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
    JOIN public.tb_estado ec ON ec.id=ca.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
    WHERE a.id_colaborador=(ctx->>'id_colaborador')::bigint
      AND a.fecha_inicio<=(statement_timestamp() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(statement_timestamp() AT TIME ZONE 'America/Lima')::date)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
    IF asignacion IS NULL THEN RAISE EXCEPTION 'Facturacion requiere una asignacion vigente y activa'; END IF;
  END IF;
  RETURN ctx||jsonb_build_object('es_admin',admin,'puede_registrar',rol=5 AND NOT admin,'id_asignacion',asignacion);
END;
$function$
