# Reglas Financieras y Cierre — Contrato de Consulta

Corte Markdown:12/11/2026. Revisión estática de las fuentes locales, sin DB/RPC/DOM ni instalación. La carpeta conserva el nombre de su corte original.

## Invariantes actuales

- Conservar origen comercial, movimiento, saldo/KPI y snapshot; no son la misma entidad.
- El pago y el bloque deben verificar sus condiciones de saldo/transacción en servidor. Reintentar solo55P03 de las RPC permitidas.
- No sumar solicitud, derivación, etapa BANCO, retorno y comisión como operaciones finales independientes.
- Retención automática: helper de SQL03 por empresa/cuenta/banco/depósito en Lima. No extrapolar reglas de calendario ni inferir liberación automática.
- Ganancias especiales y comisión receptora se calculan con sus lectores específicos; no usar una suma universal del monto procesado.
- Reconciliación administrativa no crea un Ingreso KPI comercial. Cierre conserva snapshot y nuevo ciclo inicia en cero.
- Reportes históricos conservan fuentes separadas de ingreso/salida, filtros y clasificación compartida. El saldo de caja vivo no reescribe un cierre.
- Registro Pagado de un caso especial no demuestra por sí solo una fuente elegible para un bono laboral.

## Fuentes para revisar la fórmula concreta

- [Operaciones/retención](../../backend_implementacion/03.operacion_proceso_y_excel.sql).
- [Pago Deuda/comisión/match](../../backend_implementacion/04.pago_deuda.sql).
- [Caja, deltas, KPI y cierre](../../backend_implementacion/05.ruta_operacion_y_cajas.sql).
- [Recaudación/jobs](../../backend_implementacion/12.recaudacion_cortes_abonos.sql).
- [Reporte vivo e histórico](../../../src/features/reportes/services/reporte-cierre-caja.service.ts).

No se cambiaron importes ni reglas por esta auditoría. No se comprobaron balances productivos, cron ni funciones instaladas. Los ejemplos económicos del antecedente siguen en su copia histórica; no recalcular ni aplicar un ajuste desde esta guía.
