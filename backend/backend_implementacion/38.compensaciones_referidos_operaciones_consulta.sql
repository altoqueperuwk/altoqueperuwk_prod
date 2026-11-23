-- Consulta de evidencia operativa. No cambia elegibilidad ni aprueba bonos.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_contexto()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_ctx jsonb; v_admin boolean;
BEGIN
 v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','CONSULTAR');
 v_admin:=COALESCE((v_ctx->>'es_super_admin')::boolean,false);
 RETURN jsonb_build_object('id_usuario',(v_ctx->>'id_usuario')::bigint,
   'id_colaborador',NULLIF(v_ctx->>'id_colaborador','')::bigint,
   'puede_registrar',COALESCE((v_ctx->>'puede_registrar')::boolean,false),
   'puede_aprobar',v_admin AND COALESCE((v_ctx->>'puede_aprobar')::boolean,false),
   'puede_revisar',v_admin AND COALESCE((v_ctx->>'puede_revisar')::boolean,false));
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_referido_contexto() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_referido_contexto() TO authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_operaciones(
  p_id bigint DEFAULT NULL, p_dni varchar DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_ctx jsonb; v_ref public.tb_compensacion_referido%ROWTYPE;
 v_dni varchar; v_candidate jsonb; v_items jsonb;
BEGIN
 v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','CONSULTAR');
 IF NOT COALESCE((v_ctx->>'es_super_admin')::boolean,false) THEN
   RAISE EXCEPTION 'Solo el administrador puede consultar operaciones para validar referidos';
 END IF;
 IF p_id IS NOT NULL THEN
   SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id;
   IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
   PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'CONSULTAR',false);
   v_dni:=v_ref.documento_referido_snapshot;
   v_candidate:=public.f_get_compensacion_referido_operacion(p_id);
 ELSE
   v_dni:=btrim(p_dni);
 END IF;
 IF v_dni IS NULL OR v_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 digitos'; END IF;
 SELECT COALESCE(jsonb_agg(to_jsonb(q) ORDER BY q.fecha DESC,q.id DESC),'[]'::jsonb) INTO v_items FROM (
   SELECT op.id,op.tipo_servicio servicio,op.nombre_banco_cliente banco,
     op.monto_deposito_cliente monto,op.nombre_estado estado,op.comision_servicio porcentaje,
     COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) fecha,
     op.codigo_operacion_deposito_cliente codigo,
     COALESCE((v_candidate->>'id')::bigint=op.id,false) seleccionable,
     CASE WHEN (v_candidate->>'id')::bigint=op.id THEN 'Siguiente operacion elegible para validar'
       WHEN upper(btrim(op.nombre_estado)) IS DISTINCT FROM 'PAGADO' THEN 'No esta pagada; no acredita una efectivizacion completada'
       WHEN p_id IS NULL THEN 'Consulta informativa; registra o abre el referido para evaluar el bono'
       ELSE 'No es la siguiente operacion elegible: revisar tipo, tasa del 1% o vinculacion previa'
     END motivo
   FROM public.tb_operacion_proceso op
   WHERE op.dni_cliente=v_dni AND (p_id IS NULL OR op.id_cliente=v_ref.id_cliente)
     AND (p_id IS NOT NULL OR v_ctx->>'alcance'='GLOBAL' OR EXISTS (
       SELECT 1 FROM public.tb_usuario u WHERE u.id IN (op.id_usuario,op.id_usuario_gestor)
         AND ((v_ctx->>'alcance'='SEDE' AND u.id_sucursal=(v_ctx->>'id_sucursal_alcance')::bigint)
           OR (v_ctx->>'alcance'='PROPIO' AND u.id=(v_ctx->>'id_usuario')::bigint))
     ))
   ORDER BY COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) DESC,op.id DESC LIMIT 100
 ) q;
 RETURN jsonb_build_object('dni',v_dni,'items',v_items,'limite',100);
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_referido_operaciones(bigint,varchar) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_referido_operaciones(bigint,varchar) TO authenticated;

-- Los importes declarados no acreditan operaciones ni generan bonos aprobados.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_declaracion(
  p_dni varchar, p_notas varchar, p_clave uuid, p_nombre varchar, p_monto numeric, p_id_banco bigint
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE
  v_resultado jsonb; v_banco varchar; v_declaracion jsonb; v_anterior jsonb;
BEGIN
  PERFORM public.f_private_compensacion_contexto('REFERIDOS','REGISTRAR');
  IF NULLIF(btrim(p_nombre),'') IS NULL OR length(btrim(p_nombre))>250 THEN
    RAISE EXCEPTION 'Ingresa el nombre del referido (hasta 250 caracteres)';
  END IF;
  IF p_monto IS NULL OR p_monto::text IN ('NaN','Infinity','-Infinity') OR p_monto<=0
    OR p_monto<>round(p_monto,2) OR p_monto>999999999999.99 THEN
    RAISE EXCEPTION 'Ingresa un monto mayor a cero, con hasta dos decimales';
  END IF;
  SELECT nombre INTO v_banco FROM public.tb_banco WHERE id=p_id_banco AND id_estado=1;
  IF v_banco IS NULL THEN RAISE EXCEPTION 'Selecciona un banco activo'; END IF;
  -- La función base serializa por usuario/clave y conserva la autorización y el estado pendiente.
  v_resultado := public.f_post_compensacion_referido(p_dni,p_notas,p_clave);
  v_declaracion := jsonb_build_object('nombre',btrim(p_nombre),'monto',p_monto,'id_banco',p_id_banco,'banco',v_banco);
  SELECT datos->'declaracion_referido' INTO v_anterior FROM public.tb_compensacion_evento
    WHERE id=(v_resultado->>'id_evento')::bigint FOR UPDATE;
  IF v_anterior IS NOT NULL THEN
    IF (v_anterior - 'banco') IS DISTINCT FROM (v_declaracion - 'banco') THEN
      RAISE EXCEPTION 'La clave de registro corresponde a otra declaración';
    END IF;
    RETURN v_resultado;
  END IF;
  UPDATE public.tb_compensacion_evento SET datos=COALESCE(datos,'{}'::jsonb)||jsonb_build_object('declaracion_referido',v_declaracion)
    WHERE id=(v_resultado->>'id_evento')::bigint AND estado_evento='PENDIENTE';
  IF NOT FOUND THEN RAISE EXCEPTION 'Solo se puede declarar un referido pendiente'; END IF;
  UPDATE public.tb_compensacion_referido SET nombre_referido_snapshot=btrim(p_nombre)
    WHERE id=(v_resultado->>'id')::bigint;
  RETURN v_resultado;
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_referido_declaracion(varchar,varchar,uuid,varchar,numeric,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_referido_declaracion(varchar,varchar,uuid,varchar,numeric,bigint) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_get_compensacion_referido_operaciones','f_get_compensacion_referido_contexto','f_post_compensacion_referido_declaracion')
ORDER BY n.nspname, p.proname;
