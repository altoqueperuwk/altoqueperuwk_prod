# Pedido C4-1 · Integrar información de Innovación

**Asignar a C8 (integración de chrome compartido).**

- **Archivo compartido congelado:** `src/features/compensaciones/evidencias/evidencias-page.tsx`.
- **Cambio solicitado:** en el encabezado de la ruta fija `PROPUESTA_INNOVACION`, agregar junto al título un `ButtonUtility` con icono de información y abrir/cerrar `InnovacionInfoDialog` de `./innovacion-info-dialog`.
- **Alcance:** solo presentación; conservar registro, tabla, permisos, estados y llamadas de servicio. No extender el cambio a las demás rutas que reutilizan `EvidenciasPage`.
- **Motivo:** D6 aprobó un modal informativo por ruta con reglas económicas trazables. `EvidenciasPage` también pertenece a C1/C2/C4 y está congelado para evitar colisiones.
