# Bloque 13 — Sueldos, Cierres y Reportes

Fecha: 5 de octubre de 2026. Solo frontend de Compensaciones. No modifica SQL ni datos financieros.

## Implementación

- Sueldos y detalle actual de Cierres comparten columnas y presentación: colaborador/DNI, sueldo, bonos, comisiones, descuentos, total a pagar, pagado, saldo pendiente y estado.
- Estados cortos: Por revisar, Observada, Aprobada, Pago parcial, Pago registrado y No pagable. Anulada/reemplazada no muestra saldo pendiente como deuda exigible.
- Resumen de Sueldos abierto inicialmente, como los indicadores visibles del legacy; sigue siendo plegable.
- Detalle de sueldo: desglose del cálculo guardado y estimación del recálculo separados. Antes podían mezclarse conceptos simulados con totales guardados.
- Formulario de pago: «Qué se paga», monto precargado desde el saldo consultado, fecha, referencia y medio. No aparece si falla la consulta de saldo. Se bloquean acciones durante la carga y se valida que el monto sea finito y positivo; el backend conserva sus validaciones.
- Respuestas atrasadas al cambiar/cerrar detalle no reemplazan el sueldo visible.
- Cierre histórico: nombres legibles, saldo por persona, sin PK de liquidación visible; huella y número de cierre bajo Información de auditoría. Se conserva la validación de integridad y el historial.
- Confirmación de cierre usa texto corto sin «snapshot».
- Reportes agrupa DNI bajo el nombre en pantalla, controla textos extensos, fechas inválidas, nulos y cero, y usa tonos semánticos para descuentos/saldos/importes.
- La exportación sigue utilizando las columnas originales completas. No se oculta el DNI en el archivo exportado ni se altera el cálculo.
- Portada de Reportes: nombres largos controlados, importes por sede diferenciados; el contador de días con tardanza se llama Tardanzas, no Puntualidad. La conversión sigue limitada a siete días.

## Validaciones

- 133 pruebas de Compensaciones en 22 archivos; TypeScript sin errores. Sin `npm run build`.
- Nuevas pruebas usan DataTable real con filas pobladas: identidad, saldo parcial, anulaciones, cero/nulo, desglose guardado frente a simulación y formulario precargado.
- En la sesión de desarrollo, Sueldos, Cierres y Reportes muestran «Sin mes disponible». No se abrió/calculó un mes ni se registró ningún pago para esta revisión.
- [Vista visual aislada](../archivo-historico/refactorizacion_compensaciones/preview/README.md): columnas/celdas reales con cuatro fixtures en memoria; estructura de tabla y pie simplificados. No es el recorrido integrado de DataTable ni consulta la base.
- DOM visual aislado: filas pendientes, parciales, pagadas, anuladas y nombre largo; temas claro/oscuro. Móvil 390 × 844: regiones de tabla de 342 px con contenido de 1117 px (Sueldos/Cierres) y 717 px (Reporte). El scroll horizontal de Sueldos llegó a 683 px y permite ver estado/saldo; no hay desbordamiento global observado.
- Capturas en [frontend-simple-13](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-simple-13). Se restauró el viewport; las acciones del navegador fueron de lectura y controles locales de la vista ficticia.

## Alcance de la similitud y pendientes

La presentación se acerca al flujo legacy, pero no se declara paridad total ni conciliación económica.

- Cargo/jornada, días pagables, tardanzas y minutos extra por fila de sueldo no vienen en el contrato `Liquidacion`. No se inventan. Incorporarlos requiere revisar una consulta backend o exponer el desglose correcto.
- Estados independientes de sueldo y comisiones no están disponibles en la bandeja agregada. El detalle consulta pagos por componente, pero la tabla no debe deducir esos estados del total pagado.
- Los cierres históricos consultados contienen totales por persona, no el mismo desglose completo de la tabla actual. No se rellena un cierre con datos actuales.
- La vista aislada permite revisar celdas pobladas; queda pendiente probar un mes representativo dentro de la aplicación: abrir detalle, revisar componentes, permisos, reportes y cierre sin ejecutar pagos reales.
- Gratificaciones, rankings y cualquier campo ausente del contrato siguen sujetos a su implementación específica; este bloque no los certifica.
- Falta conciliación con operaciones y resultados esperados del cliente, y aceptación funcional final.

## Migración

Frontend únicamente: no se ejecutan scripts SQL, ALTER TABLE ni cambios a `tb_usuario`. La vista de QA no tiene entrada en los menús/rutas y no es parte de la operación productiva. No publicar los fixtures como datos reales.
