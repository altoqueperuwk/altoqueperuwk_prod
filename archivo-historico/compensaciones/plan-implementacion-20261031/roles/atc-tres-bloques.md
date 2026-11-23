# ATC: Implementación en Tres Bloques

Fecha: 02/11/2026. Esta ejecución parte del Excel vigente y del [plan del rol](01-atencion-al-cliente.md). Divide opciones y criterios de cierre; no supone que todos los contratos ya estén instalados.

| Bloque | Opciones | Entregable y verificación | Estado |
| --- | --- | --- | --- |
| 1. Entrada y consulta propia | Centro de Trabajo, Dashboard, Asistencia | Cards hacia páginas existentes, permisos exactos, consulta de resultados de solicitudes sin autoaprobación. | Implementado localmente. Ver [evidencia](../../avances/atc-orquestacion-1-20261102.md). Validación de sesión ATC real pendiente. |
| 2. Captura y seguimiento de operaciones | Registro de Clientes, TikTok Live, Calificaciones/QR, SafetyPay | Captura propia, evidencia, vínculos elegibles, siete días donde corresponde, estados separados y reversas. | Implementado y verificado en desarrollo. Ver [evidencia](../../avances/atc-orquestacion-2-20261102.md); aceptación visual ATC/producción pendientes. |
| 3. Actividad comercial y cierre integrado | Referidos, Llamadas, Tarjetas Erróneas, Propuesta de Innovación | Captura/sustento, trazabilidad, revisión por tercero, consulta en Dashboard; pruebas integradas de las opciones de ATC. | Implementado en desarrollo, SQL81 instalado. Ver [evidencia](../../avances/atc-orquestacion-3-20261102.md); aceptación visual ATC, fuente Pancake y producción pendientes. |

## Bloque 1

- Centro: `/compensaciones/resumen?vista=centro`, una vista del mismo recurso Dashboard. No requiere asignar un permiso bancario ni crea una segunda tabla de casos.
- Sidebar conserva las opciones; añade Centro de Trabajo solo si recibe Dashboard asignado. La card usa la ruta existente y la misma política de perfil.
- Catálogo común con nombres transversales. Registro de Clientes reemplaza la etiqueta anterior «Todos los Registros» para `/compensaciones/atenciones`; no elimina registros.
- Dashboard mantiene sus consultas y estados financieros. El nuevo botón sustituye accesos rápidos duplicados.
- Asistencia personal consulta solicitudes de todos los estados y muestra su resultado. Jefatura/Administración mantienen su bandeja pendiente. El backend sigue resolviendo el alcance desde la identidad autenticada.
- No contiene capturas de uniforme/indisciplina para ATC ni concede autoaprobación.

## Bloque 2

1. Contrastar las RPC y su versión instalada antes de modificar los flujos.
2. Registro de Clientes: validar documento, alta/edición permitida, atribución, plazo y operación pagada elegible. Pago Deuda solo cumple al registrar la comisión final; probar vencimiento y reversa.
3. TikTok Live: transición implementada desde `atenciones?canal=LIVE` a la opción específica, con permiso exacto y evidencia al registrar. SQL80 conserva registros y vínculos y las pruebas cubren la clave de captación única. El maestro de clientes mantiene su propio permiso para validar/crear/editar.
4. Calificaciones: QR/enlace, respuesta real del cliente y selección de operaciones elegibles. Mantener calificación, estado operativo y estado económico separados.
5. SafetyPay: capturar en el contrato de Interbank existente; editar/eliminar solo pendientes autorizadas; filtros, avance de sede y revisión de bono sin inventar cuotas o estados.
6. Ejecutar pruebas de cambio de documento, concurrencia/reintento, pago y reversa en entorno de pruebas. No presentar aprobación económica como desembolso de Sueldos.

## Bloque 3

Ejecución de desarrollo documentada en [Orquestación 3](../../avances/atc-orquestacion-3-20261102.md). Los criterios de aceptación global permanecen abiertos donde se indica; no confundir los tres bloques implementados con producción certificada.

1. Referidos, Llamadas y Tarjetas: comprobar operación/sustento, propietario, duplicación, revisión y consecuencias por un único hecho.
2. Innovación: mantener Usuario, Título, Descripción y Fecha; sin enlace de evidencia retirado. Borrador/Guardar compactos; decisión administrativa separada de registro.
3. Contrastar importes con configuración y servidor. Pendiente no equivale a comisión cero confirmada.
4. Probar las opciones bajo sesión ATC real: permisos por URL/RPC/evidencia/exportación, teclado, estados de carga/error/vacío, móvil y temas claro/oscuro.
5. Documentar scripts preparados, instalación de pruebas, verificación ejecutada y producción por separado.

## Límites para el Cierre Total

- Fuente Pancake aún no disponible. No simular conexión ni presentar adjudicación automática mensual como terminada.
- Resolver los pendientes económicos del plan del rol antes de habilitar efectos que dependan de ellos; capturar evidencia no los confirma.
- Las pruebas frontend con mocks no certifican las políticas instaladas en la base ni sustituyen pruebas de extremo a extremo.
- No cambiar el comportamiento de Operaciones ni permisos de otros roles por conveniencia de ATC.
