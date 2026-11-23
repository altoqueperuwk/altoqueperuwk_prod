# Referidos: concurrencia, cierre y DOM autenticado

Fecha: 7 de octubre de 2026. Continuación del [bloque 44](44_referidos_conciliacion_y_qa.md). Solo desarrollo y datos ficticios. No se accedió a producción.

## Resultado

Se verificaron los tres frentes pendientes del bloque anterior: carreras de RPC, cierre mensual global y recorrido autenticado con historial poblado. No se necesitaron cambios adicionales de SQL ni de componentes productivos. Esto no equivale a certificar todas las combinaciones posibles ni a aceptación del cliente.

- Backend: **56 comprobaciones aprobadas**, incluida limpieza. [Resultado reproducible](ejecuciones/referidos-concurrencia-2026-10-07T16-45-49-909Z/resultado.json).
- Frontend: **25 pruebas aprobadas**, dos archivos (`referidos.test.tsx` y `referido-historial.test.tsx`), ejecutados con Vitest. No se ejecutó build ni se repitió toda la suite global.
- DOM: ruta real `/compensaciones/referidos`, sesión autenticada existente, cinco efectivizaciones ficticias; escritorio y marco de 390 × 844 px.

## Concurrencia

El nuevo runner [referidos-concurrencia.cjs](scripts/referidos-concurrencia.cjs) ejecuta las funciones públicas completas desde conexiones PostgreSQL independientes, con `SET LOCAL ROLE authenticated` y contexto JWT de sesión. No simula respuestas de las funciones.

| Carrera | Conexiones | Resultado esperado y observado |
| --- | ---: | --- |
| Primera validación | 6 | Una aprobación; los demás rechazan el estado ya resuelto. |
| Alta repetida de una operación adicional | 6 | Un evento; todos reciben el mismo identificador. |
| Aprobación repetida de adicional | 6 | Una aprobación y una valorización. |
| Alta de operaciones distintas | 2 | Dos eventos independientes pendientes. |
| Aprobar contra rechazar | 6 | Una decisión terminal; ningún perdedor la sobrescribe. |

Total: **26 llamadas concurrentes**. Una barrera de bloqueo sobre periodo/referido comprueba mediante `pg_stat_activity` que los participantes se solapan antes de liberarlos. Se rechazan deadlocks, timeouts y errores inesperados. Los errores de negocio por estado no pendiente son resultados esperados, no fallos ocultados.

Límite: concurrencia del motor/RPC mediante sesiones SQL; no es una prueba de carga HTTP/PostgREST ni múltiples inicios de sesión reales. Tampoco constituye stress prolongado.

## Cierre global ficticio

Se reserva febrero de 2038 únicamente si no contiene periodo, eventos ni asignaciones ajenas. No se alteran asignaciones existentes. Dentro de una transacción se prepara asistencia/sueldo ficticios, resuelve el pendiente, calcula y aprueba la liquidación con separación de responsables, prevalida y ejecuta el cierre global real.

- En la ejecución final, las comisiones aprobadas sumaron **S/ 24**: 4 + 8 + 12. El ganador de aprobar/rechazar puede variar; el esperado se deriva de las decisiones realmente confirmadas.
- Los eventos aprobados pasan a liquidados y el reporte utiliza fuente **CIERRE** con la misma comisión.
- Alterar el evento vivo dentro de la prueba no cambia el reporte cerrado: se comprueba el snapshot.
- Repetir el cierre devuelve el mismo identificador, sin duplicarlo.
- Se usa la opción de permitir saldos no pagados; **no se generan pagos**.
- Todo el escenario de cierre se revierte con ROLLBACK. Se comprueba ausencia del periodo futuro y conservación de las asignaciones ajenas.

## DOM real, sin arnés de datos

Se consultó la aplicación y su tabla reales, conectadas al backend de desarrollo. El [marco móvil](../archivo-historico/refactorizacion_compensaciones/preview/referidos-autenticado-movil.html) solo fija el ancho del iframe; no sustituye consultas, componentes ni respuestas.

El recorrido poblado observó dos aprobadas (S/ 4 y S/ 8), dos rechazadas y una pendiente. Corresponde a una ejecución anterior cuya carrera ganó el rechazo; no debe confundirse con los S/ 24 de la ejecución final. Se verificaron:

- Cinco filas, estados, importes, acumulado y acciones por estado.
- Apertura del detalle y paginación real: cambio de 20 a 50 sin perder filas.
- Ancho interno de 390 px sin desborde horizontal de la página. La tabla conserva scroll horizontal local (284 px visibles frente a 871 px de contenido).
- Acceso por teclado al motivo y confirmación de rechazo, seguido de Cancelar; no se envió la decisión desde el navegador.
- El administrador autenticado sin colaborador conserva el registro deshabilitado. No se modificaron su identidad ni sus permisos para eludir esa protección.

Capturas ficticias revisadas: [escritorio](../archivo-historico/refactorizacion_compensaciones/capturas/referidos-autenticado-2026-10-07/desktop-historial.jpg) y [móvil con rechazo abierto](../archivo-historico/refactorizacion_compensaciones/capturas/referidos-autenticado-2026-10-07/movil-rechazo.jpg). La captura de escritorio registra el sector visible del historial, no todas las filas simultáneamente.

No se probó teléfono físico ni alta desde el navegador con otra identidad. Las altas/revisiones efectivas sí se ejercitaron por las RPC en desarrollo.

## Aislamiento y limpieza

Los fixtures tienen marca `QA_REFERIDOS_45`, identificadores reservados verificados libres y UUID sintético sin cuenta en `auth.users`. No se crearon credenciales ni se enviaron invitaciones. Los permisos sintéticos de prueba son propios y se eliminan/revierten; las cuentas existentes permanecen intactas.

La ejecución usada para DOM se retiró mediante [limpieza explícita verificada](ejecuciones/referidos-concurrencia-2026-10-07T16-45-27-933Z/resultado.json). La ejecución final terminó con `cleaned: true`. Se eliminaron exclusivamente datos ficticios de este runner; las capturas/resultados permiten reconstruir la prueba. Tras recargar la ruta real, el DOM mostró nuevamente **Referidos registrados (0)**. Se cerraron las pestañas temporales, conservando las del usuario.

## Repetición y migración

```text
node refactorizacion_compensaciones/scripts/referidos-concurrencia.cjs <ruta-al-modulo-pg>
npx vitest run src/features/compensaciones/evidencias/referidos.test.tsx src/features/compensaciones/evidencias/referido-historial.test.tsx
```

El runner usa la conexión protegida de desarrollo del proyecto; no incluir claves en comandos o documentos. `--hold-dom` conserva temporalmente los fixtures hasta crear `release-dom` en su directorio de ejecución o vencer diez minutos; después limpia. `--cleanup` permite limpiar exclusivamente sus fixtures identificados.

Este bloque **no publica SQL ni agrega una migración**. Mantener el orden de despliegue y las inferencias de los bloques 43/44. Quedan fuera de esta certificación la carga HTTP sostenida, dispositivo físico y aceptación funcional del cliente. SafetyPay y Todos los registros continúan aplazados por directriz del usuario.
