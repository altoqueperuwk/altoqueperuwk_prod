# Registro Nuevo · informe backend · 18/11/2026

## Resultado

SQL127 conserva las reglas del registro y solo amplía lectura con filtros separados para Registro Nuevo y TikTok Live. Se verificó en desarrollo con una compilación reversible; no se modificaron operaciones, tarifas, plazos ni permisos de negocio.

[127.compensaciones_registro_nuevo_filtros_separados.sql](../../../../backend/backend_implementacion/127.compensaciones_registro_nuevo_filtros_separados.sql)
- `f_get_compensacion_clientes_nuevos`
- `f_get_compensacion_tiktok_clientes`

El archivo mantiene BEGIN/COMMIT, ACL de `authenticated` y DROP informativo de las firmas reemplazadas. No contiene ALTER TABLE ni DROP COLUMN.

| Punto | Evidencia |
| --- | --- |
| B-a · Estados | ✔ Las claves de estado/aprobación y sus datos de vencimiento siguen llegando del RPC; el frontend usa el diccionario compartido. |
| B-b · Búsqueda | ✔ Nombre de cliente y colaborador son opcionales; DNI conserva coincidencia exacta y se prueban combinaciones antes de paginar. |
| B-c · KPI | ✔ Totales, importes y conteos se calculan antes de `LIMIT/OFFSET`; el navegador no suma páginas. |
| B-d · Servicio | ✔ Los servicios de clientes nuevos y TikTok transmiten los filtros nuevos sin cambiar el contrato de alta/evidencia. |
| B-e · Integridad | ✔ ROLLBACK en desarrollo confirmó compilación, ACL y cero filas escritas; se conservan evidencia privada, atribución y permisos. |

## Verificación

Resultado de la ejecución reversible: dos funciones compiladas, ACL preservadas y `businessRowsWritten: false`. La instalación vigente es únicamente de desarrollo; producción no fue consultada.

## Cierre Fase 7

El contrato backend queda documentado junto al informe visual de la opción. La evidencia de pantalla está en `informe.md`; no se mezclan capturas con los resultados de RPC ni se declaran pruebas de negocio que no fueron ejecutadas.
