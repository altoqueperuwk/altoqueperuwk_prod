CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_evento()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE v_evento_datos jsonb; meses date[]:=ARRAY[]::date[]; fecha date; op bigint; c record;
BEGIN
 FOR v_evento_datos IN SELECT x FROM jsonb_array_elements(
   CASE WHEN TG_OP='INSERT' THEN jsonb_build_array(to_jsonb(NEW))
     WHEN TG_OP='DELETE' THEN jsonb_build_array(to_jsonb(OLD))
     ELSE jsonb_build_array(to_jsonb(OLD),to_jsonb(NEW)) END) x LOOP
   fecha:=coalesce(nullif(v_evento_datos->>'periodo_imputacion','')::date,nullif(v_evento_datos->>'periodo','')::date,
     nullif(v_evento_datos->>'fecha','')::date,
     (nullif(v_evento_datos->>'fecha_pagado','')::timestamptz AT TIME ZONE 'America/Lima')::date,
     (nullif(v_evento_datos->>'fecha_evento','')::timestamptz AT TIME ZONE 'America/Lima')::date,
     (nullif(v_evento_datos->>'fecha_registro','')::timestamptz AT TIME ZONE 'America/Lima')::date);
   IF fecha IS NOT NULL THEN meses:=array_append(meses,date_trunc('month',fecha)::date); END IF;
   IF TG_TABLE_NAME IN('tb_operacion_proceso','tb_operacion_caja','tb_operacion_proceso_eliminada') THEN
     op:=CASE WHEN TG_TABLE_NAME='tb_operacion_proceso' THEN (v_evento_datos->>'id')::bigint
       ELSE (v_evento_datos->>'id_operacion_proceso')::bigint END;
     -- La comision pertenece al mes del alta, incluso si se cobra el mes siguiente.
     FOR c IN SELECT DISTINCT cli.fecha_registro FROM public.tb_cliente cli
       WHERE cli.id=nullif(v_evento_datos->>'id_cliente','')::bigint
          OR cli.numero_documento=nullif(regexp_replace(coalesce(v_evento_datos->>'dni_cliente',''),'[^0-9]','','g'),'')
          OR EXISTS(SELECT 1 FROM public.tb_operacion_proceso o
            LEFT JOIN public.tb_operacion_proceso raiz ON raiz.id=o.id_operacion_padre
            WHERE o.id IN(op,nullif(v_evento_datos->>'id_operacion_padre','')::bigint) AND (cli.id IN(o.id_cliente,raiz.id_cliente)
              OR cli.numero_documento=nullif(regexp_replace(coalesce(o.dni_cliente,raiz.dni_cliente,''),'[^0-9]','','g'),'')))
     LOOP meses:=array_append(meses,date_trunc('month',c.fecha_registro AT TIME ZONE 'America/Lima')::date); END LOOP;
   ELSIF TG_TABLE_NAME='tb_compensacion_evento_referencia' THEN
     SELECT periodo_imputacion INTO fecha FROM public.tb_compensacion_evento WHERE id=(v_evento_datos->>'id_evento')::bigint;
     IF fecha IS NOT NULL THEN meses:=array_append(meses,date_trunc('month',fecha)::date); END IF;
   END IF;
 END LOOP;
 IF TG_TABLE_NAME IN('tb_compensacion_regla','tb_compensacion_asignacion','tb_compensacion_colaborador_importe') THEN
   -- Un parametro no provoca revisiones retroactivas de periodos ya cerrados.
   SELECT array_agg(p.periodo) INTO meses FROM public.tb_compensacion_periodo p
   WHERE p.estado_periodo IN('ABIERTO','EN_CALCULO','EN_REVISION','OBSERVADO','REABIERTO');
 END IF;
 FOR fecha IN SELECT DISTINCT m FROM unnest(meses) m WHERE m IS NOT NULL ORDER BY m LOOP
   PERFORM public.f_private_compensacion_seguimiento_encolar(fecha,TG_TABLE_NAME);
 END LOOP;
 RETURN NULL;
END;
$function$
