# Facturación: Tres Bloques de Implementación

Actualizado: 02/11/2026. La implementación de desarrollo no acredita producción ni cierra las precisiones económicas del plan del rol.

| Bloque | Opciones | Estado |
| --- | --- | --- |
| 1. Accesos y Resultados Propios | Menú, Centro de Trabajo, Dashboard y Asistencia | Implementado en desarrollo; contratos existentes de servidor verificados, revisión visual pendiente |
| 2. Auditoría Operativa | Efectivizaciones y Pago Deuda como fuentes, errores, hallazgos y trazabilidad | Implementado e instalado en desarrollo; revisión visual pendiente |
| 3. Bonos y Descuentos | Resultados del rol, evidencias, estados y pruebas integrales | Implementado e instalado en desarrollo con SQL87; revisión visual y producción pendientes |

## Bloque 1

Ver [evidencia y límites](../../avances/facturacion-orquestacion-1-20261102.md).

- Menú y Centro usan nombres comunes e intersección con permisos reales. Colaboradores presenta la ficha propia; no se conceden accesos de jefatura laboral por compartir sede.
- Dashboard abre los resultados económicos personales mediante el motor compartido. Seguimiento provisional y liquidado permanecen separados. Las tarifas configuradas se conservan en la vista de Responsabilidades, no se presentan como ganancias obtenidas.
- Responsabilidades conserva filtros por mes de Lima y tipo, con timeout y descarte de respuestas de otra identidad o periodo. Las consultas se actualizan al volver a la página y cada minuto mediante el hook compartido; no ejecutan procesos económicos.
- Asistencia usa la vista personal: marcaciones y solicitudes propias. El usuario solicita corrección; Jefatura autorizada o Administración revisa. No importa archivos, resuelve solicitudes, edita asistencia ajena ni se autoaprueba.
- Las comprobaciones en desarrollo usan autenticación del rol real y fixtures revertidos. No se reinstalaron parches antiguos ni se cambiaron permisos, tarifas o liquidaciones.

## Bloque 2

Ver [evidencia de Auditoría Operativa](../../avances/facturacion-orquestacion-2-20261102.md).

SQL86 separa lectura funcional por DNI de ejecución bancaria. Los reportes de error y operación extra conservan su revisión independiente, evidencia e identidad. Se revalida la existencia previa del comprobante y se muestra el estado actual sin alterar la declaración inicial. Los hallazgos exigen fuente operativa y evitan expedientes duplicados por concepto/operación. El catálogo no habilita supervisión laboral ni decisiones gerenciales a Facturación.

## Bloque 3

Ver [evidencia de Bonos y Descuentos](../../avances/facturacion-orquestacion-3-20261102.md).

SQL87 verifica fuentes antes de acreditar auditorías, exige implementación para remunerar innovación y conserva los importes consolidados en liquidaciones aprobadas, parcialmente pagadas o pagadas. Una auditoría aprobada cuya fuente deja de ser válida queda en revisión; Administración independiente puede reabrirla, con motivo y versión, mientras no esté consolidada. Después de consolidar corresponde el procedimiento autorizado de ajuste.

Criterio confirmado por el usuario para Facturación: el primer hecho pierde el bono mensual; solo los posteriores descuentan. Se respeta la cronología, la confirmación de las incidencias y una sola falta de uniforme por día. No se cambió la tarifa ni la fórmula existente de tardanzas, ni se trasladó esta decisión a otros roles.

La regresión final tiene 986 pruebas aprobadas, 14 omitidas y cero fallos. Se verificaron cálculo, aprobación independiente, pago parcial/total y reversa con RPC reales y datos temporales revertidos; esto no acredita inspección visual ni pagos bancarios reales.

## Pendientes Transversales

Revisión por DOM con Facturación, móvil, teclado y temas; precisiones económicas del plan por rol; aprobación y despliegue de producción. No trasladar tarifas de otros cargos ni adjudicar efectos dependientes de criterios que aún no están confirmados.
