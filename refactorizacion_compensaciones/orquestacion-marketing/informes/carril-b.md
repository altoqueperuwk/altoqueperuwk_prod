# Informe Carril B · Marketing (19/11/2026)

## Hecho (B1–B2)
- `incidencias-page.tsx`: `soloLectura = isFacturacion || isPagos || isMarketing`; título "Incidencias" para Pagos y Marketing. Con ello Marketing no ve formulario ni selector de sección, ve solo lo propio, filtro de tres estados, "Penalidades Aprobadas" y cabecera "Colaborador".
- `incidencia-detail-content.tsx`: Marketing cuenta como perfil sin revisión (sin acciones de aprobar/rechazar).
- `incidencias-page.test.tsx`: mock con `isMarketing` y prueba nueva de Marketing (sin formulario, tres estados, Penalidades Aprobadas, Colaborador). Regresión con Facturación, Pagos y perfil por defecto (Admin/Jefe/ATC) en las pruebas existentes.

## Verificación
- `npx tsc --noEmit -p tsconfig.app.json`: limpio.
- vitest `incidencias/` y `marketing/` (30 s, 3 workers): 12 archivos, 114 pruebas en verde.
- Sin ver en navegador (sin credenciales). Pendiente Ola 2: Marketing en `/compensaciones/incidencias` con datos; confirmar que el servidor entrega solo lo propio y acepta la ruta/contexto para el rol 6 (revisión de Carril D1).

## Hecho (B3–B5) · Alerta Temprana
- Piezas nuevas en `marketing/`: `alerta-temprana-page.tsx` (página propia; reutiliza formulario, filtros y diálogo de revisión de A sin editarlos), `alerta-temprana-columns.tsx`, `alerta-temprana-contrapartida.ts`.
- Estado único Pendiente/Aprobado/Rechazado (`opcionesEstado`); sin "Estado de validación", sin "Liquidado" (lo liquidado se lee Aprobado). Descripción con "Valida: Jefe de Tienda". Flujo de revisión sin cambios (hoy solo Administración; Jefe de Tienda no entra por SQL 113, decisión del usuario).
- Columna "Contrapartida" en alertas aprobadas con `vinculo_penalidad` (SQL 146): "Bono Marketing S/ x" (`importe_bono`) y "Penalidad del asesor <nombre> · S/ x"; si `penalidad_propia_previa` es true, "Descuento cubierto por otra penalidad del asesor". Sin vínculo o no aprobada: "—", sin fallar.
- Edición única fuera de mis archivos: `marketing-capturas-page.tsx` (entrada de A), una línea: rama `alert` ahora renderiza `AlertaTempranaPage`. Alerta ya no pasa por `marketing-captura-panel.tsx`.
- Pruebas nuevas: `alerta-temprana-page.test.tsx` (4).

## Verificación
- tsc limpio; vitest `marketing/` 4 archivos, 37 pruebas en verde (e `incidencias/` en verde antes de esta fase).
- Sin ver en navegador. Ola 2: ver alerta aprobada con vínculo y 1366 px.

## Pendiente / notas
- La rama `alert` del panel de A (`marketing-captura-panel.tsx`) quedó sin uso; A puede retirarla.
- El motivo "Conversación" de la definición no existe como tipo en el servidor (solo Error de Datos y Chat sin Respuesta; "Conversación" es un campo de texto): no se inventó.
