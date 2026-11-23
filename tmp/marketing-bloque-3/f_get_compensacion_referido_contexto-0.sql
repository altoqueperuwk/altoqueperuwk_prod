CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_contexto()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_ctx jsonb; v_admin boolean;
BEGIN
 v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','CONSULTAR');
 v_admin:=COALESCE((v_ctx->>'es_super_admin')::boolean,false);
 RETURN jsonb_build_object('id_usuario',(v_ctx->>'id_usuario')::bigint,
   'id_colaborador',NULLIF(v_ctx->>'id_colaborador','')::bigint,
   'puede_registrar',COALESCE((v_ctx->>'puede_registrar')::boolean,false),
   'puede_agregar_efectivizacion',v_admin,'puede_revertir',v_admin,
   'puede_aprobar',COALESCE((v_ctx->>'puede_aprobar')::boolean,false),
   'puede_revisar',COALESCE((v_ctx->>'puede_revisar')::boolean,false));
END;
$function$
