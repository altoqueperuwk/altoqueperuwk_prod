CREATE OR REPLACE FUNCTION public.f_get_compensacion_colaborador_mes_admin(p_mes date, p_codigo text DEFAULT 'COLABORADOR_MES_ATENCIONES'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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
$function$
