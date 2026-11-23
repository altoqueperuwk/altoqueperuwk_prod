CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_evento_vigente(p_id bigint)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE e public.tb_compensacion_evento%ROWTYPE; t public.tb_compensacion_evento_tipo%ROWTYPE; fuente jsonb;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 SELECT * INTO t FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento;
 IF e.id IS NULL OR e.estado_evento<>'APROBADO' THEN RETURN false; END IF;
 IF t.codigo='PROPUESTA_INNOVACION' THEN RETURN public.f_private_compensacion_innovacion_comprobada(e.id); END IF;
 IF t.codigo='CUADRE_PERFECTO' THEN
  fuente:=public.f_private_compensacion_pagos_cuadre_fuente(e.id_colaborador_beneficiario,e.periodo_imputacion);
  RETURN e.datos->>'flujo'='PAGOS_CUADRE_V1' AND e.datos#>>'{revision_bancaria,huella}'=fuente->>'huella'
   AND fuente->>'mes_cerrado'='true' AND fuente->>'sin_descuadre'='true' AND (fuente->>'operaciones')::bigint>0
   AND fuente->>'operaciones'=fuente->>'pagadas' AND fuente->>'operaciones'=fuente->>'cerradas' AND fuente->>'operaciones'=fuente->>'vouchers_validados'
   AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento_revision r JOIN public.tb_usuario u ON u.id=r.id_usuario_revisor AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))
    WHERE r.id_evento=e.id AND r.decision='APROBADO' AND r.id_usuario_revisor<>e.id_usuario_registra);
 END IF;
 IF e.datos->>'flujo'='PAGOS_DETECCION_V1' THEN
  RETURN EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
   WHERE r.id_evento=e.id AND r.tipo_referencia='OPERACION' AND o.id=(e.datos->>'id_operacion')::bigint
    AND btrim(o.dni_cliente)=e.datos#>>'{operacion,dni}' AND o.monto_deposito_cliente=(e.datos#>>'{operacion,monto}')::numeric
    AND upper(btrim(o.nombre_estado)) IN('PENDIENTE','PAGADO')
    AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso IN(o.id,coalesce(o.id_operacion_padre,o.id))))
   AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento_revision r JOIN public.tb_usuario u ON u.id=r.id_usuario_revisor AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))
     WHERE r.id_evento=e.id AND r.decision='APROBADO' AND r.id_usuario_revisor<>e.id_usuario_registra)
   AND e.cantidad=1 AND e.importe_aprobado=least((e.criterios_validacion_snapshot#>>'{regla_registro,monto}')::numeric,
     coalesce((e.criterios_validacion_snapshot#>>'{regla_registro,tope_importe}')::numeric,(e.criterios_validacion_snapshot#>>'{regla_registro,monto}')::numeric));
 END IF;
 IF t.codigo IN('REGISTRO_PRESENCIAL','CALIFICACION_PRESENCIAL') THEN
  RETURN public.f_private_compensacion_calificacion_valida(e.datos,e.descripcion,e.id_colaborador_beneficiario,e.criterios_validacion_snapshot->'validez_calificacion')
   AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(r.id_operacion) op
    WHERE r.id_evento=e.id AND r.tipo_referencia='OPERACION' AND op->>'dni'=e.datos->>'cliente_documento');
 END IF;
 RETURN true;
EXCEPTION WHEN invalid_text_representation OR numeric_value_out_of_range THEN RETURN false;
END; $function$
