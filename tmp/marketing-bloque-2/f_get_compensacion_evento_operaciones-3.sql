CREATE OR REPLACE FUNCTION public.f_get_compensacion_evento_operaciones(p_id_evento bigint, p_codigo text, p_dni text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  dni text; items jsonb;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id_evento,'CONSULTAR',false);
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  SELECT * INTO tipo FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento;
  IF tipo.categoria NOT IN('TARJETA_TERCERO','CALIFICACION','REFERIDO') AND tipo.codigo<>'TIKTOK_LIVE'
    THEN RAISE EXCEPTION 'Este concepto no admite vinculacion operativa'; END IF;
  IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) AND (
    NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=4)
    OR ctx->>'alcance'<>'PROPIO' OR ev.id_colaborador_beneficiario IS DISTINCT FROM (ctx->>'id_colaborador')::bigint)
    THEN RAISE EXCEPTION 'Solo puedes vincular tus propios registros'; END IF;
  dni:=coalesce(nullif(ev.datos->>'cliente_documento',''),nullif(ev.datos->>'numero_documento',''),
    (SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='CLIENTE' ORDER BY id LIMIT 1));
  IF dni IS NULL OR dni !~ '^[0-9]{8}$' OR p_dni IS DISTINCT FROM dni THEN RAISE EXCEPTION 'El DNI debe coincidir con el cliente del registro'; END IF;
  IF nullif(btrim(p_codigo),'') IS NOT NULL AND (length(btrim(p_codigo))<3 OR length(btrim(p_codigo))>100)
    THEN RAISE EXCEPTION 'El codigo debe tener entre 3 y 100 caracteres'; END IF;
  SELECT coalesce(jsonb_agg(q.d),'[]'::jsonb) INTO items FROM (
    SELECT d FROM public.tb_operacion_proceso op
    CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(op.id) d
    WHERE op.id_operacion_padre IS NULL AND d->>'dni'=dni AND (d->>'pagada')::boolean
      AND (nullif(btrim(p_codigo),'') IS NULL OR strpos(lower(coalesce(d->>'codigo','')),lower(btrim(p_codigo)))>0)
    ORDER BY op.id DESC LIMIT 30
  ) q;
  RETURN jsonb_build_object('items',items);
END;
$function$
