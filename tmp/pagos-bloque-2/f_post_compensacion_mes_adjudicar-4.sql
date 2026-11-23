CREATE OR REPLACE FUNCTION public.f_post_compensacion_mes_adjudicar(p_mes date, p_criterio text, p_version text, p_justificacion text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE actor bigint; r jsonb; a public.tb_compensacion_mes_adjudicacion%ROWTYPE; c jsonb; n integer; i integer:=0;
 cent integer; tipo bigint; concepto bigint; eid bigint; BEGIN
 actor:=public.f_private_compensacion_pancake_actor();
 PERFORM pg_advisory_xact_lock(hashtextextended('PANCAKE:'||p_mes::text,0));
 SELECT * INTO a FROM public.tb_compensacion_mes_adjudicacion WHERE periodo=p_mes AND criterio=p_criterio;
 IF a.id IS NOT NULL THEN
 IF a.version IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'Ya existe otra decisión mensual'; END IF;
 RETURN jsonb_build_object('id_adjudicacion',a.id,'idempotente',true,'snapshot',a.snapshot); END IF;
 PERFORM public.f_private_compensacion_pancake_abierto(p_mes);
 IF (now() AT TIME ZONE 'America/Lima')::date<p_mes+interval '1 month' OR length(btrim(coalesce(p_justificacion,'')))<10 THEN RAISE EXCEPTION 'Mes en curso o falta justificación'; END IF;
 -- Mantener las fuentes SQL estables hasta publicar la bolsa de diez mil céntimos.
 -- SHARE bloquea mutaciones concurrentes durante este corto cierre administrativo.
 LOCK TABLE public.tb_compensacion_evento,public.tb_compensacion_evento_referencia,
 public.tb_compensacion_asignacion,public.tb_asistencia_jornada,public.tb_compensacion_liquidacion IN SHARE ROW EXCLUSIVE MODE;
 PERFORM public.f_private_compensacion_pancake_abierto(p_mes);
 r:=public.f_private_compensacion_mes_ranking(p_mes,p_criterio);
 IF r->>'estado'<>'LISTO' OR r->>'version' IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'Fuentes pendientes o versión cambió; actualizar ranking'; END IF;
 SELECT t.id,t.id_concepto INTO tipo,concepto FROM public.tb_compensacion_evento_tipo t
 JOIN public.tb_compensacion_concepto co ON co.id=t.id_concepto
 WHERE t.codigo=CASE p_criterio WHEN 'ATENCIONES' THEN 'COLABORADOR_MES_ATENCIONES' ELSE 'COLABORADOR_MES_CALIFICACIONES' END
 AND co.codigo=CASE p_criterio WHEN 'ATENCIONES' THEN 'BONO_COLABORADOR_ATENCIONES' ELSE 'BONO_COLABORADOR_CALIFICACIONES' END;
 IF tipo IS NULL THEN RAISE EXCEPTION 'Falta catálogo del premio'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento WHERE periodo_imputacion=p_mes AND id_tipo_evento=tipo) THEN
 RAISE EXCEPTION 'Hay premio previo, incluso anulado: conciliar antes de adjudicar'; END IF;
 SELECT count(*) INTO n FROM jsonb_array_elements(r->'candidatos') x WHERE x->>'puesto'='1';
 IF n<1 OR n>10000 THEN RAISE EXCEPTION 'Cantidad de ganadores inválida'; END IF;
 INSERT INTO public.tb_compensacion_mes_adjudicacion(periodo,criterio,version,snapshot,justificacion,id_usuario)
 VALUES(p_mes,p_criterio,p_version,r,p_justificacion,actor) RETURNING * INTO a;
 FOR c IN SELECT value FROM jsonb_array_elements(r->'candidatos') WHERE value->>'puesto'='1' ORDER BY (value->>'id_colaborador')::bigint LOOP
 cent:=10000/n+CASE WHEN i<10000%n THEN 1 ELSE 0 END; i:=i+1;
 INSERT INTO public.tb_compensacion_mes_premio VALUES(a.id,(c->>'id_colaborador')::bigint,cent);
 INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,
 fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,criterios_validacion_snapshot,
 estado_evento,base_calculo,cantidad,tarifa_aplicada,importe_aprobado,id_usuario_registra)
 VALUES(tipo,(c->>'id_colaborador')::bigint,(c->>'id_sucursal')::bigint,
 ((p_mes+interval '1 month - 1 day')::timestamp+interval '12 hours') AT TIME ZONE 'America/Lima',p_mes,'IMPORTACION',
 'COLABORADOR_MES_79:'||a.id||':'||(c->>'id_colaborador'),'Colaborador del Mes',p_justificacion,
 jsonb_build_object('id_adjudicacion',a.id,'criterio',p_criterio),jsonb_build_array(jsonb_build_object('tipo','ADJUDICACION_MENSUAL','id',a.id)),r,
 'APROBADO',1,1,cent/100.0,cent/100.0,actor) RETURNING id INTO eid;
 INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
 VALUES(eid,1,'ADJUDICACION_MENSUAL','APROBADO',p_justificacion,actor,jsonb_build_object('id_adjudicacion',a.id,'centimos',cent));
 END LOOP;
 RETURN jsonb_build_object('id_adjudicacion',a.id,'ganadores',n,'total_centimos',10000,'estado','ADJUDICADO_NO_PAGADO');
END $function$
