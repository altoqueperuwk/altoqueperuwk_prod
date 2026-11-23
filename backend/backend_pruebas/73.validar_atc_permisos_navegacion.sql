-- Pruebas posteriores a 73.compensaciones_atc_navegacion_consolidada.sql.
-- PENDIENTES, no ejecutadas. SOLO staging aislado, como propietario de funciones
-- y tablas. Primera transaccion READ ONLY; segunda simula revocaciones y termina
-- en ROLLBACK. Ante un error, ejecutar ROLLBACK antes de continuar.
-- No ejecuta RPC de captura, regeneracion de QR, pagos ni liquidaciones.
-- No usa datos inventados: requiere al menos un ATC real de prueba con perfil vigente.

BEGIN TRANSACTION READ ONLY;
DO $$
DECLARE u record; ruta text; nav jsonb; rutas text[]; entradas text[];
  canonicas text[] := ARRAY[
    '/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/calificaciones',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/referidos',
    '/compensaciones/llamadas','/compensaciones/tarjetas-erroneas','/compensaciones/atenciones',
    '/compensaciones/otros-bonos/propuesta_innovacion'];
  probados integer:=0;
BEGIN
  FOREACH ruta IN ARRAY canonicas LOOP
    IF NOT public.f_private_compensacion_atc_ruta_permitida(ruta) THEN
      RAISE EXCEPTION 'Ruta canonica denegada: %',ruta;
    END IF;
  END LOOP;
  FOREACH ruta IN ARRAY ARRAY['/compensaciones','/compensaciones/colaboradores',
    '/compensaciones/otros-bonos/bono_puntualidad','/compensaciones/otros-bonos/tiktok_live',
    '/compensaciones/mis-bonos-descuentos','/compensaciones/liquidaciones',
    '/compensaciones/liquidaciones?vista=bonos-descuentos','/compensaciones/configuracion',
    '/compensaciones/cierres','/compensaciones/reportes','/compensaciones/evidencias',
    '/compensaciones/incidencias','/compensaciones/otros-bonos/liderazgo_subordinado',
    '/compensaciones/otros-bonos/colaborador_mes_atenciones'] LOOP
    IF public.f_private_compensacion_atc_ruta_permitida(ruta) THEN
      RAISE EXCEPTION 'Ruta ajena/alias aceptado como menu: %',ruta;
    END IF;
  END LOOP;
  IF public.f_private_compensacion_atc_ruta_permitida(NULL) THEN RAISE EXCEPTION 'NULL permitido'; END IF;
  IF NOT public.f_private_compensacion_atc_ruta_permitida('/operaciones/pos') THEN
    RAISE EXCEPTION 'La politica invade Operaciones';
  END IF;
  FOREACH ruta IN ARRAY ARRAY['public.f_private_compensacion_contexto(character varying,character varying)',
    'public.f_private_compensacion_atc_ruta_permitida(text)',
    'public.f_private_compensacion_calificacion_propia()'] LOOP
    IF has_function_privilege('authenticated',ruta,'EXECUTE') OR has_function_privilege('anon',ruta,'EXECUTE') THEN
      RAISE EXCEPTION 'Helper privado expuesto: %',ruta;
    END IF;
  END LOOP;
  IF NOT has_function_privilege('authenticated','public.f_get_tb_navegacion_x_usuario(bigint)','EXECUTE')
    OR has_function_privilege('anon','public.f_get_tb_navegacion_x_usuario(bigint)','EXECUTE') THEN
    RAISE EXCEPTION 'Grants de navegacion incorrectos';
  END IF;
  -- Claim reservado a la sesion propietaria de pruebas; no es una RPC nueva.
  PERFORM set_config('request.jwt.claim.role','service_role',true);
  PERFORM set_config('request.jwt.claims','{"role":"service_role"}',true);
  FOR u IN SELECT x.id FROM public.tb_usuario x
    JOIN public.tb_estado eu ON eu.id=x.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    WHERE x.id_rol=4 AND NOT coalesce(x.flag_super_admin,false)
  LOOP
    nav:=public.f_get_tb_navegacion_x_usuario(u.id);
    SELECT coalesce(array_agg(r),ARRAY[]::text[]) INTO rutas
      FROM jsonb_array_elements_text(nav->'rutas_permitidas') r WHERE r LIKE '/compensaciones/%';
    IF NOT rutas<@canonicas THEN RAISE EXCEPTION 'ATC % tiene rutas adicionales: %',u.id,rutas; END IF;
    SELECT coalesce(array_agg(item->>'ruta'),ARRAY[]::text[]) INTO entradas
    FROM (SELECT g item FROM jsonb_array_elements(nav->'menus') g
      UNION ALL SELECT c FROM jsonb_array_elements(nav->'menus') g
        CROSS JOIN LATERAL jsonb_array_elements(g->'children') c) t
    WHERE item->>'ruta' LIKE '/compensaciones/%';
    IF NOT entradas<@rutas OR cardinality(entradas)<>cardinality(rutas) THEN
      RAISE EXCEPTION 'Menu/rutas divergentes para ATC %',u.id;
    END IF;
    IF cardinality(rutas)>0 AND (cardinality(rutas)<>9 OR NOT canonicas<@rutas) THEN
      RAISE EXCEPTION 'ATC habilitado % no tiene las nueve opciones',u.id;
    END IF;
    IF EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu
      JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
      WHERE pu.id_usuario=u.id AND (pm.ruta='/atencion/mi-enlace-qr' OR
        ((pm.ruta LIKE '/compensaciones/%' OR pm.ruta='/compensaciones') AND NOT pm.ruta=ANY(canonicas)))) THEN
      RAISE EXCEPTION 'Permiso legacy/ajeno ATC activo para %',u.id;
    END IF;
    probados:=probados+1;
  END LOOP;
  IF probados=0 THEN RAISE EXCEPTION 'Sin ATC reales para probar navegacion'; END IF;
  RAISE NOTICE 'READ ONLY: navegacion/ACL verificadas para % ATC',probados;
END;
$$;
ROLLBACK;

BEGIN;
DO $$
DECLARE usuario public.tb_usuario%ROWTYPE; ctx jsonb; recurso text; accion text;
  destino text; permiso bigint; activo bigint; inactivo bigint; denegado boolean;
  snapshot_otros jsonb; snapshot_accesos jsonb;
BEGIN
  SELECT id INTO STRICT activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO';
  SELECT id INTO STRICT inactivo FROM public.tb_estado WHERE upper(btrim(nombre))='INACTIVO';
  SELECT u.* INTO usuario FROM public.tb_usuario u
    JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id AND c.id_estado=activo
    JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id AND a.id_estado=activo
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE' AND ca.id_estado=activo
    WHERE u.id_rol=4 AND u.id_estado=activo AND NOT coalesce(u.flag_super_admin,false) AND u.auth_user_id IS NOT NULL
      AND c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
      AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date)
      AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
      AND (SELECT count(*) FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
        WHERE pu.id_usuario=u.id AND pu.id_estado=activo AND pm.id_estado=activo
          AND public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) AND pm.ruta LIKE '/compensaciones/%')=9
    ORDER BY u.id LIMIT 1;
  IF usuario.id IS NULL THEN RAISE EXCEPTION 'Falta fixture ATC vigente con las nueve opciones; no se omiten pruebas'; END IF;
  SELECT coalesce(jsonb_agg(to_jsonb(pu) ORDER BY pu.id),'[]') INTO snapshot_otros
    FROM public.tb_permiso_usuario pu JOIN public.tb_usuario u ON u.id=pu.id_usuario
    WHERE u.id_rol IS DISTINCT FROM 4 OR coalesce(u.flag_super_admin,false);
  SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY a.id),'[]') INTO snapshot_accesos FROM public.tb_compensacion_acceso a;
  PERFORM set_config('request.jwt.claim.sub',usuario.auth_user_id::text,true);
  PERFORM set_config('request.jwt.claim.role','authenticated',true);
  PERFORM set_config('request.jwt.claims',jsonb_build_object('sub',usuario.auth_user_id,'role','authenticated','email',usuario.email)::text,true);

  -- Navegacion solo de la sesion; no se puede consultar otro usuario.
  denegado:=false;
  BEGIN PERFORM public.f_get_tb_navegacion_x_usuario(-1);
  EXCEPTION WHEN raise_exception THEN denegado:=true; END;
  IF NOT denegado THEN RAISE EXCEPTION 'Navegacion admite otra identidad'; END IF;
  ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
  IF ctx->>'alcance' IS DISTINCT FROM 'PROPIO' THEN RAISE EXCEPTION 'Resumen no es propio'; END IF;

  -- Mis Bonos/Puntualidad/seguimientos: aliases de lectura -> Resumen.
  FOREACH recurso IN ARRAY ARRAY['MIS_BONOS','BONO:BONO_PUNTUALIDAD',
    'BONO:LIDERAZGO_SUBORDINADO','BONO:COLABORADOR_MES_ATENCIONES'] LOOP
    ctx:=public.f_private_compensacion_contexto(recurso::varchar,'CONSULTAR');
    IF ctx->>'alcance' IS DISTINCT FROM 'PROPIO' OR (ctx->>'id_usuario')::bigint<>usuario.id
      OR coalesce((ctx->>'es_super_admin')::boolean,true) OR (ctx->>'id_colaborador') IS NULL THEN
      RAISE EXCEPTION 'Alias no conserva identidad/alcance propio: %',recurso;
    END IF;
    FOREACH accion IN ARRAY ARRAY['REGISTRAR','EDITAR','REVISAR','APROBAR','PAGAR','CERRAR','CONFIGURAR'] LOOP
      IF coalesce((ctx->>('puede_'||lower(accion)))::boolean,true) THEN RAISE EXCEPTION 'Capacidad de escritura en alias'; END IF;
      denegado:=false;
      BEGIN PERFORM public.f_private_compensacion_contexto(recurso::varchar,accion::varchar);
      EXCEPTION WHEN raise_exception THEN denegado:=true; END;
      IF NOT denegado THEN RAISE EXCEPTION 'Alias permite %: %',accion,recurso; END IF;
    END LOOP;
    destino:='/compensaciones/resumen';
    SELECT pu.id INTO STRICT permiso FROM public.tb_permiso_usuario pu
      JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu AND pm.ruta=destino AND pm.id_estado=activo
      WHERE pu.id_usuario=usuario.id AND pu.id_estado=activo;
    UPDATE public.tb_permiso_usuario SET id_estado=inactivo WHERE id=permiso;
    denegado:=false;
    BEGIN PERFORM public.f_private_compensacion_contexto(recurso::varchar,'CONSULTAR');
    EXCEPTION WHEN raise_exception THEN denegado:=true; END;
    IF NOT denegado THEN RAISE EXCEPTION 'Alias sin permiso canonico: %',recurso; END IF;
    -- Incluso una asignacion legacy activa no sustituye el destino canonico.
    INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado,id_usuario_registra)
      SELECT usuario.id,pm.id,activo,usuario.id FROM public.tb_permiso_menu pm
      WHERE pm.id_estado=activo AND pm.ruta=
        CASE WHEN recurso='MIS_BONOS' THEN '/compensaciones/mis-bonos-descuentos'
          ELSE '/compensaciones/otros-bonos/'||lower(substring(recurso FROM 6)) END
      ON CONFLICT(id_usuario,id_permiso_menu) DO UPDATE SET id_estado=EXCLUDED.id_estado;
    IF NOT FOUND THEN RAISE EXCEPTION 'Falta menu legacy para probar %',recurso; END IF;
    ctx:=public.f_get_tb_navegacion_x_usuario(usuario.id);
    IF (ctx->'rutas_permitidas') ? destino THEN RAISE EXCEPTION 'Alias legacy restaura destino canonico'; END IF;
    denegado:=false;
    BEGIN PERFORM public.f_private_compensacion_contexto(recurso::varchar,'CONSULTAR');
    EXCEPTION WHEN raise_exception THEN denegado:=true; END;
    IF NOT denegado THEN RAISE EXCEPTION 'Permiso legacy habilita alias: %',recurso; END IF;
    UPDATE public.tb_permiso_usuario SET id_estado=activo WHERE id=permiso;
  END LOOP;

  -- LIVE conserva captura/edicion contextual propias con evidencia via 55/58.
  -- No se ejecutan las RPC de captura: se prueba su autorizacion compartida.
  FOREACH accion IN ARRAY ARRAY['CONSULTAR','REGISTRAR','EDITAR'] LOOP
    ctx:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE',accion::varchar);
    IF ctx->>'alcance' IS DISTINCT FROM 'PROPIO'
      OR (ctx->>'id_usuario')::bigint IS DISTINCT FROM usuario.id
      OR (ctx->>'id_colaborador') IS NULL
      OR coalesce((ctx->>'es_super_admin')::boolean,true)
      OR NOT coalesce((ctx->>'puede_registrar')::boolean,false)
      OR NOT coalesce((ctx->>'puede_editar')::boolean,false) THEN
      RAISE EXCEPTION 'LIVE pierde captura/edicion propia: %',accion;
    END IF;
    FOREACH recurso IN ARRAY ARRAY['REVISAR','APROBAR','PAGAR','CERRAR','CONFIGURAR'] LOOP
      IF coalesce((ctx->>('puede_'||lower(recurso)))::boolean,true) THEN
        RAISE EXCEPTION 'LIVE habilita capacidad administrativa: %',recurso;
      END IF;
    END LOOP;
  END LOOP;
  FOREACH accion IN ARRAY ARRAY['REVISAR','APROBAR','PAGAR','CERRAR','CONFIGURAR'] LOOP
    denegado:=false;
    BEGIN PERFORM public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE',accion::varchar);
    EXCEPTION WHEN raise_exception THEN denegado:=true; END;
    IF NOT denegado THEN RAISE EXCEPTION 'LIVE permite %',accion; END IF;
  END LOOP;
  SELECT pu.id INTO STRICT permiso FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu AND pm.ruta='/compensaciones/atenciones' AND pm.id_estado=activo
    WHERE pu.id_usuario=usuario.id AND pu.id_estado=activo;
  UPDATE public.tb_permiso_usuario SET id_estado=inactivo WHERE id=permiso;
  -- El permiso legacy activo por si solo nunca autoriza consulta ni captura LIVE.
  INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado,id_usuario_registra)
    SELECT usuario.id,pm.id,activo,usuario.id FROM public.tb_permiso_menu pm
    WHERE pm.ruta='/compensaciones/otros-bonos/tiktok_live' AND pm.id_estado=activo
    ON CONFLICT(id_usuario,id_permiso_menu) DO UPDATE SET id_estado=EXCLUDED.id_estado;
  IF NOT FOUND THEN RAISE EXCEPTION 'Falta menu legacy LIVE para la prueba negativa'; END IF;
  FOREACH accion IN ARRAY ARRAY['CONSULTAR','REGISTRAR','EDITAR'] LOOP
    denegado:=false;
    BEGIN PERFORM public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE',accion::varchar);
    EXCEPTION WHEN raise_exception THEN denegado:=true; END;
    IF NOT denegado THEN RAISE EXCEPTION 'LIVE sin permiso Atenciones permite %',accion; END IF;
  END LOOP;
  UPDATE public.tb_permiso_usuario SET id_estado=activo WHERE id=permiso;

  -- Colaboradores, nominas y administracion no son aliases de consulta.
  FOREACH recurso IN ARRAY ARRAY['COLABORADORES','LIQUIDACIONES','CIERRES','CONFIGURACION','REPORTES','EVIDENCIAS','INCIDENCIAS'] LOOP
    denegado:=false;
    BEGIN PERFORM public.f_private_compensacion_contexto(recurso::varchar,'CONSULTAR');
    EXCEPTION WHEN raise_exception THEN denegado:=true; END;
    IF NOT denegado THEN RAISE EXCEPTION 'ATC accede a recurso ajeno: %',recurso; END IF;
  END LOOP;
  IF public.f_private_compensacion_calificacion_propia() IS NULL THEN RAISE EXCEPTION 'QR canonico no disponible'; END IF;
  UPDATE public.tb_permiso_usuario pu SET id_estado=inactivo FROM public.tb_permiso_menu pm
    WHERE pu.id_usuario=usuario.id AND pm.id=pu.id_permiso_menu AND pm.ruta='/compensaciones/calificaciones';
  INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado,id_usuario_registra)
    SELECT usuario.id,pm.id,activo,usuario.id FROM public.tb_permiso_menu pm
    WHERE pm.ruta='/atencion/mi-enlace-qr' AND pm.id_estado=activo
    ON CONFLICT(id_usuario,id_permiso_menu) DO UPDATE SET id_estado=EXCLUDED.id_estado;
  IF NOT FOUND THEN RAISE EXCEPTION 'Falta menu legacy QR para la prueba negativa'; END IF;
  IF public.f_private_compensacion_calificacion_propia() IS NOT NULL THEN RAISE EXCEPTION 'QR funciona solo con alias legacy'; END IF;

  -- Menu inactivo tampoco autoriza un alias aunque la asignacion siga activa.
  UPDATE public.tb_permiso_menu SET id_estado=inactivo WHERE ruta='/compensaciones/resumen';
  denegado:=false;
  BEGIN PERFORM public.f_private_compensacion_contexto('MIS_BONOS','CONSULTAR');
  EXCEPTION WHEN raise_exception THEN denegado:=true; END;
  IF NOT denegado THEN RAISE EXCEPTION 'Alias con catalogo inactivo'; END IF;
  -- Perfil incompleto y usuario inactivo no reciben acceso por defecto.
  UPDATE public.tb_compensacion_asignacion a SET id_estado=inactivo
    FROM public.tb_compensacion_colaborador c WHERE c.id=a.id_colaborador AND c.id_usuario=usuario.id;
  denegado:=false;
  BEGIN PERFORM public.f_private_compensacion_contexto('ASISTENCIA','CONSULTAR');
  EXCEPTION WHEN raise_exception THEN denegado:=true; END;
  IF NOT denegado THEN RAISE EXCEPTION 'ATC sin asignacion autorizado'; END IF;
  UPDATE public.tb_usuario SET id_estado=inactivo WHERE id=usuario.id;
  denegado:=false;
  BEGIN PERFORM public.f_private_compensacion_contexto('ASISTENCIA','CONSULTAR');
  EXCEPTION WHEN raise_exception THEN denegado:=true; END;
  IF NOT denegado THEN RAISE EXCEPTION 'ATC inactivo autorizado'; END IF;
  IF snapshot_otros IS DISTINCT FROM (SELECT coalesce(jsonb_agg(to_jsonb(pu) ORDER BY pu.id),'[]')
    FROM public.tb_permiso_usuario pu JOIN public.tb_usuario u ON u.id=pu.id_usuario
    WHERE u.id_rol IS DISTINCT FROM 4 OR coalesce(u.flag_super_admin,false)) THEN
    RAISE EXCEPTION 'Se modificaron permisos de otros roles';
  END IF;
  IF snapshot_accesos IS DISTINCT FROM (SELECT coalesce(jsonb_agg(to_jsonb(a) ORDER BY a.id),'[]') FROM public.tb_compensacion_acceso a) THEN
    RAISE EXCEPTION 'Se modificaron accesos de compensaciones';
  END IF;
  RAISE NOTICE 'Accesos/aliases ATC verificados; revertir toda la transaccion ahora';
END;
$$;
ROLLBACK;
