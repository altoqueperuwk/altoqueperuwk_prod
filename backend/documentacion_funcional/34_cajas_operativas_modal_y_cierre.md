# Cajas Operativas: Funcionamiento Vigente

<!-- vigencia-documental-20261112 -->

Corte: 12/11/2026. Este bloque sustituye las opciones alternativas conservadas al final. Contraste de código local; instalación y ejecución del job no verificadas en esta revisión.

## Contrato actual

- La caja viva está en tb_caja_operativa; sus movimientos, en tb_operacion_caja. El cierre conserva un snapshot en tb_caja_operativa_cierre y sus fuentes relacionadas.
- Reconciliar saldo bancario utiliza f_patch_tb_caja_operativa_reconciliar_saldo_bancario. El ajuste administrativo no equivale a un nuevo depósito comercial ni a un Ingreso KPI.
- La edición libre del saldo inicial tiene sus propias restricciones: no sustituirla por una modificación arbitraria después de movimientos.
- El cierre de ruta usa f_post_tb_caja_operativa_cierre_ruta y la rutina individual correspondiente. La nueva caja/ciclo comienza en cero; no arrastrar automáticamente el saldo histórico como una alternativa vigente.
- Las operaciones finalizadas se vinculan al histórico según sus fuentes de ingreso/salida. Una pendiente atendida después del cierre afecta la caja viva; no reescribe la ganancia anterior.
- El frontend bancario muestra Cierre deshabilitado. SQL12 define f_job_cerrar_cajas_operativas_2230; su existencia no demuestra que pg_cron esté instalado, programado ni funcionando en el ambiente actual.
- El contexto de cierre de ingreso y el de salida pueden diferir. Reportes y bandejas usan sus fuentes históricas y clasificaciones compartidas; no resolverlos solo por fecha de creación.

## Fuentes actuales

- [SQL de cajas, movimientos, KPI y cierre](../backend_implementacion/05.ruta_operacion_y_cajas.sql).
- [SQL de recaudación y job](../backend_implementacion/12.recaudacion_cortes_abonos.sql).
- [Página bancaria](../../src/features/operaciones/efectivizacion/bancaria/pages/bancaria-page.tsx).
- [Servicio de operaciones/caja](../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts).
- [Reportes actuales](08_reportes_contrato_futuro.md).

Para validar caja/cierre, contrastar saldo inicial/actual, movimientos, KPI, pendientes heredadas y snapshot, con fixtures transaccionales en desarrollo. No ejecutar el job ni cerrar cajas reales para comprobar documentación.

## Antecedente preservado

El contenido de origen se conserva en la copia Markdown de consolidación fuera del contexto activo. No sustituye el contrato actual descrito arriba.
