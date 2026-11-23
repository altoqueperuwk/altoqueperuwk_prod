-- Marketing bloque 1. Requiere SQL90. Alcance personal; sin tablas, tarifas o permisos nuevos.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_perfil(p_col bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE r jsonb; n integer;
BEGIN
 SELECT count(*),jsonb_agg(jsonb_build_object('codigo',ca.codigo,'nombre',ca.nombre,'fecha_inicio',a.fecha_inicio,'fecha_fin',a.fecha_fin))->0 INTO n,r
 FROM public.tb_usuario u JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
 JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
 JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
 JOIN public.tb_estado ect ON ect.id=ca.id_estado AND upper(btrim(ect.nombre))='ACTIVO'
 WHERE u.auth_user_id=auth.uid() AND u.id_rol=6 AND NOT coalesce(u.flag_super_admin,false) AND c.id=p_col
 AND ca.codigo='DISENO_MARKETING'
 AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN c.fecha_ingreso AND coalesce(c.fecha_cese,'infinity'::date)
 AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date);
 IF n<>1 THEN RAISE EXCEPTION 'Marketing requiere una asignacion laboral activa, unica y vigente del area'; END IF;
 RETURN r;
END; $function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_ruta_permitida(p_ruta text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
 SELECT CASE WHEN p_ruta IS NULL THEN false
 WHEN split_part(split_part(rtrim(p_ruta,'/'),'?',1),'#',1) IN('/sistema','/reportes','/dashboard')
   OR p_ruta LIKE '/sistema/%' OR p_ruta LIKE '/reportes/%' THEN false
 WHEN p_ruta='/compensaciones' OR p_ruta LIKE '/compensaciones/%' THEN split_part(split_part(rtrim(p_ruta,'/'),'?',1),'#',1)
   IN('/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/mis-bonos-descuentos')
 ELSE true END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_ruta_permitida(text) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_contexto(p_recurso character varying, p_accion character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_actor public.tb_usuario%ROWTYPE;
  v_id_colaborador bigint;
  v_es_super_admin boolean := false;
  v_permitido boolean := false;
  v_ruta text;
  v_jefe boolean;
  v_alias_atc boolean := false;
  v_capacidades jsonb;
  v_es_evidencia boolean;
  v_recurso character varying := UPPER(TRIM(COALESCE(p_recurso, '')));
  v_accion character varying := UPPER(TRIM(COALESCE(p_accion, '')));
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Se requiere una sesion autenticada';
  END IF;

  SELECT u.*
  INTO v_actor
  FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id = u.id_estado
  WHERE u.auth_user_id = auth.uid()
    AND UPPER(e.nombre) = 'ACTIVO'
  LIMIT 1;

  IF v_actor.id IS NULL THEN
    RAISE EXCEPTION 'El usuario autenticado no tiene un perfil operativo activo';
  END IF;

  SELECT c.id
  INTO v_id_colaborador
  FROM public.tb_compensacion_colaborador c
  JOIN public.tb_estado e ON e.id = c.id_estado
  WHERE c.id_usuario = v_actor.id
    AND UPPER(e.nombre) = 'ACTIVO'
  LIMIT 1;

  -- Mantener la misma semantica administrativa del sistema actual:
  -- el rol Administrador (id_rol = 1) tambien tiene alcance global aunque
  -- su flag_super_admin no haya sido marcado de forma individual.
  v_es_super_admin := COALESCE(v_actor.flag_super_admin, false)
    OR v_actor.id_rol = 1;
  v_es_evidencia := v_recurso IN ('EVIDENCIAS','CATALOGO_EVIDENCIAS','LLAMADAS','REFERIDOS','CALIFICACIONES','TARJETAS','AUDITORIA')
    OR (v_recurso LIKE 'BONO:%' AND EXISTS (
      SELECT 1 FROM public.tb_compensacion_evento_tipo t
      JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE t.categoria='OTRO' AND t.codigo=substring(v_recurso FROM 6) AND t.codigo<>'META_AREA'));
  IF (v_recurso NOT IN('RESUMEN','MIS_BONOS','COLABORADORES','ASISTENCIA','INCIDENCIAS','LIQUIDACIONES','CIERRES','CONFIGURACION','REPORTES') AND NOT v_es_evidencia)
    OR v_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR','REVISAR','APROBAR','PAGAR','CERRAR','CONFIGURAR') THEN
    RAISE EXCEPTION 'Recurso o acción de compensaciones inválido';
  END IF;
  IF NOT v_es_super_admin AND v_actor.id_rol=3 AND v_actor.id_sucursal IS NULL THEN
    RAISE EXCEPTION 'El jefe de sede debe tener una sede asignada';
  END IF;

  IF v_es_super_admin THEN
    RETURN jsonb_build_object(
      'id_usuario', v_actor.id,
      'id_sucursal_usuario', v_actor.id_sucursal,
      'id_colaborador', v_id_colaborador,
      'es_super_admin', true,
      'recurso', v_recurso,
      'accion', v_accion,
      'alcance', 'GLOBAL',
      'id_sucursal_alcance', NULL,
      'puede_consultar',true,'puede_registrar',true,'puede_editar',true,
      'puede_revisar',true,'puede_aprobar',true,'puede_pagar',true,'puede_cerrar',true,'puede_configurar',true
    );
  END IF;

  IF v_actor.id_rol=6 THEN
    PERFORM public.f_private_compensacion_marketing_perfil(v_id_colaborador);
    IF v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA') OR
      (v_accion<>'CONSULTAR' AND NOT(v_recurso='ASISTENCIA' AND v_accion='REGISTRAR')) THEN
      RAISE EXCEPTION 'Marketing bloque 1: consulta propia y solicitud de correccion, sin gestion administrativa';
    END IF;
  END IF;
  IF v_actor.id_rol=2 THEN
    PERFORM public.f_private_compensacion_pagos_perfil(v_id_colaborador);
    IF v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA','CATALOGO_EVIDENCIAS','REFERIDOS','CALIFICACIONES','AUDITORIA',
      'BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:REPORTE_ABANDONO') OR
      v_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR') THEN
      RAISE EXCEPTION 'Pagos: captura y consulta propias, sin gestion administrativa';
    END IF;
  END IF;
  IF v_recurso='LIQUIDACIONES' THEN RAISE EXCEPTION 'Liquidaciones es exclusiva de administracion'; END IF;
  IF v_actor.id_rol=3 AND v_recurso IN('CIERRES','CONFIGURACION','REPORTES') THEN
    RAISE EXCEPTION 'La administracion de planillas, cierres y configuracion no corresponde a Jefatura';
  END IF;
  v_ruta := CASE v_recurso
    WHEN 'RESUMEN' THEN '/compensaciones/resumen'
    WHEN 'MIS_BONOS' THEN '/compensaciones/mis-bonos-descuentos'
    WHEN 'COLABORADORES' THEN '/compensaciones/colaboradores'
    WHEN 'ASISTENCIA' THEN '/compensaciones/asistencia'
    WHEN 'EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'CATALOGO_EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'LLAMADAS' THEN '/compensaciones/llamadas'
    WHEN 'REFERIDOS' THEN '/compensaciones/referidos'
    WHEN 'CALIFICACIONES' THEN '/compensaciones/calificaciones'
    WHEN 'TARJETAS' THEN '/compensaciones/tarjetas-erroneas'
    WHEN 'INCIDENCIAS' THEN '/compensaciones/incidencias'
    WHEN 'AUDITORIA' THEN '/compensaciones/auditoria-activa'
    WHEN 'LIQUIDACIONES' THEN '/compensaciones/liquidaciones'
    WHEN 'CIERRES' THEN '/compensaciones/cierres'
    WHEN 'CONFIGURACION' THEN '/compensaciones/configuracion'
    WHEN 'REPORTES' THEN '/compensaciones/reportes'
    ELSE CASE WHEN v_recurso LIKE 'BONO:%' THEN '/compensaciones/otros-bonos/'||lower(substring(v_recurso FROM 6)) END END;
  IF v_actor.id_rol IN(2,6) AND v_recurso='MIS_BONOS' THEN v_ruta:='/compensaciones/resumen'; END IF;
  IF v_ruta IS NULL THEN RAISE EXCEPTION 'Recurso de compensaciones inválido: %',v_recurso; END IF;
  -- Alias internos de lectura: la antigua asignacion nunca es autoridad.
  -- Colaboradores y EVIDENCIAS NO son aliases: siguen denegados a ATC.
  IF v_actor.id_rol=4 THEN
    IF v_id_colaborador IS NULL OR NOT EXISTS (
      SELECT 1 FROM public.tb_compensacion_colaborador c
      JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
      JOIN public.tb_estado ec ON ec.id=ca.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
      WHERE c.id=v_id_colaborador AND c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
        AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date)
        AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
    ) THEN RAISE EXCEPTION 'ATC requiere colaborador y asignacion vigentes'; END IF;
    v_alias_atc := v_recurso IN ('MIS_BONOS','BONO:BONO_PUNTUALIDAD',
      'BONO:LIDERAZGO_SUBORDINADO','BONO:COLABORADOR_MES_ATENCIONES');
    IF v_alias_atc THEN
      IF v_accion<>'CONSULTAR' THEN RAISE EXCEPTION 'Alias ATC exclusivo de lectura propia'; END IF;
      v_ruta := '/compensaciones/resumen';
    END IF;
    -- La URL legacy LIVE es alias; el recurso conserva captura/edicion propias
    -- con evidencia en Todos los Registros y permiso canonico para toda accion.
    -- ATC_LIVE_OPCION_80: conserva la ruta exacta BONO:TIKTOK_LIVE.
  END IF;
  IF v_actor.id_rol=3 AND NOT public.f_private_compensacion_jefatura_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La opcion no corresponde a las responsabilidades de Jefatura';
  END IF;
  IF v_actor.id_rol=5 AND NOT public.f_private_compensacion_facturacion_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La opcion no corresponde a las responsabilidades de Facturacion';
  END IF;
  -- El catálogo es una dependencia de las capturas específicas, no una entrada
  -- a Todos los Registros. Resolverlo desde una ruta vigente realmente asignada.
  IF v_actor.id_rol IN(2,4) AND v_recurso='CATALOGO_EVIDENCIAS' AND v_accion='CONSULTAR' THEN
    SELECT pm.ruta INTO v_ruta FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_actor.id AND CASE WHEN v_actor.id_rol=2 THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
        ELSE public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) END
      AND (pm.ruta IN('/compensaciones/auditoria-activa','/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/calificaciones','/compensaciones/tarjetas-erroneas')
        OR pm.ruta LIKE '/compensaciones/otros-bonos/%')
    ORDER BY pm.id LIMIT 1;
    IF v_ruta IS NULL THEN RAISE EXCEPTION 'No tiene acceso a los catalogos de capturas ATC'; END IF;
  END IF;
  IF v_actor.id_rol=4 AND NOT public.f_private_compensacion_atc_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La ruta de Compensaciones no corresponde al perfil Atencion al Cliente';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_actor.id AND (pm.ruta=v_ruta OR (
      v_recurso='CATALOGO_EVIDENCIAS' AND (
        pm.ruta IN('/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/calificaciones','/compensaciones/tarjetas-erroneas')
        OR pm.ruta LIKE '/compensaciones/otros-bonos/%')))
  ) THEN RAISE EXCEPTION 'No tiene acceso a la opción de Sistema: %',v_ruta; END IF;

  -- Sistema controla la entrada al módulo; el perfil controla acciones y alcance.
  -- No se requiere una segunda fila en tb_compensacion_acceso.
  v_jefe := coalesce(v_actor.id_rol=3,false);
  v_capacidades := jsonb_build_object(
    'puede_consultar',true,
    'puede_registrar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS'),
    'puede_editar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS'),
    'puede_revisar',v_jefe AND (v_es_evidencia OR v_recurso='INCIDENCIAS'),
    'puede_aprobar',v_jefe AND (v_es_evidencia OR v_recurso IN('INCIDENCIAS','ASISTENCIA')),
    'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  IF v_actor.id_rol=4 THEN
    -- Consulta no equivale a registro: premios automaticos, calificaciones y bandeja conjunta son solo lectura.
    v_capacidades := v_capacidades || jsonb_build_object(
      'puede_registrar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_editar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false
    );
  END IF;
  IF v_alias_atc THEN
    v_capacidades := jsonb_build_object('puede_consultar',true,'puede_registrar',false,
      'puede_editar',false,'puede_revisar',false,'puede_aprobar',false,
      'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  IF v_actor.id_rol=5 THEN
    v_capacidades:=v_capacidades||jsonb_build_object(
      'puede_registrar',v_recurso IN('ASISTENCIA','INCIDENCIAS','REFERIDOS','AUDITORIA','BONO:PROPUESTA_INNOVACION'),
      'puede_editar',v_recurso IN('ASISTENCIA','INCIDENCIAS','REFERIDOS','AUDITORIA','BONO:PROPUESTA_INNOVACION'),
      'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  IF v_actor.id_rol=2 THEN
    v_capacidades:=jsonb_build_object('puede_consultar',true,
      'puede_registrar',v_recurso IN('ASISTENCIA','REFERIDOS','AUDITORIA','BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:REPORTE_ABANDONO'),
      'puede_editar',v_recurso IN('REFERIDOS','BONO:PROPUESTA_INNOVACION'),'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  IF v_actor.id_rol=6 THEN
    v_capacidades:=jsonb_build_object('puede_consultar',true,'puede_registrar',v_recurso='ASISTENCIA',
      'puede_editar',false,'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  v_permitido := coalesce((v_capacidades->>('puede_'||lower(v_accion)))::boolean,false);

  IF NOT COALESCE(v_permitido, false) THEN
    RAISE EXCEPTION
      'No tiene permiso para la accion % en el recurso %',
      v_accion,
      v_recurso;
  END IF;

  RETURN jsonb_build_object(
    'id_usuario', v_actor.id,
    'id_sucursal_usuario', v_actor.id_sucursal,
    'id_colaborador', v_id_colaborador,
    'es_super_admin', false,
    'recurso', v_recurso,
    'accion', v_accion,
    'alcance', CASE WHEN v_jefe AND v_recurso<>'MIS_BONOS' THEN 'SEDE' ELSE 'PROPIO' END,
    'id_sucursal_alcance', CASE WHEN v_jefe AND v_recurso<>'MIS_BONOS' THEN v_actor.id_sucursal END
  ) || v_capacidades;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_mis_bonos_catalogo(p_id_rol bigint)
 RETURNS TABLE(codigo text, concepto text, tipo text, fuentes text[])
 LANGUAGE sql
 STABLE
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT ca.* FROM public.f_private_compensacion_mis_bonos_catalogo() ca WHERE p_id_rol=4
 UNION ALL
 SELECT j.* FROM (VALUES
 ('BONO_PUNTUALIDAD','Bono Puntualidad y Disciplina','BONO',ARRAY['BONO_PUNTUALIDAD']),
 ('BONO_META_SEDE','Bono por Meta de Sede (SafetyPay)','BONO',ARRAY['BONO_META_SEDE']),
 ('BONO_INNOVACION','Bono por Aporte e Innovación Operativa (Extra)','BONO',ARRAY['BONO_INNOVACION']),
 ('BONO_REGISTRO_PRESENCIAL','Atención / Registro Presencial','BONO',ARRAY['BONO_REGISTRO_PRESENCIAL']),
 ('BONO_LIDERAZGO','Bono Liderazgo','BONO',ARRAY['BONO_LIDERAZGO']),
 ('COMISION_REGISTRO_EFECTIVIZACION','Registro Nuevo y Efectivización','COMISION',ARRAY['COMISION_REGISTRO_EFECTIVIZACION']),
 ('COMISION_CALIFICACION_PRESENCIAL','Atención Presencial Calificada','COMISION',ARRAY['COMISION_CALIFICACION_PRESENCIAL']),
 ('COMISION_AUDITORIA_ACTIVA','Comisión de Auditoría Activa (Caza-Errores)','COMISION',ARRAY['COMISION_AUDITORIA_ACTIVA','BONO_REPORTE_INCIDENCIA']),
 ('COMISION_LLAMADA','Llamada / Contacto','COMISION',ARRAY['COMISION_LLAMADA']),
 ('COMISION_REFERIDO','Referido','COMISION',ARRAY['COMISION_REFERIDO']),
 ('COMISION_TIKTOK_LIVE','TIKTOK LIVE','COMISION',ARRAY['COMISION_TIKTOK_LIVE']),
 ('PENALIDAD_TARDANZA','Tardanza','DESCUENTO',ARRAY['PENALIDAD_TARDANZA']),
 ('JEFE_ERROR_SUPERVISION','Error Supervisión','DESCUENTO',ARRAY['JEFE_ERROR_SUPERVISION']),
 ('JEFE_ABANDONO_SOLIDARIO','Abandono Chat (Solidario)','DESCUENTO',ARRAY['JEFE_ABANDONO_SOLIDARIO']),
 ('JEFE_QUEJA_TARDIA','Queja Tardía / Omisión de Reporte','DESCUENTO',ARRAY['JEFE_QUEJA_TARDIA']),
 ('JEFE_UNIFORME','Falta de Uniforme (Jefatura)','DESCUENTO',ARRAY['JEFE_UNIFORME']),
 ('JEFE_ERROR_CUADRO','Error en Cuadro de Comisiones','DESCUENTO',ARRAY['JEFE_ERROR_CUADRO']),
 ('JEFE_INDISCIPLINA','Indisciplina Recurrente Activa','DESCUENTO',ARRAY['JEFE_INDISCIPLINA'])
 ) j(codigo,concepto,tipo,fuentes) WHERE p_id_rol=3
 UNION ALL
 -- ESQUEMA 12 p.4: solo clasificacion. Importes y condiciones provienen del motor.
 SELECT f.* FROM (VALUES
 ('BONO_PUNTUALIDAD','Bono Puntualidad y Disciplina','BONO',ARRAY['BONO_PUNTUALIDAD']),
 ('BONO_DETECCION_ERROR_PAGO','Detección de Error de Monto o Cuenta Antes / Después del Pago','BONO',ARRAY['BONO_DETECCION_ERROR_PAGO']),
 ('BONO_OPERACION_EXTRA','Operación Real No Registrada por Tienda / Pagos','BONO',ARRAY['BONO_OPERACION_EXTRA']),
 ('BONO_INNOVACION','Bono por Propuesta de Innovación','BONO',ARRAY['BONO_INNOVACION']),
 ('COMISION_REFERIDO','Referido','COMISION',ARRAY['COMISION_REFERIDO']),
 ('PENALIDAD_TARDANZA','Tardanza','DESCUENTO',ARRAY['PENALIDAD_TARDANZA']),
 ('FAC_ERROR_SOLUCION','Error con Solución','DESCUENTO',ARRAY['FAC_ERROR_SOLUCION']),
 ('FAC_ERROR_SIN_SOLUCION','Error sin Solución','DESCUENTO',ARRAY['FAC_ERROR_SIN_SOLUCION']),
 ('FAC_UNIFORME','Falta de Uniforme Completo','DESCUENTO',ARRAY['FAC_UNIFORME']),
 ('FAC_INDISCIPLINA','Indisciplina Recurrente Activa','DESCUENTO',ARRAY['FAC_INDISCIPLINA'])
 ) f(codigo,concepto,tipo,fuentes) WHERE p_id_rol=5
 UNION ALL
 SELECT p.* FROM (VALUES
 ('BONO_PUNTUALIDAD','Bono Puntualidad y Disciplina','BONO',ARRAY['BONO_PUNTUALIDAD']),
 ('BONO_CUADRE_PERFECTO','Cuadre Perfecto','BONO',ARRAY['BONO_CUADRE_PERFECTO']),
 ('BONO_REPORTE_ABANDONO','Bono por Reporte de Abandono Comercial','BONO',ARRAY['BONO_REPORTE_ABANDONO']),
 ('BONO_DETECCION_ERROR_MANUAL','Deteccion de Error en Datos Manuales / Codigos','BONO',ARRAY['BONO_DETECCION_ERROR_MANUAL']),
 ('BONO_INNOVACION','Bono por Propuesta de Innovación','BONO',ARRAY['BONO_INNOVACION']),
 ('BONO_REGISTRO_PRESENCIAL','Atención / Registro Presencial','BONO',ARRAY['BONO_REGISTRO_PRESENCIAL']),
 ('COMISION_REFERIDO','Referido','COMISION',ARRAY['COMISION_REFERIDO']),
 ('COMISION_TIKTOK_LIVE','TIKTOK LIVE','COMISION',ARRAY['COMISION_TIKTOK_LIVE']),
 ('COMISION_REGISTRO_EFECTIVIZACION','Registro Nuevo y Efectivización','COMISION',ARRAY['COMISION_REGISTRO_EFECTIVIZACION','COMISION_AUDITAR_NUEVOS']),
 ('PENALIDAD_TARDANZA','Tardanza','DESCUENTO',ARRAY['PENALIDAD_TARDANZA'])
 ) p(codigo,concepto,tipo,fuentes) WHERE p_id_rol=2
 UNION ALL
 SELECT 'PAG_'||x.sufijo,x.nombre,'DESCUENTO',array_agg(DISTINCT x.codigo ORDER BY x.codigo) FROM (
 SELECT pt.codigo,
 CASE WHEN pt.codigo LIKE '%_CIERRE_INCOMPLETO' THEN 'CIERRE_INCOMPLETO'
 WHEN pt.codigo LIKE '%_RETRASO_VOUCHER' THEN 'RETRASO_VOUCHER'
 WHEN pt.codigo LIKE '%_ERROR_PAGO_CRITICO' THEN 'ERROR_PAGO_CRITICO'
 WHEN pt.codigo LIKE '%_DESCUADRE' THEN 'DESCUADRE'
 WHEN pt.codigo LIKE '%_UNIFORME' THEN 'UNIFORME'
 WHEN pt.codigo LIKE '%_INDISCIPLINA' THEN 'INDISCIPLINA'
 WHEN pt.codigo LIKE '%_ERROR_CUADRO' THEN 'ERROR_CUADRO' END sufijo,
 CASE WHEN pt.codigo LIKE '%_CIERRE_INCOMPLETO' THEN 'Cierre Diario Incompleto'
 WHEN pt.codigo LIKE '%_RETRASO_VOUCHER' THEN 'Retraso de Vouchers'
 WHEN pt.codigo LIKE '%_ERROR_PAGO_CRITICO' THEN 'Error de Pago Crítico'
 WHEN pt.codigo LIKE '%_DESCUADRE' THEN 'Descuadre'
 WHEN pt.codigo LIKE '%_UNIFORME' THEN 'Falta de Uniforme Completo'
 WHEN pt.codigo LIKE '%_INDISCIPLINA' THEN 'Indisciplina Recurrente Activa'
 WHEN pt.codigo LIKE '%_ERROR_CUADRO' THEN 'Error en Cuadro de Comisiones' END nombre
 FROM public.tb_compensacion_penalidad_tipo pt JOIN public.tb_compensacion_cargo ca ON ca.id=pt.id_cargo
 WHERE ca.codigo IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS') AND pt.codigo LIKE 'PAG_%' AND p_id_rol=2
 ) x WHERE x.sufijo IS NOT NULL GROUP BY x.sufijo,x.nombre
 UNION ALL
 SELECT m.* FROM (VALUES
 ('BONO_PUNTUALIDAD','Bono Puntualidad y Disciplina','BONO',ARRAY['BONO_PUNTUALIDAD']),
 ('BONO_VIDEO_VIRAL','Bono por Video Viral','BONO',ARRAY['BONO_VIDEO_VIRAL']),
 ('BONO_INNOVACION','Bono por Propuesta de Innovación','BONO',ARRAY['BONO_INNOVACION']),
 ('BONO_RECUPERACION','Recuperación','BONO',ARRAY['BONO_RECUPERACION']),
 ('COMISION_ALERTA_TEMPRANA','Bono Co-Fiscalización / Alerta Temprana','COMISION',ARRAY['COMISION_ALERTA_TEMPRANA']),
 ('COMISION_REFERIDO','Referido','COMISION',ARRAY['COMISION_REFERIDO']),
 ('COMISION_TIKTOK_LIVE','TikTok Live','COMISION',ARRAY['COMISION_TIKTOK_LIVE']),
 ('MKT_UNIFORME','Falta de Uniforme Completo','DESCUENTO',ARRAY['MKT_UNIFORME']),
 ('MKT_INDISCIPLINA','Indisciplina Recurrente Activa','DESCUENTO',ARRAY['MKT_INDISCIPLINA'])
 ) m(codigo,concepto,tipo,fuentes) WHERE p_id_rol=6;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_mis_bonos_datos(p_mes date, p_vista text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; col bigint; usuario bigint; rol bigint; mes date; periodo bigint; liquidacion bigint;
 lineas jsonb:='[]'; registros jsonb; simulacion jsonb:='{}';
BEGIN
 ctx:=public.f_private_compensacion_contexto('MIS_BONOS','CONSULTAR');
 col:=nullif(ctx->>'id_colaborador','')::bigint;usuario:=nullif(ctx->>'id_usuario','')::bigint;
 SELECT u.id_rol INTO rol FROM public.tb_usuario u
   JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
   JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
   JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
   WHERE u.id=usuario AND u.auth_user_id=auth.uid() AND c.id=col AND NOT coalesce(u.flag_super_admin,false);
 IF ctx->>'alcance' IS DISTINCT FROM 'PROPIO' OR col IS NULL OR rol IS NULL OR rol NOT IN(2,3,4,5,6)
 THEN RAISE EXCEPTION 'Consulta exclusiva de un perfil personal de Compensaciones'; END IF;
 -- El rol de Facturacion no habilita administracion ni sustituye el cargo vigente.
 IF rol=5 AND (coalesce((ctx->>'es_admin')::boolean,false)
   OR coalesce((ctx->>'es_super_admin')::boolean,false) OR NOT EXISTS(
   SELECT 1 FROM public.tb_compensacion_asignacion a
   JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
   JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='FACTURACION'
   JOIN public.tb_estado ect ON ect.id=ca.id_estado AND upper(btrim(ect.nombre))='ACTIVO'
   WHERE a.id_colaborador=col AND (now() AT TIME ZONE 'America/Lima')::date
     BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)))
 THEN RAISE EXCEPTION 'Facturacion requiere cargo activo y vigente sin administracion'; END IF;
 IF rol=2 THEN PERFORM public.f_private_compensacion_pagos_perfil(col); END IF;
 IF rol=6 THEN PERFORM public.f_private_compensacion_marketing_perfil(col); END IF;
 IF p_mes IS NULL OR p_vista IS NULL OR p_vista NOT IN('SEGUIMIENTO','LIQUIDADO') THEN RAISE EXCEPTION 'Periodo o vista invalida'; END IF;
 mes:=date_trunc('month',p_mes)::date;
 SELECT id INTO periodo FROM public.tb_compensacion_periodo WHERE tb_compensacion_periodo.periodo=mes;
 SELECT id INTO liquidacion FROM public.tb_compensacion_liquidacion l WHERE l.id_periodo=periodo AND l.id_colaborador=col
   AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA');
 IF p_vista='SEGUIMIENTO' AND periodo IS NOT NULL AND NOT (rol IN(2,5,6) AND liquidacion IS NOT NULL) THEN
   -- 73/74 y 75 son dependencias opcionales del cache privado mensual.
   -- Detectar 75 conserva instalaciones legacy; los filtros NO integran su clave.
   IF rol NOT IN(2,5,6) AND to_regprocedure('public.f_private_compensacion_seguimiento_consultar(bigint,bigint)') IS NOT NULL THEN
     EXECUTE 'SELECT public.f_private_compensacion_seguimiento_consultar($1,$2)' INTO simulacion USING periodo,col;
   ELSE
     simulacion:=public.f_private_compensacion_liquidacion_simular(periodo,col);
   END IF;
   lineas:=coalesce(simulacion->'detalles','[]');
 ELSIF (p_vista='LIQUIDADO' OR rol IN(2,5,6)) AND liquidacion IS NOT NULL THEN
   SELECT coalesce(jsonb_agg(jsonb_build_object('concepto_codigo',d.concepto_codigo_snapshot,
     'concepto_nombre',d.concepto_nombre_snapshot,'categoria',d.categoria_snapshot,'naturaleza',d.naturaleza_snapshot,
     'clave_origen',d.clave_origen,'id_evento',d.id_evento,'id_operacion',d.id_operacion,
     'tipo_origen',d.tipo_origen,'cantidad',d.cantidad,'importe',d.importe,
     'datos_origen',d.datos_origen_snapshot,'fecha',l.fecha_aprobacion,'estado',l.estado_liquidacion)),'[]')
   INTO lineas FROM public.tb_compensacion_liquidacion_detalle d
   JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion WHERE d.id_liquidacion=liquidacion;
 END IF;
 WITH confirmadas AS (
   SELECT ca.codigo, j->>'concepto_codigo' concepto_origen,
     coalesce(j->'datos_origen'->>'fecha_atribucion',j->'datos_origen'->>'fecha_efectiva',j->'datos_origen'->>'fecha_evento',
       CASE WHEN p_vista='SEGUIMIENTO' THEN ev.fecha_evento::text END) fecha_filtro,
     j->>'clave_origen' clave,
     coalesce(j->'datos_origen'->>'fecha_atribucion',j->'datos_origen'->>'fecha_efectiva',j->'datos_origen'->>'fecha_evento',ev.fecha_evento::text,j->>'fecha',mes::text) fecha,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN ca.concepto
       ELSE coalesce(nullif(ev.titulo,''),j->>'concepto_nombre',ca.concepto) END descripcion,
     coalesce(j->>'estado','PROVISIONAL') estado,coalesce((j->>'cantidad')::numeric,1) cantidad,
     (j->>'importe')::numeric importe,false pendiente,j->>'tipo_origen' origen,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'dni_cliente',j->'datos_origen'->>'documento') END documento,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'nombre_cliente',j->'datos_origen'->>'nombre') END cliente,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'codigo_operacion',j->'datos_origen'->>'codigo',j->>'id_operacion') END operacion
   FROM jsonb_array_elements(lineas) j
   LEFT JOIN public.tb_compensacion_evento ev ON ev.id=nullif(j->>'id_evento','')::bigint
   LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=coalesce(nullif(j->'datos_origen'->>'id_penalidad_tipo','')::bigint,ev.id_penalidad_tipo)
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON
     CASE WHEN j->>'naturaleza'='DESCUENTO' AND pt.codigo IS NOT NULL THEN pt.codigo ELSE j->>'concepto_codigo' END=ANY(ca.fuentes)
   WHERE j->>'categoria'<>'SUELDO'
     AND NOT(rol=5 AND liquidacion IS NULL AND coalesce(ev.estado_evento='APROBADO',false) AND (
       (coalesce(ev.datos->>'flujo','')='FACTURACION_AUDITORIA_V1' AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(ev.id))
       OR (EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo tipo WHERE tipo.id=ev.id_tipo_evento AND tipo.codigo='PROPUESTA_INNOVACION')
         AND NOT public.f_private_compensacion_innovacion_comprobada(ev.id))))
 ), pendientes_evento AS (
   SELECT ca.codigo,co.codigo concepto_origen,ev.fecha_evento::text fecha_filtro,'EVENTO_PENDIENTE:'||ev.id clave,ev.fecha_evento::text fecha,
     CASE WHEN rol IN(2,3,5,6) THEN ca.concepto ELSE coalesce(nullif(ev.titulo,''),ca.concepto) END descripcion,ev.estado_evento::text estado,
     0::numeric cantidad,NULL::numeric importe,true pendiente,'EVENTO'::text origen,
     NULL::text documento,NULL::text cliente,NULL::text operacion
   FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
   LEFT JOIN public.tb_compensacion_concepto co ON co.id=te.id_concepto
   LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON
     (CASE WHEN pt.codigo IS NOT NULL AND ev.id_colaborador_responsable=col THEN pt.codigo ELSE co.codigo END)=ANY(ca.fuentes)
   WHERE p_vista='SEGUIMIENTO' AND ev.estado_evento='PENDIENTE'
     AND CASE WHEN pt.codigo IS NOT NULL THEN ev.id_colaborador_responsable=col ELSE ev.id_colaborador_beneficiario=col END
     AND coalesce(ev.periodo_imputacion,date_trunc('month',ev.fecha_evento AT TIME ZONE 'America/Lima')::date)=mes
     AND ev.datos->>'flujo' IS DISTINCT FROM 'TIKTOK_CLIENTE_NUEVO_7_DIAS'
 ), pendientes_facturacion AS (
   SELECT ca.codigo,co.codigo concepto_origen,ev.fecha_evento::text fecha_filtro,'FACTURACION_REVISION:'||ev.id clave,ev.fecha_evento::text fecha,
     ca.concepto descripcion,CASE WHEN te.codigo='PROPUESTA_INNOVACION' THEN 'EN_IMPLEMENTACION' ELSE 'EN_REVISION' END estado,
     0::numeric cantidad,NULL::numeric importe,true pendiente,'EVENTO'::text origen,NULL::text documento,NULL::text cliente,NULL::text operacion
   FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
   JOIN public.tb_compensacion_concepto co ON co.id=te.id_concepto
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON co.codigo=ANY(ca.fuentes)
   WHERE rol IN(2,5,6) AND liquidacion IS NULL AND p_vista='SEGUIMIENTO' AND ev.estado_evento='APROBADO'
     AND ev.id_colaborador_beneficiario=col AND ev.periodo_imputacion=mes
     AND ((coalesce(ev.datos->>'flujo','')='FACTURACION_AUDITORIA_V1' AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(ev.id))
       OR (te.codigo='PROPUESTA_INNOVACION' AND NOT public.f_private_compensacion_innovacion_comprobada(ev.id)) OR (rol=2 AND NOT public.f_private_compensacion_pagos_evento_vigente(ev.id)))
 ), pendientes_auditoria AS (
   -- Un reporte puede descontar al responsable y premiar al reportante. Aqui
   -- solo se cuenta la expectativa propia del jefe, sin importe ni datos ajenos.
   SELECT ca.codigo,co.codigo concepto_origen,ev.fecha_evento::text fecha_filtro,'AUDITORIA_PENDIENTE:'||ev.id clave,ev.fecha_evento::text fecha,
     ca.concepto descripcion,ev.estado_evento::text estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'EVENTO'::text origen,NULL::text documento,NULL::text cliente,NULL::text operacion
   FROM public.tb_compensacion_evento ev
   JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento AND te.categoria IN('PENALIDAD','AUDITORIA_PAGO')
   JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
   JOIN public.tb_compensacion_concepto co ON co.id=pt.id_concepto_bono_reportante
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON co.codigo=ANY(ca.fuentes)
   WHERE rol=3 AND ca.codigo='COMISION_AUDITORIA_ACTIVA' AND p_vista='SEGUIMIENTO'
     AND ev.estado_evento='PENDIENTE' AND ev.id_colaborador_beneficiario=col
     AND ev.id_colaborador_responsable IS DISTINCT FROM col AND pt.monto_bono_reportante>0
     AND coalesce(ev.periodo_imputacion,date_trunc('month',ev.fecha_evento AT TIME ZONE 'America/Lima')::date)=mes
 ), pendientes_tiktok AS (
   SELECT 'COMISION_TIKTOK_LIVE'::text codigo,'COMISION_TIKTOK_LIVE'::text concepto_origen,t->>'fecha_registro' fecha_filtro,'TIKTOK_PENDIENTE:'||(t->>'id') clave,t->>'fecha_registro' fecha,
     'Registro de cliente TikTok Live'::text descripcion,t->>'estado' estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'CLIENTE'::text origen,t->>'documento' documento,t->>'nombre' cliente,t->>'id_operacion' operacion
   FROM public.f_private_compensacion_tiktok_clientes(col) t WHERE p_vista='SEGUIMIENTO' AND rol IN(2,3,4)
     AND t->>'estado' IN('ESPERANDO_OPERACION','OPERACION_PENDIENTE')
     AND date_trunc('month',(t->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date=mes
 ), pendientes_cliente AS (
   SELECT 'COMISION_REGISTRO_EFECTIVIZACION'::text codigo,'COMISION_REGISTRO_EFECTIVIZACION'::text concepto_origen,c.fecha_registro::text fecha_filtro,'CLIENTE_PENDIENTE:'||c.id clave,c.fecha_registro::text fecha,
     'Registro de cliente nuevo'::text descripcion,'ESPERANDO_OPERACION'::text estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'CLIENTE'::text origen,c.numero_documento::text documento,c.nombre::text cliente,NULL::text operacion
   FROM public.tb_cliente c WHERE p_vista='SEGUIMIENTO' AND c.id_usuario=usuario AND rol IN(2,3,4)
     AND date_trunc('month',c.fecha_registro AT TIME ZONE 'America/Lima')::date=mes AND now()<=c.fecha_registro+interval '168 hours'
     AND NOT EXISTS(
       -- Acotar por cliente antes de resolver el estado financiero. Sin esta
       -- barrera el plan puede evaluar el helper para operaciones de toda la tabla.
       WITH candidatas AS MATERIALIZED (
         SELECT op.id FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
           AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
       ), estados AS MATERIALIZED (
         SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id) estado FROM candidatas op
       )
       SELECT 1 FROM estados WHERE (estado->>'pagada')::boolean
         AND (estado->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours')
 ), todas AS(SELECT * FROM confirmadas UNION ALL SELECT * FROM pendientes_evento UNION ALL SELECT * FROM pendientes_facturacion UNION ALL SELECT * FROM pendientes_auditoria UNION ALL SELECT * FROM pendientes_tiktok UNION ALL SELECT * FROM pendientes_cliente)
 SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY codigo,clave),'[]') INTO registros FROM todas t;
 -- Proyectar campos operativos, nunca devolver simulacion, datos_origen,
 -- miembros de liderazgo, tramos, sueldos ni snapshots completos al navegador.
 RETURN jsonb_build_object('registros',registros,'perfil_rol',rol,'periodo',mes,'vista',p_vista,'periodo_disponible',periodo IS NOT NULL,
   'liquidacion_disponible',liquidacion IS NOT NULL,
   'estado_liquidacion',(SELECT estado_liquidacion FROM public.tb_compensacion_liquidacion WHERE id=liquidacion),
   'cargo_actual',CASE WHEN rol=2 THEN public.f_private_compensacion_pagos_perfil(col) WHEN rol=6 THEN public.f_private_compensacion_marketing_perfil(col) END,
   'seguimiento_consolidado',rol IN(2,5,6) AND liquidacion IS NOT NULL AND p_vista='SEGUIMIENTO','advertencias',CASE WHEN rol IN(2,3,5,6) THEN
     (SELECT coalesce(jsonb_agg(jsonb_build_object('codigo',b->>'codigo','mensaje',
       CASE WHEN rol=6 AND b->>'codigo'='ASISTENCIA_INCOMPLETA' THEN 'Faltan jornadas de asistencia consolidadas para este periodo.' WHEN rol IN(2,5,6) THEN 'El motor tiene una observacion en el periodo propio.' ELSE b->>'mensaje' END)),'[]')
      FROM jsonb_array_elements(coalesce(simulacion->'bloqueos','[]')) b)
     ELSE coalesce(simulacion->'bloqueos','[]') END);
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_get_tb_navegacion_x_usuario(p_id_usuario bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_es_super_admin boolean := false;
  v_es_jefe_tienda boolean := false;
  v_usuario jsonb := '{}'::jsonb;
  v_nombres text[];
  v_rutas text[];
  v_menus jsonb := '[]'::jsonb;
BEGIN
  IF p_id_usuario IS NULL OR (
    coalesce(auth.role(), '') <> 'service_role'
    AND NOT EXISTS (
      SELECT 1 FROM public.tb_usuario actor
      JOIN public.tb_estado estado ON estado.id=actor.id_estado AND upper(btrim(estado.nombre))='ACTIVO'
      WHERE actor.id=p_id_usuario
        AND (actor.auth_user_id=auth.uid() OR lower(actor.email)=lower(coalesce(auth.jwt()->>'email','')))
    )
  ) THEN
    RAISE EXCEPTION 'Solo puedes consultar la navegación de tu propia sesión';
  END IF;

  SELECT jsonb_build_object('id',u.id,'nombre',u.nombre,'email',u.email,'flag_super_admin',u.flag_super_admin),
    coalesce(u.flag_super_admin,false),(u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false))
  INTO v_usuario,v_es_super_admin,v_es_jefe_tienda
  FROM public.tb_usuario u WHERE u.id=p_id_usuario;
  IF v_usuario='{}'::jsonb THEN RETURN jsonb_build_object('usuario',NULL,'menus','[]'::jsonb,'rutas_permitidas','[]'::jsonb,'nombres_permitidos','[]'::jsonb); END IF;

  -- Rama exclusiva ATC: permisos por ID/ruta, sin expandir por nombre compartido.
  -- Los aliases URL se resuelven antes de cargar la pagina antigua en frontend.
  IF NOT v_es_super_admin AND EXISTS (
    SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol IN(2,4,6)
  ) THEN
    WITH permitidos AS (
      SELECT pm.* FROM public.tb_permiso_menu pm
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE (pm.ruta IS NULL OR (pm.ruta<>'/atencion/mi-enlace-qr'
        AND (CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=6)
        THEN public.f_private_compensacion_marketing_ruta_permitida(pm.ruta::text)
        WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=2)
        THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
        ELSE public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) END)))
        AND EXISTS (SELECT 1 FROM public.tb_permiso_usuario pu
          JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
          WHERE pu.id_usuario=p_id_usuario AND pu.id_permiso_menu=pm.id)
    ), visibles AS (
      SELECT p.* FROM permitidos p
      UNION
      SELECT pm.* FROM public.tb_permiso_menu pm
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pm.ruta IS NULL AND EXISTS(SELECT 1 FROM permitidos c WHERE c.id_padre=pm.id)
    )
    SELECT coalesce(jsonb_agg(jsonb_build_object('id',r.id,'nombre',r.nombre,'ruta',r.ruta,
      'icono',r.icono,'orden',r.orden,'children',coalesce((
        SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre,'ruta',c.ruta,
          'icono',c.icono,'orden',c.orden) ORDER BY c.orden,c.id)
        FROM visibles c WHERE c.id_padre=r.id),'[]'::jsonb)) ORDER BY r.orden,r.id),'[]'::jsonb)
    INTO v_menus FROM visibles r WHERE r.id_padre IS NULL;
    SELECT array_agg(pm.nombre ORDER BY pm.orden,pm.id),array_agg(pm.ruta ORDER BY pm.orden,pm.id)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pm.ruta<>'/atencion/mi-enlace-qr'
      AND (CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=6)
        THEN public.f_private_compensacion_marketing_ruta_permitida(pm.ruta::text)
        WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=2)
        THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
        ELSE public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) END)
      AND EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu
        JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
        WHERE pu.id_usuario=p_id_usuario AND pu.id_permiso_menu=pm.id);
    RETURN jsonb_build_object('usuario',v_usuario,'menus',v_menus,
      'rutas_permitidas',to_jsonb(coalesce(v_rutas,ARRAY[]::text[])),
      'nombres_permitidos',to_jsonb(coalesce(v_nombres,ARRAY[]::text[])));
  END IF;

  IF v_es_super_admin THEN
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden,pm.id),NULL),array_remove(array_agg(pm.ruta ORDER BY pm.orden,pm.id),NULL)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO');
  ELSE
    SELECT array_remove(array_agg(pm.nombre ORDER BY pm.orden,pm.id),NULL),array_remove(array_agg(pm.ruta ORDER BY pm.orden,pm.id),NULL)
    INTO v_nombres,v_rutas FROM public.tb_permiso_menu pm
    LEFT JOIN public.tb_permiso_usuario pu ON pu.id_permiso_menu=pm.id AND pu.id_usuario=p_id_usuario
      AND pu.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
      AND (pu.id IS NOT NULL OR (v_es_jefe_tienda AND pm.ruta='/sistema/permiso-usuario'));
  END IF;

  WITH permitidos AS (
    SELECT DISTINCT pm.* FROM public.tb_permiso_menu pm
    WHERE pm.id_estado=(SELECT e.id FROM public.tb_estado e WHERE upper(e.nombre)='ACTIVO')
      AND (v_es_super_admin OR pm.nombre=ANY(coalesce(v_nombres,ARRAY[]::text[])) OR pm.id IN (
        SELECT child.id_padre FROM public.tb_permiso_menu child
        WHERE child.nombre=ANY(coalesce(v_nombres,ARRAY[]::text[])) AND child.id_padre IS NOT NULL))
  ), raices AS (SELECT p.* FROM permitidos p WHERE p.id_padre IS NULL)
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',r.id,'nombre',r.nombre,'ruta',r.ruta,'icono',r.icono,'orden',r.orden,
    'children',coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre,'ruta',c.ruta,'icono',c.icono,'orden',c.orden)
      ORDER BY c.orden,c.id) FROM permitidos c WHERE c.id_padre=r.id),'[]'::jsonb)) ORDER BY r.orden,r.id),'[]'::jsonb)
  INTO v_menus FROM raices r;
  RETURN jsonb_build_object('usuario',v_usuario,'menus',coalesce(v_menus,'[]'::jsonb),
    'rutas_permitidas',to_jsonb(coalesce(v_rutas,ARRAY[]::text[])),
    'nombres_permitidos',to_jsonb(coalesce(v_nombres,ARRAY[]::text[])));
END;
$function$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_perfil(bigint) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_marketing_perfil','f_private_compensacion_marketing_ruta_permitida','f_private_compensacion_contexto','f_private_compensacion_mis_bonos_catalogo','f_private_compensacion_mis_bonos_datos','f_get_tb_navegacion_x_usuario') ORDER BY n.nspname,p.proname;
