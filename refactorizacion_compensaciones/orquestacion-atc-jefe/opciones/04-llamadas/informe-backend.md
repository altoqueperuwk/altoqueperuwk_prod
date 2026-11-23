# Llamadas · backend · 18/11/2026 · instalado en desarrollo

[133.compensaciones_llamadas_filtros_separados.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/133.compensaciones_llamadas_filtros_separados.sql)
- f_get_compensacion_llamadas_filtradas
Nuevo lector exclusivo con los once parámetros previos y tres opcionales: documento exacto del cliente, nombre parcial de cliente y nombre parcial/DNI exacto del colaborador. Filtros AND antes de resumen/paginación; categoría fija LLAMADA. Conserva el lector general vigente SQL130 (incluye SQL129). Sin ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutados; DROP final informativo.

Preparación/ROLLBACK autorizados: pasaron 14 casos sintéticos, PREPARE real, paridad de lectura Admin/Jefe/ATC, categoría distinta rechazada y anon denegado. Instalado con --apply tras autorización expresa del usuario. Segunda conexión independiente confirmó cuerpo exacto SQL133, ACL, SECURITY DEFINER/search_path y lector general SQL130 intacto. Sin filas de negocio escritas.

| Punto | Evidencia |
| --- | --- |
| B-a | ✔ Claves de estado y mapeo compartido conservados. |
| B-b | ✔ Filtros separados probados con rollback e instalados; búsqueda automática por cliente verificada en pantalla sin errores. |
| B-c | ✔ Resumen y total desde servidor antes de LIMIT/OFFSET. |
| B-d | N/A: llamada no exige una operación ni servicio operativo. |
| B-e | ✔ Sin cambios de tarifas/plazos/permisos ni RPC administrativas para ATC. |

Frontend conserva el lector general para consulta sin filtros personales; la consulta separada se usa al ingresar DNI/nombre/colaborador. Prueba de servicio verifica ambas rutas. Ver detalle y verificador en `pedidos/llamadas-filtros-backend.md`.
