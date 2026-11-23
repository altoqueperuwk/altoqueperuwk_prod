-- Mis Bonos y Descuentos: lectura propia ATC, Jefe y Facturacion (rol 5).
-- Dependencias: 19,20,30,55,57,58. Contexto MIS_BONOS habilitado para rol 5 por Main.
-- No altera tablas, no calcula/persiste liquidaciones, no aprueba ni paga eventos.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_mis_bonos_catalogo()
RETURNS TABLE(codigo text,concepto text,tipo text,fuentes text[])
LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
 VALUES
 ('BONO_PUNTUALIDAD','Bono Puntualidad y Disciplina','BONO',ARRAY['BONO_PUNTUALIDAD']),
 ('BONO_COLABORADOR_MES','Bono Colaborador del Mes','BONO',ARRAY['BONO_COLABORADOR_ATENCIONES','BONO_COLABORADOR_CALIFICACIONES']),
 ('BONO_INNOVACION','Bono por Propuesta de Innovación','BONO',ARRAY['BONO_INNOVACION']),
 ('BONO_SEGURIDAD_TARJETA','Seguridad Tarjeta','BONO',ARRAY['BONO_SEGURIDAD_TARJETA']),
 ('BONO_META_AREA','Meta de Área','BONO',ARRAY['BONO_META_AREA','BONO_META_SEDE']),
 ('COMISION_REGISTRO_EFECTIVIZACION','Registro Nuevo y Efectivización','COMISION',ARRAY['COMISION_REGISTRO_EFECTIVIZACION']),
 ('COMISION_CALIFICACION_PRESENCIAL','Atención Presencial Calificada','COMISION',ARRAY['COMISION_CALIFICACION_PRESENCIAL','BONO_REGISTRO_PRESENCIAL']),
 ('COMISION_REFERIDO','Referido','COMISION',ARRAY['COMISION_REFERIDO']),
 ('COMISION_LLAMADA','Llamada / Contacto','COMISION',ARRAY['COMISION_LLAMADA']),
 ('COMISION_TIKTOK_LIVE','TIKTOK LIVE','COMISION',ARRAY['COMISION_TIKTOK_LIVE']),
 ('PENALIDAD_TARDANZA','Tardanza','DESCUENTO',ARRAY['PENALIDAD_TARDANZA']),
 ('ATC_ERROR_DATOS','Error de Datos','DESCUENTO',ARRAY['ATC_ERROR_DATOS']),
 ('ATC_ABANDONO_CHAT','Abandono Chat','DESCUENTO',ARRAY['ATC_ABANDONO_CHAT']),
 ('ATC_MAL_FLUJO','Mal Flujo CMR / Safety','DESCUENTO',ARRAY['ATC_MAL_FLUJO']),
 ('ATC_PROCESO_AIRE','Dejar Conversación / Proceso al Aire','DESCUENTO',ARRAY['ATC_PROCESO_AIRE']),
 ('ATC_ERROR_REGISTRO','Error en Registro Manual o Código','DESCUENTO',ARRAY['ATC_ERROR_REGISTRO']),
 ('ATC_UNIFORME','Falta de Uniforme Completo','DESCUENTO',ARRAY['ATC_UNIFORME']),
 ('ATC_INDISCIPLINA','Indisciplina Recurrente Activa','DESCUENTO',ARRAY['ATC_INDISCIPLINA']);
$$;

-- Sobrecarga interna: la firma sin argumentos conserva exactamente el catalogo
-- ATC. El rol proviene de la sesion validada, nunca de un parametro de las RPC.
-- ESQUEMA 12 p.3: clasificacion de conceptos, sin tarifas ni calculos nuevos.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_mis_bonos_catalogo(p_id_rol bigint)
RETURNS TABLE(codigo text,concepto text,tipo text,fuentes text[])
LANGUAGE sql IMMUTABLE SET search_path=pg_catalog,public AS $$
 SELECT ca.* FROM public.f_private_compensacion_mis_bonos_catalogo() ca WHERE p_id_rol=4
 UNION ALL
 SELECT j.* FROM (VALUES
 ('BONO_PUNTUALIDAD','Bono Puntualidad y Disciplina','BONO',ARRAY['BONO_PUNTUALIDAD']),
 ('BONO_META_SEDE','Bono por Meta de Sede (SafetyPay)','BONO',ARRAY['BONO_META_SEDE']),
 ('BONO_INNOVACION','Bono por Aporte e Innovación Operativa (Extra)','BONO',ARRAY['BONO_INNOVACION']),
 ('BONO_REGISTRO_PRESENCIAL','Atención / Registro Presencial','BONO',ARRAY['BONO_REGISTRO_PRESENCIAL']),
 ('BONO_LIDERAZGO','Bono Liderazgo','BONO',ARRAY['BONO_LIDERAZGO']),
 ('COMISION_REGISTRO_EFECTIVIZACION','Registro Nuevo y Efectivización','COMISION',ARRAY['COMISION_REGISTRO_EFECTIVIZACION']),
 ('COMISION_CALIFICACION_PRESENCIAL','Atención Presencial Calificada','COMISION',ARRAY['COMISION_CALIFICACION_PRESENCIAL']),
 ('COMISION_AUDITORIA_ACTIVA','Comisión de Auditoría Activa (Caza-Errores)','COMISION',ARRAY['COMISION_AUDITORIA_ACTIVA','BONO_REPORTE_INCIDENCIA']),
 ('COMISION_LLAMADA','Llamada / Contacto','COMISION',ARRAY['COMISION_LLAMADA']),
 ('COMISION_REFERIDO','Referido','COMISION',ARRAY['COMISION_REFERIDO']),
 ('COMISION_TIKTOK_LIVE','TIKTOK LIVE','COMISION',ARRAY['COMISION_TIKTOK_LIVE']),
 ('PENALIDAD_TARDANZA','Tardanza','DESCUENTO',ARRAY['PENALIDAD_TARDANZA']),
 ('JEFE_ERROR_SUPERVISION','Error Supervisión','DESCUENTO',ARRAY['JEFE_ERROR_SUPERVISION']),
 ('JEFE_ABANDONO_SOLIDARIO','Abandono Chat (Solidario)','DESCUENTO',ARRAY['JEFE_ABANDONO_SOLIDARIO']),
 ('JEFE_QUEJA_TARDIA','Queja Tardía / Omisión de Reporte','DESCUENTO',ARRAY['JEFE_QUEJA_TARDIA']),
 ('JEFE_UNIFORME','Falta de Uniforme (Jefatura)','DESCUENTO',ARRAY['JEFE_UNIFORME']),
 ('JEFE_ERROR_CUADRO','Error en Cuadro de Comisiones','DESCUENTO',ARRAY['JEFE_ERROR_CUADRO']),
 ('JEFE_INDISCIPLINA','Indisciplina Recurrente Activa','DESCUENTO',ARRAY['JEFE_INDISCIPLINA'])
 ) j(codigo,concepto,tipo,fuentes) WHERE p_id_rol=3
 UNION ALL
 -- ESQUEMA 12 p.4: solo clasificacion. Importes y condiciones provienen del motor.
 SELECT f.* FROM (VALUES
 ('BONO_PUNTUALIDAD','Bono Puntualidad y Disciplina','BONO',ARRAY['BONO_PUNTUALIDAD']),
 ('BONO_DETECCION_ERROR_PAGO','Detección de Error de Monto o Cuenta Antes / Después del Pago','BONO',ARRAY['BONO_DETECCION_ERROR_PAGO']),
 ('BONO_OPERACION_EXTRA','Operación Real No Registrada por Tienda / Pagos','BONO',ARRAY['BONO_OPERACION_EXTRA']),
 ('BONO_INNOVACION','Bono por Propuesta de Innovación','BONO',ARRAY['BONO_INNOVACION']),
 ('COMISION_REFERIDO','Referido','COMISION',ARRAY['COMISION_REFERIDO']),
 ('PENALIDAD_TARDANZA','Tardanza','DESCUENTO',ARRAY['PENALIDAD_TARDANZA']),
 ('FAC_ERROR_SOLUCION','Error con Solución','DESCUENTO',ARRAY['FAC_ERROR_SOLUCION']),
 ('FAC_ERROR_SIN_SOLUCION','Error sin Solución','DESCUENTO',ARRAY['FAC_ERROR_SIN_SOLUCION']),
 ('FAC_UNIFORME','Falta de Uniforme Completo','DESCUENTO',ARRAY['FAC_UNIFORME']),
 ('FAC_INDISCIPLINA','Indisciplina Recurrente Activa','DESCUENTO',ARRAY['FAC_INDISCIPLINA'])
 ) f(codigo,concepto,tipo,fuentes) WHERE p_id_rol=5;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_mis_bonos_datos(p_mes date,p_vista text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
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
 IF ctx->>'alcance' IS DISTINCT FROM 'PROPIO' OR col IS NULL OR rol IS NULL OR rol NOT IN(3,4,5)
 THEN RAISE EXCEPTION 'Consulta exclusiva del perfil personal ATC, Jefe o Facturacion'; END IF;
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
 IF p_mes IS NULL OR p_vista IS NULL OR p_vista NOT IN('SEGUIMIENTO','LIQUIDADO') THEN RAISE EXCEPTION 'Periodo o vista invalida'; END IF;
 mes:=date_trunc('month',p_mes)::date;
 SELECT id INTO periodo FROM public.tb_compensacion_periodo WHERE tb_compensacion_periodo.periodo=mes;
 SELECT id INTO liquidacion FROM public.tb_compensacion_liquidacion l WHERE l.id_periodo=periodo AND l.id_colaborador=col
   AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA');
 IF p_vista='SEGUIMIENTO' AND periodo IS NOT NULL THEN
   -- 73/74 y 75 son dependencias opcionales del cache privado mensual.
   -- Detectar 75 conserva instalaciones legacy; los filtros NO integran su clave.
   IF to_regprocedure('public.f_private_compensacion_seguimiento_consultar(bigint,bigint)') IS NOT NULL THEN
     EXECUTE 'SELECT public.f_private_compensacion_seguimiento_consultar($1,$2)' INTO simulacion USING periodo,col;
   ELSE
     simulacion:=public.f_private_compensacion_liquidacion_simular(periodo,col);
   END IF;
   lineas:=coalesce(simulacion->'detalles','[]');
 ELSIF p_vista='LIQUIDADO' AND liquidacion IS NOT NULL THEN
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
     CASE WHEN rol=5 OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN ca.concepto
       ELSE coalesce(nullif(ev.titulo,''),j->>'concepto_nombre',ca.concepto) END descripcion,
     coalesce(j->>'estado','PROVISIONAL') estado,coalesce((j->>'cantidad')::numeric,1) cantidad,
     (j->>'importe')::numeric importe,false pendiente,j->>'tipo_origen' origen,
     CASE WHEN rol=5 OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'dni_cliente',j->'datos_origen'->>'documento') END documento,
     CASE WHEN rol=5 OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'nombre_cliente',j->'datos_origen'->>'nombre') END cliente,
     CASE WHEN rol=5 OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'codigo_operacion',j->'datos_origen'->>'codigo',j->>'id_operacion') END operacion
   FROM jsonb_array_elements(lineas) j
   LEFT JOIN public.tb_compensacion_evento ev ON ev.id=nullif(j->>'id_evento','')::bigint
   LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=coalesce(nullif(j->'datos_origen'->>'id_penalidad_tipo','')::bigint,ev.id_penalidad_tipo)
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON
     CASE WHEN j->>'naturaleza'='DESCUENTO' AND pt.codigo IS NOT NULL THEN pt.codigo ELSE j->>'concepto_codigo' END=ANY(ca.fuentes)
   WHERE j->>'categoria'<>'SUELDO'
 ), pendientes_evento AS (
   SELECT ca.codigo,co.codigo concepto_origen,ev.fecha_evento::text fecha_filtro,'EVENTO_PENDIENTE:'||ev.id clave,ev.fecha_evento::text fecha,
     CASE WHEN rol IN(3,5) THEN ca.concepto ELSE coalesce(nullif(ev.titulo,''),ca.concepto) END descripcion,ev.estado_evento::text estado,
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
   FROM public.f_private_compensacion_tiktok_clientes(col) t WHERE p_vista='SEGUIMIENTO' AND rol IN(3,4)
     AND t->>'estado' IN('ESPERANDO_OPERACION','OPERACION_PENDIENTE')
     AND date_trunc('month',(t->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date=mes
 ), pendientes_cliente AS (
   SELECT 'COMISION_REGISTRO_EFECTIVIZACION'::text codigo,'COMISION_REGISTRO_EFECTIVIZACION'::text concepto_origen,c.fecha_registro::text fecha_filtro,'CLIENTE_PENDIENTE:'||c.id clave,c.fecha_registro::text fecha,
     'Registro de cliente nuevo'::text descripcion,'ESPERANDO_OPERACION'::text estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'CLIENTE'::text origen,c.numero_documento::text documento,c.nombre::text cliente,NULL::text operacion
   FROM public.tb_cliente c WHERE p_vista='SEGUIMIENTO' AND c.id_usuario=usuario AND rol IN(3,4)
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
 ), todas AS(SELECT * FROM confirmadas UNION ALL SELECT * FROM pendientes_evento UNION ALL SELECT * FROM pendientes_auditoria UNION ALL SELECT * FROM pendientes_tiktok UNION ALL SELECT * FROM pendientes_cliente)
 SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY codigo,clave),'[]') INTO registros FROM todas t;
 -- Proyectar campos operativos, nunca devolver simulacion, datos_origen,
 -- miembros de liderazgo, tramos, sueldos ni snapshots completos al navegador.
 RETURN jsonb_build_object('registros',registros,'perfil_rol',rol,'periodo',mes,'vista',p_vista,'periodo_disponible',periodo IS NOT NULL,
   'liquidacion_disponible',liquidacion IS NOT NULL,'advertencias',CASE WHEN rol IN(3,5) THEN
     (SELECT coalesce(jsonb_agg(jsonb_build_object('codigo',b->>'codigo','mensaje',
       CASE WHEN rol=5 THEN 'El motor tiene una observacion en el periodo propio.' ELSE b->>'mensaje' END)),'[]')
      FROM jsonb_array_elements(coalesce(simulacion->'bloqueos','[]')) b)
     ELSE coalesce(simulacion->'bloqueos','[]') END);
END;
$$;

-- Filtra antes de agregar/paginar. No usa aprobacion como fecha economica.
-- Las lineas mensuales sin fecha diaria se conservan solo para el mes completo.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_dashboard_filtrar(
 p_datos jsonb,p_mes date,p_estado text DEFAULT NULL,p_desde date DEFAULT NULL,p_hasta date DEFAULT NULL,p_criterio text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog SET timezone='America/Lima' AS $$
DECLARE mes date:=date_trunc('month',p_mes)::date; fin date; desde date; hasta date; registros jsonb;
BEGIN
 fin:=(mes+interval '1 month')::date;
 IF p_desde>p_hasta THEN RAISE EXCEPTION 'Desde no puede ser posterior a Hasta'; END IF;
 IF p_estado IS NOT NULL AND p_estado NOT IN('PENDIENTE','PROVISIONAL','HABILITADO','APROBADA','PAGO_PARCIAL','PAGADA','ESPERANDO_OPERACION','OPERACION_PENDIENTE')
 THEN RAISE EXCEPTION 'Estado de origen invalido'; END IF;
 IF p_criterio IS NOT NULL AND p_criterio NOT IN('ATENCIONES','CALIFICACIONES') THEN RAISE EXCEPTION 'Criterio invalido'; END IF;
 desde:=greatest(mes,coalesce(p_desde,mes)); hasta:=least(fin,coalesce(p_hasta+1,fin));
 SELECT coalesce(jsonb_agg(r ORDER BY r->>'codigo',r->>'clave'),'[]') INTO registros
 FROM jsonb_array_elements(p_datos->'registros') r
 WHERE (p_estado IS NULL OR r->>'estado'=p_estado)
   AND (p_criterio IS NULL OR (r->>'codigo'='BONO_COLABORADOR_MES' AND r->>'concepto_origen'=
     CASE p_criterio WHEN 'ATENCIONES' THEN 'BONO_COLABORADOR_ATENCIONES' ELSE 'BONO_COLABORADOR_CALIFICACIONES' END))
   AND ((p_desde IS NULL AND p_hasta IS NULL) OR (desde<hasta
   AND (CASE WHEN nullif(r->>'fecha_filtro','') IS NULL THEN desde=mes AND hasta=fin
     WHEN length(r->>'fecha_filtro')=10 THEN (r->>'fecha_filtro')::date>=desde AND (r->>'fecha_filtro')::date<hasta
     ELSE (r->>'fecha_filtro')::timestamptz>=(desde::timestamp AT TIME ZONE 'America/Lima')
       AND (r->>'fecha_filtro')::timestamptz<(hasta::timestamp AT TIME ZONE 'America/Lima') END)));
 RETURN p_datos||jsonb_build_object('registros',registros,'filtros',jsonb_build_object(
   'estado',p_estado,'desde',desde,'hasta_exclusivo',hasta,'criterio',p_criterio,'zona','America/Lima'),
   'nota_fechas','Rango intersectado con el mes de imputación en Lima. Líneas sin fecha diaria verificable solo se incluyen al consultar el mes completo.');
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_mis_bonos_descuentos(
 p_mes date,p_vista text,p_tipo text,p_concepto text,p_pagina integer,p_tamano integer,
 p_estado text,p_desde date,p_hasta date,p_criterio text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE datos jsonb; resultado jsonb; disponible boolean;
BEGIN
 IF p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100)
   OR (p_tipo IS NOT NULL AND p_tipo NOT IN('BONO','COMISION','DESCUENTO')) THEN RAISE EXCEPTION 'Filtro o paginacion invalida'; END IF;
 datos:=public.f_private_compensacion_dashboard_filtrar(
   public.f_private_compensacion_mis_bonos_datos(p_mes,p_vista),p_mes,p_estado,p_desde,p_hasta,p_criterio);
 disponible:=(datos->>'periodo_disponible')::boolean AND (p_vista='SEGUIMIENTO' OR (datos->>'liquidacion_disponible')::boolean);
 IF p_concepto IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint) WHERE codigo=p_concepto)
 THEN RAISE EXCEPTION 'Concepto invalido'; END IF;
 WITH filas AS (
   SELECT ca.codigo,ca.concepto,ca.tipo,coalesce(sum((r->>'cantidad')::numeric) FILTER(WHERE NOT (r->>'pendiente')::boolean),0) cantidad,
     count(*) FILTER(WHERE (r->>'pendiente')::boolean) pendientes,
     CASE WHEN (datos->>'periodo_disponible')::boolean AND (p_vista='SEGUIMIENTO' OR (datos->>'liquidacion_disponible')::boolean)
       THEN CASE WHEN count(*) FILTER(WHERE (r->>'pendiente')::boolean)>0 AND count(*) FILTER(WHERE NOT (r->>'pendiente')::boolean)=0 THEN NULL ELSE coalesce(sum((r->>'importe')::numeric) FILTER(WHERE NOT (r->>'pendiente')::boolean),0) END END importe
   FROM public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint) ca LEFT JOIN jsonb_array_elements(datos->'registros') r ON r->>'codigo'=ca.codigo
   WHERE (p_tipo IS NULL OR ca.tipo=p_tipo) AND (p_concepto IS NULL OR ca.codigo=p_concepto)
     AND (p_criterio IS NULL OR ca.codigo='BONO_COLABORADOR_MES')
     AND ((p_estado IS NULL AND p_desde IS NULL AND p_hasta IS NULL AND p_criterio IS NULL) OR r IS NOT NULL)
   GROUP BY ca.codigo,ca.concepto,ca.tipo
 ), pagina AS(SELECT * FROM filas ORDER BY tipo,codigo LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY tipo,codigo) FROM pagina p),'[]'),
   'total',(SELECT count(*) FROM filas),'pagina',p_pagina,'tamano_pagina',p_tamano,
   'total_paginas',ceil((SELECT count(*) FROM filas)::numeric/p_tamano),
   'conceptos',(SELECT jsonb_agg(jsonb_build_object('codigo',codigo,'concepto',concepto,'tipo',tipo) ORDER BY concepto) FROM public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint)),
   'kpis',(SELECT jsonb_build_object('bonos',CASE WHEN disponible THEN coalesce(sum(importe) FILTER(WHERE tipo='BONO'),0) END,'comisiones',CASE WHEN disponible THEN coalesce(sum(importe) FILTER(WHERE tipo='COMISION'),0) END,
     'descuentos',CASE WHEN disponible THEN coalesce(sum(importe) FILTER(WHERE tipo='DESCUENTO'),0) END,'neto',CASE WHEN disponible THEN coalesce(sum(CASE WHEN tipo='DESCUENTO' THEN -importe ELSE importe END),0) END,'pendientes',coalesce(sum(pendientes),0)) FROM filas)) INTO resultado;
 RETURN (datos-ARRAY['registros','perfil_rol'])||resultado||jsonb_build_object('disponible',(datos->>'periodo_disponible')::boolean AND (p_vista='SEGUIMIENTO' OR (datos->>'liquidacion_disponible')::boolean),'aviso',CASE WHEN NOT (datos->>'periodo_disponible')::boolean THEN 'No existe un periodo configurado para este mes.' WHEN p_vista='LIQUIDADO' AND NOT (datos->>'liquidacion_disponible')::boolean THEN 'Aún no existe una liquidación vigente aprobada para este periodo.' WHEN p_vista='SEGUIMIENTO' THEN 'Importes provisionales del motor de preliquidación. Los registros pendientes no generan importes; esta vista no acredita un pago.' || CASE WHEN jsonb_array_length(coalesce(datos->'advertencias','[]'))>0 THEN ' El motor tiene observaciones: '||(SELECT string_agg(b->>'mensaje','; ') FROM jsonb_array_elements(datos->'advertencias') b) ELSE '' END END);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_mis_bonos_descuentos_detalle(
 p_mes date,p_vista text,p_concepto text,p_pagina integer,p_tamano integer,
 p_estado text,p_desde date,p_hasta date,p_criterio text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE datos jsonb; resultado jsonb; nombre text;
BEGIN
 IF p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Paginacion invalida'; END IF;
 datos:=public.f_private_compensacion_dashboard_filtrar(
   public.f_private_compensacion_mis_bonos_datos(p_mes,p_vista),p_mes,p_estado,p_desde,p_hasta,p_criterio);
 SELECT concepto INTO nombre FROM public.f_private_compensacion_mis_bonos_catalogo((datos->>'perfil_rol')::bigint) WHERE codigo=p_concepto;
 IF nombre IS NULL THEN RAISE EXCEPTION 'Concepto invalido'; END IF;
 WITH filas AS(SELECT r||jsonb_build_object('id',r->>'clave') r FROM jsonb_array_elements(datos->'registros') r WHERE r->>'codigo'=p_concepto),
 pagina AS(SELECT r FROM filas ORDER BY r->>'fecha' DESC,r->>'clave' LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(r ORDER BY r->>'fecha' DESC,r->>'clave') FROM pagina),'[]'),
   'total',(SELECT count(*) FROM filas),'pagina',p_pagina,'tamano_pagina',p_tamano,'total_paginas',ceil((SELECT count(*) FROM filas)::numeric/p_tamano),
   'codigo',p_concepto,'concepto',nombre) INTO resultado;
 RETURN (datos-ARRAY['registros','perfil_rol'])||resultado;
END;
$$;
-- Wrappers legacy: conservan firmas, defaults y OID. La firma extendida requiere
-- TODOS sus argumentos, sin defaults: ninguna llamada corta puede ser ambigua.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_mis_bonos_descuentos(
 p_mes date,p_vista text DEFAULT 'SEGUIMIENTO',p_tipo text DEFAULT NULL,p_concepto text DEFAULT NULL,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
 SELECT public.f_get_compensacion_mis_bonos_descuentos(p_mes,p_vista,p_tipo,p_concepto,p_pagina,p_tamano,
   NULL::text,NULL::date,NULL::date,NULL::text);
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_mis_bonos_descuentos_detalle(
 p_mes date,p_vista text,p_concepto text,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
 SELECT public.f_get_compensacion_mis_bonos_descuentos_detalle(p_mes,p_vista,p_concepto,p_pagina,p_tamano,
   NULL::text,NULL::date,NULL::date,NULL::text);
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_mis_bonos_catalogo(),public.f_private_compensacion_mis_bonos_catalogo(bigint),public.f_private_compensacion_mis_bonos_datos(date,text),public.f_private_compensacion_dashboard_filtrar(jsonb,date,text,date,date,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_mis_bonos_descuentos(date,text,text,text,integer,integer,text,date,date,text),public.f_get_compensacion_mis_bonos_descuentos_detalle(date,text,text,integer,integer,text,date,date,text) ,public.f_get_compensacion_mis_bonos_descuentos(date,text,text,text,integer,integer),public.f_get_compensacion_mis_bonos_descuentos_detalle(date,text,text,integer,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_mis_bonos_descuentos(date,text,text,text,integer,integer,text,date,date,text),public.f_get_compensacion_mis_bonos_descuentos_detalle(date,text,text,integer,integer,text,date,date,text) ,public.f_get_compensacion_mis_bonos_descuentos(date,text,text,text,integer,integer),public.f_get_compensacion_mis_bonos_descuentos_detalle(date,text,text,integer,integer) TO authenticated;
NOTIFY pgrst,'reload schema';

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_mis_bonos_datos','f_private_compensacion_dashboard_filtrar',
 'f_get_compensacion_mis_bonos_descuentos','f_get_compensacion_mis_bonos_descuentos_detalle')
ORDER BY n.nspname,p.proname;
