# Bloque 17: DOM móvil y PDF multipágina

## Estado

- PDF general financiero: 100 filas ficticias, seis páginas renderizadas y revisadas. Nombres extensos, cabeceras de continuidad y numeración visibles; importes sin división de decimales.
- DOM responsive: las nueve rutas reales se abrieron en un marco de 390 × 844 px. No es una simulación de componentes ni una captura del legacy.
- Conciliación: nueva ejecución de solo lectura con 19 comprobaciones correctas. Continúa sin haber un periodo real disponible en desarrollo.
- No se modificaron SQL, configuración del cliente, pagos, aprobaciones ni cierres. Tampoco se registraron nuevas exportaciones en el backend.

## Cambios aplicados

### Reportes

`src/features/compensaciones/reportes/reportes-export.ts`:

- Anchos de columna explícitos: más espacio para identificación y texto, manteniendo columnas monetarias estables.
- Importes y cantidades sin saltos de línea; textos largos ajustables dentro de su columna.
- Márgenes reservados para título y cabeceras de continuidad a partir de la segunda página.
- Numeración «Página X de Y» en todas las páginas.
- Se conserva la eliminación del elemento temporal ante éxito o error.

`src/types/html2pdf.d.ts`: se tiparon `toPdf()` y `get("pdf")` para agregar cabeceras y numeración al documento generado. No cambia otros consumidores.

`reportes-export.test.ts`: mantiene cinco pruebas e incorpora comprobaciones de anchos, importes sin saltos, cabeceras y numeración. El test unitario del PDF utiliza un generador simulado; la prueba visual usa el generador real.

### Resumen

`src/features/compensaciones/resumen/compensaciones-resumen-page.tsx`: el selector nativo de periodo tenía un ancho intrínseco excesivo con nombres largos. Se limita su ancho y se trunca el texto. Antes, el `main` tenía 375 px de ancho y 495 px de contenido; después ambos son 375 px. No se modificó el selector compartido.

## Método móvil y evidencias

El ajuste global del navegador siguió sin aplicarse: 390 × 844 solicitados, 836 × 884 efectivos. Se restauró dicho ajuste.

Se agregó `preview/movil.html`, que muestra las pantallas reales del mismo localhost en un iframe de 390 × 844 px. La medición dentro del documento confirma `clientWidth = scrollWidth = 390` y `clientHeight = 844` en las nueve rutas:

Resumen, Colaboradores, Asistencia, Evidencias, Incidencias, Sueldos, Cierres, Configuración y Reportes.

La ausencia de desbordamiento del documento no basta por sí sola: se detectó y corrigió el desbordamiento interno de Resumen. En Reportes se verificó una tabla con ancho de contenedor 323 px, contenido 834 px y desplazamiento horizontal efectivo de 442 px mediante teclado.

También se abrieron, inspeccionaron y cerraron sin guardar:

- Nueva evidencia: modal de 366 × 796 px, contenido desplazable y acciones visibles.
- Detalle del sueldo ficticio General Puntual: modal de 366 × 796 px, importes guardados y controles visibles. No se pulsó aprobar, rechazar ni observar.

Las capturas y métricas están en `capturas/frontend-finanzas-17/`, incluido `movil-dom.json`, `movil-resumen-corregido.png`, `movil-evidencia-modal.png` y `movil-sueldo-detalle.png`.

Límites: se valida distribución responsive a 390 px, no emulación táctil, teclado virtual ni un teléfono físico. No se certifica cada formulario de las nueve opciones. La apertura del menú lateral mediante el navegador conectado falló; queda pendiente su comprobación móvil. Se preservó la pestaña original del usuario.

## PDF verificado

El escenario largo se agregó a `preview/pdf-finanzas.html` y `preview/pdf-finanzas.ts`; es local y no usa RPC. Incluye 100 filas numeradas FICTICIO 001 a FICTICIO 100 y total sintético S/ 174500.00.

Archivo: `archivo-historico/output/pdf/compensaciones-multipagina-verificacion.pdf`.

- SHA256: `c63f2b417928e6289dbc0e4b65d34a8b6d717554119f660b1d975a91db9b83c5`.
- Tamaño: 3051601 bytes.
- Seis páginas A4 horizontal; secuencia de filas revisada: 001–011, 012–030, 031–049, 050–068, 069–087 y 088–100.
- Render final y metadatos en `capturas/frontend-finanzas-17-final/`. El contacto de cabeceras permite revisar las cinco cabeceras de continuidad juntas.

La habilidad PDF hizo detectar importes divididos y falta de cabeceras en la primera generación. Se corrigieron y se volvió a renderizar el documento completo antes de entregarlo. La tabla sigue siendo rasterizada: no se declara accesibilidad ni texto seleccionable de sus filas. No se garantiza soporte de cualquier cantidad de columnas o importes extraordinariamente largos sin una prueba adicional.

## Conciliación real: condición necesaria

Resultado actualizado: `ejecuciones/FINANZAS-CONCILIACION-2026-10-06T04-02-59-001Z/resultado.json`.

Solo existe el periodo ficticio 9: tres liquidaciones, total S/ 5250.00, pagado cero y saldo S/ 5250.00. `realPeriodsAvailable = 0`; no se debe marcar aceptación financiera real.

Para completar esta validación se requiere en desarrollo un mes real completo o una copia anonimizada coherente que contenga:

1. Asignaciones de colaboradores vinculadas a usuarios operativos, cargo, sede, sueldo y jornada aplicables al mes.
2. Operaciones con fechas, estados e identidad del gestor; evidencias/actividad y decisiones necesarias para cada bono.
3. Marcaciones, ausencias y correcciones de asistencia; incidencias y descuentos aprobados.
4. Metas de las sedes aplicables al mes y sus reglas de reparto.
5. Una nómina o reporte del legacy del mismo mes con totales esperados independientes y pagos existentes, si se van a contrastar saldos.

No bastan operaciones sueltas ni datos ficticios adicionales para declarar este punto cerrado. El siguiente paso requiere que el usuario prepare o autorice ese conjunto en desarrollo; no se asume autorización de acceso o modificación de producción.

## Verificación ligera

Vitest de Compensaciones: 142 pruebas, 24 archivos, correctos. TypeScript se comprueba sin empaquetar Vite. No se ejecutó `npm run build`.
