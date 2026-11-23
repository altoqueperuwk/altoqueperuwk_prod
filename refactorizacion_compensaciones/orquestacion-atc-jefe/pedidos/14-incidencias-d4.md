# Pedido D4 · Incidencias heredadas

## Verificación de alcance

- `LegacyAtencionesPage` quedó eliminado de `atenciones-page.tsx`; ATC, Jefe y Administración usan la pantalla vigente basada en `ClientesNuevosPage`. Las políticas de ruta mantienen fuera a perfiles no autorizados y Pagos usa la vista nueva.
- `incidencia-popup.tsx` **no está muerto**: Administración lo alcanza desde `/compensaciones/incidencias` mediante el registro inline. Se conserva también `incidencia-formulario.test.tsx`, porque cubre ese flujo administrativo.
- `incidencias-page.tsx` mantiene la referencia al popup de forma intencional. Jefatura entra por `IncidenciasEquipoPage`; ATC recibe 403 en la ruta de incidencias.

## Eliminación y divisiones realizadas

- Eliminados `LegacyAtencionesPage` y su prueba histórica `atenciones-page.test.tsx`; la cobertura queda en `clientes-nuevos-page.test.tsx`.
- Dividido `evidencias-page.tsx` en el wrapper de ruta y `evidencias-content.tsx` sin cambiar contratos ni reglas.
- Dividido `incidencia-detail-modal.tsx` en wrapper y `incidencia-detail-content.tsx`.
- Dividido `colaborador-popup.tsx` en wrapper y `colaborador-popup-content.tsx`.
- `incidencias-equipo-page.tsx` quedó separado de `incidencia-equipo-detail.tsx`.

## Decisión

No se eliminan el popup ni su prueba: la navegación administrativa real los requiere. No se modificaron permisos, montos, RPC ni archivos bajo `/operaciones/`.
