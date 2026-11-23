# Informe · Carril A (Video Viral y Recuperación)

Fecha: 19/11/2026. Sin ver en navegador (sin credenciales); queda para la Ola 2.

## Hecho
- A1: `marketing-capturas-page.tsx` (742 líneas) dividido, sin cambiar comportamiento (29 pruebas previas en verde antes de A2-A4). Piezas: `marketing-form-state.ts`, `marketing-campaign-form.tsx`, `marketing-capture-form.tsx`, `marketing-columns.tsx`, `marketing-filters.tsx`, `marketing-review-dialog.tsx` y el panel `marketing-captura-panel.tsx`. B ya reutiliza varias.
- A2/A3: `video-viral-page.tsx` y `recuperacion-page.tsx`, una pantalla por ruta, sin pestañas. `MarketingCapturasPage` queda como punto de entrada compatible (elige por `alert` / `initialRecovery`). Títulos y descripción propios; Recuperación indica "Valida: Jefe de Tienda" y muestra la verificación de inactividad que devuelve el servidor (columna Verificación, con motivo y aviso). Sin importes fijos en textos.
- A4: filtro con `opcionesEstado("registro", [PENDIENTE, APROBADO, RECHAZADO])`; fuera la columna y el filtro "Estado de validación" y "Liquidado" (una fila LIQUIDADA se lee Aprobado); "Monto" sin "Importe", muestra "—" si el cálculo está pendiente; `minWidth` en todas las columnas para 1366 px.
- A5: pruebas nuevas en `marketing-capturas-page.test.tsx` (pantallas propias, estado único, Monto, Administrador en lectura en Recuperación, punto de entrada); 33 pruebas de marketing/ (capturas, rutas, servicio) en verde; `tsc` limpio.

## Notas
- El filtro "Pendiente" envía `PENDIENTE`; los borradores (que se leen Pendiente) ya no se filtran con él: ajustar en el servidor si importa (Carril D).
- La rama `ALERTA_TEMPRANA` de `marketing-columns.tsx` y del panel quedó sin uso real si B usa su propia página; B puede retirarla.
- `alerta-temprana-page.test.tsx` (carril B) falla con "useSessionCache must be used within a SessionCacheProvider" al ejecutar la carpeta completa; es de B, no del A.
- Pedido opcional: `pedidos/a-1.md`.
