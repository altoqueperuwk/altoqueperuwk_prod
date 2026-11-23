# Referidos · backend · 18/11/2026

[132.compensaciones_referidos_filtros_separados.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/132.compensaciones_referidos_filtros_separados.sql)
- f_get_compensacion_referidos_filtrados
Agrega filtros opcionales AND: DNI exacto del cliente, nombre parcial del cliente y nombre parcial/DNI exacto del colaborador. Conserva fechas, resumen, alcance, paginación y RPC128. Sin ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutados; DROP final informativo.

Preparación/ROLLBACK e instalación autorizadas el 18/11/2026. Pasaron 14 casos sintéticos, PREPARE real, paridad ATC/Jefe/Admin, anon denegado y preservación del lector anterior. --apply exitoso. Segunda conexión independiente confirmó cuerpo SQL132, ACL, SECURITY DEFINER/search_path y RPC128 intacta. Sin filas de negocio escritas.

| Checklist | Evidencia |
| --- | --- |
| B-a | ✔ Claves de estado/aprobación/coincidencia conservadas; diccionario en frontend. |
| B-b | ✔ Tres filtros independientes y combinaciones comprobados antes de paginar. |
| B-c | ✔ Totales y resumen calculados en servidor sobre el conjunto filtrado. |
| B-d | ✔ Servicio conservado; etiqueta normalizada en frontend. |
| B-e | ✔ Sin cambios de tarifas, plazos, permisos o flujo económico. |

Frontend usa la nueva RPC; prueba de servicio confirma parámetros separados y fechas explícitas. No se modificó Operaciones ni fixtures persistentes. Detalle técnico en `pedidos/referidos-filtros-backend.md`.
