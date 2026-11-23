-- Nombres transversales: menu, Dashboard y catalogo de conceptos existentes.
-- Instalar despues de SQL100. No modifica codigos, reglas, tarifas ni snapshots consolidados.
BEGIN;

UPDATE public.tb_compensacion_concepto SET nombre='Registro Nuevo'
WHERE codigo='COMISION_REGISTRO_EFECTIVIZACION' AND nombre IS DISTINCT FROM 'Registro Nuevo';
UPDATE public.tb_compensacion_concepto SET nombre='Atención Calificada'
WHERE codigo='COMISION_CALIFICACION_PRESENCIAL' AND nombre IS DISTINCT FROM 'Atención Calificada';

CREATE OR REPLACE FUNCTION public.f_private_compensacion_mis_bonos_catalogo()
 RETURNS TABLE(codigo text, concepto text, tipo text, fuentes text[])
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
 VALUES
 ('BONO_PUNTUALIDAD','Bono Puntualidad y Disciplina','BONO',ARRAY['BONO_PUNTUALIDAD']),
 ('BONO_COLABORADOR_MES','Bono Colaborador del Mes','BONO',ARRAY['BONO_COLABORADOR_ATENCIONES','BONO_COLABORADOR_CALIFICACIONES']),
 ('BONO_INNOVACION','Bono por Propuesta de Innovación','BONO',ARRAY['BONO_INNOVACION']),
 ('BONO_SEGURIDAD_TARJETA','Seguridad Tarjeta','BONO',ARRAY['BONO_SEGURIDAD_TARJETA']),
 ('BONO_META_AREA','Meta de Área','BONO',ARRAY['BONO_META_AREA','BONO_META_SEDE']),
 ('COMISION_REGISTRO_EFECTIVIZACION','Registro Nuevo','COMISION',ARRAY['COMISION_REGISTRO_EFECTIVIZACION']),
 ('COMISION_CALIFICACION_PRESENCIAL','Atención Calificada','COMISION',ARRAY['COMISION_CALIFICACION_PRESENCIAL','BONO_REGISTRO_PRESENCIAL']),
 ('COMISION_REFERIDO','Referido','COMISION',ARRAY['COMISION_REFERIDO']),
 ('COMISION_LLAMADA','Llamada / Contacto','COMISION',ARRAY['COMISION_LLAMADA']),
 ('COMISION_TIKTOK_LIVE','TIKTOK LIVE','COMISION',ARRAY['COMISION_TIKTOK_LIVE']),
 ('PENALIDAD_TARDANZA','Tardanza','DESCUENTO',ARRAY['PENALIDAD_TARDANZA']),
 ('ATC_ERROR_DATOS','Error de Datos','DESCUENTO',ARRAY['ATC_ERROR_DATOS']),
 ('ATC_ABANDONO_CHAT','Abandono Chat','DESCUENTO',ARRAY['ATC_ABANDONO_CHAT']),
 ('ATC_MAL_FLUJO','Mal Flujo CMR / Safety','DESCUENTO',ARRAY['ATC_MAL_FLUJO']),
 ('ATC_PROCESO_AIRE','Dejar Conversación / Proceso al Aire','DESCUENTO',ARRAY['ATC_PROCESO_AIRE']),
 ('ATC_ERROR_REGISTRO','Error en Registro Manual o Código','DESCUENTO',ARRAY['ATC_ERROR_REGISTRO']),
 ('ATC_UNIFORME','Falta de Uniforme Completo','DESCUENTO',ARRAY['ATC_UNIFORME']),
 ('ATC_INDISCIPLINA','Indisciplina Recurrente Activa','DESCUENTO',ARRAY['ATC_INDISCIPLINA']);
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
 ('COMISION_REGISTRO_EFECTIVIZACION','Registro Nuevo','COMISION',ARRAY['COMISION_REGISTRO_EFECTIVIZACION']),
 ('COMISION_CALIFICACION_PRESENCIAL','Atención Calificada','COMISION',ARRAY['COMISION_CALIFICACION_PRESENCIAL']),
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
 ('COMISION_REGISTRO_EFECTIVIZACION','Registro Nuevo','COMISION',ARRAY['COMISION_REGISTRO_EFECTIVIZACION','COMISION_AUDITAR_NUEVOS']),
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

REVOKE ALL ON FUNCTION public.f_private_compensacion_mis_bonos_catalogo() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_mis_bonos_catalogo(bigint) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_mis_bonos_catalogo')
ORDER BY n.nspname,p.proname;
