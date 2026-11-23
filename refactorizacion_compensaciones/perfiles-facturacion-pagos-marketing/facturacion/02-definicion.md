# Facturación · definición de alto nivel

Principio: Dashboard solo informativo; todo lo que se edita o cambia de estado se hace en la opción de origen.

## Qué opciones tiene

| Opción | Tipo | Qué hace para Facturación |
|---|---|---|
| Dashboard / Centro de Trabajo | compartida | Ver Bonos y Penalidades del mes con su Origen |
| Asistencia, Puntualidad y Disciplina | compartida | Ver su asistencia y su bono |
| Propuesta de Innovación, Referidos | compartida | Registrar y consultar |
| **Auditoría de Pagos** | propia de Facturación (compartida con Pagos en consulta) | Registrar **Error de Pago** (S/ 20) y **Operación Extra** (S/ 0.20) con evidencia y operación vinculada |
| Incidencias del equipo | compartida | Ver las penalidades que le aplica Gerencia (Error con/sin solución, uniforme, indisciplina) |
| Evidencias | de apoyo | **Se retira del menú** (decidido) |
| Colaboradores | propia | **Se mantiene como "Mi ficha"**: cargo, horario y cuenta de pago propios |
| Mis Bonos y Penalidades | duplicada | **Se retira** (decidido) |

**Opciones nuevas: ninguna.** Los diez conceptos y sus pantallas ya existen; el trabajo es de orden y presentación.

## Origen propuesto por concepto (para la columna Origen y la flecha)

| Concepto | Opción de destino |
|---|---|
| Detección de Error de Pago, Operación Extra | Auditoría de Pagos |
| Bono Puntualidad y Disciplina | Puntualidad y Disciplina |
| Propuesta de Innovación | Propuesta de Innovación |
| Referido | Referidos |
| Tardanza | Asistencia |
| Error con Solución, Error sin Solución | Incidencias del equipo |
| Falta de Uniforme, Indisciplina Recurrente | Incidencias del equipo (con filtro de concepto) |

## Definiciones propuestas

1. **Estados de acción:** Pendiente, Aprobado, Rechazado. "Estado de operación" y "Liquidado" salen del filtro de aprobación; la operación vinculada se muestra como dato (Monto efectivizado), no como estado.
2. **Penalidades de Gerencia (Error con/sin solución):** Facturación las ve, no las registra. Solo lectura en Incidencias del equipo.
3. **Monto:** una sola columna Monto (Bono +, Penalidad −), y Monto efectivizado para el dinero de la operación.
4. **Validación:** Gerencia valida Detección de Error de Pago y Operación Extra (decidido); se muestra como ayuda del concepto.

## Qué rescatamos del legacy

| Legacy | Uso |
|---|---|
| Auditoría de pagos (Asesor · Error reportado · Enviado por · Jefa responsable · Estado · Fecha) | Referencia de Auditoría de Pagos. Estado ya es Pendiente/Aprobado/Rechazado en el legacy |
| Reportes de penalidad (Cliente · Trabajador · Penalidad · Motivo · Enviado por · Estado · Fecha) | Referencia de Incidencias del equipo |
