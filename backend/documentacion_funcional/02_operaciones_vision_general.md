# Operaciones — Visión General Vigente

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Flujo y dominios

La web registra clientes y procesos comerciales por efectivización bancaria, SafetyPay, POS, Link Pago y Pago Deuda. El estado de una operación, la disponibilidad de su depósito, el movimiento de caja y un beneficio laboral tienen fuentes distintas.

| Dominio | Fuente principal | Responsabilidad |
| --- | --- | --- |
| Operación comercial | tb_operacion_proceso | Servicio, cliente, participantes, rutas, estado, importes, referencias y etapas. |
| Movimiento | tb_operacion_caja | Impacto financiero trazable, origen y reversa; no acredita por sí solo ejecución bancaria externa. |
| Caja viva | tb_caja_operativa | Saldo y acumulados del ciclo actual. |
| Resumen/ruta | tb_ruta_operacion_kpi y lectores específicos | KPI según ruta/contexto y consulta. |
| Cierre | tb_caja_operativa_cierre y vínculos/snapshots | Fuente histórica protegida; distinta de caja viva. |

Registro manual/importación → proceso pendiente → atención/pago autorizado → movimientos/consulta y, cuando corresponda, cierre. Derivar una operación o crear etapas de Pago Deuda no crea nuevos clientes ni permite contar varias veces el mismo negocio.

## Entradas reales

BCP, BBVA, Scotiabank, BanBif, Interbank y SafetyPay montan BancariaPage; POS/Link Pago montan AsistidaPage. Pago Deuda tiene tres aliases que montan la misma página. Consultar [mapa de rutas](36_mapa_funcional_vigente_2026-09.md).
Las opciones visibles dependen de permisos. Los seguimientos globales y la bandeja de recordatorios son consultas/tareas complementarias; no son otra operación de pago.

## Regla de cambio

Un cambio de saldo debe preservar movimientos, KPI, reversa y cierre. Una mejora de filtro no autoriza ampliar operaciones devueltas. No eliminar movimientos para corregir la apariencia de una bandeja.
No reinstalar todos los SQL como una secuencia universal. Revisar la definición/contrato y el [índice de evoluciones](../backend_implementacion/00.indice_backend_implementacion.md).

## Lectura por tarea

- [Bancaria e importaciones](03_operaciones_efectivizacion_bancaria.md).
- [POS/Link Pago](04_operaciones_efectivizacion_asistida.md).
- [Pago Deuda](05_operaciones_pago_deuda.md).
- [Caja y cierre](34_cajas_operativas_modal_y_cierre.md).
- [Recaudación](recaudacion-estado-vigente.md).
- [Reportes y métricas](08_reportes_contrato_futuro.md).
- [Validación y despliegue](verificacion-y-despliegue-vigentes.md).
