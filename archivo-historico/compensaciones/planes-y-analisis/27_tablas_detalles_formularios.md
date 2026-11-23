# Bloque 12 — Tablas, detalles y formularios

Fecha: 5 de octubre de 2026. Alcance: Evidencias e Incidencias. No modifica SQL, permisos, cálculos ni registros de producción.

## Cambios aplicados

- Calificaciones: fecha, asesor con sede/documento, cliente, estrellas, comentario, estado y ganancia aprobada.
- Llamadas y tarjetas erróneas: cliente, colaborador, registrador, fecha, importe aprobado, estado y notas. Se eliminan columnas de categoría redundantes.
- Referidos: nombre, colaborador, fecha, comisión aprobada, estado y notas, usando únicamente campos del contrato existente.
- Penalidades: trabajador, penalidad, motivo, remitente, descuento previsto, descuento aprobado, estado y fecha.
- Auditoría: diferencia bono previsto al reportante de descuento aprobado; un bono no definido no se presenta como cero.
- Detalles: título operativo sin PK visible, cliente/DNI/estrellas donde corresponde, textos completos con salto de línea y estados legibles.
- Formulario de reporte: sede filtra responsables; cambiar sede limpia responsable, penalidad e importes. Se mantienen las consultas de penalidades por persona y fecha y la protección contra respuestas atrasadas.
- Una sola categoría no requiere un selector técnico adicional. Al elegir penalidad se muestran importes previstos y se aclara que requieren aprobación.
- Textos largos se abrevian visualmente en tablas y conservan el texto completo en el atributo title y en detalles.
- Importe nulo: pendiente solo para borradores/pendientes; rechazado/anulado muestra un guion; aprobado sin importe muestra «Sin importe». Cero aprobado sigue siendo S/ 0.00.

Se conservan los componentes Untitled UI y los tokens semánticos. Revisar abre el detalle con los controles actuales; no se sustituye la revisión por una aprobación directa desde la tabla.

## Validación y evidencias

- Suite de Compensaciones: 127 pruebas en 21 archivos, sin fallos.
- TypeScript: `npx tsc --noEmit -p tsconfig.app.json --pretty false`.
- No se ejecuta `npm run build`.
- Pruebas de tablas pobladas: fixtures únicamente en memoria, con estrellas, textos largos, cero/nulo, descuentos previstos/aprobados y cliente en detalle.
- Prueba del formulario con componentes reales: selección de Norte excluye responsables de Lince; muestra importes al elegir penalidad; cambiar sede los limpia. No llama a create/send.
- DOM de desarrollo: Calificaciones y Penalidades muestran sus nuevas columnas. Se abre el reporte y se filtra Norte, que muestra únicamente sus colaboradores ficticios existentes. El catálogo de ese colaborador no permitió elegir una penalidad; la presentación de importes se verifica en la prueba local, no en esa captura.
- Móvil de Penalidades y formulario: viewport 390 × 844, ancho del documento 390. No hay desbordamiento global en esa medición; la tabla conserva su contenedor de scroll horizontal.
- Ningún formulario del navegador fue guardado o enviado. Se restaura el viewport y se cancela el reporte.

Capturas: [carpeta del bloque 12](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-simple-12). Las tablas en el período observado están vacías: estas capturas no certifican una validación visual de filas pobladas ni una conciliación económica.

## Brechas que no se deben ocultar

- El contrato actual de referidos no expone todos los campos legacy, como banco y monto efectivizado. No se inventan columnas ni valores.
- El evento de incidencia consultado no expone cliente ni jefa responsable con el detalle que muestra el legacy, aunque el alta admite referencias operativas. Necesita revisar la consulta backend antes de completar esas columnas.
- Ranking/distribución global de calificaciones y configuración de validez no se reproducen a partir de una sola página de resultados: requieren datos agregados completos.
- El bloque no declara paridad completa de las nueve pantallas. Continúan pendientes el afinado de detalles/formularios de Sueldos, Cierres y Reportes y su aceptación con datos representativos.
- Las capturas son de desarrollo; no se copiaron datos individuales de producción ni se alteraron decisiones económicas.

## Migración

Este bloque solo cambia frontend y agrega pruebas. No requiere ejecutar scripts SQL ni alterar tablas. Mantiene las RPC y los payloads existentes.
