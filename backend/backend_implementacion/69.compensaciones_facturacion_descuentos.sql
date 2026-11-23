-- Facturacion, pagina 4: calculo privado de uniforme e indisciplina.
-- Dependencias: tablas 17/18/19 y penalidad registrada de SQL29.
-- Integracion SQL29/30 a cargo de Main. No altera SQL65 ni persiste importes.
-- El primer hecho pierde puntualidad sin multa; el motor determina la perdida
-- del bono. Este helper devuelve exclusivamente el descuento del candidato.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_descuento_incidente(p_id_evento bigint)
RETURNS numeric
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public
AS $$
DECLARE
  ev public.tb_compensacion_evento%ROWTYPE;
  pt public.tb_compensacion_penalidad_tipo%ROWTYPE;
  dia date;
  mes date;
  perdio boolean;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'Incidencia inexistente'; END IF;
  pt:=public.f_private_compensacion_incidencia_penalidad_registrada(p_id_evento);
  IF pt.codigo IS NULL OR pt.codigo NOT IN ('FAC_UNIFORME','FAC_INDISCIPLINA') THEN
    RAISE EXCEPTION 'El calculo cronologico solo aplica a uniforme e indisciplina de Facturacion';
  END IF;
  dia:=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date;
  mes:=date_trunc('month',dia)::date;
  IF ev.periodo_imputacion IS DISTINCT FROM mes THEN
    RAISE EXCEPTION 'La incidencia debe imputarse al mes del hecho';
  END IF;
  IF ev.estado_evento NOT IN ('PENDIENTE','APROBADO','LIQUIDADO') THEN RETURN 0::numeric; END IF;

  -- Validar el cargo del responsable a la fecha del hecho, no el rol del actor
  -- administrativo que resuelve ni la sede actual del usuario de Facturacion.
  -- La ultima asignacion activa vigente debe corresponder a la penalidad registrada.
  IF NOT EXISTS (
    SELECT 1 FROM (
      SELECT a.id_cargo FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE a.id_colaborador=ev.id_colaborador_responsable
        AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
    ) vigente
    JOIN public.tb_compensacion_cargo ca ON ca.id=vigente.id_cargo
    WHERE ca.codigo='FACTURACION' AND ca.id=pt.id_cargo
  ) THEN RAISE EXCEPTION 'La incidencia requiere cargo FACTURACION vigente para el responsable'; END IF;

  -- Orden cronologico (fecha_evento,id), no orden de aprobacion. El candidato
  -- puede estar PENDIENTE; los antecedentes solo APROBADO/LIQUIDADO, excluyendo self.
  -- Uniforme: una sola multa por persona/dia, incluso entre versiones de PT.
  IF pt.codigo='FAC_UNIFORME' AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)='FAC_UNIFORME'
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date=dia
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
  ) THEN RETURN 0::numeric; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND ant.periodo_imputacion=mes
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date>=mes
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)
          IN ('FAC_UNIFORME','FAC_INDISCIPLINA')
  ) OR EXISTS (
    -- Una tardanza confirmada mayor a cinco minutos pierde puntualidad;
    -- solo dias previos del mismo mes habilitan multa para este candidato.
    SELECT 1 FROM public.tb_asistencia_jornada j
    LEFT JOIN public.tb_asistencia_carga c ON c.id=j.id_carga
    WHERE j.id_colaborador=ev.id_colaborador_responsable AND j.fecha>=mes AND j.fecha<dia
      AND (j.id_carga IS NULL OR c.estado_carga='CONFIRMADA')
      AND j.estado_dia NOT IN ('PENDIENTE','DATOS_INCONSISTENTES','SIN_MARCACION')
      AND j.entrada_real>j.entrada_programada+interval '5 minutes'
  ) INTO perdio;
  -- Importe de la PT registrada (snapshot), nunca una tarifa fija nueva.
  RETURN CASE WHEN perdio THEN pt.monto_referencia ELSE 0::numeric END;
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_facturacion_descuento_incidente(bigint)
  FROM PUBLIC,anon,authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_facturacion_descuento_incidente')
ORDER BY n.nspname, p.proname;
