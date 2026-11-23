-- 107. Periodo mensual automatico de Compensaciones.
-- Requisito estructural: aplicar SOLO los dos bloques de evolucion (107) de SQL19,
-- ubicados debajo de tb_compensacion_periodo y tb_compensacion_periodo_his.
-- No reinstalar SQL19 completo ni ejecutar los DROP informativos del final.
-- SQL93 y SQL98 son las versiones base de los contratos preservados aqui.
-- No calcula, aprueba, paga, cierra, reabre ni modifica periodos existentes.
BEGIN;
DO $requisitos$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid='public.tb_compensacion_periodo'::regclass
                 AND attname='apertura_automatica' AND NOT attisdropped)
     OR NOT EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid='public.tb_compensacion_periodo_his'::regclass
                    AND attname='apertura_automatica' AND NOT attisdropped) THEN
    RAISE EXCEPTION 'Aplicar primero los dos bloques de evolucion (107) de SQL19';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname='pg_cron') THEN
    RAISE EXCEPTION 'Se requiere pg_cron habilitado para preparar el periodo sin usuarios conectados';
  END IF;
END;
$requisitos$;

-- INICIO FUNCIONES 107
CREATE OR REPLACE FUNCTION public.f_private_compensacion_periodo_actual_asegurar()
RETURNS bigint LANGUAGE plpgsql VOLATILE SECURITY DEFINER
SET search_path=pg_catalog,public AS $periodo$
DECLARE
  v_mes date := date_trunc('month', statement_timestamp() AT TIME ZONE 'America/Lima')::date;
  v_id bigint;
BEGIN
  SELECT id INTO v_id FROM public.tb_compensacion_periodo WHERE periodo=v_mes;
  IF v_id IS NOT NULL THEN RETURN v_id; END IF;
  INSERT INTO public.tb_compensacion_periodo
    (periodo,nombre,fecha_inicio,fecha_fin,zona_horaria,estado_periodo,numero_calculo,
     id_usuario_abre,id_usuario_actualiza,apertura_automatica)
  VALUES (v_mes,to_char(v_mes,'YYYY-MM'),v_mes,(v_mes+interval '1 month - 1 day')::date,
          'America/Lima','ABIERTO',0,NULL,NULL,true)
  ON CONFLICT (periodo) DO NOTHING RETURNING id INTO v_id;
  IF v_id IS NULL THEN
    SELECT id INTO v_id FROM public.tb_compensacion_periodo WHERE periodo=v_mes;
  END IF;
  RETURN v_id;
END;
$periodo$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_periodo_actual_asegurar() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_periodo(
  p_id bigint DEFAULT NULL,
  p_periodo_desde date DEFAULT NULL,
  p_periodo_hasta date DEFAULT NULL,
  p_estado_periodo character varying DEFAULT NULL
)
RETURNS SETOF jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'LIQUIDACIONES',
    'CONSULTAR'
  );
  v_alcance := v_contexto ->> 'alcance';
  PERFORM public.f_private_compensacion_periodo_actual_asegurar();

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', pe.id,
    'periodo', pe.periodo,
    'nombre', pe.nombre,
    'fecha_inicio', pe.fecha_inicio,
    'fecha_fin', pe.fecha_fin,
    'zona_horaria', pe.zona_horaria,
    'estado_periodo', pe.estado_periodo,
    'numero_calculo', pe.numero_calculo,
    'fecha_apertura', pe.fecha_apertura,
    'fecha_aprobacion', pe.fecha_aprobacion,
    'fecha_cierre', pe.fecha_cierre,
    'id_usuario_abre', pe.id_usuario_abre,
    'apertura_automatica', pe.apertura_automatica,
    'id_usuario_actualiza', pe.id_usuario_actualiza,
    'fecha_actualizacion', pe.fecha_actualizacion,
    'total_liquidaciones', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COUNT(*)
        FROM public.tb_compensacion_liquidacion l
        WHERE l.id_periodo = pe.id
          AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA')
      )
      ELSE NULL
    END,
    'liquidaciones_pendientes', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COUNT(*)
        FROM public.tb_compensacion_liquidacion l
        WHERE l.id_periodo = pe.id
          AND l.estado_liquidacion IN (
            'BORRADOR', 'CALCULADA', 'OBSERVADA', 'APROBADA', 'PAGO_PARCIAL'
          )
      )
      ELSE NULL
    END,
    'total_pagar', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COALESCE(SUM(l.total_pagar), 0)
        FROM public.tb_compensacion_liquidacion l
        WHERE l.id_periodo = pe.id
          AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA')
      )
      ELSE NULL
    END,
    'total_pagado', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COALESCE(SUM(l.total_pagado), 0)
        FROM public.tb_compensacion_liquidacion l
        WHERE l.id_periodo = pe.id
          AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA')
      )
      ELSE NULL
    END,
    'solicitudes_asistencia_pendientes', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COUNT(*)
        FROM public.tb_asistencia_solicitud sa
        JOIN public.tb_asistencia_jornada aj ON aj.id = sa.id_jornada
        WHERE aj.fecha BETWEEN pe.fecha_inicio AND pe.fecha_fin
          AND sa.estado_solicitud = 'PENDIENTE'
      )
      ELSE NULL
    END,
    'eventos_pendientes', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COUNT(*)
        FROM public.tb_compensacion_evento ev
        WHERE ev.fecha_evento::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
          AND ev.estado_evento = 'PENDIENTE'
      )
      ELSE NULL
    END,
    'tiene_cierre_vigente', EXISTS (
      SELECT 1
      FROM public.tb_compensacion_cierre ci
      WHERE ci.id_periodo = pe.id
        AND ci.estado_cierre = 'VIGENTE'
    )
  )
  FROM public.tb_compensacion_periodo pe
  WHERE (p_id IS NULL OR pe.id = p_id)
    AND (
      p_periodo_desde IS NULL
      OR pe.periodo >= date_trunc('month', p_periodo_desde)::date
    )
    AND (
      p_periodo_hasta IS NULL
      OR pe.periodo <= date_trunc('month', p_periodo_hasta)::date
    )
    AND (
      p_estado_periodo IS NULL
      OR pe.estado_periodo = UPPER(TRIM(p_estado_periodo))
    )
  ORDER BY pe.periodo DESC, pe.id DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_mis_bonos_datos(p_mes date, p_vista text)
 RETURNS jsonb
 LANGUAGE plpgsql
 VOLATILE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; col bigint; usuario bigint; rol bigint; mes date; periodo bigint; liquidacion bigint;
 lineas jsonb:='[]'; registros jsonb; simulacion jsonb:='{}';
BEGIN
 ctx:=public.f_private_compensacion_contexto('MIS_BONOS','CONSULTAR');
 col:=nullif(ctx->>'id_colaborador','')::bigint;usuario:=nullif(ctx->>'id_usuario','')::bigint;
 SELECT u.id_rol INTO rol FROM public.tb_usuario u
   JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
   JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
   JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
   WHERE u.id=usuario AND u.auth_user_id=auth.uid() AND c.id=col AND NOT coalesce(u.flag_super_admin,false);
 IF ctx->>'alcance' IS DISTINCT FROM 'PROPIO' OR col IS NULL OR rol IS NULL OR rol NOT IN(2,3,4,5,6)
 THEN RAISE EXCEPTION 'Consulta exclusiva de un perfil personal de Compensaciones'; END IF;
 -- El rol de Facturacion no habilita administracion ni sustituye el cargo vigente.
 IF rol=5 AND (coalesce((ctx->>'es_admin')::boolean,false)
   OR coalesce((ctx->>'es_super_admin')::boolean,false) OR NOT EXISTS(
   SELECT 1 FROM public.tb_compensacion_asignacion a
   JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
   JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='FACTURACION'
   JOIN public.tb_estado ect ON ect.id=ca.id_estado AND upper(btrim(ect.nombre))='ACTIVO'
   WHERE a.id_colaborador=col AND (now() AT TIME ZONE 'America/Lima')::date
     BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)))
 THEN RAISE EXCEPTION 'Facturacion requiere cargo activo y vigente sin administracion'; END IF;
 IF rol=2 THEN PERFORM public.f_private_compensacion_pagos_perfil(col); END IF;
 IF rol=6 THEN PERFORM public.f_private_compensacion_marketing_perfil(col); END IF;
 IF p_mes IS NULL OR p_vista IS NULL OR p_vista NOT IN('SEGUIMIENTO','LIQUIDADO') THEN RAISE EXCEPTION 'Periodo o vista invalida'; END IF;
 mes:=date_trunc('month',p_mes)::date;
 PERFORM public.f_private_compensacion_periodo_actual_asegurar();
 SELECT id INTO periodo FROM public.tb_compensacion_periodo WHERE tb_compensacion_periodo.periodo=mes;
 SELECT id INTO liquidacion FROM public.tb_compensacion_liquidacion l WHERE l.id_periodo=periodo AND l.id_colaborador=col
   AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA');
 IF p_vista='SEGUIMIENTO' AND periodo IS NOT NULL AND NOT (rol IN(2,5,6) AND liquidacion IS NOT NULL) THEN
   -- 73/74 y 75 son dependencias opcionales del cache privado mensual.
   -- Detectar 75 conserva instalaciones legacy; los filtros NO integran su clave.
   IF rol NOT IN(2,5,6) AND to_regprocedure('public.f_private_compensacion_seguimiento_consultar(bigint,bigint)') IS NOT NULL THEN
     EXECUTE 'SELECT public.f_private_compensacion_seguimiento_consultar($1,$2)' INTO simulacion USING periodo,col;
   ELSE
     simulacion:=public.f_private_compensacion_liquidacion_simular(periodo,col);
   END IF;
   lineas:=coalesce(simulacion->'detalles','[]');
 ELSIF (p_vista='LIQUIDADO' OR rol IN(2,5,6)) AND liquidacion IS NOT NULL THEN
   SELECT coalesce(jsonb_agg(jsonb_build_object('concepto_codigo',d.concepto_codigo_snapshot,
     'concepto_nombre',d.concepto_nombre_snapshot,'categoria',d.categoria_snapshot,'naturaleza',d.naturaleza_snapshot,
     'clave_origen',d.clave_origen,'id_evento',d.id_evento,'id_operacion',d.id_operacion,
     'tipo_origen',d.tipo_origen,'cantidad',d.cantidad,'importe',d.importe,
     'datos_origen',d.datos_origen_snapshot,'fecha',l.fecha_aprobacion,'estado',l.estado_liquidacion)),'[]')
   INTO lineas FROM public.tb_compensacion_liquidacion_detalle d
   JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion WHERE d.id_liquidacion=liquidacion;
 END IF;
 WITH confirmadas AS (
   SELECT ca.codigo, j->>'concepto_codigo' concepto_origen,
     coalesce(j->'datos_origen'->>'fecha_atribucion',j->'datos_origen'->>'fecha_efectiva',j->'datos_origen'->>'fecha_evento',
       CASE WHEN p_vista='SEGUIMIENTO' THEN ev.fecha_evento::text END) fecha_filtro,
     j->>'clave_origen' clave,
     coalesce(j->'datos_origen'->>'fecha_atribucion',j->'datos_origen'->>'fecha_efectiva',j->'datos_origen'->>'fecha_evento',ev.fecha_evento::text,j->>'fecha',mes::text) fecha,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN ca.concepto
       ELSE coalesce(nullif(ev.titulo,''),j->>'concepto_nombre',ca.concepto) END descripcion,
     coalesce(j->>'estado','PROVISIONAL') estado,coalesce((j->>'cantidad')::numeric,1) cantidad,
     (j->>'importe')::numeric importe,false pendiente,j->>'tipo_origen' origen,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'dni_cliente',j->'datos_origen'->>'documento') END documento,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'nombre_cliente',j->'datos_origen'->>'nombre') END cliente,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'codigo_operacion',j->'datos_origen'->>'codigo',j->>'id_operacion') END operacion
   FROM jsonb_array_elements(lineas) j
   LEFT JOIN public.tb_compensacion_evento ev ON ev.id=nullif(j->>'id_evento','')::bigint
   LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=coalesce(nullif(j->'datos_origen'->>'id_penalidad_tipo','')::bigint,ev.id_penalidad_tipo)
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON
     CASE WHEN j->>'naturaleza'='DESCUENTO' AND pt.codigo IS NOT NULL THEN pt.codigo ELSE j->>'concepto_codigo' END=ANY(ca.fuentes)
   WHERE j->>'categoria'<>'SUELDO'
     AND NOT(rol=5 AND liquidacion IS NULL AND coalesce(ev.estado_evento='APROBADO',false) AND (
       (coalesce(ev.datos->>'flujo','')='FACTURACION_AUDITORIA_V1' AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(ev.id))
       OR (EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo tipo WHERE tipo.id=ev.id_tipo_evento AND tipo.codigo='PROPUESTA_INNOVACION')
         AND NOT public.f_private_compensacion_innovacion_comprobada(ev.id))))
 ), pendientes_evento AS (
   SELECT ca.codigo,co.codigo concepto_origen,ev.fecha_evento::text fecha_filtro,'EVENTO_PENDIENTE:'||ev.id clave,ev.fecha_evento::text fecha,
     CASE WHEN rol IN(2,3,5,6) THEN ca.concepto ELSE coalesce(nullif(ev.titulo,''),ca.concepto) END descripcion,ev.estado_evento::text estado,
     0::numeric cantidad,NULL::numeric importe,true pendiente,'EVENTO'::text origen,
     NULL::text documento,NULL::text cliente,NULL::text operacion
   FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
   LEFT JOIN public.tb_compensacion_concepto co ON co.id=te.id_concepto
   LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON
     (CASE WHEN pt.codigo IS NOT NULL AND ev.id_colaborador_responsable=col THEN pt.codigo ELSE co.codigo END)=ANY(ca.fuentes)
   WHERE p_vista='SEGUIMIENTO' AND ev.estado_evento='PENDIENTE'
     AND CASE WHEN pt.codigo IS NOT NULL THEN ev.id_colaborador_responsable=col ELSE ev.id_colaborador_beneficiario=col END
     AND coalesce(ev.periodo_imputacion,date_trunc('month',ev.fecha_evento AT TIME ZONE 'America/Lima')::date)=mes
     AND ev.datos->>'flujo' IS DISTINCT FROM 'TIKTOK_CLIENTE_NUEVO_7_DIAS'
 ), pendientes_facturacion AS (
   SELECT ca.codigo,co.codigo concepto_origen,ev.fecha_evento::text fecha_filtro,'FACTURACION_REVISION:'||ev.id clave,ev.fecha_evento::text fecha,
     ca.concepto descripcion,CASE WHEN te.codigo='PROPUESTA_INNOVACION' THEN 'EN_IMPLEMENTACION' ELSE 'EN_REVISION' END estado,
     0::numeric cantidad,NULL::numeric importe,true pendiente,'EVENTO'::text origen,NULL::text documento,NULL::text cliente,NULL::text operacion
   FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
   JOIN public.tb_compensacion_concepto co ON co.id=te.id_concepto
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON co.codigo=ANY(ca.fuentes)
   WHERE rol IN(2,5,6) AND liquidacion IS NULL AND p_vista='SEGUIMIENTO' AND ev.estado_evento='APROBADO'
     AND ev.id_colaborador_beneficiario=col AND ev.periodo_imputacion=mes
     AND ((coalesce(ev.datos->>'flujo','')='FACTURACION_AUDITORIA_V1' AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(ev.id))
       OR (te.codigo='PROPUESTA_INNOVACION' AND NOT public.f_private_compensacion_innovacion_comprobada(ev.id)) OR (rol=2 AND NOT public.f_private_compensacion_pagos_evento_vigente(ev.id)) OR (rol=6 AND NOT public.f_private_compensacion_marketing_evento_vigente(ev.id)))
 ), pendientes_auditoria AS (
   -- Un reporte puede descontar al responsable y premiar al reportante. Aqui
   -- solo se cuenta la expectativa propia del jefe, sin importe ni datos ajenos.
   SELECT ca.codigo,co.codigo concepto_origen,ev.fecha_evento::text fecha_filtro,'AUDITORIA_PENDIENTE:'||ev.id clave,ev.fecha_evento::text fecha,
     ca.concepto descripcion,ev.estado_evento::text estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'EVENTO'::text origen,NULL::text documento,NULL::text cliente,NULL::text operacion
   FROM public.tb_compensacion_evento ev
   JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento AND te.categoria IN('PENALIDAD','AUDITORIA_PAGO')
   JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
   JOIN public.tb_compensacion_concepto co ON co.id=pt.id_concepto_bono_reportante
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON co.codigo=ANY(ca.fuentes)
   WHERE rol=3 AND ca.codigo='COMISION_AUDITORIA_ACTIVA' AND p_vista='SEGUIMIENTO'
     AND ev.estado_evento='PENDIENTE' AND ev.id_colaborador_beneficiario=col
     AND ev.id_colaborador_responsable IS DISTINCT FROM col AND pt.monto_bono_reportante>0
     AND coalesce(ev.periodo_imputacion,date_trunc('month',ev.fecha_evento AT TIME ZONE 'America/Lima')::date)=mes
 ), pendientes_tiktok AS (
   SELECT 'COMISION_TIKTOK_LIVE'::text codigo,'COMISION_TIKTOK_LIVE'::text concepto_origen,t->>'fecha_registro' fecha_filtro,'TIKTOK_PENDIENTE:'||(t->>'id') clave,t->>'fecha_registro' fecha,
     'Registro de cliente TikTok Live'::text descripcion,t->>'estado' estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'CLIENTE'::text origen,t->>'documento' documento,t->>'nombre' cliente,t->>'id_operacion' operacion
   FROM public.f_private_compensacion_tiktok_clientes(col) t WHERE p_vista='SEGUIMIENTO' AND rol IN(2,3,4,6)
     AND t->>'estado' IN('ESPERANDO_OPERACION','OPERACION_PENDIENTE')
     AND date_trunc('month',(t->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date=mes
 ), pendientes_cliente AS (
   SELECT 'COMISION_REGISTRO_EFECTIVIZACION'::text codigo,'COMISION_REGISTRO_EFECTIVIZACION'::text concepto_origen,c.fecha_registro::text fecha_filtro,'CLIENTE_PENDIENTE:'||c.id clave,c.fecha_registro::text fecha,
     'Registro de cliente nuevo'::text descripcion,'ESPERANDO_OPERACION'::text estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'CLIENTE'::text origen,c.numero_documento::text documento,c.nombre::text cliente,NULL::text operacion
   FROM public.tb_cliente c WHERE p_vista='SEGUIMIENTO' AND c.id_usuario=usuario AND rol IN(2,3,4)
     AND date_trunc('month',c.fecha_registro AT TIME ZONE 'America/Lima')::date=mes AND now()<=c.fecha_registro+interval '168 hours'
     AND NOT EXISTS(
       -- Acotar por cliente antes de resolver el estado financiero. Sin esta
       -- barrera el plan puede evaluar el helper para operaciones de toda la tabla.
       WITH candidatas AS MATERIALIZED (
         SELECT op.id FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
           AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
       ), estados AS MATERIALIZED (
         SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id) estado FROM candidatas op
       )
       SELECT 1 FROM estados WHERE (estado->>'pagada')::boolean
         AND (estado->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours')
 ), todas AS(SELECT * FROM confirmadas UNION ALL SELECT * FROM pendientes_evento UNION ALL SELECT * FROM pendientes_facturacion UNION ALL SELECT * FROM pendientes_auditoria UNION ALL SELECT * FROM pendientes_tiktok UNION ALL SELECT * FROM pendientes_cliente)
 SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY codigo,clave),'[]') INTO registros FROM todas t;
 -- Proyectar campos operativos, nunca devolver simulacion, datos_origen,
 -- miembros de liderazgo, tramos, sueldos ni snapshots completos al navegador.
 RETURN jsonb_build_object('registros',registros,'perfil_rol',rol,'periodo',mes,'vista',p_vista,'periodo_disponible',periodo IS NOT NULL,
   'liquidacion_disponible',liquidacion IS NOT NULL,
   'estado_liquidacion',(SELECT estado_liquidacion FROM public.tb_compensacion_liquidacion WHERE id=liquidacion),
   'cargo_actual',CASE WHEN rol=2 THEN public.f_private_compensacion_pagos_perfil(col) WHEN rol=6 THEN public.f_private_compensacion_marketing_perfil(col) END,
   'seguimiento_consolidado',rol IN(2,5,6) AND liquidacion IS NOT NULL AND p_vista='SEGUIMIENTO','advertencias',CASE WHEN rol IN(2,3,5,6) THEN
     (SELECT coalesce(jsonb_agg(jsonb_build_object('codigo',b->>'codigo','mensaje',
       CASE WHEN rol=6 AND b->>'codigo'='ASISTENCIA_INCOMPLETA' THEN 'Faltan jornadas de asistencia consolidadas para este periodo.' WHEN rol IN(2,5,6) THEN 'El motor tiene una observacion en el periodo propio.' ELSE b->>'mensaje' END)),'[]')
      FROM jsonb_array_elements(coalesce(simulacion->'bloqueos','[]')) b)
     ELSE coalesce(simulacion->'bloqueos','[]') END);
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_cierre_periodos()
RETURNS SETOF jsonb LANGUAGE plpgsql VOLATILE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
BEGIN
 PERFORM public.f_private_compensacion_contexto('CIERRES','CONSULTAR');
 PERFORM public.f_private_compensacion_periodo_actual_asegurar();
 RETURN QUERY SELECT jsonb_build_object('id',pe.id,'periodo',pe.periodo,'nombre',pe.nombre,
  'fecha_inicio',pe.fecha_inicio,'fecha_fin',pe.fecha_fin,'zona_horaria',pe.zona_horaria,'estado_periodo',pe.estado_periodo,
  'tiene_cierre_vigente',EXISTS(SELECT 1 FROM public.tb_compensacion_cierre ci WHERE ci.id_periodo=pe.id AND ci.estado_cierre='VIGENTE'))
 FROM public.tb_compensacion_periodo pe ORDER BY pe.periodo DESC,pe.id DESC;
END; $$;

-- Las consultas publicas tambien dejan de declararse STABLE: su respaldo puede insertar el mes actual.
ALTER FUNCTION public.f_get_compensacion_mis_bonos_descuentos(date,text,text,text,integer,integer,text,date,date,text) VOLATILE;
ALTER FUNCTION public.f_get_compensacion_mis_bonos_descuentos_detalle(date,text,text,integer,integer,text,date,date,text) VOLATILE;
-- FIN FUNCIONES 107

-- Inicializa el mes vigente al instalar, y recupera automaticamente cualquier mes
-- actual perdido por una limpieza de desarrollo. El reloj siempre es America/Lima.
SELECT public.f_private_compensacion_periodo_actual_asegurar();
-- Cada hora incluye las 00:00 de Lima; el resto permite recuperarse de una interrupcion.
-- El nombre hace que reinstalar actualice el mismo job, sin duplicarlo.
SELECT cron.schedule('compensaciones-periodo-actual', '0 * * * *',
  'SELECT public.f_private_compensacion_periodo_actual_asegurar();');
COMMIT;

-- Consulta informativa exigida por AGENTS.md; NO ejecutar sus resultados al instalar.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_periodo_actual_asegurar',
 'f_get_tb_compensacion_periodo','f_private_compensacion_mis_bonos_datos','f_get_compensacion_cierre_periodos',
 'f_get_compensacion_mis_bonos_descuentos','f_get_compensacion_mis_bonos_descuentos_detalle')
ORDER BY n.nspname,p.proname;
