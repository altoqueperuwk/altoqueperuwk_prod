# Herramientas Activas

No ejecutar scripts para recuperar contexto. Revisar propósito, entorno y efectos antes de cualquier ejecución.

| Archivo                                      | Motivo de conservación                                                                                                                                                                                                                        |
| -------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| db-development.cjs                           | Helper compartido por scripts actuales y pruebas de integración. Mantiene el candado de desarrollo.                                                                                                                                           |
| verificar-referidos-ui.cjs                   | SQL128: compilación/análisis de consulta, nueve casos sintéticos y reversa con ROLLBACK por defecto. `--apply`/`--revert` requieren confirmación previa; recibe `--pg-module=<ruta-pg>`. Ver la verificación del estándar UI, ruta Referidos. |
| conciliar-mes-inferido.cjs                   | Regenera la evidencia de conciliación sintética consumida por una prueba local; requiere entorno de desarrollo y usa rollback.                                                                                                                |
| pruebas-configuracion-simple-08.cjs / 09.cjs | Dependencias referenciadas por pruebas/backend actuales.                                                                                                                                                                                      |

`verificar-llamadas-ui.cjs` verifica SQL129 con 19 casos sintéticos, controles de otras categorías y reversa con ROLLBACK por defecto. Recibe `--pg-module=<ruta-pg>`; `--apply`/`--revert` requieren confirmación previa. Ver [verificación de Llamadas](../estandar-ui/06-llamadas-verificacion.md).

Los instaladores y verificadores recientes también están en `scripts/` de la raíz del proyecto; el mapa técnico identifica los correspondientes al área solicitada. Los antiguos scripts puntuales se archivaron con sus bytes originales; sus rutas relativas no constituyen herramientas listas para ejecutar desde el archivo.

`verificar-tarjetas-ui.cjs` verifica SQL130 desde SQL129 con 24 casos sintéticos y reversa mediante ROLLBACK por defecto. `--apply`/`--revert` requieren confirmación; recibe `--pg-module=<ruta-pg>`. Conserva el documento exacto de Llamadas y amplía el criterio solo a Tarjetas. Ver [verificación de Tarjetas](../estandar-ui/06-tarjetas-verificacion.md). Después de instalar una evolución posterior del lector compartido, no reaplicar verificadores anteriores sin revisar el cuerpo vigente.
