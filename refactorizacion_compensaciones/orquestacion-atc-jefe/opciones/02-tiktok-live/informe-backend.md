# TikTok Live · Backend · 18/11/2026

SQL127 amplió el lector compartido de Registro Nuevo/TikTok Live en desarrollo; no se modificó el flujo de alta ni se consultó producción.

| Punto | Resultado |
| --- | --- |
| B-a | ✔ `tiktok-clientes.service.ts` usa `normalizeClientesNuevosResult`, conserva claves de estado/aprobación; el diccionario compartido traduce etiquetas. |
| B-b | ✔ SQL127, `f_get_compensacion_tiktok_clientes`: nombre parcial (`p_nombre_cliente`, `p_colaborador`) y DNI exacto del colaborador; el servicio transmite ambos filtros. Documento de cliente conserva búsqueda previa; no se cambia ese contrato. |
| B-c | ✔ SQL127 calcula KPI/totales antes de LIMIT/OFFSET y devuelve `total`, `total_comision`, `esperando`, `habilitados`, `bloqueados`, `en_revision`; el frontend no suma páginas. |
| B-d | ✔ SQL58 devuelve clave de servicio; `clientes-nuevos-columns.tsx` usa `serviceLabel` para presentación. |
| B-e | ✔ Sin cambios de tarifas, plazos ni permisos. SQL58 atribuye el evento al colaborador del contexto autenticado y exige evidencia privada propia. |

Verificación: pruebas simuladas de listado, filtros, paginación, preservación de estados parciales, carga de evidencia y respuesta incierta aprobadas. La compilación reversible de SQL127 confirmó ambas funciones, ACL preservadas y cero filas de negocio escritas (`businessRowsWritten: false`). No se creó SQL adicional.
