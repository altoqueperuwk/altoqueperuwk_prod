CREATE OR REPLACE FUNCTION public.f_private_compensacion_usuario_vincular_auth(p_id_usuario bigint)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_usuario public.tb_usuario%ROWTYPE; v_auth uuid; v_total bigint;
BEGIN
  SELECT * INTO v_usuario FROM public.tb_usuario WHERE id=p_id_usuario FOR UPDATE;
  IF v_usuario.id IS NULL THEN RAISE EXCEPTION 'El usuario vinculado no existe'; END IF;
  IF nullif(btrim(v_usuario.email),'') IS NULL THEN RAISE EXCEPTION 'Configura el correo del usuario antes de guardar su ficha'; END IF;
  SELECT count(*) INTO v_total FROM public.tb_usuario WHERE lower(btrim(email))=lower(btrim(v_usuario.email));
  IF v_total<>1 THEN RAISE EXCEPTION 'El correo corresponde a varios usuarios operativos; corrige el duplicado antes de vincular'; END IF;
  SELECT count(*), (array_agg(id))[1] INTO v_total,v_auth FROM auth.users
    WHERE lower(btrim(email))=lower(btrim(v_usuario.email)) AND deleted_at IS NULL;
  IF v_total=0 THEN RAISE EXCEPTION 'El usuario % no tiene cuenta de acceso en Supabase Auth. Completa su alta de acceso antes de guardar la ficha',v_usuario.username; END IF;
  IF v_total<>1 THEN RAISE EXCEPTION 'El correo tiene varias cuentas de acceso; revisa la identidad antes de vincular'; END IF;
  PERFORM id FROM auth.users WHERE id=v_auth AND email_confirmed_at IS NOT NULL
    AND lower(btrim(email))=lower(btrim(v_usuario.email)) AND deleted_at IS NULL FOR SHARE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'El usuario % debe confirmar su correo de acceso antes de vincular la ficha',v_usuario.username;
  END IF;
  IF v_usuario.auth_user_id IS NOT NULL AND v_usuario.auth_user_id IS DISTINCT FROM v_auth THEN
    RAISE EXCEPTION 'El usuario ya está vinculado a otra cuenta Auth; revisa la identidad sin reemplazarla automáticamente';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=v_auth AND id<>p_id_usuario) THEN
    RAISE EXCEPTION 'La cuenta Auth ya está vinculada a otro usuario operativo';
  END IF;
  IF v_usuario.auth_user_id IS NULL THEN
    UPDATE public.tb_usuario SET auth_user_id=v_auth WHERE id=p_id_usuario;
  END IF;
  RETURN v_auth;
END;
$function$
