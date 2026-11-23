CREATE OR REPLACE FUNCTION public.f_get_compensacion_safetypay_operaciones(p_mes date, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE usuario bigint; resultado jsonb;
BEGIN
  usuario:=public.f_private_compensacion_safetypay_usuario();
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  WITH base AS (
    SELECT a.id,a.estado,a.fecha_atencion,op.codigo_operacion_deposito_cliente codigo,op.dni_cliente documento,
      op.monto_deposito_cliente monto,op.nombre_comunidad comunidad,
      coalesce(op.nombre_estado,'Pendiente') estado_operacion,
      a.estado='VIGENTE' AND coalesce((d->>'pagada')::boolean,false) contabiliza
    FROM public.tb_compensacion_atencion a
    JOIN public.tb_operacion_proceso op ON op.id=a.id_operacion_raiz
    CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(op.id) d
    WHERE a.id_usuario_asesor=usuario AND lower(btrim(op.ruta_origen))='safetypay'
      AND (a.fecha_atencion AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
      AND (a.fecha_atencion AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
  ), pagina AS (SELECT * FROM base ORDER BY fecha_atencion DESC,id DESC
    LIMIT least(greatest(p_tamano,1),100) OFFSET (greatest(p_pagina,1)-1)*least(greatest(p_tamano,1),100))
  SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(to_jsonb(p)) FROM pagina p),'[]'::jsonb),
    'total',(SELECT count(*) FROM base)) INTO resultado;
  RETURN resultado;
END;
$function$
