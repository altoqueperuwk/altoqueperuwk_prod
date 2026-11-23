# 09 · Decisiones

## Cerradas (por el usuario, en la definición de Pagos)

- El volumen solo informa; no hay bono ni penalidad por volumen.
- Actividad vive dentro de Control de Pagos, sin nueva entrada de menú; lee `tb_operacion_proceso`; cada fila lleva flecha "Ver en Operaciones".
- Jefe Superior: vista de lectura del equipo; reasignar carteras sigue en Operaciones.
- Uniforme, Indisciplina y Error en cuadro: Incidencias en solo lectura (propias); el Dashboard apunta ahí.
- Estados de acción Pendiente/Aprobado/Rechazado; "Monto", no "Importe"; un solo reloj de 48 h.
- El cargo condiciona qué se muestra (Asistente Virtual sin Tardanza por minuto).
- SQL en desarrollo se instala directo; sin commit hasta que el usuario lo pida.

## Abiertas (no bloquean la Ola 0)

| Id | Tema | Propuesta por defecto |
| --- | --- | --- |
| D-1 | **Puntualidad en el menú de Pagos**: agregar la opción "Puntualidad y Disciplina" | Sí, agregar (así lo indica la definición) |
| D-2 | **Etiqueta de Incidencias para Pagos**: "Incidencias" (propias) vs. "Incidencias del equipo" | "Incidencias" (solo ve las propias; el Jefe Superior ve equipo desde Control de Pagos) |
| D-3 | **Asistente Virtual S/ 50**: bono provisional; confirmar con Administración antes de producción | Se mantiene como configuración provisional; no es cambio de código |

Si el usuario no responde, se aplican las propuestas por defecto y se registran en el cierre.

## Decisiones de la Ola 4 (19/11/2026, orquestador)

- Facturación: el filtro de estado de Referidos e Innovación se mantiene por clave exacta del servidor; los estados ocultos (Anulado, Borrador, En revisión) se ven con "Todos". No se agrega SQL.
- Marketing: "Conversación" del formulario de Alerta Temprana es la referencia obligatoria del chat, no un motivo; no se cambia.
- Marketing: la primera falta de Uniforme/Indisciplina del mes no descuenta (regla del servidor); el Dashboard lo muestra como "Pierde Puntualidad".
- Marketing: la Recuperación aprobada de prueba queda "En revisión" porque su fuente no cumple; se conserva como ejemplo del bloqueo.
- Pagos: la ayuda con monto por cargo cubre penalidades; los bonos se quedan solo con la regla (su tarifa vive en reglas de cálculo, no en un monto fijo).
- Pagos: no hay Asistente Virtual en desarrollo; se verificó por simulación dentro de ROLLBACK.
- Rendimiento: las RPC miden 0.2–2 s; picos de 20 s en el navegador coinciden con recargas de esquema de PostgREST tras instalar SQL. Sin cambios.
