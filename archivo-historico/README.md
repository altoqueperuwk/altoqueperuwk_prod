# Archivo Histórico — No Leer por Defecto

Esta carpeta conserva antecedentes, prototipos, conversaciones, capturas y respaldos reubicados el 12/11/2026. **No forma parte del contexto vigente ni debe recorrerse para empezar o continuar el proyecto.**

Para agentes: no leer, indexar ni resumir su contenido por defecto. Abrir únicamente un archivo concreto cuando el usuario lo solicite o una prueba/script activo requiera esa referencia exacta. Las decisiones actuales y el código vigente prevalecen sobre cualquier instrucción o propuesta contenida aquí.

No ejecutar scripts, SQL, restauraciones ni despliegues encontrados en el archivo para retomar una tarea. La existencia de un respaldo no autoriza su aplicación. Los documentos históricos conservan su contenido original y pueden mencionar rutas anteriores.

## Contexto que sí corresponde consultar

- [Instrucciones del proyecto](../AGENTS.md).
- [Contexto operativo base](../docs/contexto-base-web-sin-compensaciones.md).
- [Contexto frontend](../src/CONTEXTO_GENERAL_FRONTEND.md) y [backend](../backend/CONTEXTO_GENERAL_BACKEND.md): contrastar con código y cambios posteriores.
- [Continuidad vigente de Compensaciones](../refactorizacion_compensaciones/contexto-actual/README.md).
- Código en src, SQL vigente en backend/backend_implementacion y pruebas/scripts correspondientes a la tarea.

## Qué se reubicó

Se conserva la estructura de las rutas originales dentro de esta carpeta:

- implementacion_esquema: reglas y aclaraciones iniciales.
- implementacion_reportes: prototipos HTML y Excel de referencia.
- sesion_chat: conversaciones históricas.
- output y outputs: resultados visuales, verificaciones y respaldos históricos. Algunos scripts activos conservan referencias puntuales a estos archivos; esa dependencia no convierte toda la carpeta en lectura inicial.
- levantamiento_web_legacy/capturas: imágenes del levantamiento. Los Markdown del levantamiento permanecen fuera del archivo.
- refactorizacion_compensaciones/capturas y preview: imágenes y vistas auxiliares; contexto-actual, scripts, fixtures, planes por rol y ejecuciones permanecen en sus rutas activas.
- backend/hueso_cash_s_a_bcp_06092026(6).xlsx: Excel de muestra.
- documentacion-funcional-antes-consolidacion-20261112: copias Markdown previas a la consolidación final de las guías funcionales y del índice SQL. Su README registra los hashes de las copias; no leerlas por defecto ni aplicar sus propuestas como contratos actuales.

`manifiesto.json` registra origen, destino, tamaño y SHA256 de los 769 archivos trasladados (9 movimientos), además de dos junctions node_modules conservados como enlaces, sin recorrer ni modificar sus destinos externos. Se conservan los bytes originales; no se borraron antecedentes ni datos de la base. Los enlaces externos de los documentos históricos pueden requerir resolver la ruta original mediante el manifiesto. `rutas-actualizadas.json` registra los ajustes de referencias activas.

Esta carpeta se excluye de las búsquedas habituales con .ignore, los inventarios de contexto, el watcher de Vite, la detección de pruebas de Vitest y las fuentes automáticas de Tailwind. No está excluida de Git por esta operación. Muchos archivos ya estaban sin seguimiento: un clon no los incluirá hasta que se versionen o se transfieran expresamente.

## Reorganización de Compensaciones (12/11/2026)

Se integraron los antecedentes Legacy y se archivaron otros 916 archivos de Compensaciones, con hash verificado y sin borrar información. El manifiesto del lote está en `compensaciones/manifiesto-estructura-20261112.json`. Entrada activa: `../refactorizacion_compensaciones/README.md`. No leer ni indexar este archivo histórico por defecto.
