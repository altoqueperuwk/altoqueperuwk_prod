-- Seguimiento ATC asincrono: no aprueba, liquida ni paga. Instalar tras 30/57/58/74.
-- Tablas nuevas y su evolucion permanecen en este archivo. No requiere ALTER de fuentes.
-- Programacion pg_cron OPT-IN: ver documento de instalacion; este archivo no agenda jobs.
BEGIN;
CREATE TABLE IF NOT EXISTS public.tb_compensacion_seguimiento_invalidacion (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  periodo date NOT NULL,
  id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
  motivo text NOT NULL,
  procesada boolean NOT NULL DEFAULT false,
  fecha_evento timestamptz NOT NULL DEFAULT clock_timestamp(),
  CHECK(periodo=date_trunc('month',periodo)::date)
);
CREATE INDEX IF NOT EXISTS idx_compensacion_seguimiento_invalidacion_pendiente
  ON public.tb_compensacion_seguimiento_invalidacion(periodo,id_colaborador,id) WHERE NOT procesada;
CREATE TABLE IF NOT EXISTS public.tb_compensacion_seguimiento_cola (
  periodo date NOT NULL,
  id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
  revision bigint NOT NULL DEFAULT 1 CHECK(revision>0),
  revision_procesada bigint NOT NULL DEFAULT 0 CHECK(revision_procesada>=0),
  ultima_transaccion bigint NOT NULL DEFAULT txid_current(),
  motivo text NOT NULL,
  disponible_desde timestamptz NOT NULL DEFAULT now(),
  intentos integer NOT NULL DEFAULT 0 CHECK(intentos>=0),
  error_codigo text,
  fecha_evento timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(periodo,id_colaborador),
  CHECK(periodo=date_trunc('month',periodo)::date)
);
CREATE INDEX IF NOT EXISTS idx_compensacion_seguimiento_pendiente
  ON public.tb_compensacion_seguimiento_cola(disponible_desde,periodo,id_colaborador)
  WHERE revision>revision_procesada;
CREATE TABLE IF NOT EXISTS public.tb_compensacion_seguimiento_resultado (
  periodo date NOT NULL,
  id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
  revision bigint NOT NULL,
  resultado jsonb,
  huella text,
  fecha_calculo timestamptz NOT NULL DEFAULT now(),
  requiere_revision boolean NOT NULL DEFAULT false,
  congelado boolean NOT NULL DEFAULT false,
  PRIMARY KEY(periodo,id_colaborador)
);
CREATE TABLE IF NOT EXISTS public.tb_compensacion_seguimiento_historial (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  periodo date NOT NULL,
  id_colaborador bigint NOT NULL,
  revision bigint NOT NULL,
  huella text,
  resultado jsonb,
  requiere_revision boolean NOT NULL,
  congelado boolean NOT NULL,
  fecha_calculo timestamptz NOT NULL DEFAULT now(),
  UNIQUE(periodo,id_colaborador,revision)
);
ALTER TABLE public.tb_compensacion_seguimiento_cola ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tb_compensacion_seguimiento_invalidacion ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tb_compensacion_seguimiento_resultado ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tb_compensacion_seguimiento_historial ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tb_compensacion_seguimiento_cola,public.tb_compensacion_seguimiento_resultado,
  public.tb_compensacion_seguimiento_historial,public.tb_compensacion_seguimiento_invalidacion FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_encolar(p_periodo date,p_motivo text)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE filas integer;
BEGIN
 IF p_periodo IS NULL THEN RETURN 0; END IF;
 INSERT INTO public.tb_compensacion_seguimiento_invalidacion(periodo,id_colaborador,motivo)
 SELECT DISTINCT date_trunc('month',p_periodo)::date,c.id,left(p_motivo,120)
 FROM public.tb_compensacion_colaborador c
 JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
 WHERE EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
   JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
   WHERE a.id_colaborador=c.id AND a.fecha_inicio<(date_trunc('month',p_periodo)+interval '1 month')::date
     AND coalesce(a.fecha_fin,'infinity'::date)>=date_trunc('month',p_periodo)::date)
 ORDER BY c.id;
 -- Append-only: un pago no toca filas que el worker mantiene bloqueadas.
 -- La agrupacion por colaborador/mes ocurre al consumir, no al registrar el pago.
 GET DIAGNOSTICS filas=ROW_COUNT;
 RETURN filas;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_evento()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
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
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_recuperar(p_limite integer DEFAULT 100)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE filas integer;
BEGIN
 IF p_limite IS NULL OR p_limite NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'Limite invalido'; END IF;
 INSERT INTO public.tb_compensacion_seguimiento_cola(periodo,id_colaborador,motivo)
 SELECT p.periodo,c.id,'RECUPERACION'
 FROM public.tb_compensacion_periodo p CROSS JOIN public.tb_compensacion_colaborador c
 JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false)
 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
 LEFT JOIN public.tb_compensacion_seguimiento_resultado r ON r.periodo=p.periodo AND r.id_colaborador=c.id
 LEFT JOIN public.tb_compensacion_seguimiento_cola q ON q.periodo=p.periodo AND q.id_colaborador=c.id
 WHERE p.estado_periodo IN('ABIERTO','EN_CALCULO','EN_REVISION','OBSERVADO','REABIERTO')
   AND (q.periodo IS NULL OR q.revision=q.revision_procesada)
   AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_seguimiento_invalidacion i
     WHERE i.periodo=p.periodo AND i.id_colaborador=c.id AND NOT i.procesada)
   AND (r.fecha_calculo IS NULL OR r.fecha_calculo<now()-interval '60 seconds')
   AND EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
     JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
     WHERE a.id_colaborador=c.id AND a.fecha_inicio<p.periodo+interval '1 month'
       AND coalesce(a.fecha_fin,'infinity'::date)>=p.periodo)
 ORDER BY r.fecha_calculo NULLS FIRST,p.periodo,c.id LIMIT p_limite
 ON CONFLICT(periodo,id_colaborador) DO UPDATE SET revision=tb_compensacion_seguimiento_cola.revision+1,
   motivo='RECUPERACION',disponible_desde=now(),ultima_transaccion=txid_current(),fecha_evento=now();
 GET DIAGNOSTICS filas=ROW_COUNT;
 RETURN filas;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_procesar(p_limite integer DEFAULT 25)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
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
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_ciclo(p_limite integer DEFAULT 25)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
BEGIN
 IF NOT pg_try_advisory_xact_lock(hashtextextended('compensacion-seguimiento-ciclo',0)) THEN
   RETURN jsonb_build_object('procesados',0,'errores',0,'ocupado',true);
 END IF;
 PERFORM public.f_private_compensacion_seguimiento_recuperar(p_limite);
 RETURN public.f_private_compensacion_seguimiento_procesar(p_limite);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_seguimiento_consultar(p_id_periodo bigint,p_id_colaborador bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE pe record; r public.tb_compensacion_seguimiento_resultado%ROWTYPE; q record;
BEGIN
 SELECT * INTO pe FROM public.tb_compensacion_periodo WHERE id=p_id_periodo;
 SELECT * INTO r FROM public.tb_compensacion_seguimiento_resultado WHERE periodo=pe.periodo AND id_colaborador=p_id_colaborador;
 SELECT * INTO q FROM public.tb_compensacion_seguimiento_cola WHERE periodo=pe.periodo AND id_colaborador=p_id_colaborador;
 IF pe.estado_periodo IN('APROBADO','CERRADO') OR coalesce(r.congelado,false) OR EXISTS(
   SELECT 1 FROM public.tb_compensacion_liquidacion l WHERE l.id_periodo=p_id_periodo
     AND l.id_colaborador=p_id_colaborador AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')) THEN
   RETURN coalesce(r.resultado,jsonb_build_object('detalles','[]'::jsonb,'bloqueos',jsonb_build_array(jsonb_build_object(
     'codigo','PERIODO_CONGELADO','mensaje','Periodo consolidado: consulta la vista Liquidado.'))));
 END IF;
 IF r.resultado IS NOT NULL AND r.revision=q.revision AND q.revision=q.revision_procesada
   AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_seguimiento_invalidacion i
     WHERE i.periodo=pe.periodo AND i.id_colaborador=p_id_colaborador AND NOT i.procesada)
   AND r.fecha_calculo>=now()-interval '60 seconds' THEN RETURN r.resultado; END IF;
 -- Lectura sin mutaciones. El cron recupera el trabajo; no depender de una pagina abierta.
 RETURN public.f_private_compensacion_liquidacion_simular(p_id_periodo,p_id_colaborador);
END;
$$;

DO $$
DECLARE tabla text;
BEGIN
 FOREACH tabla IN ARRAY ARRAY['tb_operacion_proceso','tb_operacion_proceso_eliminada','tb_operacion_caja','tb_cliente',
   'tb_compensacion_evento','tb_compensacion_evento_referencia','tb_asistencia_jornada','tb_compensacion_asignacion',
   'tb_compensacion_regla','tb_compensacion_colaborador_importe','tb_compensacion_referido_operacion','tb_compensacion_periodo'] LOOP
   IF to_regclass('public.'||tabla) IS NULL THEN RAISE EXCEPTION 'Falta dependencia %',tabla; END IF;
   EXECUTE format('DROP TRIGGER IF EXISTS trg_compensacion_seguimiento ON public.%I',tabla);
   EXECUTE format('CREATE TRIGGER trg_compensacion_seguimiento AFTER INSERT OR UPDATE OR DELETE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.f_private_compensacion_seguimiento_evento()',tabla);
 END LOOP;
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_seguimiento_encolar(date,text),
 public.f_private_compensacion_seguimiento_evento(),public.f_private_compensacion_seguimiento_recuperar(integer),
 public.f_private_compensacion_seguimiento_procesar(integer),public.f_private_compensacion_seguimiento_ciclo(integer),
 public.f_private_compensacion_seguimiento_consultar(bigint,bigint) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_private_compensacion_seguimiento_ciclo(integer) TO service_role;
COMMIT;
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_seguimiento_encolar','f_private_compensacion_seguimiento_evento',
 'f_private_compensacion_seguimiento_recuperar','f_private_compensacion_seguimiento_procesar',
 'f_private_compensacion_seguimiento_ciclo','f_private_compensacion_seguimiento_consultar')
ORDER BY n.nspname,p.proname;
