# Informe Carril A · Control de Pagos (19/11/2026)

**Hecho (A1-A5)**
- A1: "Importe pendiente de conciliación" pasa a "Monto pendiente de conciliación"; la cabecera de incidencias ya decía Monto. Quité además un aviso de error duplicado al fallar un guardado.
- A2: `pagos-control-page.tsx` (466 líneas) queda como orquestador; salen `pagos-control-columnas.tsx`, `pagos-control-resumen.tsx` (tarjetas y cuadre), `pagos-control-accion-dialog.tsx` y `pagos-control-formato.ts`. Comportamiento igual.
- A3: sección **Actividad** dentro de Control de Pagos (resumen por colaborador, carga por cartera, flecha "Ver en Operaciones", aviso "No genera bono ni penalidad"). Servicio tipado `pagos-actividad.service.ts` sobre `f_get_compensacion_pagos_actividad`; si la función no existe devuelve `disponible: false` y se muestra un aviso sin datos.
- A4: vista de lectura del Jefe Superior: selector "Colaborador" y aviso de lectura cuando el servidor informa `es_jefe_superior`; al ver a otro se ocultan voucher, cuadre y descargo. Los demás cargos no ven selector.
- A5: 18 pruebas en verde (Actividad sin función, con datos, vacía; Jefe Superior vs. otro cargo; Administrador sin cambios).

**Verificación:** `tsc --noEmit -p tsconfig.app.json` limpio; `vitest run pagos/` 18/18; prettier aplicado.
**No verificado en navegador:** no dispongo de las credenciales de desarrollo (se entregaron en el chat del usuario, no a este carril), así que no vi la pantalla con datos, 1366 px ni modo oscuro.

**Pedidos abiertos (no pude editarlo)**
- `pedidos/a-1.md`: el servidor hoy no deja al Jefe Superior consultar a otros ni devuelve `es_jefe_superior`; sin eso la vista de equipo no se activa.
- `pedidos/a-2.md`: cerrado; el servicio ya usa la forma real del SQL 140 (colaboradores, carga_cartera, detalle). Flecha desde detalle por banco.
