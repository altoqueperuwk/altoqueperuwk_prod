CREATE OR REPLACE FUNCTION public.f_private_compensacion_administracion_revision(p_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE actor public.tb_usuario%ROWTYPE; e public.tb_compensacion_evento%ROWTYPE; t public.tb_compensacion_evento_tipo%ROWTYPE;
 rutas text[]; destino text; fuentes jsonb; huella text; propio boolean; protegido boolean; automatico boolean; disponible boolean; permiso boolean; fuente_valida boolean:=true; motivo text:='';
BEGIN
 SELECT u.* INTO actor FROM public.tb_usuario u JOIN public.tb_estado es ON es.id=u.id_estado AND upper(btrim(es.nombre))='ACTIVO'
 WHERE u.auth_user_id=auth.uid();
 IF actor.id IS NULL OR NOT(coalesce(actor.flag_super_admin,false) OR actor.id_rol=1) THEN RAISE EXCEPTION 'Revision exclusiva de Administracion'; END IF;
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 IF e.id IS NULL THEN RAISE EXCEPTION 'El expediente no existe'; END IF;
 SELECT * INTO t FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento;
 SELECT coalesce(array_agg(x),'{}'::text[]) INTO rutas FROM jsonb_array_elements_text(public.f_get_tb_navegacion_x_usuario(actor.id)->'rutas_permitidas') x;
 destino:=CASE WHEN e.id_penalidad_tipo IS NOT NULL THEN '/compensaciones/incidencias'
  WHEN t.codigo IN('AUDITORIA_ACTIVA','DETECCION_ERROR_PAGO','OPERACION_EXTRA','DETECCION_ERROR_MANUAL','CUADRE_PERFECTO') THEN '/compensaciones/auditoria-activa'
  WHEN t.categoria='LLAMADA' THEN '/compensaciones/llamadas' WHEN t.categoria='REFERIDO' THEN '/compensaciones/referidos'
  WHEN t.categoria='CALIFICACION' OR t.codigo='REGISTRO_PRESENCIAL' THEN '/compensaciones/calificaciones'
  WHEN t.categoria='TARJETA_TERCERO' THEN '/compensaciones/tarjetas-erroneas'
  WHEN t.codigo='RECUPERACION_CLIENTE' AND NOT '/compensaciones/otros-bonos/video_viral'=ANY(rutas) THEN '/compensaciones/otros-bonos/recuperacion_cliente'
  WHEN t.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE') THEN '/compensaciones/otros-bonos/video_viral'
  WHEN t.categoria='OTRO' THEN '/compensaciones/otros-bonos/'||lower(t.codigo) ELSE '/compensaciones/evidencias' END;
 permiso:=coalesce(actor.flag_super_admin,false) OR destino=ANY(rutas);
 IF NOT permiso AND NOT '/compensaciones/evidencias'=ANY(rutas) THEN RAISE EXCEPTION 'No tiene acceso al expediente de esta opcion'; END IF;
 propio:=e.id_usuario_registra=actor.id OR EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador WHERE id_usuario=actor.id AND id IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable));
 protegido:=e.estado_evento='LIQUIDADO' OR EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=e.periodo_imputacion AND estado_periodo IN('APROBADO','CERRADO'))
  OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion_detalle d JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion WHERE d.id_evento=p_id AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'));
 automatico:=coalesce(e.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS',false) OR t.codigo IN('BONO_PUNTUALIDAD','LIDERAZGO_SUBORDINADO','COLABORADOR_MES_ATENCIONES','COLABORADOR_MES_CALIFICACIONES')
  OR e.fuente='CLIENTE' AND t.codigo<>'TIKTOK_LIVE';
 disponible:=permiso AND NOT propio AND NOT protegido AND NOT automatico;
 IF NOT permiso THEN motivo:='La consulta conjunta no permite decidir sin el permiso de la opcion';
 ELSIF propio THEN motivo:='El expediente requiere otro revisor: eres autor, beneficiario o responsable';
 ELSIF protegido THEN motivo:='Periodo o sueldo consolidado; corresponde un ajuste auditado';
 ELSIF automatico THEN motivo:='Seguimiento automatico: se evalua desde sus fuentes, sin aprobacion manual';
 ELSIF e.estado_evento NOT IN('PENDIENTE','APROBADO') THEN motivo:='El estado actual no admite aprobacion'; END IF;
 IF disponible AND e.estado_evento='PENDIENTE' THEN
  BEGIN
   PERFORM public.f_private_compensacion_atc_trazabilidad_validar(p_id);
   IF t.categoria='CALIFICACION' AND NOT public.f_private_compensacion_calificacion_valida(e.datos,e.descripcion,e.id_colaborador_beneficiario,e.criterios_validacion_snapshot->'validez_calificacion') THEN
    RAISE EXCEPTION 'La calificacion no cumple estrellas o requisitos de validez'; END IF;
   IF t.categoria='CALIFICACION' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
    CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(r.id_operacion) d
    WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION' AND d->>'dni'=e.datos->>'cliente_documento') THEN
    RAISE EXCEPTION 'Vincula Efectivizacion pagada o Pago Deuda final con comision cobrada del mismo cliente'; END IF;
   IF e.datos->>'flujo'='MARKETING_CAPTURA_V1' THEN PERFORM public.f_private_compensacion_marketing_validar(p_id); END IF;
  EXCEPTION WHEN raise_exception THEN fuente_valida:=false;motivo:=SQLERRM;
  END;
 END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('tipo',coalesce(o.tipo_servicio,r.tipo_referencia),'codigo',coalesce(nullif(o.codigo_operacion_deposito_cliente,''),r.identificador_externo,'Sin codigo'),
  'estado',CASE WHEN o.id IS NULL THEN 'Sin operacion enlazada' ELSE coalesce(s.valor->>'estado','Pendiente') END,'monto',o.monto_deposito_cliente) ORDER BY r.id),'[]'),
  md5(coalesce(string_agg(to_jsonb(r)::text||coalesce(to_jsonb(o)::text,'')||coalesce(s.valor::text,''),'|' ORDER BY r.id),''))
 INTO fuentes,huella FROM public.tb_compensacion_evento_referencia r LEFT JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
 LEFT JOIN LATERAL(SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) valor) s ON o.id IS NOT NULL
 WHERE r.id_evento=p_id;
 RETURN jsonb_build_object('id',e.id,'version',md5(to_jsonb(e)::text||huella),'estado',e.estado_evento,'destino',destino,
  'puede_revisar',disponible AND e.estado_evento='PENDIENTE','puede_aprobar',disponible AND fuente_valida AND (e.estado_evento='PENDIENTE' OR t.codigo='PROPUESTA_INNOVACION' AND e.estado_evento='APROBADO'),
  'puede_observar',disponible AND e.estado_evento='PENDIENTE','puede_anular',permiso AND NOT propio AND NOT protegido AND NOT automatico AND t.categoria<>'LLAMADA' AND t.codigo<>'PROPUESTA_INNOVACION' AND e.estado_evento IN('BORRADOR','PENDIENTE','RECHAZADO'),
  'bloqueado',NOT permiso OR propio OR protegido OR automatico,'permiso_decision',permiso,'protegido',protegido,'propio',propio,'motivo',motivo,'automatico',automatico,
  'requiere_implementacion',t.codigo='PROPUESTA_INNOVACION' AND NOT public.f_private_compensacion_innovacion_comprobada(p_id),'fuentes',fuentes);
END; $function$
