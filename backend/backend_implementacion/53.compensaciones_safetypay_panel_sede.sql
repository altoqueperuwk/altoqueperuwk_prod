-- SafetyPay: filas propias ATC, sede Jefatura, global administracion.
-- Dependencias: contexto de 20, 23, 43, 47, 48; calidad de 70 ya instalada.
-- No altera tablas ni formulas economicas. Metadata adicional en snapshot existente.
-- Consulta: identidad y alcance provienen exclusivamente de la sesion.
-- PROPIO=ATC, SEDE=Jefatura autorizada, GLOBAL=administracion autorizada.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_safetypay_panel_contexto()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; actor public.tb_usuario%ROWTYPE; col bigint; alcance text;
BEGIN
  ctx:=public.f_private_compensacion_contexto('BONO:META_SEDE_SAFETYPAY','CONSULTAR');
  alcance:=ctx->>'alcance';
  SELECT u.* INTO actor FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE u.id=(ctx->>'id_usuario')::bigint AND u.auth_user_id=auth.uid();
  IF actor.id IS NULL OR NOT coalesce((ctx->>'puede_consultar')::boolean,false)
    OR alcance IS NULL OR alcance NOT IN('PROPIO','SEDE','GLOBAL') THEN
    RAISE EXCEPTION 'Consulta SafetyPay no autorizada'; END IF;
  IF alcance='GLOBAL' THEN
    IF NOT coalesce((ctx->>'es_super_admin')::boolean,false)
      OR NOT coalesce(actor.id_rol=1 OR actor.flag_super_admin,false) THEN
      RAISE EXCEPTION 'Alcance global SafetyPay no autorizado'; END IF;
  ELSE
    IF coalesce(actor.flag_super_admin,false) OR actor.id_rol IS NULL
      OR (alcance='PROPIO' AND actor.id_rol<>4)
      OR (alcance='SEDE' AND (actor.id_rol<>3 OR actor.id_sucursal IS NULL
        OR actor.id_sucursal IS DISTINCT FROM (ctx->>'id_sucursal_alcance')::bigint)) THEN
      RAISE EXCEPTION 'Alcance personal o de sede SafetyPay no autorizado'; END IF;
    SELECT c.id INTO col FROM public.tb_compensacion_colaborador c
      JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE c.id=(ctx->>'id_colaborador')::bigint AND c.id_usuario=actor.id;
    IF col IS NULL OR public.f_private_compensacion_safetypay_usuario() IS DISTINCT FROM actor.id THEN
      RAISE EXCEPTION 'Identidad SafetyPay no autorizada'; END IF;
  END IF;
  RETURN ctx;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_safetypay_filas(p_mes date)
RETURNS TABLE(id bigint, cliente text, documento text, codigo_cliente text, tarjeta text,
  banco text, codigo text, monto numeric, operacion text, colaborador text, fecha timestamptz,
  estado text, duplicado boolean)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; asignacion public.tb_compensacion_asignacion%ROWTYPE;
  inicio date:=date_trunc('month',p_mes)::date; fin date:=(date_trunc('month',p_mes)+interval '1 month')::date;
BEGIN
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  ctx:=public.f_private_compensacion_safetypay_panel_contexto();
  SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE a.id_colaborador=(ctx->>'id_colaborador')::bigint AND (ctx->>'alcance'<>'SEDE' OR a.id_sucursal=(ctx->>'id_sucursal_alcance')::bigint) AND a.fecha_inicio<fin
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=fin-1)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  IF ctx->>'alcance'<>'GLOBAL' AND asignacion.id IS NULL THEN RETURN; END IF;
  RETURN QUERY WITH base AS (
    SELECT op.id,op.nombre_cliente::text cliente,op.dni_cliente::text documento,
      nullif(a.operacion_snapshot#>>'{safetypay,codigo_cliente}','') codigo_cliente,
      -- Solo last4 se propaga al CTE: busqueda, orden y JSON nunca usan el PAN.
      nullif(right(regexp_replace(coalesce(op.numero_tarjeta,''),'[^0-9]','','g'),4),'')::text tarjeta,
      coalesce(nullif(a.operacion_snapshot#>>'{safetypay,banco}',''),nullif(op.nombre_banco_cliente,''),'Sin banco') banco,
      coalesce(op.nombre_comunidad,'Sin codigo')::text codigo,op.monto_deposito_cliente monto,
      op.codigo_operacion_deposito_cliente::text operacion,
      coalesce(c.nombre_completo,op.nombre_usuario,'Sin colaborador')::text colaborador,
      coalesce(op.fecha_deposito_cliente,op.fecha_registro) fecha,
      coalesce(op.nombre_estado,'Pendiente')::text estado
    FROM public.tb_operacion_proceso op
    JOIN public.tb_compensacion_colaborador c ON c.id_usuario=op.id_usuario
    JOIN LATERAL (
      SELECT ax.id_sucursal,ax.id_plan FROM public.tb_compensacion_asignacion ax
      JOIN public.tb_estado ex ON ex.id=ax.id_estado AND upper(btrim(ex.nombre))='ACTIVO'
      WHERE ax.id_colaborador=c.id
        AND ax.fecha_inicio<=(coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date
        AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=(coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date)
      ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1
    ) sede ON (ctx->>'alcance'='GLOBAL' OR sede.id_sucursal=asignacion.id_sucursal)
    LEFT JOIN LATERAL (SELECT atn.operacion_snapshot FROM public.tb_compensacion_atencion atn
      WHERE atn.id_operacion_raiz=op.id ORDER BY (atn.estado='VIGENTE') DESC,atn.id DESC LIMIT 1) a ON true
    WHERE (ctx->>'alcance'<>'PROPIO' OR op.id_usuario=(ctx->>'id_usuario')::bigint)
      AND op.id_operacion_padre IS NULL AND lower(btrim(coalesce(op.ruta_origen,'')))='safetypay'
      AND upper(btrim(coalesce(op.tipo_servicio,'')))='EFECTIVIZACION'
      AND (coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date>=inicio
      AND (coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date<fin
      AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id)
  ) SELECT b.*,b.codigo_cliente IS NOT NULL AND count(*) OVER(PARTITION BY b.banco,b.codigo_cliente)>1 duplicado FROM base b;
END;
$$;

-- Reemplaza la firma anterior; los nuevos limites son opcionales.
DROP FUNCTION IF EXISTS public.f_get_compensacion_atc_safetypay_panel(date,text,text,text,boolean,integer,integer);
CREATE OR REPLACE FUNCTION public.f_get_compensacion_atc_safetypay_panel(
  p_mes date,p_busqueda text DEFAULT '',p_banco text DEFAULT '',p_codigo text DEFAULT '',
  p_duplicados boolean DEFAULT false,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20,
  p_desde date DEFAULT NULL,p_hasta date DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; asignacion public.tb_compensacion_asignacion%ROWTYPE; sede text; resultado jsonb;
  inicio date:=date_trunc('month',p_mes)::date; fin date:=(date_trunc('month',p_mes)+interval '1 month - 1 day')::date; meta jsonb;
  chats jsonb; revision_chats boolean:=false; estado_bono text;
BEGIN
  IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Consulta o paginacion invalida'; END IF;
  IF p_desde IS NOT NULL AND p_hasta IS NOT NULL AND p_desde>p_hasta THEN
    RAISE EXCEPTION 'La fecha Desde no puede ser posterior a Hasta'; END IF;
  ctx:=public.f_private_compensacion_safetypay_panel_contexto();
  SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE a.id_colaborador=(ctx->>'id_colaborador')::bigint AND (ctx->>'alcance'<>'SEDE' OR a.id_sucursal=(ctx->>'id_sucursal_alcance')::bigint) AND a.fecha_inicio<=fin AND (a.fecha_fin IS NULL OR a.fecha_fin>=fin)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  SELECT s.nombre INTO sede FROM public.tb_sucursal s WHERE s.id=asignacion.id_sucursal;
  IF ctx->>'alcance'='GLOBAL' THEN sede:='Todas las Sedes'; END IF;
  IF ctx->>'alcance'<>'GLOBAL' AND asignacion.id IS NOT NULL THEN meta:=public.f_private_compensacion_meta_evaluar(asignacion.id_plan,asignacion.id_sucursal,inicio); END IF;
  IF ctx->>'alcance'='SEDE' AND EXISTS(SELECT 1 FROM public.tb_compensacion_cargo WHERE id=asignacion.id_cargo AND codigo='JEFE_TIENDA') THEN
    chats:=public.f_private_compensacion_meta_sede_chats(asignacion.id_sucursal,inicio);
    SELECT EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento AND t.codigo='META_SEDE_SAFETYPAY'
      WHERE ev.id_colaborador_beneficiario=asignacion.id_colaborador AND ev.periodo_imputacion=inicio
        AND ev.estado_evento IN('APROBADO','LIQUIDADO')
        AND ev.criterios_validacion_snapshot#>>'{revision_meta_jefatura,sin_chats_descuidados}'='true'
        AND (ev.criterios_validacion_snapshot->>'id_asignacion')::bigint=asignacion.id) INTO revision_chats;
    estado_bono:=CASE WHEN (chats->>'confirmados')::bigint>0 THEN 'NO_APLICA'
      WHEN (chats->>'pendientes')::bigint>0 THEN 'EN_REVISION'
      WHEN meta->>'porcentaje' IS NULL THEN 'POR_EVALUAR'
      WHEN (meta->>'porcentaje')::numeric<100 THEN 'META_PENDIENTE'
      WHEN revision_chats THEN 'HABILITADO' ELSE 'PENDIENTE_REVISION_CHATS' END;
  END IF;
  WITH base AS MATERIALIZED (SELECT * FROM public.f_private_compensacion_atc_safetypay_filas(inicio)),
  filtradas AS (SELECT * FROM base b WHERE (coalesce(p_banco,'')='' OR b.banco=p_banco)
    AND (p_desde IS NULL OR (b.fecha AT TIME ZONE 'America/Lima')::date>=p_desde)
    AND (p_hasta IS NULL OR (b.fecha AT TIME ZONE 'America/Lima')::date<=p_hasta)
    AND (coalesce(p_codigo,'')='' OR b.codigo=p_codigo) AND (NOT coalesce(p_duplicados,false) OR b.duplicado)
    AND (coalesce(btrim(p_busqueda),'')='' OR strpos(lower(concat_ws(' ',b.cliente,b.documento,b.codigo_cliente,b.tarjeta,b.operacion,b.colaborador)),lower(btrim(p_busqueda)))>0)),
  pagina AS (SELECT * FROM filtradas ORDER BY fecha DESC,id DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
  SELECT jsonb_build_object('sede',sede,'mes',inicio,'alcance',ctx->>'alcance',
    'estado',CASE WHEN ctx->>'alcance'<>'GLOBAL' AND asignacion.id IS NULL THEN 'SIN_ASIGNACION' ELSE 'OK' END,
    'meta',jsonb_build_object('objetivo',meta->'valor_meta','acumulado',meta->'acumulado','porcentaje',meta->'porcentaje',
      'operaciones',meta->'operaciones','heredada',meta->'meta_heredada','periodo_origen',meta->'periodo_origen'),
    'resumen',jsonb_build_object('codigos',(SELECT count(*) FROM base),'monto_registrado',(SELECT coalesce(sum(monto),0) FROM base),
      'duplicados',(SELECT count(*) FROM base WHERE duplicado),'sin_codigo_cliente',(SELECT count(*) FROM base WHERE codigo_cliente IS NULL)),
    'bancos',coalesce((SELECT jsonb_agg(to_jsonb(x) ORDER BY x.monto DESC,x.nombre) FROM (SELECT banco nombre,sum(monto) monto,count(*) cantidad FROM base GROUP BY banco) x),'[]'::jsonb),
    'codigos',coalesce((SELECT jsonb_agg(to_jsonb(x) ORDER BY x.monto DESC,x.nombre) FROM (SELECT codigo nombre,sum(monto) monto,count(*) cantidad FROM base GROUP BY codigo) x),'[]'::jsonb),
    'ranking',coalesce((SELECT jsonb_agg(to_jsonb(x) ORDER BY x.cantidad DESC,x.nombre) FROM (SELECT colaborador nombre,count(*) cantidad,sum(monto) monto FROM base GROUP BY colaborador) x),'[]'::jsonb),
    'items',coalesce((SELECT jsonb_agg(to_jsonb(p)||jsonb_build_object(
      'id_comunidad',op.id_comunidad,'tipo_documento',coalesce(cl.tipo_documento,CASE WHEN length(op.dni_cliente)=9 THEN 2 ELSE 1 END),
      'puede_modificar',op.id_usuario=(ctx->>'id_usuario')::bigint AND upper(btrim(op.nombre_estado))='PENDIENTE'
        AND op.fecha_pagado IS NULL AND lower(btrim(coalesce(nullif(op.ruta_destino,''),op.ruta_origen)))='safetypay'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=op.id)
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_caja m WHERE m.id_operacion_proceso=op.id AND (m.id_caja_cierre IS NOT NULL OR upper(m.tipo_movimiento)='SALIDA'))
      ) ORDER BY p.fecha DESC,p.id DESC) FROM pagina p JOIN public.tb_operacion_proceso op ON op.id=p.id
        LEFT JOIN public.tb_cliente cl ON cl.id=op.id_cliente),'[]'::jsonb),
    'total',(SELECT count(*) FROM filtradas),'pagina',p_pagina,'tamano',p_tamano) INTO resultado;
  RETURN resultado||jsonb_build_object('bono_jefatura',CASE WHEN chats IS NOT NULL THEN
    chats||jsonb_build_object('estado',estado_bono,'revision_confirmada',revision_chats) ELSE NULL END);
END;
$$;

-- Mismo INSERT operativo validado de 48, no crea un segundo ledger ni paga la operacion.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_atc_safetypay_codigo(
  p_codigo text,p_documento text,p_tipo_documento bigint,p_monto numeric,p_id_comunidad bigint,p_fecha_deposito date,
  p_codigo_cliente text,p_tarjeta text,p_banco text
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE resultado jsonb; usuario bigint;
BEGIN
  usuario:=public.f_private_compensacion_safetypay_usuario();
  IF p_monto IS NULL OR p_monto::text IN('NaN','Infinity','-Infinity') OR p_monto<=0 OR p_monto>=100000 OR round(p_monto,2)<>p_monto THEN
    RAISE EXCEPTION 'El monto debe ser mayor a cero y menor a S/ 100,000.00, con hasta dos decimales'; END IF;
  IF p_codigo_cliente IS NULL OR p_codigo_cliente !~ '^[0-9]{6}$' THEN RAISE EXCEPTION 'El codigo cliente requiere 6 digitos'; END IF;
  IF p_tarjeta IS NULL OR p_tarjeta !~ '^[0-9]{4}$' THEN RAISE EXCEPTION 'La tarjeta requiere sus ultimos 4 digitos'; END IF;
  IF p_banco IS NULL OR p_banco NOT IN('CMR','IBK','IO') THEN RAISE EXCEPTION 'Banco SafetyPay no valido'; END IF;
  resultado:=public.f_post_compensacion_safetypay_operacion(p_codigo,p_documento,p_tipo_documento,p_monto,p_id_comunidad,p_fecha_deposito);
  UPDATE public.tb_operacion_proceso SET numero_tarjeta=p_tarjeta WHERE id=(resultado->>'id')::bigint AND id_usuario=usuario;
  UPDATE public.tb_compensacion_atencion SET operacion_snapshot=operacion_snapshot||jsonb_build_object('safetypay',
    jsonb_build_object('codigo_cliente',p_codigo_cliente,'banco',p_banco,'fuente','REGISTRO_ATC_SAFETYPAY_V1'))
    WHERE id_operacion_raiz=(resultado->>'id')::bigint AND id_usuario_asesor=usuario AND estado='VIGENTE';
  IF NOT FOUND THEN RAISE EXCEPTION 'No se confirmo la trazabilidad SafetyPay'; END IF;
  RETURN resultado;
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_safetypay_panel_contexto(),
  public.f_private_compensacion_atc_safetypay_filas(date) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_atc_safetypay_panel(date,text,text,text,boolean,integer,integer,date,date),
  public.f_post_compensacion_atc_safetypay_codigo(text,text,bigint,numeric,bigint,date,text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_atc_safetypay_panel(date,text,text,text,boolean,integer,integer,date,date),
  public.f_post_compensacion_atc_safetypay_codigo(text,text,bigint,numeric,bigint,date,text,text,text) TO authenticated;
NOTIFY pgrst,'reload schema';

-- Generador informativo: no ejecuta los DROP resultantes.
SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_safetypay_panel_contexto',
                   'f_private_compensacion_atc_safetypay_filas',
                   'f_get_compensacion_atc_safetypay_panel')
ORDER BY n.nspname, p.proname;
