# Pagos · decisiones

Estado: **cerrado a nivel de definición** (19/11/2026). Listo para orquestar cuando se defina la ola de los tres perfiles.

## Decididas por el usuario

| # | Tema | Decisión |
|---|---|---|
| 1 | Volumen | **Solo informa.** No crea bono ni penalidad; el Esquema 12 no define montos por carga. Si más adelante se quisiera pagar por volumen, es una regla nueva que Administración aprueba |
| 3 | Jefe Superior | **Vista de lectura del equipo** dentro de Control de Pagos: cierres, vouchers y actividad de todos los cargos de Pagos. No reasigna carteras |
| 7 | Asistente Virtual | **Bono de cumplimiento general y disciplina = S/ 50, igual que Puntualidad y Disciplina.** Provisional: Administración lo confirma antes de producción |
| 6 | Uniforme, Indisciplina, Error en cuadro de comisiones | **Vista de lectura de Incidencias** con solo las propias; la flecha del Dashboard lleva ahí |

## Asumidas con la recomendación (confirmar si no estás de acuerdo)

| # | Tema | Decisión asumida |
|---|---|---|
| 2 | Dónde vive Actividad | Sección de Control de Pagos, sin opción nueva en el menú |
| 4 | Reasignar carteras | Sigue en Operaciones; Compensaciones solo lo refleja |
| 5 | Puntualidad y Disciplina | Se agrega al menú de Pagos |
| 8 | Reglas por cargo | Se muestran en la ayuda del concepto, desde la configuración |
| 9 | Plazo de cierre y voucher | 48 horas desde el pago (unifica "dos días") |
| 10 | Datos de volumen | Cargar datos de prueba representativos en desarrollo antes de diseñar los indicadores |

## Qué queda para la orquestación

- Frontend: agregar Puntualidad al menú, completar el mapa de Origen de Pagos, sección Actividad y vista del Jefe Superior en Control de Pagos, vista de lectura de Incidencias, cambiar "Importe" por "Monto".
- Backend (solo si se aprueba Actividad): una función de lectura que agregue `tb_operacion_proceso` por colaborador, banco y flujo; en desarrollo, con ROLLBACK; no toca Operaciones. Además, el bono del Asistente Virtual requiere configurar su monto.
- Nada de esto está ejecutado.
