-- Desarrollo, dentro de BEGIN/ROLLBACK administrados por el ejecutor. Dependencias 47 y 48.
DO $$
DECLARE asesor public.tb_usuario%ROWTYPE; otro public.tb_usuario%ROWTYPE; admin public.tb_usuario%ROWTYPE;
  menu bigint; activo bigint; contexto jsonb; resultado jsonb; listado jsonb; codigo text:='QA-META-SAFETYPAY-'||txid_current(); n bigint;
BEGIN
  SELECT u.* INTO asesor FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado
    WHERE u.id_rol=4 AND u.auth_user_id IS NOT NULL AND upper(e.nombre)='ACTIVO' ORDER BY (u.id=24) DESC,u.id LIMIT 1;
  SELECT u.* INTO otro FROM public.tb_usuario u WHERE u.id_rol=4 AND u.auth_user_id IS NOT NULL AND u.id<>asesor.id ORDER BY u.id LIMIT 1;
  SELECT u.* INTO admin FROM public.tb_usuario u WHERE u.id_rol=1 AND u.auth_user_id IS NOT NULL ORDER BY u.id LIMIT 1;
  SELECT id INTO activo FROM public.tb_estado WHERE upper(nombre)='ACTIVO' ORDER BY id LIMIT 1;
  SELECT id INTO menu FROM public.tb_permiso_menu WHERE ruta='/compensaciones/otros-bonos/meta_sede_safetypay';
  IF asesor.id IS NULL OR otro.id IS NULL OR admin.id IS NULL OR menu IS NULL THEN RAISE EXCEPTION 'Faltan usuarios o permiso Meta SafetyPay'; END IF;
  DELETE FROM public.tb_permiso_usuario WHERE id_usuario=asesor.id AND id_permiso_menu IN(
    SELECT id FROM public.tb_permiso_menu WHERE ruta IN('/operaciones/interbank','/operaciones/safetypay','/compensaciones/atenciones'));
  INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado) VALUES(asesor.id,menu,activo)
    ON CONFLICT(id_usuario,id_permiso_menu) DO UPDATE SET id_estado=EXCLUDED.id_estado;
  PERFORM set_config('request.jwt.claim.sub',asesor.auth_user_id::text,true);
  contexto:=public.f_get_compensacion_safetypay_registro_contexto();
  resultado:=public.f_post_compensacion_safetypay_operacion(codigo,'99994801',1,1000,(contexto#>>'{comunidades,0,id}')::bigint,CURRENT_DATE);
  IF resultado->>'id' IS NULL THEN RAISE EXCEPTION 'No se confirmo registro desde Meta'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso WHERE id=(resultado->>'id')::bigint AND id_usuario=asesor.id
    AND lower(ruta_origen)='safetypay' AND upper(nombre_estado)='PENDIENTE') THEN RAISE EXCEPTION 'Registro no es una operacion pendiente del ATC'; END IF;
  listado:=public.f_get_compensacion_safetypay_operaciones(CURRENT_DATE,1,100);
  IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(listado->'items') x WHERE x->>'codigo'=codigo AND NOT (x->>'contabiliza')::boolean) THEN
    RAISE EXCEPTION 'La tabla de Meta no muestra el registro pendiente'; END IF;
  SELECT count(*) INTO n FROM public.tb_operacion_proceso WHERE codigo_operacion_deposito_cliente=codigo;
  BEGIN
    PERFORM public.f_post_compensacion_safetypay_operacion(codigo,'99994801',1,1000,(contexto#>>'{comunidades,0,id}')::bigint,CURRENT_DATE);
    RAISE EXCEPTION 'Duplicado permitido';
  EXCEPTION WHEN raise_exception THEN IF SQLERRM='Duplicado permitido' THEN RAISE; END IF; END;
  IF (SELECT count(*) FROM public.tb_operacion_proceso WHERE codigo_operacion_deposito_cliente=codigo)<>n THEN RAISE EXCEPTION 'Duplicado dejo otra operacion'; END IF;
  BEGIN
    PERFORM public.f_post_compensacion_safetypay_operacion(codigo||'INVALIDO','123',1,1000,(contexto#>>'{comunidades,0,id}')::bigint,CURRENT_DATE);
    RAISE EXCEPTION 'Documento invalido permitido';
  EXCEPTION WHEN raise_exception THEN IF SQLERRM='Documento invalido permitido' THEN RAISE; END IF; END;
  INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado) VALUES(otro.id,menu,activo)
    ON CONFLICT(id_usuario,id_permiso_menu) DO UPDATE SET id_estado=EXCLUDED.id_estado;
  PERFORM set_config('request.jwt.claim.sub',otro.auth_user_id::text,true);
  listado:=public.f_get_compensacion_safetypay_operaciones(CURRENT_DATE,1,100);
  IF EXISTS(SELECT 1 FROM jsonb_array_elements(listado->'items') x WHERE x->>'codigo'=codigo) THEN RAISE EXCEPTION 'Se expuso el registro a otro ATC'; END IF;
  DELETE FROM public.tb_permiso_usuario WHERE id_usuario=otro.id AND id_permiso_menu=menu;
  BEGIN
    PERFORM public.f_get_compensacion_safetypay_registro_contexto(); RAISE EXCEPTION 'Sin permiso pudo registrar';
  EXCEPTION WHEN raise_exception THEN IF SQLERRM='Sin permiso pudo registrar' THEN RAISE; END IF; END;
  PERFORM set_config('request.jwt.claim.sub',admin.auth_user_id::text,true);
  BEGIN
    PERFORM public.f_get_compensacion_safetypay_registro_contexto(); RAISE EXCEPTION 'Administrador pudo registrar como ATC';
  EXCEPTION WHEN raise_exception THEN IF SQLERRM='Administrador pudo registrar como ATC' THEN RAISE; END IF; END;
END;
$$;
