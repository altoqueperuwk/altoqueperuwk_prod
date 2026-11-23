-- Bloque 3 Jefatura. Aplicar despues de SQL84. Sin DDL, tarifas nuevas ni pagos.
-- Conserva mes fuente y calculo por unidad de SQL29; seguimiento diario provisional.
-- La captura atomica conserva el nombre de RPC por compatibilidad con ATC.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_liderazgo_equipo(p_mes date,p_id_jefe bigint,p_hasta date DEFAULT NULL)
RETURNS TABLE(id bigint,nombre_completo text,numero_documento text,fecha_desde date,fecha_hasta date,id_asignacion bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public
AS $$
  WITH limite AS (
    SELECT date_trunc('month',p_mes)::date inicio,
      least(coalesce(p_hasta,(date_trunc('month',p_mes)+interval '1 month - 1 day')::date),
        (date_trunc('month',p_mes)+interval '1 month - 1 day')::date) corte
  ), jefe AS (
    SELECT a.*,greatest(a.fecha_inicio,c.fecha_ingreso) inicio_laboral,c.fecha_cese
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    CROSS JOIN limite l
    WHERE a.id_colaborador=p_id_jefe AND a.fecha_inicio<=l.corte AND c.fecha_ingreso<=l.corte
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=l.corte) AND (c.fecha_cese IS NULL OR c.fecha_cese>=l.corte)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
  )
  SELECT DISTINCT ON(c.id) c.id,c.nombre_completo::text,c.numero_documento::text,
    greatest(l.inicio,j.inicio_laboral,a.fecha_inicio,c.fecha_ingreso,eq.fecha_desde),
    least(j.fecha_fin,j.fecha_cese,a.fecha_fin,c.fecha_cese,eq.fecha_hasta),a.id
  FROM public.tb_compensacion_asignacion a
  JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador
  JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
  JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  JOIN public.tb_compensacion_equipo_liderazgo eq ON eq.id_subordinado=c.id AND eq.id_jefe=p_id_jefe
  CROSS JOIN jefe j
  CROSS JOIN limite l
  WHERE eq.fecha_desde<=l.corte AND (eq.fecha_hasta IS NULL OR eq.fecha_hasta>=l.corte)
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_equipo_liderazgo posterior
      WHERE posterior.id_subordinado=eq.id_subordinado AND posterior.fecha_desde>eq.fecha_desde AND posterior.fecha_desde<=l.corte)
    AND EXISTS(SELECT 1 FROM public.tb_estado ec WHERE ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO')
    AND c.id<>p_id_jefe AND a.fecha_inicio<=l.corte AND c.fecha_ingreso<=l.corte
    AND (a.fecha_fin IS NULL OR a.fecha_fin>=l.corte) AND (c.fecha_cese IS NULL OR c.fecha_cese>=l.corte)
  ORDER BY c.id,a.fecha_inicio DESC,a.id DESC;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_liderazgo_seguimiento(p_mes date,p_id_jefe bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth
AS $$
DECLARE mes date:=date_trunc('month',p_mes)::date;
  corte date:=least((mes+interval '1 month - 1 day')::date,(now() AT TIME ZONE 'America/Lima')::date);
  jefe public.tb_compensacion_asignacion%ROWTYPE; persona record; tarifa record; asignacion public.tb_compensacion_asignacion%ROWTYPE;
  puntualidad numeric; jornadas integer; evaluables integer; incompletas integer; incidentes_pendientes integer;
  causas jsonb; tardanzas jsonb; incidencias jsonb; miembros jsonb:='[]'; estado text; motivo text;
  n integer:=0; elegibles integer:=0; perdidos integer:=0; pendientes integer:=0; importe numeric;
BEGIN
  IF p_mes IS NULL OR p_id_jefe IS NULL THEN RAISE EXCEPTION 'Mes y jefe obligatorios'; END IF;
  SELECT a.* INTO jefe FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE a.id_colaborador=p_id_jefe AND a.fecha_inicio<=corte AND (a.fecha_fin IS NULL OR a.fecha_fin>=mes)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  IF jefe.id IS NULL THEN RETURN jsonb_build_object('estado','SIN_JEFE','mes_fuente',mes,'miembros',miembros,'bloqueos','[]'::jsonb,'provisional',true); END IF;
  SELECT r.* INTO tarifa FROM public.f_private_compensacion_reglas_fecha(jefe.id_plan,corte) r
    JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto AND co.codigo='BONO_LIDERAZGO'
    JOIN public.tb_estado e ON e.id=r.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE (r.id_cargo IS NULL OR r.id_cargo=jefe.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=jefe.id_sucursal)
    ORDER BY ((r.id_cargo IS NOT NULL)::int+(r.id_sucursal IS NOT NULL)::int) DESC,r.prioridad DESC,r.id DESC LIMIT 1;
  FOR persona IN SELECT * FROM public.f_private_compensacion_liderazgo_equipo(mes,p_id_jefe,corte)
    ORDER BY nombre_completo,id
  LOOP
    n:=n+1;
    SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE a.id=persona.id_asignacion
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
    puntualidad:=NULL;
    IF asignacion.id IS NOT NULL THEN
    SELECT least(r.monto,coalesce(r.tope_importe,r.monto)) INTO puntualidad
      FROM public.f_private_compensacion_reglas_colaborador_fecha(asignacion.id_plan,corte,persona.id) r
      JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto AND co.codigo='BONO_PUNTUALIDAD'
      JOIN public.tb_estado e ON e.id=r.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE r.tipo_calculo='FIJO' AND (r.id_cargo IS NULL OR r.id_cargo=asignacion.id_cargo)
        AND (r.id_sucursal IS NULL OR r.id_sucursal=asignacion.id_sucursal)
      ORDER BY ((r.id_cargo IS NOT NULL)::int+(r.id_sucursal IS NOT NULL)::int) DESC,r.prioridad DESC,r.id DESC LIMIT 1;
    END IF;
    SELECT count(*)::int,count(*) FILTER(WHERE j.entrada_programada IS NOT NULL AND j.entrada_real IS NOT NULL)::int,
      count(*) FILTER(WHERE j.estado_dia IN('PENDIENTE','FALTA_ENTRADA','FALTA_SALIDA')
        OR (j.estado_dia='COMPLETO' AND (j.entrada_real IS NULL OR j.salida_real IS NULL)))::int,
      coalesce(jsonb_agg(jsonb_build_object('tipo','TARDANZA','fecha',j.fecha,
        'detalle','Tardanza mayor a la tolerancia de 5 minutos',
        'minutos',public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5)) ORDER BY j.fecha)
        FILTER(WHERE public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5)>0),'[]'::jsonb)
      INTO jornadas,evaluables,incompletas,tardanzas
      FROM public.tb_asistencia_jornada j LEFT JOIN public.tb_asistencia_carga carga ON carga.id=j.id_carga
      WHERE j.id_colaborador=persona.id AND j.fecha BETWEEN persona.fecha_desde AND corte
        AND (j.id_carga IS NULL OR carga.estado_carga='CONFIRMADA');
    SELECT coalesce(jsonb_agg(jsonb_build_object(
        'tipo',CASE WHEN coalesce(ev.criterios_validacion_snapshot->>'codigo_penalidad',ev.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo) ~ 'UNIFORME$'
          THEN 'UNIFORME' ELSE 'INDISCIPLINA' END,
        'fecha',(ev.fecha_evento AT TIME ZONE 'America/Lima')::date,
        'detalle',coalesce(pt.nombre,'Incidencia confirmada')) ORDER BY ev.fecha_evento,ev.id)
        FILTER(WHERE ev.estado_evento IN('APROBADO','LIQUIDADO')),'[]'::jsonb),
      count(*) FILTER(WHERE ev.estado_evento='PENDIENTE')::int INTO incidencias,incidentes_pendientes
      FROM public.tb_compensacion_evento ev LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
      WHERE ev.id_colaborador_responsable=persona.id AND ev.periodo_imputacion=mes
        AND (ev.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN persona.fecha_desde AND corte
        AND ev.estado_evento IN('PENDIENTE','APROBADO','LIQUIDADO')
        AND coalesce(ev.criterios_validacion_snapshot->>'codigo_penalidad',ev.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo,'') ~ '(UNIFORME|INDISCIPLINA)$';
    causas:=tardanzas||incidencias;
    IF jsonb_array_length(causas)>0 THEN
      estado:='NO_ELEGIBLE'; motivo:='Pierde su aporte por incumplimiento de puntualidad o disciplina'; perdidos:=perdidos+1;
    ELSIF jornadas=0 OR evaluables=0 OR incompletas>0 OR incidentes_pendientes>0 OR puntualidad IS NULL OR puntualidad<=0 THEN
      estado:='PENDIENTE'; pendientes:=pendientes+1;
      motivo:=CASE WHEN incidentes_pendientes>0 THEN 'Incidencias pendientes de revision; no se confirma incumplimiento'
        WHEN puntualidad IS NULL OR puntualidad<=0 THEN 'Bono de puntualidad no configurado o no aplicable'
        WHEN jornadas=0 OR evaluables=0 THEN 'Sin asistencia confirmada evaluable'
        ELSE 'Marcaciones incompletas pendientes de revision' END;
    ELSE estado:='ELEGIBLE'; elegibles:=elegibles+1; motivo:='Conserva el bono con los registros confirmados hasta la fecha'; END IF;
    miembros:=miembros||jsonb_build_array(jsonb_build_object('id',persona.id,'nombre',persona.nombre_completo,'documento',persona.numero_documento,
      'estado',estado,'motivo',motivo,'causas',causas,'bono_puntualidad',CASE WHEN estado='ELEGIBLE' THEN puntualidad ELSE 0 END,
      'id_liquidacion_fuente',NULL,'fecha_desde',persona.fecha_desde,'fecha_hasta',persona.fecha_hasta,'jornadas',jornadas));
  END LOOP;
  importe:=CASE WHEN tarifa.id IS NOT NULL AND tarifa.tipo_calculo='POR_UNIDAD' AND tarifa.monto>=0 AND n>0
    THEN least(round(elegibles*tarifa.monto,2),coalesce(tarifa.tope_importe,round(elegibles*tarifa.monto,2))) END;
  RETURN jsonb_build_object('estado',CASE WHEN n=0 THEN 'SIN_EQUIPO' ELSE 'PROVISIONAL' END,
    'mes_fuente',mes,'fecha_corte',corte,'actualizado_en',now(),'provisional',true,
    'tarifa',tarifa.monto,'importe',importe,'total_equipo',n,'elegibles',elegibles,'perdidos',perdidos,'pendientes',pendientes,
    'miembros',miembros,'bloqueos',CASE WHEN n=0 THEN jsonb_build_array(jsonb_build_object('codigo','SIN_EQUIPO','mensaje','No hay ATC con asignacion explicita al equipo y vigencia laboral para la fecha evaluada'))
      WHEN tarifa.id IS NULL THEN jsonb_build_array(jsonb_build_object('codigo','SIN_TARIFA','mensaje','Configura la tarifa de liderazgo'))
      ELSE '[]'::jsonb END);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_atc_innovacion_registrar(
  p_fecha date,p_titulo text,p_descripcion text,p_clave uuid,p_enviar boolean DEFAULT true
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth
AS $$
DECLARE ctx jsonb; actor bigint; colaborador bigint; tipo bigint; clave text;
  evento public.tb_compensacion_evento%ROWTYPE; resultado jsonb; fecha timestamptz;
BEGIN
  ctx:=public.f_private_compensacion_contexto('BONO:PROPUESTA_INNOVACION','REGISTRAR');
  actor:=(ctx->>'id_usuario')::bigint; colaborador:=(ctx->>'id_colaborador')::bigint;
  IF colaborador IS NULL OR coalesce((ctx->>'es_super_admin')::boolean,false)
    OR NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol IN(3,4) AND auth_user_id=auth.uid()) THEN
    RAISE EXCEPTION 'Esta captura corresponde al colaborador ATC o Jefatura autenticado';
  END IF;
  IF p_clave IS NULL OR p_enviar IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro o la acción'; END IF;
  IF p_fecha IS NULL OR p_fecha>(now() AT TIME ZONE 'America/Lima')::date THEN
    RAISE EXCEPTION 'Ingresa una fecha válida, no futura'; END IF;
  IF coalesce(length(btrim(p_titulo)),0) NOT BETWEEN 1 AND 250
    OR coalesce(length(btrim(p_descripcion)),0) NOT BETWEEN 1 AND 2000 THEN
    RAISE EXCEPTION 'Título (hasta 250) y descripción (hasta 2000) son obligatorios'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=3)
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
      JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE a.id_colaborador=colaborador AND a.fecha_inicio<=p_fecha AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_fecha)) THEN
    RAISE EXCEPTION 'No tienes asignación de Jefatura para la fecha de la propuesta'; END IF;
  SELECT t.id INTO STRICT tipo FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE t.codigo='PROPUESTA_INNOVACION';
  clave:='INNOVACION_ATC:'||actor||':'||p_clave;
  PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
  SELECT * INTO evento FROM public.tb_compensacion_evento
    WHERE fuente='MANUAL' AND clave_origen=clave FOR UPDATE;
  IF FOUND THEN
    IF evento.id_usuario_registra IS DISTINCT FROM actor OR evento.id_colaborador_beneficiario IS DISTINCT FROM colaborador
      OR evento.id_tipo_evento IS DISTINCT FROM tipo OR evento.titulo IS DISTINCT FROM btrim(p_titulo)
      OR evento.descripcion IS DISTINCT FROM btrim(p_descripcion)
      OR (evento.fecha_evento AT TIME ZONE 'America/Lima')::date IS DISTINCT FROM p_fecha THEN
      RAISE EXCEPTION 'La clave de registro corresponde a otra propuesta'; END IF;
    IF evento.estado_evento NOT IN('BORRADOR','PENDIENTE') THEN
      RAISE EXCEPTION 'La propuesta ya fue resuelta; actualiza el listado'; END IF;
  ELSE
    fecha:=(p_fecha+(clock_timestamp() AT TIME ZONE 'America/Lima')::time) AT TIME ZONE 'America/Lima';
    resultado:=public.f_post_tb_compensacion_evento(
      p_id_tipo_evento=>tipo,p_fecha_evento=>fecha,p_id_colaborador_beneficiario=>colaborador,
      p_clave_origen=>clave::varchar,p_titulo=>btrim(p_titulo)::varchar,p_descripcion=>btrim(p_descripcion));
    SELECT * INTO STRICT evento FROM public.tb_compensacion_evento WHERE id=(resultado->>'id')::bigint;
  END IF;
  IF p_enviar AND evento.estado_evento='BORRADOR' THEN
    PERFORM public.f_post_tb_compensacion_evento_enviar(evento.id);
    SELECT * INTO STRICT evento FROM public.tb_compensacion_evento WHERE id=evento.id;
  END IF;
  RETURN jsonb_build_object('id',evento.id,'estado_evento',evento.estado_evento);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_tiktok_clientes(p_mes date,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20,p_tipo_documento bigint DEFAULT NULL,p_documento text DEFAULT '',p_estado text DEFAULT '',p_desde date DEFAULT NULL,p_hasta date DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; resultado jsonb;
BEGIN
 ctx:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','CONSULTAR');
 IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Consulta o paginación inválida'; END IF;
 IF p_tipo_documento IS NOT NULL AND p_tipo_documento NOT IN(1,2) THEN RAISE EXCEPTION 'Tipo de documento invalido'; END IF;
 IF coalesce(p_estado,'') NOT IN('','ESPERANDO_OPERACION','OPERACION_PENDIENTE','BONO_HABILITADO','BLOQUEADO','EN_REVISION') THEN RAISE EXCEPTION 'Estado inválido'; END IF;
 IF p_desde>p_hasta THEN RAISE EXCEPTION 'Desde no puede ser posterior a Hasta'; END IF;
 WITH clientes AS MATERIALIZED (
   SELECT j FROM public.f_private_compensacion_tiktok_clientes(NULL) j
   WHERE (ctx->>'alcance'='GLOBAL' OR (ctx->>'alcance'='PROPIO' AND (j->>'id_usuario')::bigint=(ctx->>'id_usuario')::bigint)
     OR (ctx->>'alcance'='SEDE' AND (j->>'id_sucursal')::bigint=(ctx->>'id_sucursal_alcance')::bigint))
     AND public.f_private_compensacion_equipo_visible(ctx,(j->>'id_colaborador')::bigint,
       ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date)
     AND ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
     AND ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
 ), filtradas AS (
   SELECT j FROM clientes WHERE (p_tipo_documento IS NULL OR (j->>'tipo_documento')::bigint=p_tipo_documento)
     AND (coalesce(btrim(p_documento),'')='' OR strpos(j->>'documento',btrim(p_documento))>0 OR strpos(lower(j->>'nombre'),lower(btrim(p_documento)))>0)
     AND (coalesce(p_estado,'')='' OR j->>'estado'=p_estado)
     AND (p_desde IS NULL OR ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date>=p_desde)
     AND (p_hasta IS NULL OR ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date<=p_hasta)
 ), pagina AS (SELECT j FROM filtradas ORDER BY (j->>'fecha_registro')::timestamptz DESC,(j->>'id')::bigint DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('asOf',now(),'dataState',CASE WHEN EXISTS(SELECT 1 FROM clientes WHERE j->>'estado'='EN_REVISION') THEN 'partial' ELSE 'complete' END,
   'en_revision',(SELECT count(*) FROM clientes WHERE j->>'estado'='EN_REVISION'),'items',coalesce((SELECT jsonb_agg(j ORDER BY (j->>'fecha_registro')::timestamptz DESC,(j->>'id')::bigint DESC) FROM pagina),'[]'::jsonb),
   'total',(SELECT count(*) FROM filtradas),'total_comision',(SELECT coalesce(sum((j->>'ganancia')::numeric),0) FROM clientes WHERE j->>'estado'='BONO_HABILITADO'),
   'esperando',(SELECT count(*) FROM clientes WHERE j->>'estado' IN('ESPERANDO_OPERACION','OPERACION_PENDIENTE')),
   'habilitados',(SELECT count(*) FROM clientes WHERE j->>'estado'='BONO_HABILITADO'),
   'bloqueados',(SELECT count(*) FROM clientes WHERE j->>'estado'='BLOQUEADO')) INTO resultado;
 RETURN resultado;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_storage(
  p_accion character varying,
  p_ruta text
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth, storage
AS $$
DECLARE
  v_contexto jsonb;
  v_usuario uuid := auth.uid();
  v_id_usuario bigint;
  v_id_colaborador bigint;
  v_sucursal bigint;
  v_alcance text;
BEGIN
  IF v_usuario IS NULL OR p_ruta IS NULL OR btrim(p_ruta) = '' THEN RETURN false; END IF;

  IF p_accion IN ('SUBIR','ELIMINAR_HUERFANO') THEN
    BEGIN
      PERFORM public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','REGISTRAR');
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    IF split_part(p_ruta,'/',1) <> v_usuario::text
       OR array_length(string_to_array(p_ruta,'/'),1) <> 2
       OR split_part(p_ruta,'/',2) !~* '^[0-9a-f-]{36}\.(jpg|jpeg|png|webp)$' THEN
      RETURN false;
    END IF;
    IF p_accion='SUBIR' THEN RETURN true; END IF;
    RETURN NOT EXISTS (
      SELECT 1
      FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_tipo tipo ON tipo.id=ev.id_tipo_evento
      CROSS JOIN LATERAL jsonb_array_elements(
        CASE WHEN jsonb_typeof(ev.evidencia)='array' THEN ev.evidencia ELSE '[]'::jsonb END
      ) evidencia(item)
      WHERE tipo.codigo='TIKTOK_LIVE'
        AND evidencia.item->>'bucket'='compensaciones-tiktok-live'
        AND evidencia.item->>'path'=p_ruta
    );
  END IF;

  IF p_accion <> 'LEER' THEN RETURN false; END IF;
  BEGIN
    v_contexto:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','CONSULTAR');
  EXCEPTION WHEN OTHERS THEN
    RETURN false;
  END;
  v_id_usuario:=(v_contexto->>'id_usuario')::bigint;
  v_id_colaborador:=NULLIF(v_contexto->>'id_colaborador','')::bigint;
  v_sucursal:=NULLIF(v_contexto->>'id_sucursal_alcance','')::bigint;
  v_alcance:=v_contexto->>'alcance';

  RETURN EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo tipo ON tipo.id=ev.id_tipo_evento
    CROSS JOIN LATERAL jsonb_array_elements(
      CASE WHEN jsonb_typeof(ev.evidencia)='array' THEN ev.evidencia ELSE '[]'::jsonb END
    ) evidencia(item)
    WHERE tipo.codigo='TIKTOK_LIVE'
      AND evidencia.item->>'bucket'='compensaciones-tiktok-live'
      AND evidencia.item->>'path'=p_ruta
      AND public.f_private_compensacion_equipo_visible(v_contexto,ev.id_colaborador_beneficiario,
        (ev.fecha_evento AT TIME ZONE 'America/Lima')::date)
      AND (
        COALESCE((v_contexto->>'es_super_admin')::boolean,false)
        OR ev.id_usuario_registra=v_id_usuario
        OR ev.id_colaborador_beneficiario=v_id_colaborador
        OR ev.id_colaborador_responsable=v_id_colaborador
        OR (v_alcance='SEDE' AND (
          ev.id_sucursal_origen=v_sucursal
          OR ev.id_sucursal_responsable=v_sucursal
          OR EXISTS (
            SELECT 1 FROM public.tb_compensacion_colaborador colaborador
            JOIN public.tb_usuario usuario ON usuario.id=colaborador.id_usuario
            WHERE colaborador.id=ev.id_colaborador_beneficiario
              AND usuario.id_sucursal=v_sucursal
          )
        ))
      )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_jefatura(p_mes date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; sede bigint; col bigint; asignacion public.tb_compensacion_asignacion%ROWTYPE; version public.tb_compensacion_plan_version%ROWTYPE;
 rutas jsonb; reglas jsonb; penalidades jsonb; mes date:=date_trunc('month',p_mes)::date;
 referencia date; efectiva bigint;
BEGIN
 IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona el periodo'; END IF;
 ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 IF NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=3 AND NOT coalesce(flag_super_admin,false))
   THEN RAISE EXCEPTION 'Consulta exclusiva de Jefe de Tienda'; END IF;
 sede:=(ctx->>'id_sucursal_usuario')::bigint; col:=nullif(ctx->>'id_colaborador','')::bigint;
 referencia:=least((mes+interval '1 month - 1 day')::date,(now() AT TIME ZONE 'America/Lima')::date);
 SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
 JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
 WHERE a.id_colaborador=col AND a.id_sucursal=sede AND a.fecha_inicio<mes+interval '1 month'
   AND (a.fecha_fin IS NULL OR a.fecha_fin>=mes) ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
 -- La configuracion efectiva es la fuente vigente del motor aunque su version
 -- de origen permanezca BORRADOR; no se modifica ni se publica esa version.
 SELECT ce.id_plan_version_origen INTO efectiva FROM public.tb_compensacion_configuracion_efectiva ce
 WHERE ce.id_plan=asignacion.id_plan AND ce.fecha_desde<=referencia ORDER BY ce.fecha_desde DESC,ce.id DESC LIMIT 1;
 IF efectiva IS NOT NULL THEN
   SELECT * INTO version FROM public.tb_compensacion_plan_version WHERE id=efectiva;
 ELSE
   SELECT v.* INTO version FROM public.tb_compensacion_plan_version v WHERE v.id_plan=asignacion.id_plan
     AND v.fecha_inicio<mes+interval '1 month' AND (v.fecha_fin IS NULL OR v.fecha_fin>=mes)
   ORDER BY (v.estado_version='PUBLICADA') DESC,v.numero_version DESC,v.id DESC LIMIT 1;
 END IF;
 SELECT coalesce(jsonb_agg(DISTINCT pm.ruta),'[]') INTO rutas FROM public.tb_permiso_usuario pu
 JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
 JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
 JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
 WHERE pu.id_usuario=(ctx->>'id_usuario')::bigint AND public.f_private_compensacion_jefatura_ruta_permitida(pm.ruta);
 SELECT coalesce(jsonb_agg(to_jsonb(r)),'[]') INTO reglas FROM (
   SELECT DISTINCT ON(co.codigo) co.codigo,co.nombre,r.tipo_calculo,r.monto,r.porcentaje,r.configuracion
   FROM (
     SELECT r.* FROM public.f_private_compensacion_reglas_colaborador_fecha(asignacion.id_plan,referencia,col) r
     WHERE efectiva IS NOT NULL OR version.estado_version='PUBLICADA'
     UNION ALL SELECT r.* FROM public.tb_compensacion_regla r
     WHERE efectiva IS NULL AND version.estado_version IS DISTINCT FROM 'PUBLICADA' AND r.id_plan_version=version.id
   ) r JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto
   JOIN public.tb_estado e ON e.id=r.id_estado AND upper(btrim(e.nombre))='ACTIVO'
   WHERE (r.id_cargo IS NULL OR r.id_cargo=asignacion.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=sede)
   ORDER BY co.codigo,((r.id_cargo IS NOT NULL)::int+(r.id_sucursal IS NOT NULL)::int) DESC,r.prioridad DESC,r.id DESC
 ) r;
 SELECT coalesce(jsonb_agg(jsonb_build_object('codigo',p.codigo,'nombre',p.nombre,'monto',p.monto_referencia,'configuracion',p.configuracion)),'[]')
 INTO penalidades FROM (
   SELECT p.* FROM public.f_private_compensacion_penalidades_fecha(asignacion.id_plan,referencia) p
   WHERE efectiva IS NOT NULL OR version.estado_version='PUBLICADA'
   UNION ALL SELECT p.* FROM public.tb_compensacion_penalidad_tipo p
   WHERE efectiva IS NULL AND version.estado_version IS DISTINCT FROM 'PUBLICADA' AND p.id_plan_version=version.id
 ) p WHERE p.id_cargo=asignacion.id_cargo;
 RETURN jsonb_build_object('mes',mes,'sede',(SELECT nombre FROM public.tb_sucursal WHERE id=sede),'id_colaborador',col,
   'estado',CASE WHEN asignacion.id IS NULL THEN 'SIN_ASIGNACION' WHEN efectiva IS NULL AND version.estado_version IS DISTINCT FROM 'PUBLICADA' THEN 'MATRIZ_PENDIENTE' ELSE 'OK' END,
   'estado_matriz',CASE WHEN efectiva IS NOT NULL THEN 'CONFIGURACION_EFECTIVA' ELSE version.estado_version END,'rutas',rutas,'reglas',reglas,'penalidades',penalidades,
   'equipo',(SELECT count(*) FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE u.id_rol=4 AND public.f_private_compensacion_equipo_visible(ctx,
     (SELECT c.id FROM public.tb_compensacion_colaborador c WHERE c.id_usuario=u.id),referencia,false)),
   'revisiones',(SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
     WHERE e.estado_evento='PENDIENTE' AND e.periodo_imputacion=mes AND sede IN(e.id_sucursal_origen,e.id_sucursal_responsable)
       AND public.f_private_compensacion_equipo_visible(ctx,e.id_colaborador_beneficiario,
         (e.fecha_evento AT TIME ZONE 'America/Lima')::date,false)
       AND e.id_colaborador_responsable IS DISTINCT FROM col
       AND e.id_colaborador_beneficiario IS DISTINCT FROM col AND e.id_usuario_registra IS DISTINCT FROM (ctx->>'id_usuario')::bigint
       AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario
         WHERE c.id=e.id_colaborador_beneficiario AND u.id_rol=4)
       AND t.categoria IN('LLAMADA','CALIFICACION','TARJETA_TERCERO','PENALIDAD','AUDITORIA_PAGO','OTRO')),
   'correcciones',(SELECT count(*) FROM public.tb_asistencia_solicitud s JOIN public.tb_asistencia_jornada j ON j.id=s.id_jornada
     JOIN public.tb_compensacion_asignacion a ON a.id=j.id_asignacion
     WHERE public.f_private_compensacion_equipo_visible(ctx,a.id_colaborador,j.fecha,false)
       AND s.id_usuario_solicita IS DISTINCT FROM (ctx->>'id_usuario')::bigint AND s.estado_solicitud='PENDIENTE' AND j.fecha>=mes AND j.fecha<mes+interval '1 month'),
   'incidencias_propias',(SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
     WHERE e.id_colaborador_responsable=col AND e.periodo_imputacion=mes AND e.estado_evento='PENDIENTE' AND t.categoria IN('PENALIDAD','AUDITORIA_PAGO')));
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liderazgo_equipo(date,bigint,date) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_liderazgo_seguimiento(date,bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_atc_innovacion_registrar(date,text,text,uuid,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_atc_innovacion_registrar(date,text,text,uuid,boolean) TO authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date) TO authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_storage(character varying,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_private_compensacion_tiktok_storage(character varying,text) TO authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_liderazgo_equipo','f_private_compensacion_liderazgo_seguimiento','f_post_compensacion_atc_innovacion_registrar','f_get_compensacion_tiktok_clientes','f_private_compensacion_tiktok_storage','f_get_compensacion_jefatura')
ORDER BY n.nspname,p.proname;
