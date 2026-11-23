# Pedido · Formularios de Colaboradores

La migración de `colaboradores-page.tsx` se ejecutó dentro del alcance congelado del prompt. Quedan estos puntos para una pasada específica de formularios, sin cambiar reglas económicas ni permisos:

1. `src/features/compensaciones/colaborador-popup.tsx` supera 500 líneas; la cabecera inline de «Nuevo Colaborador» ya usa `CompensacionDialogHeader` con línea separadora. Queda dividir el archivo y homologar sus avisos con el patrón compartido.
2. `src/features/compensaciones/cuentas-deposito-dialog.tsx` conserva un `<div role="alert">`; trasladar ese mensaje a `useAlert`/`ValidationAlert` cuando se autorice la modificación del diálogo.
3. `src/features/compensaciones/colaborador-ficha-layout.tsx` ya consume `CompensacionPanel`; validar en la siguiente captura que no vuelva a introducir capas duplicadas.

No se requiere cambio SQL. Este pedido no autoriza ampliar el alcance de Jefatura: la ficha y las acciones siguen siendo exclusivas de perfiles autorizados.
