# Referidos: pruebas exclusivamente BCP

> Resultado histórico de la regla anterior. La restricción temporal fue retirada por solicitud del usuario; el resultado vigente está en `70_referidos_registro_retrospectivo.md`.

Fecha: 10/10/2026. Destino confirmado: desarrollo.

## Casos solicitados

| DNI | Operación BCP | Código | Monto |
| --- | --- | --- | --- |
| 74349643 | 21996 | 00488153 | S/ 212.00 |
| 75530746 | 21997 | 00555701 | S/ 2,550.00 |
| 76763506 | 21998 | 00656791 | S/ 2,000.00 |
| 70021564 | 21999 | 00668765 | S/ 3,500.00 |
| 70362416 | 22000 | 00690629 | S/ 3,000.00 |
| 46028120 | 22001 | 00674708 | S/ 1,980.00 |

Todas figuran Pagado, con comisión porcentual 1 y sin extra en la base consultada. El pago efectivo registrado es 10/10/2026 11:54:17 America/Lima; la fecha de depósito es 15/09/2026. En la captura, la primera muestra comisión fija S/ 12, mientras que el campo comision_servicio en desarrollo es 1. Se preservó la base tal como está, sin corregir comisiones para la prueba.

## Resultado backend

`scripts/referidos-bcp.cjs`: 55 comprobaciones correctas.

- Operación real BCP existente y pagada por cada DNI.
- Control de elegibilidad con la fecha de registro actual: false.
- Control de elegibilidad con una fecha hipotética anterior al pago: true, solo evaluando la función, sin modificar fechas.
- Registro mediante RPC, alternando ATC (24) y Jefatura (15), ambos sin permiso de aprobar.
- Reintentos idempotentes sin duplicar la declaración.
- Administrador (20) consulta la evidencia por fila: operación visible, no seleccionable.
- Consulta de candidato elegible: null.
- Intento de aprobación por RPC: bloqueado por operación no elegible (pago anterior al referido).
- Estado permanece pendiente, sin importe aprobado ni operaciones consumidas.
- Comparación de snapshots completos: las operaciones originales no cambiaron.

Todas las escrituras de prueba fueron revertidas con ROLLBACK. No quedaron nuevos referidos atribuidos a estos clientes ni bonos aprobados. Se conservan los tres registros QA visibles de la prueba anterior.

## Pruebas unitarias de interfaz

`src/features/compensaciones/evidencias/referido-bcp.test.tsx`: seis casos, uno por DNI, usando respuestas simuladas BCP para verificar banco, código, estado y motivo de no elegibilidad. No ejecuta pruebas POS ni de otros bancos.

## Condición para una aprobación válida

La operación debe pagarse después del registro del referido según la regla vigente. No se retrocedieron fechas de referidos ni se alteraron pagos para hacer pasar una aprobación. Permitir validaciones retrospectivas requiere una decisión explícita de negocio y una implementación separada.
