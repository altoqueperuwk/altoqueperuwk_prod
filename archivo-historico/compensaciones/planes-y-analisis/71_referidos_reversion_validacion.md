# Revertir validación de Referidos

Implementado y desplegado exclusivamente en desarrollo el 10/10/2026.

- Acción visible para administrador, en filas VALIDADO/APROBADO.
- Modal con motivo obligatorio y advertencia sobre la reversión de todas las efectivizaciones aprobadas del referido.
- RPC con validación de rol, versión, periodos y liquidaciones vigentes.
- Devuelve a PENDIENTE el referido y sus eventos aprobados; retira sus importes aprobados.
- Conserva operaciones, referencias y snapshots append-only. Agrega revisión OBSERVADO con motivo y estado anterior.
- Nueva aprobación reutiliza la operación reservada sin duplicar referencias ni comisión. Bloquea cambios respecto del snapshot financiero original.
- No hay ALTER TABLE ni eliminación de datos.

## Verificación

- TypeScript: `npx tsc -b --pretty false`, correcto.
- Vitest: referidos.test.tsx, referido-bcp.test.tsx y referido-operaciones.test.tsx; 36 pruebas correctas.
- `scripts/referidos-reversion.cjs`: 18 comprobaciones con ROLLBACK. Administrador autorizado, atención y jefatura denegadas; motivo y versión obligatorios; bloqueo de liquidado y periodo cerrado; conservación de evidencia; nueva aprobación sin duplicados; reversión en cascada de evento adicional de prueba transaccional.
- Comparación de operación BCP antes/después: sin cambios.
- DOM localhost: botón visible en fila validada; apertura del modal con motivo y confirmación comprobada. No se confirmó ninguna reversión persistente. Las aprobaciones existentes del usuario se conservan.

## Despliegue

Aplicar las cinco funciones modificadas de 28 y después 39.compensaciones_referidos_reversion.sql. Los cambios de desarrollo ya están aplicados; producción no se modificó.
