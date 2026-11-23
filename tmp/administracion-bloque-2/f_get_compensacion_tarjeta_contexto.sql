CREATE OR REPLACE FUNCTION public.f_get_compensacion_tarjeta_contexto()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; puede_capturar boolean; tipo bigint;
BEGIN
  ctx := public.f_private_compensacion_contexto('TARJETAS','CONSULTAR');
  puede_capturar:=COALESCE((ctx->>'puede_registrar')::boolean,false);
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=3 AND NOT coalesce(flag_super_admin,false)) THEN
    SELECT id INTO tipo FROM public.tb_compensacion_evento_tipo WHERE codigo='SEGURIDAD_TARJETA';
    BEGIN
      PERFORM public.f_private_compensacion_evento_tarifa_registro(tipo,(ctx->>'id_colaborador')::bigint,now());
    EXCEPTION WHEN raise_exception THEN puede_capturar:=false;
    END;
  END IF;
  RETURN jsonb_build_object(
    'id_usuario',(ctx->>'id_usuario')::bigint,
    'id_colaborador',NULLIF(ctx->>'id_colaborador','')::bigint,
    'puede_registrar',puede_capturar,
    'puede_aprobar',COALESCE((ctx->>'puede_aprobar')::boolean,false),
    'puede_revisar',COALESCE((ctx->>'puede_revisar')::boolean,false)
  );
END;
$function$
