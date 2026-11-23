CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_confirmar(p_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE e public.tb_compensacion_evento%ROWTYPE; pt public.tb_compensacion_penalidad_tipo%ROWTYPE; validacion jsonb;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
 validacion:=public.f_private_compensacion_marketing_validar(p_id);
 IF (SELECT codigo FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento)='ALERTA_TEMPRANA' THEN
  PERFORM public.f_private_compensacion_pagos_periodo_editable(e.id_colaborador_responsable,e.periodo_imputacion);
  SELECT p.* INTO STRICT pt FROM (SELECT ax.* FROM public.tb_compensacion_asignacion ax JOIN public.tb_estado es ON es.id=ax.id_estado AND upper(btrim(es.nombre))='ACTIVO'
    WHERE ax.id_colaborador=e.id_colaborador_responsable AND (e.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN ax.fecha_inicio AND coalesce(ax.fecha_fin,'infinity'::date)
    ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1) a
  CROSS JOIN LATERAL public.f_private_compensacion_penalidades_fecha(a.id_plan,(e.fecha_evento AT TIME ZONE 'America/Lima')::date) p
  JOIN public.tb_estado es ON es.id=p.id_estado AND upper(btrim(es.nombre))='ACTIVO'
  WHERE p.id_cargo=a.id_cargo AND p.codigo=CASE WHEN e.datos#>>'{captura,motivo_tipo}'='ERROR_DATOS' THEN 'ATC_ERROR_DATOS' ELSE 'ATC_ABANDONO_CHAT' END
  ORDER BY p.id DESC LIMIT 1;
  validacion:=validacion||jsonb_build_object('id_penalidad_tipo',pt.id,'id_concepto_descuento',pt.id_concepto_descuento,'importe_descuento',e.importe_aprobado,'codigo_penalidad',pt.codigo,'deduplicacion','CONVERSACION_RESPONSABLE_DIA');
 END IF;
 UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('revision_marketing',validacion||jsonb_build_object('fecha',clock_timestamp(),'id_usuario',(SELECT id FROM public.tb_usuario WHERE auth_user_id=auth.uid()))) WHERE id=e.id;
END; $function$
