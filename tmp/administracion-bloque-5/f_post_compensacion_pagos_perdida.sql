CREATE OR REPLACE FUNCTION public.f_post_compensacion_pagos_perdida(p_values jsonb, p_enviar boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; r jsonb; previo public.tb_compensacion_evento%ROWTYPE; clave text; monto numeric; actor bigint;
BEGIN
 ctx:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR');actor:=(ctx->>'id_usuario')::bigint;
 IF NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol IN(1,5)) THEN RAISE EXCEPTION 'La perdida la reporta Facturacion o Administracion'; END IF;
 IF jsonb_typeof(p_values) IS DISTINCT FROM 'object' OR coalesce(p_values->>'monto_perdido','') !~ '^[0-9]+(\.[0-9]{1,2})?$'
  OR (p_values->>'monto_perdido')::numeric<=0 OR coalesce(p_values->>'p_clave_origen','') !~ '^[0-9a-f-]{36}$' THEN RAISE EXCEPTION 'Perdida y clave de reporte obligatorias'; END IF;
 monto:=(p_values->>'monto_perdido')::numeric;clave:='PAGOS_PERDIDA:'||actor||':'||(p_values->>'p_clave_origen');
 PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
 SELECT * INTO previo FROM public.tb_compensacion_evento WHERE clave_origen=clave FOR UPDATE;
 IF previo.id IS NOT NULL THEN
  IF previo.datos->'captura_perdida' IS DISTINCT FROM p_values THEN RAISE EXCEPTION 'La clave corresponde a otro reporte'; END IF;
  r:=jsonb_build_object('id',previo.id,'estado_evento',previo.estado_evento);
 ELSE
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_penalidad_tipo WHERE id=(p_values->>'p_id_penalidad_tipo')::bigint AND codigo ~ '^PAG_[A-Z_]+_ERROR_PAGO_CRITICO$') THEN RAISE EXCEPTION 'Concepto de perdida invalido'; END IF;
  IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(p_values->'p_referencias') ref JOIN public.tb_operacion_proceso op ON op.id=(ref->>'id_operacion')::bigint
    JOIN public.tb_compensacion_colaborador c ON c.id=(p_values->>'p_id_colaborador_responsable')::bigint
    WHERE ref->>'tipo_referencia'='OPERACION' AND coalesce(op.id_usuario_gestor,op.id_usuario)=c.id_usuario
      AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id)) THEN RAISE EXCEPTION 'Vincula la operacion real del gestor responsable'; END IF;
  r:=public.f_post_tb_compensacion_incidencia((p_values->>'p_id_tipo_evento')::bigint,(p_values->>'p_id_penalidad_tipo')::bigint,
    (p_values->>'p_id_colaborador_responsable')::bigint,(p_values->>'p_fecha_evento')::timestamptz,p_values->>'p_motivo',
    (p_values->>'p_id_colaborador_reportante')::bigint,(p_values->>'p_titulo')::varchar,p_values->'p_evidencia',p_values->'p_referencias',clave::varchar,'MANUAL');
  UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('monto_perdido',monto,'cuotas',1,'captura_perdida',p_values) WHERE id=(r->>'id')::bigint;
 END IF;
 IF p_enviar AND r->>'estado_evento'='BORRADOR' THEN r:=public.f_post_tb_compensacion_incidencia_enviar((r->>'id')::bigint,NULL); END IF;
 RETURN r;
END; $function$
