# Incidente de carga de producción — 19/10/2026

## Evidencia

- Archivo aportado: `supabase_logs(1).json`. No se copia al repositorio porque contiene parámetros operativos.
- 20 eventos `57014`, un evento `55P03`, 19 desconexiones `08006` y cuatro errores de permisos sobre `f_get_tb_operacion_recordatorio_resumen`.
- KPI de operaciones: 52,5 segundos; catálogo de cuentas: 27 segundos; consultas del dashboard a catálogos PostgreSQL: 12,6–19,8 segundos.
- La lentitud también afecta metadatos, no solamente operaciones. No hay prueba suficiente para atribuir toda la caída a una única función o a CPU.
- DOM de BCP muestra error de caché de esquema de PostgREST. Los ceros mostrados no prueban ausencia de datos.
- Muestras de actividad sin bloqueadores registrados no descartan el bloqueo histórico reportado.

## Actuaciones

- Se solicitó `NOTIFY pgrst, 'reload schema'` con éxito. Es una solicitud asíncrona, no una prueba de recuperación.
- Se confirmó que faltan índices para `id_operacion_padre` e `id_operacion_match`; ambas columnas se consultan repetidamente en Pago Deuda.
- Se prepararon los dos índices en `03.operacion_proceso_y_excel.sql`. No se modificó ninguna función.
- Primer intento concurrente de `idx_tb_operacion_proceso_padre`: cancelado por `lock_timeout=5s`. Se observó el índice inválido y no listo; no utilizar `IF NOT EXISTS` para reintentarlo sin comprobar su estado.
- Primer intento de retirar ese índice incompleto también agotó `lock_timeout`. Segundo intento con espera limitada de 30 segundos: índice incompleto retirado correctamente, sin borrar datos.
- Segundo intento de creación de `idx_tb_operacion_proceso_padre`: completado correctamente en 34.559 ms.
- Creación de `idx_tb_operacion_proceso_match`: cancelada por `lock_timeout=30s`. Conexión posterior para verificar y limpiar: `timeout expired`; su estado final no está verificado. Puede haber quedado un índice inválido. No repetir `CREATE ... IF NOT EXISTS` sin revisar `pg_index`.
- No se borraron operaciones, cambiaron permisos ni restauraron respaldos.

## Recuperación pendiente

1. Detener temporalmente las solicitudes de los navegadores para disponer de una ventana de mantenimiento.
2. Verificar ambos índices en `pg_index`. El índice padre ya terminó correctamente; no retirarlo. Si el índice match existe y es inválido, retirar únicamente ese índice incompleto, fuera de una transacción: `DROP INDEX CONCURRENTLY IF EXISTS public.idx_tb_operacion_proceso_match`.
3. Completar solamente el índice match pendiente, fuera de BEGIN/COMMIT. Verificar `pg_index.indisvalid` e `indisready`.
4. Validar carga de empresas, KPI y bandejas. No considerar corregido el incidente solamente por emitir NOTIFY.
5. Revisar métricas de recursos y logs específicos de PostgREST si persiste el fallo global. El error de permisos del recordatorio es independiente; no otorgar EXECUTE sin validar su seguridad.

No ejecutar todo el archivo 03 como parche del incidente: contiene cambios ajenos. Aplicar solamente los dos índices cuando se disponga de la ventana.
