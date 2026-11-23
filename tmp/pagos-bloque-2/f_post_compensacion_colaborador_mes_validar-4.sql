CREATE OR REPLACE FUNCTION public.f_post_compensacion_colaborador_mes_validar(p_mes date, p_codigo text, p_id_colaborador bigint, p_justificacion text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  ctx jsonb; evaluacion jsonb; candidato jsonb; mes date; fin date; v_codigo text:=upper(btrim(p_codigo));
  asignacion public.tb_compensacion_asignacion%ROWTYPE; regla public.tb_compensacion_regla%ROWTYPE;
  concepto bigint; tipo bigint; actor bigint; clave text; existente public.tb_compensacion_evento%ROWTYPE;
  nuevo public.tb_compensacion_evento%ROWTYPE; razon text:=nullif(btrim(p_justificacion),'');
BEGIN
  IF p_mes IS NULL OR p_id_colaborador IS NULL THEN RAISE EXCEPTION 'Mes y colaborador obligatorios'; END IF;
  IF v_codigo NOT IN ('COLABORADOR_MES_ATENCIONES','COLABORADOR_MES_CALIFICACIONES') THEN RAISE EXCEPTION 'Reconocimiento no permitido'; END IF;
  ctx:=public.f_private_compensacion_contexto('EVIDENCIAS','CONSULTAR');
  actor:=(ctx->>'id_usuario')::bigint;
  IF NOT coalesce((ctx->>'es_super_admin')::boolean,false)
     AND NOT EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.id=actor AND u.id_rol=1) THEN
    RAISE EXCEPTION 'Solo administración puede validar la selección mensual';
  END IF;
  mes:=date_trunc('month',p_mes)::date; fin:=(mes+interval '1 month - 1 day')::date;
  clave:='COLABORADOR_MES:'||v_codigo||':'||mes::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
  SELECT * INTO existente FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=clave FOR UPDATE;
  IF existente.id IS NOT NULL THEN
    IF existente.id_colaborador_beneficiario=p_id_colaborador AND existente.estado_evento IN('APROBADO','LIQUIDADO') THEN
      RETURN jsonb_build_object('id_evento',existente.id,'estado',existente.estado_evento,
        'importe',existente.importe_aprobado,'idempotente',true);
    END IF;
    RAISE EXCEPTION 'Ya existe una decisión para este reconocimiento y mes; solicita una corrección auditada';
  END IF;

  evaluacion:=public.f_get_compensacion_colaborador_mes_admin(mes,v_codigo);
  IF evaluacion->>'estado' NOT IN ('PRESELECCION_VALIDABLE','DESEMPATE_ADMINISTRATIVO') THEN
    RAISE EXCEPTION 'No se valida el reconocimiento: completa la asistencia y revisa los datos del mes';
  END IF;
  SELECT value INTO candidato FROM jsonb_array_elements(evaluacion->'candidatos')
    WHERE (value->>'id_colaborador')::bigint=p_id_colaborador;
  IF candidato IS NULL OR coalesce((candidato->>'elegible')::boolean,false) IS NOT TRUE THEN
    RAISE EXCEPTION 'El colaborador no cumple la elegibilidad por puntualidad y disciplina';
  END IF;
  IF coalesce((candidato->>'es_preseleccionado')::boolean,false) IS NOT TRUE
     AND coalesce((candidato->>'requiere_desempate')::boolean,false) IS NOT TRUE THEN
    RAISE EXCEPTION 'Solo se puede validar la preselección o resolver un empate del primer puesto';
  END IF;
  IF coalesce((candidato->>'requiere_desempate')::boolean,false) AND length(coalesce(razon,''))<10 THEN
    RAISE EXCEPTION 'Justifica la resolución del empate (mínimo 10 caracteres)';
  END IF;
  SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE a.id_colaborador=p_id_colaborador AND a.fecha_inicio<=fin AND (a.fecha_fin IS NULL OR a.fecha_fin>=mes)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  SELECT c.id INTO concepto FROM public.tb_compensacion_concepto c WHERE c.codigo=
    CASE WHEN v_codigo='COLABORADOR_MES_ATENCIONES' THEN 'BONO_COLABORADOR_ATENCIONES' ELSE 'BONO_COLABORADOR_CALIFICACIONES' END;
  SELECT rx.* INTO regla FROM public.f_private_compensacion_reglas_colaborador_fecha(asignacion.id_plan,fin,p_id_colaborador) rx
    JOIN public.tb_estado e ON e.id=rx.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE rx.id_concepto=concepto AND rx.tipo_calculo='FIJO' AND rx.monto>0
      AND (rx.id_cargo IS NULL OR rx.id_cargo=asignacion.id_cargo)
      AND (rx.id_sucursal IS NULL OR rx.id_sucursal=asignacion.id_sucursal)
    ORDER BY ((rx.id_cargo IS NOT NULL)::int+(rx.id_sucursal IS NOT NULL)::int) DESC,rx.prioridad DESC,rx.id DESC LIMIT 1;
  IF regla.id IS NULL OR concepto IS NULL THEN RAISE EXCEPTION 'No hay tarifa fija vigente para este reconocimiento'; END IF;
  SELECT t.id INTO tipo FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE t.codigo=v_codigo AND t.id_concepto=concepto;
  IF tipo IS NULL THEN RAISE EXCEPTION 'No está habilitado el tipo de reconocimiento mensual'; END IF;
  INSERT INTO public.tb_compensacion_evento(
    id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,
    fuente,clave_origen,titulo,descripcion,datos,evidencia,criterios_validacion_snapshot,
    estado_evento,id_regla_aplicada,base_calculo,cantidad,tarifa_aplicada,importe_aprobado,id_usuario_registra
  ) VALUES(
    tipo,p_id_colaborador,asignacion.id_sucursal,(fin::timestamp+interval '12 hours') AT TIME ZONE 'America/Lima',mes,
    'MANUAL',clave,'Colaborador del mes',razon,
    jsonb_build_object('codigo',v_codigo,'mes',mes,'candidato',candidato,'criterio',evaluacion->>'criterio_principal',
      'desempate',evaluacion->>'desempate','puntualidad',candidato->>'estado_puntualidad'),
    jsonb_build_array(jsonb_build_object('tipo','CALCULO_MENSUAL','fuente',
      CASE WHEN v_codigo='COLABORADOR_MES_ATENCIONES' THEN 'ATENCIONES_WEB_Y_ASISTENCIA' ELSE 'CALIFICACIONES_PRESENCIALES_Y_ASISTENCIA' END)),
    to_jsonb(regla)||jsonb_build_object('seleccion_snapshot',evaluacion,'justificacion_desempate',razon),
    'APROBADO',regla.id,1,1,regla.monto,regla.monto,actor
  ) RETURNING * INTO nuevo;
  INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
    VALUES(nuevo.id,1,'VALIDACION_COLABORADOR_MES','APROBADO',razon,actor,
      jsonb_build_object('candidato',candidato,'criterios',evaluacion,'regla',to_jsonb(regla)));
  RETURN jsonb_build_object('id_evento',nuevo.id,'estado',nuevo.estado_evento,'importe',nuevo.importe_aprobado,'idempotente',false);
END;
$function$
