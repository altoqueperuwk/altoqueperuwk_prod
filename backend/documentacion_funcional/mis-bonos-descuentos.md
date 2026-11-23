# Mis Bonos y Descuentos — ATC

**Naturaleza:** antecedente/entrega/propuesta con vigencia delimitada; ruta conservada para trazabilidad.

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Estado actual del área

PDF12 y decisiones actuales prevalecen sobre ESQUEMA9/Legacy. SQL115 agrega corrección/expediente/descargo y cuota diaria manual. Jefatura usa tres rutas directas; no reincorporar auditoría anterior ni penalidades como menús propios.

Las capturas, importes de ejemplo y pruebas anteriores no certifican el estado actual de una base ni amplían permisos.

Guía de reemplazo: [compensaciones-estado-vigente.md](compensaciones-estado-vigente.md). Para validar acciones o despliegue, usar [verificación vigente](verificacion-y-despliegue-vigentes.md).

## Contratos citados y fuentes actuales

Ubicaciones candidatas extraídas por nombre del SQL local; no equivalen a firma/ACL instalada. Sobre cargas y helpers revisar también el índice completo.

| Nombre citado | Definición candidata local |
| --- | --- |
| f_get_compensacion_mis_bonos_descuentos | [87.compensaciones_facturacion_bonos_consolidacion.sql:1382](../backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql) |
| f_get_compensacion_mis_bonos_descuentos_detalle | [76.compensaciones_dashboard_filtros.sql:230](../backend_implementacion/76.compensaciones_dashboard_filtros.sql) |
| f_private_compensacion_contexto | [113.compensaciones_hallazgos_rutas_directas.sql:52](../backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql) |
| f_private_compensacion_liquidacion_simular | [100.compensaciones_captaciones_conceptos_referidos.sql:422](../backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) |
| f_private_compensacion_mis_bonos_datos | [108.compensaciones_dashboard_tardanza.sql:5](../backend_implementacion/108.compensaciones_dashboard_tardanza.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/mis-bonos-descuentos.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
