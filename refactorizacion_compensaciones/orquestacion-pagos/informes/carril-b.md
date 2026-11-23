# Informe Carril B · Auditoría de Pagos, Abandono Comercial, Incidencias (19/11/2026)

## Hecho

- **B1** `evidencias/pagos-detecciones-page.tsx` pasó de 448 a unas 140 líneas; se dividió en `pagos-detecciones-form.tsx` (registro), `-filtros.tsx` y `-columns.tsx`. Filtro de estado con `opcionesEstado("registro", [PENDIENTE, APROBADO, RECHAZADO])`; nueva columna **Monto efectivizado** (monto de la operación del snapshot); `minWidth` 110 en Estado; la métrica "Comisión" pasó a "Monto aprobado". No se muestra "Valida" (la definición de Pagos no indica un validador distinto).
- **B2** Abandono Comercial (`REPORTE_ABANDONO`): mismas piezas, columna propia **Conversación**, sin Monto efectivizado; no hay "Importe" en la pantalla.
- **B3** Incidencias para Pagos en solo lectura: en `incidencias-page.tsx` la variante de Facturación se generalizó con `soloLectura = isFacturacion || isPagos` (sin formulario, sin selector de sección, tres estados, "Penalidades Aprobadas", cabecera "Colaborador"; título "Incidencias" para Pagos). En `incidencia-detail-content.tsx` Pagos cuenta como perfil sin revisión (no ve acciones de aprobar/rechazar). Administrador, Jefe y ATC sin cambios de rama.
- **B4** Pruebas nuevas: Pagos en Incidencias (`incidencias-page.test.tsx`) y vocabulario/columnas de auditoría y abandono (`pagos-detecciones-page.test.tsx`).

## Verificación

- `npx tsc --noEmit -p tsconfig.app.json`: sin errores en mis archivos. Persisten errores en `pagos/pagos-control-page.tsx` y `resumen/dashboard-personal.test.tsx` (trabajo en curso de otros carriles).
- vitest de `evidencias` e `incidencias` (timeout 30 s, 3 workers): 633 pruebas en verde; los dos archivos tocados (21 pruebas) en verde tras ajustar tres aserciones. En el barrido completo hubo otras fallas antes del ajuste, solo en estos dos archivos.
- Navegador: la sesión abierta es de Facturación. Incidencias de Facturación sigue igual (Colaborador, tres estados, Penalidades Aprobadas). **No visto con Pagos ni con Administrador**: no tengo credenciales de Pagos y no las escribo ni las tecleo. Pendiente para la Ola 2: Pagos en `auditoria-activa`, `otros-bonos/reporte_abandono` e `incidencias` (confirmar que el servidor entrega solo lo propio) y 1366 px con datos.

## Pedidos / riesgos

- Sin pedidos. La columna Acciones usa `w-20` del modo compact de `DataTable` (congelado); si a 1366 px queda pegada al borde, pedir `minWidth` ahí.
- Si el RPC de incidencias no limita a lo propio para el cargo Pagos, es un ajuste de servidor (Carril D / orquestador).
