# Atención Calificada · backend · 18/11/2026 · instalado en desarrollo

[135.compensaciones_calificaciones_filtros_separados.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/135.compensaciones_calificaciones_filtros_separados.sql)
- f_get_compensacion_calificaciones_filtradas
Lector exclusivo con filtros AND para DNI exacto de cliente, nombre parcial de cliente, nombre parcial o DNI exacto del colaborador, y comentario parcial. Conserva fechas, estado, estrellas, paginación, alcance por perfil y agrega métricas calculadas en servidor. Mantiene intacto el lector anterior y las funciones de vínculo de operaciones. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutados; la consulta DROP al final es informativa.

| Punto | Resultado |
| --- | --- |
| B-a Estados estables | ✔ Devuelve claves de estado y tipo; el frontend conserva el mapeo global. |
| B-b Búsqueda nombre/DNI | ✔ 15 casos sintéticos, incluidos filtros individuales y combinados; consulta por pantalla sin error. |
| B-c KPI del servidor | ✔ Resumen completo y totales iguales entre páginas 1 y 2 con tamaño 1, por ATC/Jefe/Admin. |
| B-d Servicio estable | ✔ Sin cambio en el contrato de servicio; etiquetas las presenta el frontend. |
| B-e Reglas/permisos | ✔ Sin cambios económicos ni de flujo. Mismo DNI en operaciones continúa validado por las funciones existentes; sin campo de enlace Pancake. |

Flujo: 15 casos con ROLLBACK, paridad con el lector anterior para ATC/Jefe/Admin, KPI independientes de página, acceso anónimo rechazado y datos de negocio sin escritura. SQL135 instalado en DESARROLLO; una conexión independiente confirmó SECURITY DEFINER, search_path, ACL de authenticated y service_role, rechazo de anon y conservación del lector anterior. El permiso service_role ya estaba presente por privilegios por defecto; quedó explícito en SQL135 para igualar el contrato existente.

El modal de operaciones conserva el filtro de mismo DNI y permite guardar la selección sin solicitar Pancake; la prueba verifica que no aparezca un campo de texto y que el RPC envíe Pancake como null.
