# Una devolución para varias solicitudes de Pago Deuda

**Naturaleza:** antecedente/entrega/propuesta con vigencia delimitada; ruta conservada para trazabilidad.

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Estado actual del área

Solicitud, salida, retorno/match y comisión final son etapas distintas. Conservar distribuciones múltiples, concurrencia, cuenta receptora, reversa y fuentes de cierre; no contar etapas como servicios separados.

Cualquier afirmación de instalación/producción pertenece a la entrega original y a su evidencia. No se consultó el ambiente en esta revisión.

Guía de reemplazo: [05_operaciones_pago_deuda.md](05_operaciones_pago_deuda.md). Para validar acciones o despliegue, usar [verificación vigente](verificacion-y-despliegue-vigentes.md).

## Contratos citados y fuentes actuales

Ubicaciones candidatas extraídas por nombre del SQL local; no equivalen a firma/ACL instalada. Sobre cargas y helpers revisar también el índice completo.

| Nombre citado | Definición candidata local |
| --- | --- |
| f_get_tb_pago_deuda | [04.pago_deuda.sql:248](../backend_implementacion/04.pago_deuda.sql) |
| f_get_tb_pago_deuda_bandeja | [04.pago_deuda.sql:906](../backend_implementacion/04.pago_deuda.sql) |
| f_get_tb_pago_deuda_tiene_cierre | [04.pago_deuda.sql:181](../backend_implementacion/04.pago_deuda.sql) |
| f_patch_tb_pago_deuda_match | [04.pago_deuda.sql:2597](../backend_implementacion/04.pago_deuda.sql) |
| f_patch_tb_pago_deuda_match_multiple | [04.pago_deuda.sql:2847](../backend_implementacion/04.pago_deuda.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/83_match_multiple_pago_deuda_desarrollo_20261028.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
