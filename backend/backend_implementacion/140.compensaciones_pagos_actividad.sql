-- 140. Pagos: actividad operativa del periodo (solo lectura de tb_operacion_proceso).
-- f_get_compensacion_pagos_actividad(p_periodo, p_id_usuario, p_detalle_limite) devuelve por colaborador de Pagos:
--   operaciones_pagadas, monto_pagado, derivadas, recibidas, dias con pago y su cierre (a tiempo / tardio / pendiente, plazo 48 h),
--   carga_cartera por banco de salida, y un detalle con id_operacion_ref para la flecha "Ver en Operaciones".
-- Cada indicador es un dato: no hay umbrales, montos de bono ni penalidad. No escribe en ninguna tabla.
-- Atribucion: pagador = coalesce(id_usuario_gestor,id_usuario) (igual que Control de Pagos). Pagada = estado PAGADO con fecha_pagado,
-- operacion final (sin hijas) y no eliminada. Derivada: flag_derivado con id_usuario_deriva = colaborador. Recibida: flag_derivado
-- cuyo gestor actual es el colaborador y no la derivo el mismo. Fechas por dia calendario de Lima.
-- Cierre del dia: todas las operaciones pagadas ese dia con cierre de caja <= fecha_pagado+48 h => a tiempo; cualquier cierre
-- posterior al plazo o sin cierre vencido => tardio; el resto => pendiente. Cierre anterior al pago no cuenta.
-- Acceso: Administrador (super admin) y Jefe Superior de Pagos pueden consultar a otros (o a todos con p_id_usuario NULL);
-- el resto de Pagos solo a si mismo; cualquier otro perfil recibe error.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_pagos_actividad(
 p_periodo date,p_id_usuario bigint DEFAULT NULL,p_detalle_limite integer DEFAULT 200)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth SET timezone='America/Lima' AS $$
DECLARE ctx jsonb; admin boolean; jefe boolean:=false; propio_col bigint; propio_usr bigint; mes date; fin date; res jsonb;
BEGIN
 IF p_periodo IS NULL THEN RAISE EXCEPTION 'Periodo requerido'; END IF;
 IF p_detalle_limite IS NULL OR p_detalle_limite<1 OR p_detalle_limite>500 THEN RAISE EXCEPTION 'Limite de detalle invalido (1 a 500)'; END IF;
 ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 admin:=coalesce((ctx->>'es_super_admin')::boolean,false);
 propio_col:=(ctx->>'id_colaborador')::bigint; propio_usr:=(ctx->>'id_usuario')::bigint;
 IF NOT admin THEN
  jefe:=(public.f_private_compensacion_pagos_perfil(propio_col)->>'codigo')='JEFE_SUPERIOR_PAGOS';
  IF NOT jefe AND p_id_usuario IS NOT NULL AND p_id_usuario IS DISTINCT FROM propio_usr THEN
   RAISE EXCEPTION 'Consulta exclusiva de tu actividad'; END IF;
 END IF;
 mes:=date_trunc('month',p_periodo)::date; fin:=(mes+interval '1 month')::date;
 IF p_id_usuario IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.tb_usuario u JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
   WHERE u.id=p_id_usuario AND u.id_rol=2) THEN RAISE EXCEPTION 'Selecciona un colaborador de Pagos'; END IF;

 WITH objetivo AS MATERIALIZED(
  SELECT c.id id_colaborador,u.id id_usuario,c.nombre_completo nombre,
   (SELECT ca.codigo FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
     WHERE a.id_colaborador=c.id AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
     ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1) cargo
  FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2
  JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
  WHERE CASE WHEN p_id_usuario IS NOT NULL THEN u.id=p_id_usuario WHEN admin OR jefe THEN true ELSE u.id=propio_usr END),
 pagadas AS MATERIALIZED(
  SELECT o.id,coalesce(o.id_usuario_gestor,o.id_usuario) id_usuario,o.fecha_pagado,
   (o.fecha_pagado AT TIME ZONE 'America/Lima')::date dia,o.tipo_servicio servicio,
   coalesce(nullif(btrim(o.nombre_banco_empresa_cuenta_salida),''),'Sin banco') banco,
   coalesce(o.monto_transferencia_cliente,o.monto_deposito_cliente,0) monto,
   ch.fecha_cierre,o.fecha_pagado+interval '48 hours' limite
  FROM public.tb_operacion_proceso o
  LEFT JOIN public.tb_caja_operativa_cierre ch ON ch.id=coalesce(o.id_caja_cierre_salida,o.id_caja_cierre) AND ch.fecha_cierre>=o.fecha_pagado
  WHERE upper(btrim(o.nombre_estado))='PAGADO' AND o.fecha_pagado IS NOT NULL
   AND o.fecha_pagado>=(mes::timestamp AT TIME ZONE 'America/Lima') AND o.fecha_pagado<(fin::timestamp AT TIME ZONE 'America/Lima')
   AND coalesce(o.id_usuario_gestor,o.id_usuario) IN(SELECT id_usuario FROM objetivo)
   AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=o.id)
   AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso IN(o.id,coalesce(o.id_operacion_padre,o.id)))),
 pagadas_e AS(
  SELECT p.*,CASE WHEN p.fecha_cierre IS NOT NULL THEN CASE WHEN p.fecha_cierre<=p.limite THEN 'A_TIEMPO' ELSE 'TARDIO' END
    WHEN now()>p.limite THEN 'TARDIO' ELSE 'PENDIENTE' END cierre_estado FROM pagadas p),
 dias AS(
  SELECT id_usuario,dia,CASE WHEN bool_or(cierre_estado='TARDIO') THEN 'TARDIO' WHEN bool_or(cierre_estado='PENDIENTE') THEN 'PENDIENTE' ELSE 'A_TIEMPO' END estado
  FROM pagadas_e GROUP BY id_usuario,dia),
 derivaciones AS MATERIALIZED(
  SELECT o.id,o.id_usuario_deriva,coalesce(o.id_usuario_gestor,o.id_usuario_reasignado) id_destino,o.fecha_derivacion,o.tipo_servicio servicio,
   coalesce(nullif(btrim(o.nombre_banco_empresa_cuenta_salida),''),'Sin banco') banco,
   coalesce(o.monto_transferencia_cliente,o.monto_deposito_cliente,0) monto
  FROM public.tb_operacion_proceso o
  WHERE o.flag_derivado AND o.fecha_derivacion>=(mes::timestamp AT TIME ZONE 'America/Lima') AND o.fecha_derivacion<(fin::timestamp AT TIME ZONE 'America/Lima')
   AND (o.id_usuario_deriva IN(SELECT id_usuario FROM objetivo) OR coalesce(o.id_usuario_gestor,o.id_usuario_reasignado) IN(SELECT id_usuario FROM objetivo))
   AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso IN(o.id,coalesce(o.id_operacion_padre,o.id)))),
 detalle AS(
  SELECT p.id_usuario,p.id id_operacion_ref,'PAGADA'::text tipo,p.fecha_pagado fecha,p.servicio,p.banco,p.monto,p.cierre_estado,p.fecha_cierre,p.limite FROM pagadas_e p
  UNION ALL SELECT d.id_usuario_deriva,d.id,'DERIVADA',d.fecha_derivacion,d.servicio,d.banco,d.monto,NULL,NULL,NULL
   FROM derivaciones d WHERE d.id_usuario_deriva IN(SELECT id_usuario FROM objetivo)
  UNION ALL SELECT d.id_destino,d.id,'RECIBIDA',d.fecha_derivacion,d.servicio,d.banco,d.monto,NULL,NULL,NULL
   FROM derivaciones d WHERE d.id_destino IN(SELECT id_usuario FROM objetivo) AND d.id_usuario_deriva IS DISTINCT FROM d.id_destino),
 colab AS(
  SELECT t.*,
   (SELECT count(*) FROM pagadas_e p WHERE p.id_usuario=t.id_usuario) operaciones_pagadas,
   (SELECT coalesce(sum(p.monto),0) FROM pagadas_e p WHERE p.id_usuario=t.id_usuario) monto_pagado,
   (SELECT count(*) FROM detalle d WHERE d.id_usuario=t.id_usuario AND d.tipo='DERIVADA') derivadas,
   (SELECT count(*) FROM detalle d WHERE d.id_usuario=t.id_usuario AND d.tipo='RECIBIDA') recibidas,
   (SELECT count(*) FROM dias d WHERE d.id_usuario=t.id_usuario) dias_con_pagos,
   (SELECT count(*) FROM dias d WHERE d.id_usuario=t.id_usuario AND d.estado='A_TIEMPO') dias_cierre_a_tiempo,
   (SELECT count(*) FROM dias d WHERE d.id_usuario=t.id_usuario AND d.estado='TARDIO') dias_cierre_tardio,
   (SELECT count(*) FROM dias d WHERE d.id_usuario=t.id_usuario AND d.estado='PENDIENTE') dias_cierre_pendiente,
   coalesce((SELECT jsonb_agg(jsonb_build_object('banco',b.banco,'operaciones',b.n,'monto',b.m) ORDER BY b.n DESC,b.banco)
     FROM(SELECT p.banco,count(*) n,sum(p.monto) m FROM pagadas_e p WHERE p.id_usuario=t.id_usuario GROUP BY p.banco) b),'[]'::jsonb) carga_cartera
  FROM objetivo t),
 tope AS(SELECT d.*,row_number() OVER(ORDER BY d.fecha DESC,d.id_operacion_ref DESC,d.tipo) rn FROM detalle d)
 SELECT jsonb_build_object('periodo',mes,'zona','America/Lima','plazo_horas',48,'es_admin',admin,'es_jefe_superior',jefe,
  'colaboradores',coalesce((SELECT jsonb_agg(jsonb_build_object('id_usuario',c.id_usuario,'id_colaborador',c.id_colaborador,'nombre',c.nombre,'cargo',c.cargo,
     'operaciones_pagadas',c.operaciones_pagadas,'monto_pagado',c.monto_pagado,'derivadas',c.derivadas,'recibidas',c.recibidas,
     'dias_con_pagos',c.dias_con_pagos,'dias_cierre_a_tiempo',c.dias_cierre_a_tiempo,'dias_cierre_tardio',c.dias_cierre_tardio,
     'dias_cierre_pendiente',c.dias_cierre_pendiente,'carga_cartera',c.carga_cartera) ORDER BY c.nombre) FROM colab c),'[]'::jsonb),
  'total_detalle',(SELECT count(*) FROM detalle),
  'detalle_truncado',(SELECT count(*) FROM detalle)>p_detalle_limite,
  'detalle',coalesce((SELECT jsonb_agg(jsonb_build_object('id_usuario',t.id_usuario,'id_operacion_ref',t.id_operacion_ref,'tipo',t.tipo,'fecha',t.fecha,
     'servicio',t.servicio,'banco',t.banco,'monto',t.monto,'cierre_estado',t.cierre_estado,'fecha_cierre',t.fecha_cierre,'limite_cierre',t.limite) ORDER BY t.rn)
     FROM tope t WHERE t.rn<=p_detalle_limite),'[]'::jsonb)) INTO res;
 RETURN res;
END; $$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_pagos_actividad(date,bigint,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_pagos_actividad(date,bigint,integer) TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS public.f_get_compensacion_pagos_actividad(date,bigint,integer);' AS drop_statement;
