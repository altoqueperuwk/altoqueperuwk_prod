# Ganancias: comisión de pago de deuda por cuenta receptora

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
| f_get_tb_ruta_operacion_ganancias_efectivizacion_v2 | [05.ruta_operacion_y_cajas.sql:1534](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2 | [05.ruta_operacion_y_cajas.sql:8367](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_ruta_operacion_kpi_operaciones_v2 | [05.ruta_operacion_y_cajas.sql:7893](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/82_ganancias_pago_deuda_por_cuenta_receptora_20261023.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
