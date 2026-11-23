-- Registro de llamada + celular opcional del cliente, en la misma transacción.
-- Dependencias: 02, 27 y 37 vigentes. Sin cambios estructurales ni tarifas.
-- Conserva la firma original de f_post_compensacion_llamada_registrar para otros clientes.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_llamada_contacto(
  p_dni varchar,
  p_nombre varchar,
  p_clave uuid,
  p_celular text DEFAULT NULL,
  p_id_colaborador bigint DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth
AS $$
DECLARE
  v_ctx jsonb;
  v_key text;
  v_phone text := nullif(btrim(p_celular),'');
  v_old public.tb_compensacion_evento%ROWTYPE;
  v_result jsonb;
  v_cliente bigint;
BEGIN
  v_ctx:=public.f_private_compensacion_llamada_contexto('REGISTRAR');
  IF v_phone IS NOT NULL AND v_phone !~ '^[0-9]{7,15}$' THEN
    RAISE EXCEPTION 'Ingresa un celular de 7 a 15 digitos o dejalo vacio';
  END IF;
  IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro'; END IF;
  v_key:='LLAMADA:'||(v_ctx->>'id_usuario')||':'||p_clave::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_key,0));
  SELECT * INTO v_old FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=v_key;
  -- La RPC existente valida identidad, beneficiario, sede, DNI, nombre e
  -- idempotencia, crea/actualiza tb_cliente y envía la llamada a revisión.
  v_result:=public.f_post_compensacion_llamada_registrar(p_dni,p_nombre,p_clave,p_id_colaborador);
  IF v_old.id IS NOT NULL THEN
    IF nullif(v_old.datos->>'cliente_celular','') IS DISTINCT FROM v_phone THEN
      RAISE EXCEPTION 'La clave ya corresponde a otra llamada o celular';
    END IF;
    RETURN v_result;
  END IF;
  SELECT ref.id_cliente INTO v_cliente FROM public.tb_compensacion_evento_referencia ref
  WHERE ref.id_evento=(v_result->>'id')::bigint AND ref.tipo_referencia='CLIENTE' ORDER BY ref.id LIMIT 1;
  IF v_cliente IS NULL THEN RAISE EXCEPTION 'No se pudo vincular el cliente de la llamada'; END IF;
  -- Vacío significa no informado: no elimina un celular existente.
  IF v_phone IS NOT NULL THEN
    PERFORM public.f_patch_tb_cliente(p_id=>v_cliente,p_celular=>v_phone::bigint);
  END IF;
  UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('cliente_celular',v_phone)
  WHERE id=(v_result->>'id')::bigint;
  RETURN v_result;
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_llamada_contacto(varchar,varchar,uuid,text,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_llamada_contacto(varchar,varchar,uuid,text,bigint) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_post_compensacion_llamada_contacto')
ORDER BY n.nspname,p.proname;
