# Recaudación y SafetyPay — Estado Vigente

Corte12/11/2026; revisión estática local. No se consultaron saldos, lotes, reglas instaladas ni cron remoto.

## Separación de responsabilidades

- La operación comercial vive en tb_operacion_proceso; los movimientos y saldos, en el dominio de cajas. Un lote de recaudación organiza depósitos y vínculos; no sustituye la operación ni su historial financiero.
- SafetyPay operativo aparece en /operaciones/safetypay y en el contexto de Interbank/empresas según su ruta. Usar la ruta y cuenta de cada consulta; no sumar el mismo negocio dos veces porque aparezca en más de una pantalla.
- El registro de código SafetyPay desde Compensaciones conserva integración con operaciones pendientes. Un código registrado no equivale a operación final pagada ni a bono aprobado.
- La meta de sede/bono laboral pertenece a Compensaciones, con su revisión y fuentes. No deducir un premio desde el simple total de una bandeja bancaria.

## Retención, corte y liberación

La regla automática de retención vigente está en f_get_tb_operacion_retencion_hardcodeada (SQL03), por combinación de empresa/cuenta/banco y fecha_deposito_cliente en Lima. El catálogo de reglas y calendario no sustituye esa condición actual.

Las combinaciones Scotiabank/BanBif usan corte21:00; las BCP específicas usan00:00. El detalle y los identificadores están en la [guía bancaria](03_operaciones_efectivizacion_bancaria.md). Fuera de esas combinaciones no se presume retención automática por una antigua política genérica.

No declarar liberación automática de fondos. Los jobs/compatibilidad de abonos y la función de cierre programado son mecanismos distintos. Su presencia en SQL no acredita instalación/ejecución remota. Retenido y Pagado describen aspectos diferentes; derivación/atención siguen sus propias validaciones.

## Fuentes y pruebas dirigidas

- [Recaudación, cortes, lotes y jobs](../backend_implementacion/12.recaudacion_cortes_abonos.sql).
- [Operaciones y retención](../backend_implementacion/03.operacion_proceso_y_excel.sql).
- [Bandeja de retenciones](../backend_implementacion/10.retenciones_scotiabank_banbif.sql).
- [Servicio operativo](../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts).
- [SafetyPay y meta laboral](../../src/features/compensaciones/evidencias/safetypay-meta-page.tsx).

Los documentos de diagnóstico/despliegue de octubre son evidencia de su fecha. Sus respaldos reubicados en archivo-historico se abren solo por necesidad puntual; no ejecutar sus scripts para comprender la operación. Confirmar alcance y versión antes de cualquier validación financiera real.
