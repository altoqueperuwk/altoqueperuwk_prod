# Mapa Funcional de Operaciones — Estado Actual

Corte Markdown:12/11/2026. Revisión estática de las fuentes locales, sin DB/RPC/DOM ni instalación. La carpeta conserva el nombre de su corte original.

La referencia de rutas es [main.tsx](../../../src/main.tsx) y el [mapa general vigente](../36_mapa_funcional_vigente_2026-09.md). BancariaPage se monta por ruta; no hay una única caja global porque varias páginas reutilicen el componente.

| Vista | Fuente/capacidad | Contexto que preservar |
| --- | --- | --- |
| Efectivización TC/Unificado | Bandeja unificada y clasificación de efectivización/derivados/POS | Ruta, empresa, cuenta, estado, fechas y cierre. |
| Pago Deuda TC | Filas BANCO de la bandeja y datos de retorno | Solicitud/etapas/match no son negocios independientes. |
| Movimientos | tb_operacion_caja y merge compartido | Origen, caja, cierre y reversa. |
| Retenidos | Lectores de retención y recaudación | Combinación específica empresa/cuenta/banco y fecha_deposito_cliente; no todos los bancos tienen el mismo tab. |
| Eliminados | Estado/registro de eliminación y sus contratos | Baja/restauración no habilita borrar trazabilidad. |
| POS / Link Pago | AsistidaPage y RPC específicas | POS normal, sin envío y Link Pago tienen efectos distintos. |
| Reporte histórico | Ensamblado de fuentes de bandeja + lectores V2 | Igual clasificación/filtros; fuentes de ingreso y salida pueden diferir. |

No asumir que una etiqueta visual reproduce el estado técnico de toda una familia Pago Deuda. Los filtros de POS y sus etiquetas se resuelven con las utilidades actuales y pruebas de estado.

Guías consolidadas: [Bancaria](../03_operaciones_efectivizacion_bancaria.md), [Asistidas](../04_operaciones_efectivizacion_asistida.md), [Pago Deuda](../05_operaciones_pago_deuda.md), [Caja](../34_cajas_operativas_modal_y_cierre.md) y [Reportes](../08_reportes_contrato_futuro.md).

## Dependencias de frontend

- [Hook de bandejas](../../../src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-bandeja.ts).
- [Servicio operativo](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts).
- [Servicio Pago Deuda](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts).
- [Servicio de reportes](../../../src/features/reportes/services/reporte-cierre-caja.service.ts).

Este mapa no concede acceso ni demuestra comportamiento productivo. Consultas globales de Seguimientos requieren su revisión de alcance; no inferir aislamiento por la página.
