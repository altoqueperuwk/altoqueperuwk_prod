-- Administración de calificaciones. Depende de 18, 19, 20 y 27.
-- Sin cambios de tablas. Conserva la evidencia original en el historial.
CREATE OR REPLACE FUNCTION public.f_patch_compensacion_calificacion_administrar(
  p_id bigint, p_accion text, p_version timestamptz, p_motivo text,
  p_estrellas integer DEFAULT NULL, p_dni text DEFAULT NULL, p_comentario text DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE
  v_ctx jsonb; v_evento public.tb_compensacion_evento%ROWTYPE;
  v_accion text:=upper(btrim(p_accion)); v_actor bigint; v_paso integer;
  v_estado text; v_datos jsonb; v_descripcion text;
BEGIN
  v_ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'APROBAR',true);
  IF NOT coalesce((v_ctx->>'es_super_admin')::boolean,false) THEN
    RAISE EXCEPTION 'Solo el administrador puede modificar calificaciones';
  END IF;
  v_actor:=(v_ctx->>'id_usuario')::bigint;
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=p_id;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo
    WHERE id=v_evento.id_tipo_evento AND codigo='CALIFICACION_PRESENCIAL') THEN
    RAISE EXCEPTION 'El registro no es una calificación presencial';
  END IF;
  IF p_version IS NULL OR p_version IS DISTINCT FROM v_evento.fecha_actualizacion THEN
    RAISE EXCEPTION 'La calificación cambió. Actualice la lista antes de continuar';
  END IF;
  IF v_accion IS NULL OR v_accion NOT IN('EDITAR','PENDIENTE','RECHAZADO') THEN
    RAISE EXCEPTION 'Acción de calificación no válida';
  END IF;
  IF v_evento.estado_evento NOT IN('PENDIENTE','APROBADO','RECHAZADO') THEN
    RAISE EXCEPTION 'La calificación no admite modificaciones en su estado actual';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo
    WHERE periodo=v_evento.periodo_imputacion AND estado_periodo IN('APROBADO','CERRADO')) THEN
    RAISE EXCEPTION 'El periodo está aprobado o cerrado';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion_detalle d
    JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion
    WHERE d.id_evento=p_id AND l.estado_liquidacion NOT IN('REEMPLAZADA','ANULADA')) THEN
    RAISE EXCEPTION 'La calificación está incluida en una liquidación vigente';
  END IF;
  IF nullif(btrim(p_motivo),'') IS NULL THEN RAISE EXCEPTION 'Indique el motivo del cambio'; END IF;
  IF v_accion<>'EDITAR' AND v_actor=v_evento.id_usuario_registra THEN
    RAISE EXCEPTION 'El usuario que registró la calificación no puede resolverla';
  END IF;
  IF (v_accion='PENDIENTE' AND v_evento.estado_evento='PENDIENTE')
    OR (v_accion='RECHAZADO' AND v_evento.estado_evento='RECHAZADO') THEN
    RAISE EXCEPTION 'La calificación ya tiene ese estado';
  END IF;
  v_datos:=v_evento.datos; v_descripcion:=v_evento.descripcion;
  IF v_accion='EDITAR' THEN
    IF p_estrellas IS NULL OR p_estrellas NOT BETWEEN 1 AND 5 THEN RAISE EXCEPTION 'Estrellas entre 1 y 5'; END IF;
    IF nullif(btrim(p_dni),'') IS NOT NULL AND btrim(p_dni)!~'^[0-9]{8}$' THEN RAISE EXCEPTION 'El DNI debe tener 8 dígitos'; END IF;
    IF length(coalesce(p_comentario,''))>2000 THEN RAISE EXCEPTION 'Comentario máximo de 2000 caracteres'; END IF;
    v_datos:=v_datos||jsonb_build_object('estrellas',p_estrellas,'cliente_documento',nullif(btrim(p_dni),''));
    v_descripcion:=nullif(btrim(p_comentario),'');
  END IF;
  v_estado:=CASE WHEN v_accion='RECHAZADO' THEN 'RECHAZADO' ELSE 'PENDIENTE' END;
  SELECT coalesce(max(numero_paso),0)+1 INTO v_paso FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
  INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
  VALUES(p_id,v_paso,'ADMIN_CALIFICACION',CASE WHEN v_estado='RECHAZADO' THEN 'RECHAZADO' ELSE 'ENVIADO' END,
    btrim(p_motivo),v_actor,jsonb_build_object('accion',v_accion,'anterior',to_jsonb(v_evento),
      'nuevo',jsonb_build_object('datos',v_datos,'descripcion',v_descripcion,'estado_evento',v_estado)));
  UPDATE public.tb_compensacion_evento SET datos=v_datos,descripcion=v_descripcion,estado_evento=v_estado,
    id_regla_aplicada=NULL,base_calculo=NULL,cantidad=NULL,tarifa_aplicada=NULL,importe_aprobado=NULL,
    fecha_actualizacion=clock_timestamp() WHERE id=p_id;
  -- El snapshot de tarifa/validez de registro se conserva: no se recalcula con reglas actuales.
  RETURN jsonb_build_object('id',p_id,'estado_evento',v_estado);
END;
$$;
REVOKE ALL ON FUNCTION public.f_patch_compensacion_calificacion_administrar(bigint,text,timestamptz,text,integer,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_patch_compensacion_calificacion_administrar(bigint,text,timestamptz,text,integer,text,text) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_patch_compensacion_calificacion_administrar')
ORDER BY n.nspname,p.proname;
