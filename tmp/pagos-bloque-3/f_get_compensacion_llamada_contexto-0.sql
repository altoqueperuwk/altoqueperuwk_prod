CREATE OR REPLACE FUNCTION public.f_get_compensacion_llamada_contexto()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_contexto jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('CATALOGO_EVIDENCIAS', 'CONSULTAR');
  RETURN jsonb_build_object(
    'id_usuario', (v_contexto->>'id_usuario')::bigint,
    'id_colaborador', NULLIF(v_contexto->>'id_colaborador','')::bigint,
    'puede_registrar', COALESCE((v_contexto->>'puede_registrar')::boolean,false),
    'puede_aprobar', COALESCE((v_contexto->>'puede_aprobar')::boolean,false),
    'puede_revisar', COALESCE((v_contexto->>'puede_revisar')::boolean,false)
  );
END;
$function$
