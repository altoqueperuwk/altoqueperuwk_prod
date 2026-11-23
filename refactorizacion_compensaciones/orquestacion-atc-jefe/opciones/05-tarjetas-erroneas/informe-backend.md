# Tarjetas Erróneas · backend · 18/11/2026 · instalado en desarrollo

[134.compensaciones_tarjetas_filtros_separados.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/134.compensaciones_tarjetas_filtros_separados.sql)
- f_get_compensacion_tarjetas_filtradas
Nuevo lector exclusivo con tres filtros AND: DNI exacto cliente, nombre parcial cliente y nombre parcial/DNI exacto colaborador. Once parámetros previos más tres opcionales; categoría TARJETA_TERCERO, deniega las demás. Compuerta TARJETAS al inicio conserva exclusión Jefe incluso con ID. Mantiene lector SQL130. Sin ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutados; DROP final informativo.

Preparación/ROLLBACK autorizados: 14 casos sintéticos, PREPARE real, paridad Admin/ATC, Jefe denegado P0001, anon denegado y categoría incorrecta rechazada. Instalado con --apply tras aprobación expresa. Segunda conexión independiente READ ONLY confirmó cuerpo exacto SQL134, ACL, SECURITY DEFINER/search_path y lector SQL130 intacto. Sin filas de negocio escritas.

| Punto | Evidencia |
| --- | --- |
| B-a | ✔ Estados con claves y diccionario existentes. |
| B-b | ✔ Tres filtros separados probados e instalados; búsqueda de cliente en pantalla ATC sin errores. |
| B-c | ✔ Resumen/totales desde servidor antes de paginar. |
| B-d | N/A: puede registrar detección sin operación pagada; no se inventa servicio. |
| B-e | ✔ Evidencia privada/URL histórica intactas; sin cambios de tarifa/plazos/permiso. |

`tarjetas-evidence.service.ts` conserva bucket privado, validación JPG/PNG/WEBP hasta 5 MB, prefijo por usuario y URL firmada 15 minutos. La captura mantiene ambas altas existentes (archivo/URL), idempotencia y referencias históricas. No se subieron ni eliminaron archivos reales. Detalle: `pedidos/tarjetas-filtros-backend.md`.
