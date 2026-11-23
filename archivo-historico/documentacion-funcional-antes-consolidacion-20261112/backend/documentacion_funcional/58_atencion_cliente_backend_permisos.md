# Atención al Cliente — backend y permisos persistidos

Fecha: 17/10/2026. Paquete 8 completado en desarrollo. Avance ATC: 50% (5/10 paquetes del documento 57). Producción pendiente.

## Cambios aplicados

- Política SQL privada con las mismas 15 rutas que el frontend; prueba automática de igualdad de las listas.
- `f_private_compensacion_contexto` rechaza consultas fuera de ese perfil aunque exista una asignación antigua. Catálogo, bandeja conjunta, calificaciones y premios automáticos no autorizan registro manual para ATC.
- Alta individual, guardado por lote y reactivación/cambio de asignación validan el rol del destinatario. Se conserva la excepción de superadministración y la delegación operativa del jefe.
- Se desactivaron 16 asignaciones (8 de Ivonne y 8 de Nicolle) mediante la RPC auditada. No se borraron ni cambiaron sus IDs, no se concedieron rutas nuevas, no se alteraron asignaciones de otros perfiles.
- El árbol de Permisos de Usuario filtra las rutas disponibles según el perfil del usuario destino y elimina contenedores vacíos. El administrador continúa seleccionando los accesos permitidos; no se concede automáticamente la lista completa a nuevos usuarios.
- Tarjetas obtiene capacidades desde su propia ruta mediante `f_get_compensacion_tarjeta_contexto`, no desde el catálogo compartido. ATC conserva registro propio y no aprobación.
- No hay cambios estructurales de tablas, ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutados. Las consultas finales DROP son únicamente inventarios de firmas.

## Evidencia de ejecución

- Simulación con rollback antes de confirmar: `refactorizacion_compensaciones/ejecuciones/atc-perfil-2026-10-17T14-05-28-646Z`.
- Primera aplicación y desactivación de las 16 filas: `refactorizacion_compensaciones/ejecuciones/atc-perfil-2026-10-17T14-06-13-353Z`.
- Versión final con contexto exclusivo de Tarjetas y fuentes normalizadas: `refactorizacion_compensaciones/ejecuciones/atc-perfil-2026-10-17T14-12-43-688Z`.
- Repetir la migración no produce nuevas desactivaciones ni nuevas filas de historial. La versión final reporta cero cambios adicionales, no ausencia de la limpieza anterior.
- Cada ejecución guarda hashes de fuentes, resultado y despliegue SQL. El respaldo de permisos/funciones se guarda como `respaldo.private.json`, ignorado por Git. Mantener privado también el respaldo de la primera aplicación.

## Verificación

- Ejecutor con cinco grupos de comprobaciones: restricciones de Ivonne y Nicolle, idempotencia/conservación de IDs/otros roles, tres vías de asignación denegadas, capacidades de administrador/jefe y contexto de Tarjetas.
- Prueba integral PostgreSQL con rollback aprobada: consulta, capacidades y registro/revisión de una tarjeta ficticia; no persiste datos económicos de prueba.
- 53 pruebas focalizadas de interfaz/política aprobadas y compilación TypeScript/Vite correcta. Vite conserva la advertencia de tamaño de bundles.
- La prueba integral y el ejecutor comparten un bloqueo advisory para evitar reemplazar funciones simultáneamente durante la verificación.
- DOM con Ivonne: Nueva tarjeta habilitada y formulario accesible; se cerró sin guardar. Como administrador se inspeccionó el árbol de Ivonne: conserva las 15 opciones compatibles y no ofrece Configuración, Equipo puntual, Videos virales ni Alertas tempranas. No se guardaron asignaciones desde el navegador. La sesión quedó como administrador en Permisos de Usuario.
- [Evidencia del árbol administrativo](C:/Users/Lenovo/AppData/Local/Temp/atc-permisos-backend-50.png).

## Repetición en desarrollo

```powershell
node refactorizacion_compensaciones/scripts/atc-perfil-backend.cjs "$env:TEMP/altoque-menu-pg/node_modules/pg"
# Solo confirma si todas las comprobaciones pasan:
node refactorizacion_compensaciones/scripts/atc-perfil-backend.cjs "$env:TEMP/altoque-menu-pg/node_modules/pg" --apply
```

El conector exige `DATABASE_ENVIRONMENT=development`; no usar este ejecutor para producción. Las pruebas de escritura usan rollback/savepoints y no deben ejecutarse simultáneamente con un despliegue ajeno al bloqueo.

## Producción

1. Revisar y respaldar funciones afectadas, permisos e historial del destino. Confirmar versión del catálogo alineado (41) y cuentas/roles reales.
2. Usar el `despliegue.sql` de la versión final con ON_ERROR_STOP. Requiere contexto `auth.uid()` de un administrador activo autorizado; no contiene credenciales ni asume un UUID de desarrollo.
3. Instalar en una sola transacción las funciones de 01, 20 y 27 y la limpieza 42; recargar esquema PostgREST y validar el resultado antes de confirmar. El archivo generado contiene BEGIN/COMMIT: revisar el procedimiento de ventana, contexto y respaldos antes de ejecutarlo.
4. Comparar usuarios no ATC, filas desactivadas, IDs conservados e historial. Confirmar denegación de rutas/RPC y que registrar Tarjetas/Referidos/Llamadas siga permitido cuando haya permiso explícito.
5. Reversión revisada desde el respaldo: no reactivar indiscriminadamente las rutas que la nueva política rechaza. No se ofrece una reversión automática de permisos financieros.

Las pruebas de desarrollo no certifican aún aislamiento exhaustivo, todas las incidencias, premios automáticos o conciliación de sueldo/cierre. Esos paquetes continúan pendientes.
