-- SafetyPay Jefatura: 100% de meta + revision de ausencia de descuido de chats.
-- Instalar antes de las funciones afectadas de 27, 30 y 53. Sin ALTER TABLE.
-- Cuotas de mensajes/respuestas, margen y filtrado no participan en esta politica.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_meta_sede_chats(p_id_sucursal bigint,p_mes date)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public
AS $$
  SELECT jsonb_build_object(
    'pendientes',count(*) FILTER(WHERE ev.estado_evento='PENDIENTE'),
    'confirmados',count(*) FILTER(WHERE ev.estado_evento IN('APROBADO','LIQUIDADO')),
    'politica','META_100_CHATS_V2')
  FROM public.tb_compensacion_evento ev
  JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
  WHERE p_id_sucursal IS NOT NULL AND p_mes IS NOT NULL
    AND ev.periodo_imputacion=date_trunc('month',p_mes)::date
    AND ev.estado_evento IN('PENDIENTE','APROBADO','LIQUIDADO')
    -- Tipos existentes que acreditan especificamente abandono de chats.
    -- Otros errores operativos, filtrado y textos libres no se infieren como descuido.
    AND coalesce(ev.criterios_validacion_snapshot->>'codigo_penalidad',pt.codigo)
      IN('ATC_ABANDONO_CHAT','JEFE_ABANDONO_SOLIDARIO')
    AND ev.id_sucursal_responsable=p_id_sucursal;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_meta_sede_chats(bigint,date) FROM PUBLIC,anon,authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_meta_sede_chats')
ORDER BY n.nspname,p.proname;
