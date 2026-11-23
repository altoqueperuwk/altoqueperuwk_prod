# Bloque 19 — Conciliación sintética para la beta

## Nueva directriz

El usuario autorizó completar la conciliación con información inferida, sin exigir un mes real ni reporte legacy. Se sustituye ese requisito de entrada para la beta por una referencia numérica independiente y explícita. No se presenta el resultado como conciliación con producción ni aceptación del cliente.

## Referencia e inferencias

[Fixture de referencia](fixtures/conciliacion-inferida.json): febrero de 2028, un jefe ficticio, sueldo de S/ 1,500, asistencia completa lunes a sábado, meta de S/ 1,000 y bono mensual fijo de S/ 200 sujeto a aprobación independiente. Son valores de prueba, no nuevas configuraciones comerciales.

| Concepto | Esperado independiente | Backend abierto | Backend cerrado |
|---|---:|---:|---:|
| Sueldo | 1,500.00 | 1,500.00 | 1,500.00 |
| Bonos | 200.00 | 200.00 | 200.00 |
| Comisiones | 0.00 | 0.00 | 0.00 |
| Descuentos | 0.00 | 0.00 | 0.00 |
| Total a pagar | 1,700.00 | 1,700.00 | 1,700.00 |
| Pagado | 1,700.00 | 1,700.00 | 1,700.00 |
| Pendiente | 0.00 | 0.00 | 0.00 |

El esperado se definió antes de consultar el resultado: 1,500 + 200 = 1,700. No se genera a partir del total calculado por el backend. El desglose y resumen también coinciden. CSV/XLSX se prueban con la captura RPC abierta y cerrada, no con un servicio frontend simulado.

## Ejecución y cobertura

[Runner](scripts/conciliar-mes-inferido.cjs), reutilizando las suites de configuración 02, 04, 06, 07, 08 y cierre 09 contra las funciones ya instaladas en desarrollo. No recompila SQL ni cambia definiciones o tablas.

142 comprobaciones aprobadas:

- Bono de jefatura al 99.9% y 100%; sustento, confirmaciones, revisión por otra identidad, rechazo de autoaprobación y duplicados.
- Cálculo persistido, detalle, aprobación, pago ficticio total, cierre e integridad del snapshot. Recalcular cerrado se rechaza; modificar una meta no altera el reporte cerrado.
- Bolsa por sede al 79.9% y 80%, reparto entre colaboradores, centavos, mínimo de días y tope.
- Operaciones pagadas elegibles, exclusión de otras rutas/servicios/meses y pendientes, deduplicación padre/hijo, eliminación lógica, prioridad del gestor y asignación aplicable a la fecha.
- Asistencia, días laborables/prorrateo, personal virtual sin marcaciones y conservación de tarifas y horarios efectivos.
- Incidencias: importe capturado, sustento/descargo, revisión independiente y protección de capturas históricas.
- Protección de metas en periodos aprobados/cerrados y acceso privado a helpers.

[Resultado completo](ejecuciones/CONCILIACION-INFERIDA-2026-10-06T04-31-06-172Z/resultado.json): `synthetic_reconciled_rolled_back`, 142 comprobaciones, `productionCompared=false`.

Todos los fixtures se ejecutaron dentro de transacciones/savepoints y se revirtieron. Se comprobó que los conteos de periodos, liquidaciones y operaciones quedaron iguales. Las secuencias PostgreSQL pueden consumir identificadores incluso con rollback; no se reestablecen para evitar colisiones. Los pagos son registros ficticios de base de datos, no transferencias externas.

## Frontend y exportaciones

[Prueba de integración](../src/features/compensaciones/reportes/conciliacion-inferida.test.ts): tres casos adicionales contrastan la captura RPC con la referencia y verifican las siete columnas monetarias de CSV/XLSX, tanto abierto como cerrado. Usa la última ejecución terminada; si falta el artefacto debe ejecutarse primero el runner. Vitest no se conecta al backend ni ejecuta pagos.

Resultado global: 26 archivos, 147 pruebas aprobadas. TypeScript sin errores. No se ejecutó `npm run build`.

El PDF multipágina ya fue renderizado y revisado con 100 filas ficticias en el bloque 17. La prueba añadida aquí es financiera/CSV/XLSX; no se declara una nueva generación PDF.

## Repetición

1. Ejecutar `node refactorizacion_compensaciones/scripts/conciliar-mes-inferido.cjs <ruta-al-modulo-pg>` con la conexión de desarrollo de `.env.example`. No pasar `--apply-development`: este runner siempre revierte.
2. Esperar a que termine y confirme el resultado; no ejecutar Vitest mientras el nuevo artefacto todavía se está escribiendo.
3. Ejecutar `npx vitest run src/features/compensaciones` y `npx tsc -b --pretty false`.

No registrar credenciales en artefactos ni usar una conexión productiva.

## Estado del cierre

La conciliación sintética queda completada para los casos descritos. No se requiere información real para continuar la beta.

La validación responsive de 390 × 844 px y menú/formularios se mantiene como evidencia del bloque 18. Un teléfono físico no puede sustituirse por inferencias: queda como comprobación adicional de dispositivo, no requisito de datos ni bloqueo de la beta sintética. No se certifican comportamiento táctil, teclado virtual o todos los navegadores móviles.

La conformidad del encargado, las pruebas manuales de escritura de todos los formularios y la autorización/migración productiva continúan siendo actividades separadas; no se marcan automáticamente como aprobadas por estas pruebas.
