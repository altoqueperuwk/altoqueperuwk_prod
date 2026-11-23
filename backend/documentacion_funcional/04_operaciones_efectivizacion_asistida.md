# POS y Link Pago — Contrato Vigente

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Flujos separados

| Flujo | Origen y tratamiento | Regla que preservar |
| --- | --- | --- |
| POS normal | Solicitud en la pantalla POS y atención bancaria relacionada. | Origen y banco no son dos negocios independientes. |
| POS sin envío | Registro directo como Pagado mediante su RPC específica. | No crea caja ni movimientos del flujo normal; Pagado no acredita por sí solo una operación remunerable de Compensaciones. |
| Link Pago | Gestión asistida y sus estados. | No tiene caja/cierre propios del flujo bancario; no exigir movimientos inexistentes para consultar su operación. |

Las páginas /operaciones/pos y /operaciones/linkpago reutilizan AsistidaPage. La bandeja bancaria puede mostrar solicitudes originadas en POS; conservar relación, ruta y contexto al clasificar, atender, eliminar o reportar.
La eliminación de POS pagado y sus requisitos tiene implementación específica en el servicio/backend. No convertir esa mejora en permiso genérico para borrar cualquier operación pagada ni restaurar movimientos arbitrarios.

## Reportes y validación

Excel y PDF comparten clasificación/colecciones normalizadas con los componentes bancarios. Conservar proveedor POS, empresa, columnas y total de transferencia del contrato actual. No usar los antiguos HTML de implementacion_reportes como plantilla ejecutable.
El contexto histórico depende de caja/cierre y fuentes correspondientes. Las limitaciones de Link Pago se conservan al filtrar y exportar; un alias no crea otra fuente económica.

## Fuentes

- [Frontend asistido](../../src/features/operaciones/efectivizacion/asistida).
- [SQL POS/Link Pago](../backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql).
- [Operaciones y eliminación](../backend_implementacion/03.operacion_proceso_y_excel.sql).
- [Servicio operativo compartido](../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts).
- [Pruebas de exportación POS](../../src/features/reportes/services/reporte-pos-export.test.tsx).
- [Reportes actuales](08_reportes_contrato_futuro.md).

No se registraron, atendieron ni eliminaron solicitudes durante esta revisión. Las entregas históricas de POS describen su alcance fechado; comprobar las condiciones del servidor antes de una acción real.
