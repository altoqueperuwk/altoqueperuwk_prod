CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_procesar(p_limite integer DEFAULT 25)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE tarea record; pe record; anterior public.tb_compensacion_seguimiento_resultado%ROWTYPE;
 ids bigint[]; version_trabajo bigint;
 datos jsonb; huella text; cerrada boolean; revision_manual boolean; ok integer:=0; errores integer:=0;
BEGIN
 IF p_limite IS NULL OR p_limite NOT BETWEEN 1 AND 100 THEN RAISE EXCEPTION 'Limite invalido'; END IF;
 FOR tarea IN WITH candidatas AS (
   SELECT periodo,id_colaborador,min(fecha_evento) disponible FROM public.tb_compensacion_seguimiento_invalidacion
     WHERE NOT procesada GROUP BY periodo,id_colaborador
   UNION ALL SELECT periodo,id_colaborador,disponible_desde FROM public.tb_compensacion_seguimiento_cola
     WHERE revision>revision_procesada
 ) SELECT c.periodo,c.id_colaborador,min(c.disponible) disponible
   FROM candidatas c LEFT JOIN public.tb_compensacion_seguimiento_cola q USING(periodo,id_colaborador)
   WHERE q.disponible_desde IS NULL OR q.disponible_desde<=now()
   GROUP BY c.periodo,c.id_colaborador ORDER BY disponible,c.periodo,c.id_colaborador LIMIT p_limite LOOP
   -- No retener bloqueo de la cola durante el calculo: el pago bancario no espera al motor.
   IF NOT pg_try_advisory_xact_lock(hashtextextended('ATC_SEGUIMIENTO:'||tarea.periodo||':'||tarea.id_colaborador,0)) THEN CONTINUE; END IF;
   SELECT array_agg(id ORDER BY id) INTO ids FROM public.tb_compensacion_seguimiento_invalidacion
     WHERE periodo=tarea.periodo AND id_colaborador=tarea.id_colaborador AND NOT procesada;
   INSERT INTO public.tb_compensacion_seguimiento_cola(periodo,id_colaborador,motivo)
     VALUES(tarea.periodo,tarea.id_colaborador,'INVALIDACION')
     ON CONFLICT(periodo,id_colaborador) DO UPDATE SET
       revision=CASE WHEN tb_compensacion_seguimiento_cola.revision=tb_compensacion_seguimiento_cola.revision_procesada
         THEN tb_compensacion_seguimiento_cola.revision+1 ELSE tb_compensacion_seguimiento_cola.revision END
     RETURNING revision INTO version_trabajo;
   BEGIN
     -- Cierres/aprobaciones que actualizan el periodo esperan al consumidor,
     -- nunca al reves respecto de la captura bancaria (outbox solo INSERT).
     SELECT * INTO pe FROM public.tb_compensacion_periodo WHERE periodo=tarea.periodo FOR SHARE;
     IF pe.id IS NULL THEN RAISE EXCEPTION USING ERRCODE='P0002',MESSAGE='Periodo no configurado'; END IF;
     SELECT * INTO anterior FROM public.tb_compensacion_seguimiento_resultado
       WHERE periodo=tarea.periodo AND id_colaborador=tarea.id_colaborador;
     cerrada:=pe.estado_periodo IN('APROBADO','CERRADO') OR EXISTS(
       SELECT 1 FROM public.tb_compensacion_liquidacion l WHERE l.id_periodo=pe.id
         AND l.id_colaborador=tarea.id_colaborador AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'));
     revision_manual:=coalesce(anterior.requiere_revision,false)
       OR (cerrada AND EXISTS(SELECT 1 FROM public.tb_compensacion_seguimiento_invalidacion
         WHERE id=ANY(ids) AND motivo<>'tb_compensacion_periodo'));
     IF cerrada THEN datos:=anterior.resultado;
     ELSE datos:=public.f_private_compensacion_liquidacion_simular(pe.id,tarea.id_colaborador);
       IF datos IS NULL OR jsonb_typeof(datos->'detalles') IS DISTINCT FROM 'array'
         OR jsonb_typeof(datos->'bloqueos') IS DISTINCT FROM 'array' THEN
         RAISE EXCEPTION USING ERRCODE='22023',MESSAGE='Respuesta incompleta del motor'; END IF;
     END IF;
     -- Defensa ante intercalados de la misma transaccion o funciones del motor
     -- que alteren estado: nunca publicar un calculo nuevo despues del cierre.
     IF NOT cerrada AND (EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE id=pe.id
       AND estado_periodo IN('APROBADO','CERRADO')) OR EXISTS(
       SELECT 1 FROM public.tb_compensacion_liquidacion WHERE id_periodo=pe.id
         AND id_colaborador=tarea.id_colaborador AND estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'))) THEN
       cerrada:=true; datos:=anterior.resultado; revision_manual:=true;
     END IF;
     huella:=md5(coalesce(datos::text,'null')||cerrada::text||revision_manual::text);
     INSERT INTO public.tb_compensacion_seguimiento_resultado(periodo,id_colaborador,revision,resultado,huella,congelado,requiere_revision)
       VALUES(tarea.periodo,tarea.id_colaborador,version_trabajo,datos,huella,cerrada,revision_manual)
       ON CONFLICT(periodo,id_colaborador) DO UPDATE SET revision=excluded.revision,resultado=excluded.resultado,
         huella=excluded.huella,fecha_calculo=now(),congelado=excluded.congelado,requiere_revision=excluded.requiere_revision;
     IF anterior.huella IS DISTINCT FROM huella THEN
       INSERT INTO public.tb_compensacion_seguimiento_historial(periodo,id_colaborador,revision,resultado,huella,congelado,requiere_revision)
       VALUES(tarea.periodo,tarea.id_colaborador,version_trabajo,datos,huella,cerrada,revision_manual)
       ON CONFLICT(periodo,id_colaborador,revision) DO NOTHING;
     END IF;
     UPDATE public.tb_compensacion_seguimiento_cola SET revision_procesada=version_trabajo,intentos=0,error_codigo=NULL
       WHERE periodo=tarea.periodo AND id_colaborador=tarea.id_colaborador AND revision=version_trabajo;
     -- No usar max(id) como watermark: una transaccion mas antigua puede confirmar tarde.
     UPDATE public.tb_compensacion_seguimiento_invalidacion SET procesada=true WHERE id=ANY(ids);
     ok:=ok+1;
   EXCEPTION WHEN OTHERS THEN
     UPDATE public.tb_compensacion_seguimiento_cola SET intentos=intentos+1,error_codigo=SQLSTATE,
       disponible_desde=now()+make_interval(secs=>least(300,5*power(2,least(intentos,6)))::integer)
       WHERE periodo=tarea.periodo AND id_colaborador=tarea.id_colaborador AND revision=version_trabajo;
     errores:=errores+1;
   END;
 END LOOP;
 RETURN jsonb_build_object('procesados',ok,'errores',errores);
END;
$function$
