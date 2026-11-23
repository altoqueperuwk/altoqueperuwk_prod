# Informe backend · Asistencia

## Resultado

**Sin backend nuevo: B-a…B-e verificados.** No se ejecutó SQL ni se modificaron funciones.

| Punto | Evidencia |
| --- | --- |
| B-a · Estados | ✔ `f_get_tb_asistencia_panel` devuelve códigos de jornada; `AsistenciaStatusBadge` usa el diccionario compartido. |
| B-b · Búsqueda | ✔ El lector acepta nombre o DNI mediante `p_busqueda`/`ILIKE`; el servicio envía el valor sin cambiar contrato. |
| B-c · KPI | ✔ `summary`, `total` y `totalPages` llegan del RPC B2_02 y no se suman en el cliente. |
| B-d · Servicio | ✔ `asistenciaService` conserva contrato, paginación, alcance y estados del servidor. |
| B-e · Integridad | ✔ No se cambiaron tolerancia, cálculo, aprobación, justificación del Jefe ni permisos. |

No aplica DROP de funciones porque no se modificó ningún `.sql`.
