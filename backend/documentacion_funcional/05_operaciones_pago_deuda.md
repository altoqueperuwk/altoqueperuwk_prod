# Pago Deuda — Flujo y Contratos Vigentes

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Página y modelo

/operaciones/deuda, /operaciones/pago-deuda y /operaciones/pagodeuda montan PagoDeudaPage. Son aliases de una misma capacidad. El proceso mantiene una solicitud raíz y etapas vinculadas en tb_operacion_proceso; no confundir una fila BANCO con la totalidad del servicio.

| Etapa | Acción/fuente | Significado |
| --- | --- | --- |
| Solicitud | f_post_tb_pago_deuda_solicitud | Alta del servicio y condiciones; todavía no acredita finalización. |
| Transferencia/salida | f_patch_tb_pago_deuda_salida y f_patch_tb_pago_deuda_pagado según la acción | Atención bancaria y efecto de caja bajo validaciones. |
| Retorno | Match individual/múltiple y retorno directo cuando corresponda | Vincula devoluciones; no equivale a cobro final de comisión. |
| Comisión | f_post_tb_pago_deuda_comision | Registro separado del cobro; flag_comision_registrada interviene en el estado visual final. |

El frontend distingue Solicitado, Transferido, Devuelto y Pagado. No buscar cualquier operación con mismo DNI y nombre_estado Pagado para concluir que la deuda quedó terminada.
Las relaciones por padre/match y las distribuciones deben mantenerse en consulta, reversa y reportes. Un retorno parcial o múltiple no autoriza contabilizar todo el monto como devolución completa de cada solicitud.

## Match, concurrencia y reversa

El servicio expone f_get_tb_pago_deuda_match, consultas por lote, f_patch_tb_pago_deuda_match y f_patch_tb_pago_deuda_match_multiple. El servidor valida candidatos, importes, estado y concurrencia; no reconstruir el vínculo solo en frontend.
Las RPC de pago/match incluidas en rpcWithLockRetry admiten reintentos ante55P03; no extrapolarlo a respuestas ambiguas de transporte ni aplicar pagos duplicados.
Reiniciar transferencia, derivar banco, registrar directo y eliminar solicitud son operaciones distintas con precondiciones. Conservar caja/movimientos, comisiones y referencias; no corregirlas borrando filas aisladas.

## Comisiones, cuenta e histórico

Cuenta de salida, empresa, gestor y destino de comisión forman parte del contrato. Revisar la atribución al receptor en las consultas/KPI correspondientes; no atribuir por defecto toda ganancia al banco solicitante.
Para Compensaciones, el servicio elegible exige la etapa final definida por su regla; solicitud, transferencia, devolución y comisión no son cuatro beneficios independientes.
Bandeja BANCO, consulta de solicitud y reporte de cierre pueden mostrar etapas distintas del mismo proceso. Usar las mismas fuentes/agrupación compartidas cuando se compara histórico.

## Fuentes actuales

- [Servicio Pago Deuda](../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts).
- [Frontend Pago Deuda](../../src/features/operaciones/pago-deuda).
- [SQL del dominio](../backend_implementacion/04.pago_deuda.sql).
- [Servicio bancario](../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts).
- [Reportes](08_reportes_contrato_futuro.md) y [verificación](verificacion-y-despliegue-vigentes.md).

Los informes de match/comisión de octubre documentan pruebas/despliegues de su fecha. Esta revisión no ejecuta conciliaciones, transferencias, matches ni cobros reales.
