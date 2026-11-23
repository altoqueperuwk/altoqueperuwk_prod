# Avance estimado de la refactorización

Fecha de corte: 2026-10-03. Referencia: [plan B0–B7 / F0–F8](03_plan_fases_backend_frontend.md).

Actualización: esta ficha conserva su corte histórico. Para la estimación global de la simplificación actual al 2026-10-04 consultar [avance actual](18_avance_simplificacion_global.md), aproximadamente 65%; su alcance y ponderación son diferentes y se explican allí.

## Qué mide este porcentaje

Mide la **nueva refactorización para acercar el sistema al flujo legacy**, no la construcción histórica del módulo. Ya existen nueve pantallas y el backend transaccional; su existencia no demuestra que las brechas funcionales, visuales y de integración estén cerradas.

La estimación utiliza ocho bloques backend con el mismo peso, y separa backend y frontend al 50% para la cifra global. Es una orientación de planificación, no una medida de horas restantes ni una certificación de preparación productiva. Los bloques no tienen necesariamente el mismo esfuerzo. Se redondea hacia abajo a múltiplos de cinco para no inflar avances parciales.

| Bloque | Avance estimado de adaptación aceptada | Base de la estimación |
|---|---:|---|
| B0 — Línea base | 80% | Inventario, seguridad y 47 consultas de diagnóstico; falta completar la línea base monetaria de recorridos operativos |
| B1 — Reglas | 90% al cerrar B04 | Tolerancia, prorrateo, virtual, extras, calendario y tramos; falta cerrar excepciones y compensación específica de días no laborables |
| B2 — Personas/asistencia | 35% | B2-01/B2-02 aplicados: fichas, permisos, cabecera y estados; Resumen, historial/lote, acciones laborales y consumidor frontend pendientes |
| B3 — Evidencias/incidencias | 0% | Flujos base existentes; adaptación por tarea y pruebas de sus contratos pendientes |
| B4 — Sueldos/pagos/cierre | 0% | Motor base existente; lectura legacy, pagos por componente y conciliación de recorrido pendientes |
| B5 — Configuración | 0% | UI/CRUD previos existentes; fachada y guardado operativo del refactor pendientes |
| B6 — Reportes/seguridad | 0% | Consultas/exportaciones previas existentes; paridad, rendimiento y conciliación pendientes |
| B7 — Validación final | 0% | Regresiones parciales existentes; aceptación integral final pendiente |

Resultado orientativo tras B2-02 en desarrollo (75 comprobaciones y 47 consultas sin errores): `(80 + 90 + 35) / 8 = 25.625%`, comunicado conservadoramente como **aproximadamente 25% del refactor backend**, con **75% restante**. Sigue siendo una estimación por bloques, no una medida de esfuerzo exacta.

El nuevo refactor frontend F0–F8 no tiene todavía entregas aceptadas en esta secuencia: se contabiliza 0% de adaptación verificada, **no significa que no exista frontend**. Por tanto, con ponderación 50/50 y redondeo hacia abajo, el avance global comunicado sigue aproximadamente en **10%**, con **90% restante del plan de refactorización** (sin redondear, 12.8125%).

No sumar funciones nuevas, consultas exitosas o líneas de código como porcentaje de avance. Una fachada no se marca terminada hasta comprobar permisos, datos y consumidor frontend correspondiente.

## Orden inmediato

Actualización 2026-10-03: [F1/F2 conecta las dos consultas nuevas](11_frontend_conexion_fichas_panel.md), con 30 pruebas focalizadas de adaptadores/pantallas. Es una entrega parcial: no se declara F1/F2 completo ni se recalcula el porcentaje de aceptación integral hasta terminar la adaptación visual y el recorrido DOM con datos de desarrollo. El 0% frontend indicado arriba corresponde al corte anterior B2-02, no a ausencia de esta nueva conexión.

1. B04 confirmado en desarrollo. Mantener las excepciones monetarias no implementadas como bloqueos explícitos hasta completar su tratamiento.
2. B2-01/B2-02: fichas, cabecera y estados aplicados. Continuar resumen operativo, historial/revisión del lote existente y acciones laborales. Conservar identidad y operaciones referenciadas a `tb_usuario`.
3. F0–F2: consumir esos contratos y adaptar Resumen, Colaboradores y Asistencia al patrón conocido por el cliente.
4. B3/F3–F4: bandejas específicas de evidencias e incidencias.
5. B4/F5: sueldos, pagos por componente y cierre conciliado.
6. B5/F6 y B6/F7: configuración simple y reportes.
7. B7/F8: pruebas integrales de aceptación y preparación de migración productiva.

## Qué falta para darlo por terminado

Actualización 2026-10-03: se [preparó el lote ficticio y se validaron permisos](13_datos_ficticios_y_permisos_desarrollo.md), con 62 comprobaciones PostgreSQL y 47 diagnósticos sin errores/advertencias. Los datos ya están disponibles para DOM en octubre de 2026; los accesos temporales se revirtieron. F1/F2 siguen pendientes de aceptación en navegador y del resto de sus flujos; estos resultados no cierran B7 ni autorizan producción.

- Contratos de lectura simples y seguros para las nueve opciones.
- Adaptación visual legacy y pruebas de los nueve recorridos frontend.
- Recorrido completo de importación/corrección → evidencia/incidencia → cálculo/aprobación → pago → cierre/reporte.
- Pruebas de concurrencia, idempotencia, permisos por sede, reversas y protección de snapshots.
- Migración productiva respaldada y autorizada: **todavía no ejecutada**.

No se estima una fecha de entrega con estos porcentajes: queda por medir el esfuerzo de las fachadas y recorridos aún no iniciados. Los pendientes se resolverán por bloques comprobables, sin nuevas preguntas al cliente para la beta cuando sea viable una inferencia documentada y segura.
