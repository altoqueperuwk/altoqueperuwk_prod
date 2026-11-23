-- Aceptacion transaccional. SOLO desarrollo, despues de 43, 44 y 47.
-- El ejecutor atenciones-safetypay-backend.test.ts abre BEGIN y siempre ROLLBACK.
-- Usa usuarios/catalogos de desarrollo; no ejecutar de forma autonoma con COMMIT.
DO $$
DECLARE
  asesor public.tb_usuario%ROWTYPE;
  otro public.tb_usuario%ROWTYPE;
  administrador public.tb_usuario%ROWTYPE;
  pagador public.tb_usuario%ROWTYPE;
  pendiente public.tb_estado%ROWTYPE;
  pagado public.tb_estado%ROWTYPE;
  inactivo_id bigint;
  caja jsonb;
  regla record;
  operacion jsonb;
  listado jsonb;
  bono jsonb;
  id_op bigint;
  id_atencion bigint;
  id_reclamada bigint;
  base_id bigint;
  menu_id bigint;
  deposito timestamptz;
  mes date;
  atribucion record;
  meta_sede jsonb;
  total_antes integer;
  validas_antes integer;
  bono_antes integer;
  codigo text := 'QA-SAFETYPAY-AUTO-' || txid_current()::text;
BEGIN
  SELECT u.* INTO asesor FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE u.id_rol=4 AND u.auth_user_id IS NOT NULL ORDER BY (u.id=24) DESC,u.id LIMIT 1;
  SELECT u.* INTO otro FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE u.id_rol=4 AND u.auth_user_id IS NOT NULL AND u.id<>asesor.id ORDER BY u.id LIMIT 1;
  SELECT u.* INTO administrador FROM public.tb_usuario u WHERE u.id_rol=1 AND u.auth_user_id IS NOT NULL ORDER BY u.id LIMIT 1;
  SELECT u.* INTO pagador FROM public.tb_usuario u WHERE u.id_rol=2 AND u.auth_user_id IS NOT NULL ORDER BY u.id LIMIT 1;
  SELECT * INTO pendiente FROM public.tb_estado WHERE upper(btrim(nombre))='PENDIENTE' ORDER BY id LIMIT 1;
  SELECT * INTO pagado FROM public.tb_estado WHERE upper(btrim(nombre))='PAGADO' ORDER BY id LIMIT 1;
  IF asesor.id IS NULL OR otro.id IS NULL OR administrador.id IS NULL OR pagador.id IS NULL
     OR pendiente.id IS NULL OR pagado.id IS NULL THEN
    RAISE EXCEPTION 'Fixture: se requieren ATC, otro ATC, administrador y pagador con autenticacion, y estados Pendiente/Pagado';
  END IF;

  -- Usar un mes cubierto por la asignacion de desarrollo; el ultimo segundo
  -- local permite pagar al mes siguiente sin depender del reloj del servidor.
  SELECT (date_trunc('month',ax.fecha_inicio::timestamp)+interval '1 month - 1 second') AT TIME ZONE 'America/Lima'
    INTO deposito FROM public.tb_compensacion_asignacion ax
    JOIN public.tb_compensacion_colaborador c ON c.id=ax.id_colaborador
    JOIN public.tb_estado e ON e.id=ax.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE c.id_usuario=asesor.id AND ax.fecha_fin IS NULL
    ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1;
  IF deposito IS NULL THEN RAISE EXCEPTION 'Fixture: ATC requiere una asignacion activa abierta'; END IF;
  mes := (deposito AT TIME ZONE 'America/Lima')::date;

  SELECT id INTO menu_id FROM public.tb_permiso_menu WHERE ruta='/compensaciones/atenciones';
  -- Permisos temporales de consulta. Se revierten con toda la prueba.
  INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado)
    SELECT u.id,menu_id,u.id_estado FROM public.tb_usuario u WHERE u.id IN(asesor.id,otro.id)
      AND NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu
        WHERE pu.id_usuario=u.id AND pu.id_permiso_menu=menu_id AND pu.id_estado=u.id_estado);

  PERFORM set_config('request.jwt.claim.sub',asesor.auth_user_id::text,true);
  listado := public.f_get_compensacion_atenciones(mes);
  total_antes := (listado->>'total')::integer;
  validas_antes := (listado->>'validas')::integer;
  bono := public.f_get_compensacion_atc_bono_seguimiento('COLABORADOR_MES_ATENCIONES',mes);
  IF bono->>'atenciones_validas' IS NULL THEN
    RAISE EXCEPTION 'Fixture: ATC requiere asignacion y acceso al seguimiento del bono';
  END IF;
  bono_antes := (bono->>'atenciones_validas')::integer;

  caja := public.f_get_tb_ruta_operacion_caja_ingreso_principal('safetypay');
  SELECT r.id_codigo_servicio,cs.nombre servicio,r.id_comunidad,co.nombre comunidad INTO regla
    FROM public.tb_reglas_efectivizacion r
    JOIN public.tb_codigo_servicio cs ON cs.id=r.id_codigo_servicio
    JOIN public.tb_comunidad co ON co.id=r.id_comunidad
    JOIN public.tb_estado e ON e.id=r.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE r.id_banco=(caja->>'id_banco')::bigint AND cs.nombre ILIKE '%SafetyPay%'
    ORDER BY r.id LIMIT 1;
  IF caja IS NULL OR regla.id_codigo_servicio IS NULL THEN
    RAISE EXCEPTION 'Fixture: configurar caja primaria y regla SafetyPay activa en desarrollo';
  END IF;

  -- Registro y pago mediante las RPC existentes, sin redefinirlas.
  operacion := public.f_post_tb_operacion_proceso(
    p_id_codigo_servicio=>regla.id_codigo_servicio,p_nombre_codigo_servicio=>regla.servicio,
    p_tipo_servicio=>'EFECTIVIZACION',p_id_comunidad=>regla.id_comunidad,p_nombre_comunidad=>regla.comunidad,
    p_tipo_documento_cliente=>1,p_dni_cliente=>'99997847',p_monto_deposito_cliente=>1000,
    p_codigo_operacion_deposito_cliente=>codigo,p_fecha_deposito_cliente=>deposito,
    p_id_empresa_ingreso=>(caja->>'id_empresa')::bigint,p_nombre_empresa_ingreso=>caja->>'nombre_empresa',
    p_id_estado=>pendiente.id,p_nombre_estado=>pendiente.nombre,
    p_id_usuario=>asesor.id,p_nombre_usuario=>asesor.nombre,
    p_id_usuario_gestor=>asesor.id,p_nombre_usuario_gestor=>asesor.nombre,
    p_ruta_actual=>'safetypay',p_fecha_pendiente=>now());
  IF operacion ? 'error' THEN RAISE EXCEPTION 'Registro RPC: %',operacion->>'error'; END IF;
  id_op := (operacion->>'id')::bigint;
  SELECT id INTO id_atencion FROM public.tb_compensacion_atencion WHERE id_operacion_raiz=id_op AND estado='VIGENTE';
  IF id_op IS NULL OR id_atencion IS NULL THEN RAISE EXCEPTION 'No se vinculo la operacion nueva'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_atencion WHERE id=id_atencion
      AND id_usuario_asesor=asesor.id AND fecha_atencion=deposito AND id_operacion_pagada=id_op
      AND operacion_snapshot->>'fuente_vinculo'='SAFETYPAY_AUTOMATICO_V1'
      AND operacion_snapshot->>'codigo'=codigo) THEN
    RAISE EXCEPTION 'Vinculo sin identidad, fecha o datos de operacion correctos';
  END IF;
  listado := public.f_get_compensacion_atenciones(mes,1,100);
  IF (listado->>'total')::integer<>total_antes+1 OR (listado->>'validas')::integer<>validas_antes
     OR NOT EXISTS(SELECT 1 FROM jsonb_array_elements(listado->'items') x
       WHERE (x->>'id')::bigint=id_atencion AND NOT (x->>'contabiliza')::boolean) THEN
    RAISE EXCEPTION 'La pendiente debe aparecer inmediatamente sin contar';
  END IF;
  bono := public.f_get_compensacion_atc_bono_seguimiento('COLABORADOR_MES_ATENCIONES',mes);
  IF (bono->>'atenciones_validas')::integer<>bono_antes THEN RAISE EXCEPTION 'Una pendiente conto para el bono'; END IF;

  PERFORM set_config('request.jwt.claim.sub',pagador.auth_user_id::text,true);
  operacion := public.f_patch_tb_operacion_proceso_pagado(id_op,pagado.id,pagado.nombre,deposito+interval '1 day',pagador.id,pagador.nombre);
  IF operacion ? 'error' THEN RAISE EXCEPTION 'Pago RPC: %',operacion->>'error'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso WHERE id=id_op
      AND id_usuario=asesor.id AND id_usuario_gestor=pagador.id) THEN
    RAISE EXCEPTION 'El pago no conservo creador y gestor separados';
  END IF;
  SELECT a.id_plan,a.id_sucursal INTO atribucion
  FROM public.tb_compensacion_colaborador c
  JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
  JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  WHERE c.id_usuario=asesor.id AND a.fecha_inicio<=(deposito+interval '1 day')::date
    AND (a.fecha_fin IS NULL OR a.fecha_fin>=(deposito+interval '1 day')::date)
  ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  IF atribucion.id_plan IS NULL OR atribucion.id_sucursal IS NULL THEN
    RAISE EXCEPTION 'La asesora debe tener plan y sede activos al pagar la operacion';
  END IF;
  meta_sede:=public.f_private_compensacion_meta_evaluar(
    atribucion.id_plan,atribucion.id_sucursal,(deposito+interval '1 day')::date);
  IF (meta_sede->>'operaciones')::integer<1 OR (meta_sede->>'acumulado')::numeric<1000 THEN
    RAISE EXCEPTION 'SafetyPay pagada no se atribuyo a la meta de la sede del ATC: %',meta_sede;
  END IF;
  IF (meta_sede->>'meta_heredada')::boolean IS NULL THEN
    RAISE EXCEPTION 'La evaluacion debe declarar si la meta mensual es heredada';
  END IF;
  PERFORM set_config('request.jwt.claim.sub',asesor.auth_user_id::text,true);
  listado := public.f_get_compensacion_atenciones(mes,1,100);
  IF (listado->>'total')::integer<>total_antes+1 OR (listado->>'validas')::integer<>validas_antes+1 THEN
    RAISE EXCEPTION 'El pago no valido la misma atencion';
  END IF;
  bono := public.f_get_compensacion_atc_bono_seguimiento('COLABORADOR_MES_ATENCIONES',mes);
  IF (bono->>'atenciones_validas')::integer<>bono_antes+1 THEN RAISE EXCEPTION 'La pagada no conto automaticamente en el bono'; END IF;
  listado := public.f_get_compensacion_atenciones((deposito+interval '1 day')::date,1,100);
  IF EXISTS(SELECT 1 FROM jsonb_array_elements(listado->'items') x WHERE (x->>'id')::bigint=id_atencion) THEN
    RAISE EXCEPTION 'El pago traslado la atencion al mes siguiente';
  END IF;
  operacion := public.f_post_compensacion_atencion(id_op);
  IF (operacion->>'id')::bigint<>id_atencion THEN RAISE EXCEPTION 'El reintento manual duplico la atencion'; END IF;
  IF jsonb_array_length(public.f_get_compensacion_atencion_operaciones(codigo,NULL::text))<>0 THEN
    RAISE EXCEPTION 'El buscador ofrecio una operacion ya vinculada';
  END IF;

  PERFORM set_config('request.jwt.claim.sub',otro.auth_user_id::text,true);
  listado := public.f_get_compensacion_atenciones(mes,1,100);
  IF EXISTS(SELECT 1 FROM jsonb_array_elements(listado->'items') x WHERE (x->>'id')::bigint=id_atencion) THEN
    RAISE EXCEPTION 'Otro ATC pudo ver la atencion ajena';
  END IF;
  PERFORM set_config('request.jwt.claim.sub',administrador.auth_user_id::text,true);
  -- La consulta de administrador incluye la fila aunque no sea su creador.
  IF NOT (public.f_get_compensacion_atencion_contexto()->>'es_admin')::boolean THEN RAISE EXCEPTION 'Falta contexto administrador'; END IF;
  listado := public.f_get_compensacion_atenciones(mes,1,100);
  IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(listado->'items') x WHERE (x->>'id')::bigint=id_atencion) THEN
    RAISE EXCEPTION 'Administrador no pudo consultar la fila';
  END IF;
  PERFORM public.f_patch_compensacion_atencion_liberar(id_atencion,'Correccion QA con rollback');
  PERFORM set_config('request.jwt.claim.sub',asesor.auth_user_id::text,true);
  bono := public.f_get_compensacion_atc_bono_seguimiento('COLABORADOR_MES_ATENCIONES',mes);
  IF (bono->>'atenciones_validas')::integer<>bono_antes THEN RAISE EXCEPTION 'La liberada sigue contando'; END IF;
  operacion := public.f_post_compensacion_atencion(id_op);
  id_reclamada := (operacion->>'id')::bigint;
  IF id_reclamada=id_atencion OR (SELECT count(*) FROM public.tb_compensacion_atencion WHERE id_operacion_raiz=id_op)<>2 THEN
    RAISE EXCEPTION 'La nueva vinculacion manual perdio historial';
  END IF;

  SELECT least(coalesce(min(id),0),0)-100 INTO base_id FROM public.tb_operacion_proceso;
  -- Otra ruta, servicio distinto y una derivada no deben autovincularse.
  INSERT INTO public.tb_operacion_proceso(id,id_usuario,id_operacion_padre,tipo_servicio,ruta_origen,fecha_deposito_cliente)
    OVERRIDING SYSTEM VALUE VALUES
    (base_id,asesor.id,NULL,'EFECTIVIZACION','interbank',deposito),
    (base_id-1,asesor.id,NULL,'POS','safetypay',deposito),
    (base_id-2,asesor.id,base_id,'EFECTIVIZACION','safetypay',deposito);
  -- Un creador distinto de la sesion y un creador administrativo no acreditan ATC.
  PERFORM set_config('request.jwt.claim.sub',otro.auth_user_id::text,true);
  INSERT INTO public.tb_operacion_proceso(id,id_usuario,tipo_servicio,ruta_origen,fecha_deposito_cliente)
    OVERRIDING SYSTEM VALUE VALUES(base_id-3,asesor.id,'EFECTIVIZACION','safetypay',deposito);
  PERFORM set_config('request.jwt.claim.sub',administrador.auth_user_id::text,true);
  INSERT INTO public.tb_operacion_proceso(id,id_usuario,tipo_servicio,ruta_origen,fecha_deposito_cliente)
    OVERRIDING SYSTEM VALUE VALUES(base_id-4,administrador.id,'EFECTIVIZACION','safetypay',deposito);
  PERFORM set_config('request.jwt.claim.sub','',true);
  INSERT INTO public.tb_operacion_proceso(id,id_usuario,tipo_servicio,ruta_origen,fecha_deposito_cliente)
    OVERRIDING SYSTEM VALUE VALUES(base_id-5,asesor.id,'EFECTIVIZACION','safetypay',deposito);
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_atencion WHERE id_operacion_raiz BETWEEN base_id-5 AND base_id) THEN
    RAISE EXCEPTION 'Se vinculo una ruta, servicio, derivada o identidad excluida';
  END IF;
  PERFORM set_config('request.jwt.claim.sub',asesor.auth_user_id::text,true);
  BEGIN
    INSERT INTO public.tb_operacion_proceso(id,id_usuario,tipo_servicio,ruta_origen)
      OVERRIDING SYSTEM VALUE VALUES(base_id-6,asesor.id,'EFECTIVIZACION','safetypay');
    RAISE EXCEPTION 'La operacion sin fecha debio fallar';
  EXCEPTION WHEN not_null_violation THEN
    IF SQLERRM NOT LIKE '%fecha_deposito_cliente%' THEN RAISE; END IF;
  END;
  IF EXISTS(SELECT 1 FROM public.tb_operacion_proceso WHERE id=base_id-6) THEN
    RAISE EXCEPTION 'El error de fecha dejo una operacion huerfana';
  END IF;
  SELECT id INTO inactivo_id FROM public.tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1;
  IF inactivo_id IS NULL THEN RAISE EXCEPTION 'Fixture: se requiere estado Inactivo'; END IF;
  UPDATE public.tb_usuario SET id_estado=inactivo_id WHERE id=asesor.id;
  INSERT INTO public.tb_operacion_proceso(id,id_usuario,tipo_servicio,ruta_origen,fecha_deposito_cliente)
    OVERRIDING SYSTEM VALUE VALUES(base_id-7,asesor.id,'EFECTIVIZACION','safetypay',deposito);
  UPDATE public.tb_usuario SET id_estado=asesor.id_estado WHERE id=asesor.id;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_atencion WHERE id_operacion_raiz=base_id-7) THEN
    RAISE EXCEPTION 'Un ATC inactivo genero una atencion';
  END IF;
  IF has_function_privilege('authenticated','public.f_private_compensacion_atencion_safetypay_insertar()','EXECUTE')
     OR has_function_privilege('anon','public.f_private_compensacion_atencion_safetypay_insertar()','EXECUTE') THEN
    RAISE EXCEPTION 'La funcion privada es ejecutable por clientes';
  END IF;
END;
$$;

SELECT 'SafetyPay automatico: registro/pago reales, mes, bono, aislamiento y liberacion OK' AS resultado;
