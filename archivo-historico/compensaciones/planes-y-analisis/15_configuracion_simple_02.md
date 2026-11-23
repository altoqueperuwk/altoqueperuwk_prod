# Configuración simple 02 — Tarifa de evidencias al registro

Fecha: 2026-10-04. Aplicado únicamente en desarrollo. Entrega parcial de la sustitución de dependencias temporales; no cierra la simplificación global.

## Comportamiento

Una evidencia nueva con beneficiario y concepto económico captura en el servidor la regla aplicable a la fecha del evento, usando America/Lima. La aprobación calcula con esa captura aunque posteriormente cambie la tarifa o se retire la versión. La tarifa no se vuelve a seleccionar durante esa aprobación. Se conservan topes y condiciones de la regla capturada.

El alta todavía encuentra su tarifa en una versión publicada del plan de la asignación. Por tanto, este bloque NO activa los valores de un borrador ni elimina la dependencia de versiones al registrar. Si no hay tarifa compatible, el registro se rechaza explícitamente. FORMULA no admite esta captura.

Evidencias históricas sin captura mantienen el cálculo anterior al aprobar. No se reconstruyen retrospectivamente tarifas desconocidas. Eventos sin beneficiario o sin concepto no reciben la garantía de captura. La política REGISTRO_V1 es interna, no una versión que deba gestionar el administrador.

## Backend y frontend

- SQL 27: helper privado f_private_compensacion_evento_tarifa_registro(bigint,bigint,timestamptz), sin ejecución directa para anon/authenticated.
- f_post_tb_compensacion_evento conserva permisos, firma y validaciones; escribe la captura en criterios_validacion_snapshot existente.
- f_post_tb_compensacion_evento_resolver valida identidad/concepto de la captura, calcula con ella y la conserva al añadir el resultado aprobado. Compatibilidad explícita para registros anteriores.
- Se conservan bloqueo de mes cerrado, control de duplicados, límites económicos y prohibición de autoaprobación. No se ejecutan transferencias ni pagos.
- El listado existente devuelve el snapshot mediante ev.*; el servicio frontend lo interpreta sin nuevas RPC.
- Detalle: “Tarifa al registro” y “Se conserva al aprobar”. Un importe todavía sin aprobar no se presenta como cero. Monto fijo no pide base/cantidad; porcentaje pide monto base; otras tarifas piden unidades, minutos, horas o días. Registros históricos mantienen ambos campos compatibles.

Sin ALTER TABLE, DROP COLUMN, cambios a tb_usuario, semillas persistentes ni publicación automática. La consulta DROP final solo genera sentencias y contiene las tres funciones afectadas.

## Validación y aplicación

12 comprobaciones PostgreSQL: dos ACL del helper, dos contratos existentes y ocho casos funcionales. Incluyen captura 0.20, modificación a 0.30, segunda captura, rechazo de autoaprobación, aprobaciones independientes por 0.40/0.60 sin versión publicada, rechazo de nuevo registro sin tarifa y fecha Lima con sesión en otro huso horario.

Todos los cambios de datos de prueba usan savepoint y se revierten antes de confirmar las definiciones. Las comprobaciones no equivalen a una prueba integral de liquidación/pago/cierre ni a una prueba concurrente de dos sesiones.

- Validación previa revertida: ejecuciones/CONFIG-SIMPLE-02-2026-10-04T11-49-03-710Z/resultado.json.
- Aplicación confirmada: ejecuciones/CONFIG-SIMPLE-02-2026-10-04T11-53-26-896Z/resultado.json.
- Respaldo de definiciones/ACL y rollback: baseline.json y rollback.sql en la carpeta de aplicación.
- Frontend: 18 pruebas aprobadas (tarifas y bandejas operativas), npx tsc --noEmit -p tsconfig.app.json sin errores. Sin npm run build.

Script reproducible, exclusivo del destino de desarrollo autorizado en .env.example:

```powershell
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-02.cjs <ruta_pg>
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-02.cjs <ruta_pg> --apply-development
```

Solo extrae/reemplaza las tres definiciones del SQL 27; preserva contratos y rechaza diferencias ajenas al bloque. No ejecuta el archivo completo.

## Producción y pendientes

Producción requiere autorización y preflight propio: comprobar tablas 17/18, seguridad 20, matriz 22, firmas/ACL y diferencias respecto al destino. Respaldar las definiciones del destino, aplicar helper → alta → resolver, revocar acceso directo al helper y recargar PostgREST en una transacción. El frontend puede desplegarse después; admite registros sin captura. Nunca restaurar producción con baseline de desarrollo ni ejecutar pruebas ficticias en producción.

Antes de retirar borradores/configuración avanzada quedan: fuente efectiva para guardar parámetros sin publicar manualmente; salarios/asistencia/operaciones del motor 30; calendario 22; referencias y efectivizaciones adicionales 28; revisión de incidencias 29; vigencias de horarios, asignaciones y metas; pruebas de recálculo/mes cerrado. No borrar versiones, reglas ni historial: sus IDs siguen siendo referencias de auditoría y FK.
