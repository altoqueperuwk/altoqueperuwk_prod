# Efectivización Bancaria — Contrato Vigente

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Página, contexto y bandejas

BancariaPage se reutiliza por ruta bcp, bbva, scotiabank, banbif, interbank y safetypay. Empresa, cuenta, caja, filtro y cierre forman parte de la consulta. Compartir componentes no convierte todas las rutas en una misma caja.
El hook use-bancaria-bandeja distingue Unificado/Efectivización TC, Pago Deuda, Movimientos, Derivados, POS, Retenidos y Eliminados según la ruta. Las fuentes principales son f_get_tb_operacion_bandeja_unificada, f_get_tb_pago_deuda_bandeja y f_get_tb_operacion_caja. No asumir que todos los tabs están disponibles en todos los bancos.

## Registro e importación

f_post_tb_operacion_proceso registra el proceso comercial con sus resultados; la importación se procesa mediante las funciones Excel correspondientes y su normalización. La duplicidad se resuelve por la combinación de servicio/código normalizado/monto y ventana temporal del contrato; no solo por DNI o una fila visible.
La carga difiere sincronización de KPI en el flujo implementado; eso no autoriza omitir movimientos. Conservar fecha/hora real y America/Lima. Los formatos TXT BCP y sus históricos tienen validaciones específicas de documento, columnas y origen; no aplicar su parser a todo Excel.
Las funciones de pago verifican saldo antes de confirmar el bloque; una respuesta de error no equivale a un pago parcial exitoso. Reintentos automáticos se limitan a las RPC de la whitelist y error55P03 que aborta la transacción; no repetir una importación ni un resultado de red incierto.

## Retención automática actual

f_get_tb_operacion_retencion_hardcodeada decide según empresa/cuenta/banco y fecha_deposito_cliente. Las combinaciones actuales en SQL03 son:

| Empresa ID | Cuenta ID | Banco ID | Corte Lima |
| ---: | ---: | ---: | --- |
| 5 | 33 | 3 | 21:00 |
| 7 | 16 | 4 | 21:00 |
| 8 | 7 | 3 | 21:00 |
| 5 | 4 | 2 | 00:00 |
| 6 | 5 | 2 | 00:00 |
| 4 | 3 | 2 | 00:00 |
| 11 | 12 | 2 | 00:00 |
| 12 | 14 | 2 | 00:00 |

Para00:00 la ventana es el día local actual. Para21:00 se selecciona el ciclo que contiene la referencia actual. El depósito debe pertenecer a la ventana y no ser futuro respecto de esa referencia. No inferir la retención desde fecha de carga, regla genérica o calendario hábil.
No declarar liberación automática. Retención del ingreso y pago/derivación tienen condiciones separadas. La existencia de una bandeja Retenidos no significa que todo caso retenido bloquee cualquier atención.

## Caja, estado e histórico

Salida, gasto y saldo siguen la transacción del servidor. Directo Caja, POS sin envío, derivaciones, Pago Deuda y operaciones eliminadas tienen tratamientos específicos; no extender el flujo normal a todos los tipos.
La etiqueta visual y el filtro se resuelven con las utilidades compartidas. No imponer un significado universal a un ID de tb_estado ni contar una solicitud POS dos veces por aparecer en banco/origen.
Las consultas históricas usan cierre y fuentes de ingreso/salida, no solo el día de registro. Ver [cajas](34_cajas_operativas_modal_y_cierre.md) y [reportes](08_reportes_contrato_futuro.md).

## Fuentes actuales

- [Página bancaria](../../src/features/operaciones/efectivizacion/bancaria/pages/bancaria-page.tsx).
- [Hook de bandejas](../../src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-bandeja.ts).
- [Servicio RPC](../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts).
- [Reintentos restringidos](../../src/lib/rpc-lock-retry.ts).
- [Operaciones/importación/retención](../backend_implementacion/03.operacion_proceso_y_excel.sql).
- [Caja/KPI/cierre](../backend_implementacion/05.ruta_operacion_y_cajas.sql).
- [Retenciones específicas](../backend_implementacion/10.retenciones_scotiabank_banbif.sql).

Las verificaciones de rendimiento y producción de octubre/noviembre conservan su fecha; no se repitieron para esta guía. Cron, permisos instalados y paridad productiva requieren comprobación acotada del ambiente.
