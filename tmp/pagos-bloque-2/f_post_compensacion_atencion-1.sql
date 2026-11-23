CREATE OR REPLACE FUNCTION public.f_post_compensacion_atencion(p_id_operacion bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; d jsonb; r bigint; a public.tb_compensacion_atencion%ROWTYPE;
BEGIN
  ctx:=public.f_private_compensacion_atencion_contexto();
  SELECT coalesce(id_operacion_padre,id) INTO r FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
  IF NOT coalesce((ctx->>'puede_registrar')::boolean,false) THEN RAISE EXCEPTION 'El registro corresponde al asesor; administracion puede consultar y liberar'; END IF;
  IF r IS NULL THEN RAISE EXCEPTION 'Operacion no disponible'; END IF;
  PERFORM 1 FROM public.tb_operacion_proceso WHERE id=r FOR UPDATE;
  d:=public.f_private_compensacion_atencion_operacion(r);
  PERFORM 1 FROM public.tb_operacion_proceso WHERE id=(d->>'id')::bigint FOR UPDATE;
  d:=public.f_private_compensacion_atencion_operacion(r);
  -- El usuario operativo no identifica al asesor de Pancake. La vinculacion manual
  -- pertenece al asesor autenticado y mantiene una sola atencion vigente por raiz.
  IF NOT coalesce((d->>'pagada')::boolean,false) THEN
    RAISE EXCEPTION 'La operacion debe estar pagada y disponible';
  END IF;
  IF d->>'fecha' IS NULL THEN
    RAISE EXCEPTION 'La operacion no tiene fecha_deposito_cliente; solicita corregir el archivo de origen';
  END IF;
  SELECT * INTO a FROM public.tb_compensacion_atencion WHERE id_operacion_raiz=r AND estado='VIGENTE';
  IF a.id IS NOT NULL THEN
    IF a.id_usuario_asesor=(ctx->>'id_usuario')::bigint THEN RETURN to_jsonb(a); END IF;
    RAISE EXCEPTION 'La operacion ya tiene una atencion vigente';
  END IF;
  INSERT INTO public.tb_compensacion_atencion(id_operacion_raiz,id_operacion_pagada,id_usuario_asesor,fecha_atencion,operacion_snapshot)
    VALUES(r,(d->>'id')::bigint,(ctx->>'id_usuario')::bigint,(d->>'fecha')::timestamptz,d) RETURNING * INTO a;
  RETURN to_jsonb(a);
END;
$function$
