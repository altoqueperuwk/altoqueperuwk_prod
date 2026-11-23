# Pedido · Asistencia — cabecera de solicitudes

La ruta ya usa `CompensacionDataTable` para las solicitudes, pero `src/features/compensaciones/asistencia/asistencia-solicitudes-table.tsx` conserva un contenedor y título en capas (`pt-3 pb-5`, `-mt-2`, `rounded-xl`).

El prompt de Asistencia congela ese archivo y autoriza únicamente `asistencia-page.tsx` y `asistencia-status-badge.tsx`. Para cerrar la paridad visual, migrar el contenedor a `CompensacionPanel` estándar (`bg-secondary` en la franja, `border-b`, cuerpo `bg-primary`) sin cambiar selección, aprobación por lote, justificación ni acciones por perfil.
