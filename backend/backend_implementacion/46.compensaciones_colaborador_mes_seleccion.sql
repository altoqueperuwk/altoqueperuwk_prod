-- Seleccion y validacion administrativa mensual de bonos.
-- Empates finales requieren decision administrativa porque el PDF no prescribe
-- un criterio ulterior. La validacion registra el premio en la preliquidacion.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_colaborador_mes_admin(
  p_mes date, p_codigo text DEFAULT 'COLABORADOR_MES_ATENCIONES'
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path=public,auth
AS $$
DECLARE
  ctx jsonb; mes date; fin date; v_codigo text:=upper(btrim(p_codigo)); resultado jsonb;
BEGIN
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  IF v_codigo NOT IN ('COLABORADOR_MES_ATENCIONES','COLABORADOR_MES_CALIFICACIONES') THEN
    RAISE EXCEPTION 'Reconocimiento mensual no permitido';
  END IF;
  ctx:=public.f_private_compensacion_contexto('EVIDENCIAS','CONSULTAR');
  IF NOT coalesce((ctx->>'es_super_admin')::boolean,false)
     AND NOT EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.id=(ctx->>'id_usuario')::bigint AND u.id_rol=1) THEN
    RAISE EXCEPTION 'Solo administración puede validar la selección mensual';
  END IF;
  mes:=date_trunc('month',p_mes)::date;
  fin:=(mes+interval '1 month - 1 day')::date;
  WITH asignaciones AS (
    SELECT DISTINCT ON(c.id) c.id id_colaborador,c.id_usuario,c.nombre_completo,c.numero_documento,
      s.nombre sede,a.id id_asignacion,a.id_plan,a.id_sucursal,a.id_cargo,a.modalidad
    FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado ce ON ce.id=c.id_estado AND upper(btrim(ce.nombre))='ACTIVO'
    JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
    JOIN public.tb_estado ae ON ae.id=a.id_estado AND upper(btrim(ae.nombre))='ACTIVO'
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
    JOIN public.tb_sucursal s ON s.id=a.id_sucursal
    WHERE a.fecha_inicio<=fin AND (a.fecha_fin IS NULL OR a.fecha_fin>=mes)
      AND c.fecha_ingreso<=fin AND (c.fecha_cese IS NULL OR c.fecha_cese>=mes)
    ORDER BY c.id,a.fecha_inicio DESC,a.id DESC
  ), fuente AS (
    SELECT a.*,
      (SELECT count(*)::int FROM public.tb_compensacion_atencion atn
       CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(atn.id_operacion_raiz) op
       WHERE atn.id_usuario_asesor=a.id_usuario AND atn.estado='VIGENTE'
         AND (op->>'pagada')::boolean
         AND (op->>'fecha') IS NOT NULL
         AND (atn.fecha_atencion AT TIME ZONE 'America/Lima')::date BETWEEN mes AND fin) atenciones,
      (SELECT count(*)::int FROM public.tb_compensacion_evento ev
       JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento AND te.codigo='CALIFICACION_PRESENCIAL'
       WHERE ev.id_colaborador_beneficiario=a.id_colaborador
         AND ev.periodo_imputacion=mes AND ev.estado_evento IN('APROBADO','LIQUIDADO')
         AND coalesce((ev.datos->>'estrellas')::int,0) BETWEEN 4 AND 5) calificaciones,
      (SELECT coalesce(sum(greatest(floor(extract(epoch FROM (j.entrada_real-j.entrada_programada))/60)::int,0)),0)::int
       FROM public.tb_asistencia_jornada j WHERE j.id_colaborador=a.id_colaborador AND j.fecha BETWEEN mes AND fin
         AND j.entrada_real IS NOT NULL AND j.entrada_programada IS NOT NULL) minutos_tardanza_real,
      public.f_private_compensacion_puntualidad_mes(mes,a.id_colaborador) puntualidad,
      regla.monto importe
    FROM asignaciones a
    LEFT JOIN LATERAL (
      SELECT rx.monto FROM public.f_private_compensacion_reglas_colaborador_fecha(a.id_plan,fin,a.id_colaborador) rx
      JOIN public.tb_compensacion_concepto co ON co.id=rx.id_concepto
        AND co.codigo=CASE WHEN v_codigo='COLABORADOR_MES_ATENCIONES' THEN 'BONO_COLABORADOR_ATENCIONES' ELSE 'BONO_COLABORADOR_CALIFICACIONES' END
      JOIN public.tb_estado ec ON ec.id=co.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
      JOIN public.tb_estado er ON er.id=rx.id_estado AND upper(btrim(er.nombre))='ACTIVO'
      WHERE rx.tipo_calculo='FIJO' AND rx.monto>0
        AND (rx.id_cargo IS NULL OR rx.id_cargo=a.id_cargo)
        AND (rx.id_sucursal IS NULL OR rx.id_sucursal=a.id_sucursal)
      ORDER BY ((rx.id_cargo IS NOT NULL)::int+(rx.id_sucursal IS NOT NULL)::int) DESC,rx.prioridad DESC,rx.id DESC
      LIMIT 1
    ) regla ON true
    WHERE a.modalidad='PRESENCIAL'
  ), elegibles AS (
    SELECT *,CASE WHEN v_codigo='COLABORADOR_MES_ATENCIONES' THEN atenciones ELSE calificaciones END metrica,
      CASE WHEN v_codigo='COLABORADOR_MES_ATENCIONES' THEN calificaciones ELSE atenciones END metrica_desempate
    FROM fuente WHERE puntualidad->>'estado'='CONSERVA'
  ), orden AS (
    SELECT *, dense_rank() OVER(ORDER BY metrica DESC,metrica_desempate DESC,minutos_tardanza_real ASC) puesto,
      count(*) OVER(PARTITION BY metrica,metrica_desempate,
        minutos_tardanza_real) empate_total
    FROM elegibles WHERE metrica>0
  ), candidatos AS (
    SELECT jsonb_build_object('id_colaborador',f.id_colaborador,'nombre',f.nombre_completo,
      'documento',f.numero_documento,'sede',f.sede,'atenciones',f.atenciones,'calificaciones_4_5',f.calificaciones,
      'minutos_tarde',f.minutos_tardanza_real,
      'importe_referencia',f.importe,
      'estado_puntualidad',f.puntualidad->>'estado','motivo_elegibilidad',f.puntualidad->>'motivo',
      'elegible',f.puntualidad->>'estado'='CONSERVA','puesto',o.puesto,
      'es_preseleccionado',o.puesto=1 AND o.empate_total=1,
      'requiere_desempate',o.puesto=1 AND o.empate_total>1) fila,
      o.puesto,o.empate_total,o.metrica
    FROM fuente f LEFT JOIN orden o ON o.id_colaborador=f.id_colaborador
  )
  SELECT jsonb_build_object('periodo',mes,'codigo',v_codigo,
    'estado',CASE WHEN count(*) FILTER(WHERE fila->>'estado_puntualidad' IN('SIN_DATOS','REVISAR','SIN_TARIFA'))>0 THEN 'ASISTENCIA_PENDIENTE'
      WHEN count(*) FILTER(WHERE puesto=1)=0 THEN 'SIN_CANDIDATOS'
      WHEN bool_or(puesto=1 AND empate_total>1) THEN 'DESEMPATE_ADMINISTRATIVO'
      ELSE 'PRESELECCION_VALIDABLE' END,
    'criterio_principal',CASE WHEN v_codigo='COLABORADOR_MES_ATENCIONES'
      THEN 'Mayor número de atenciones efectivas registradas y pagadas en el mes'
      ELSE 'Mayor número de calificaciones presenciales de 4 o 5 estrellas en el mes' END,
    'desempate','Mayor resultado en el otro indicador mensual; luego menor cantidad de minutos tarde dentro de tolerancia. Si persiste igualdad, requiere decisión administrativa justificada.',
    'elegibilidad','Solo candidatos con bono de puntualidad conservado; asistencia pendiente no se declara ganadora.',
    'importe_referencia',(SELECT fila->'importe_referencia' FROM candidatos WHERE puesto=1 ORDER BY empate_total LIMIT 1),
    'candidatos',coalesce(jsonb_agg(fila ORDER BY puesto,(fila->>'nombre')),'[]'::jsonb))
  INTO resultado FROM candidatos;
  RETURN resultado;
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_colaborador_mes_admin(date,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_colaborador_mes_admin(date,text) TO authenticated;

-- Validación administrativa explícita: el evento aprobado entra a la
-- preliquidación mediante el flujo estándar de eventos de compensación.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_colaborador_mes_validar(
  p_mes date,p_codigo text,p_id_colaborador bigint,p_justificacion text DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER
SET search_path=public,auth
AS $$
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
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_colaborador_mes_validar(date,text,bigint,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_colaborador_mes_validar(date,text,bigint,text) TO authenticated;

-- Menú propio de administración para el segundo reconocimiento; no se asigna
-- permiso a usuarios ni perfiles en esta migración.
DO $$
DECLARE parent_id bigint; active_id bigint;
BEGIN
  SELECT id INTO active_id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' LIMIT 1;
  SELECT id INTO parent_id FROM public.tb_permiso_menu
    WHERE id_padre IS NULL AND ruta IS NULL AND nombre='Personal' LIMIT 1;
  IF parent_id IS NULL THEN RAISE EXCEPTION 'Falta el menú Personal'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_menu
    WHERE ruta='/compensaciones/otros-bonos/colaborador_mes_calificaciones') THEN
    INSERT INTO public.tb_permiso_menu(nombre,id_padre,ruta,icono,orden,id_estado)
      VALUES('Colaborador del mes por calificaciones',parent_id,
        '/compensaciones/otros-bonos/colaborador_mes_calificaciones','award',25,active_id);
  END IF;
END $$;

SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||
  pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_get_compensacion_colaborador_mes_admin','f_post_compensacion_colaborador_mes_validar')
ORDER BY n.nspname,p.proname;
