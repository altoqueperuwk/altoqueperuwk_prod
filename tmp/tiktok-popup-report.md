# Verificación del popup TikTok — 06/11/2026

Cambio de fuente limitado a src/features/compensaciones/evidencias/tiktok-clientes-page.test.tsx. La captura se aplica mediante Adjuntar y Guardar del popup antes de guardar el cliente. Se verifica ausencia de alta al aplicar el adjunto, conservación de Nombre, contador e inhibición de Guardar sin captura. Margen local de integración: 15 s. No se modificaron componentes, servicios ni SQL.

La ruta TikTok despacha a ClientesNuevosPage en evidencias-page.tsx; la rama antigua de EvidenciaPopup pertenece al formulario genérico y no se modificó.

Primera pasada: 16 archivos, 104 pruebas aprobadas, 1 timeout del test actualizado y 2 pruebas PostgreSQL condicionales omitidas. Segunda pasada, con margen local corregido: 16 archivos, 104 aprobadas, 1 timeout de cuota (5274 ms) y las mismas 2 condicionales omitidas. Reejecución focalizada, sin cambios en cuota y con maxWorkers=1: 2 archivos aprobados, 13/13 pruebas aprobadas. El test de registro TikTok tardó 1314 ms y el de cuota true 376 ms en esta última ejecución.

Resultado por última ejecución de cada archivo: 14 archivos y 105 pruebas aprobadas; 2 archivos PostgreSQL con una prueba condicional omitida cada uno; ningún fallo pendiente. No equivale a una única pasada completa sin timeouts.

| Suite | Aprobadas | Fallidas | Omitidas |
| --- | ---: | ---: | ---: |
| src/features/compensaciones/atenciones/atenciones-page.test.tsx | 9 | 0 | 0 |
| src/features/compensaciones/atenciones/atenciones-safetypay-backend.test.ts | 0 | 0 | 1 |
| src/features/compensaciones/atenciones/atenciones.service.test.ts | 3 | 0 | 0 |
| src/features/compensaciones/atenciones/captacion-adjunto-dialog.test.tsx | 3 | 0 | 0 |
| src/features/compensaciones/atenciones/cliente-nuevo-eligibility.test.ts | 2 | 0 | 0 |
| src/features/compensaciones/atenciones/clientes-nuevos-page.test.tsx | 10 | 0 | 0 |
| src/features/compensaciones/atenciones/clientes-nuevos.service.test.ts | 8 | 0 | 0 |
| src/features/compensaciones/atenciones/todos-los-registros.test.tsx | 23 | 0 | 0 |
| src/features/compensaciones/evidencias/evidencia-popup-atc.test.tsx | 11 | 0 | 0 |
| src/features/compensaciones/evidencias/evidencias-ux-scope.test.tsx | 5 | 0 | 0 |
| src/features/compensaciones/evidencias/otros-bonos-page.test.tsx | 6 | 0 | 0 |
| src/features/compensaciones/evidencias/tiktok-clientes-page.test.tsx | 2 | 0 | 0 |
| src/features/compensaciones/evidencias/tiktok-clientes.service.test.ts | 5 | 0 | 0 |
| src/features/compensaciones/evidencias/tiktok-cuota-modal.test.tsx | 11 | 0 | 0 |
| src/features/compensaciones/evidencias/tiktok-cuota.service.test.ts | 7 | 0 | 0 |
| src/features/compensaciones/evidencias/tiktok-plazo-backend.test.ts | 0 | 0 | 1 |

Las pruebas PostgreSQL ya eran opt-in: atenciones-safetypay-backend requiere ATENCIONES_TEST_PG y tiktok-plazo-backend requiere LLAMADAS_TEST_PG. No se definieron estas conexiones ni se añadieron omisiones. Se observaron avisos existentes de act() en pruebas de React.

Reportes brutos: tiktok-popup-regression-results.json y tiktok-popup-focused-results.json en este directorio.
