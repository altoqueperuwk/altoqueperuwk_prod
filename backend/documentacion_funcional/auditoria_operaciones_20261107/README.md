# Operaciones — Auditoría Dirigida y Fuentes Actuales

Corte Markdown:12/11/2026. Revisión estática de las fuentes locales, sin DB/RPC/DOM ni instalación. La carpeta conserva el nombre de su corte original.

## Lectura por tarea

1. [Mapa funcional](01_mapa_funcional.md): rutas y fuentes de las bandejas.
2. [Modelo de datos](03_modelo_datos.md): grano/relaciones y ubicaciones de tablas.
3. [Reglas financieras y cierre](04_reglas_financieras_cierre.md): invariantes y límites.
4. [Ciclo de vida](05_ciclo_vida.md): registro, atención, retornos y cierre.
5. [Inventario técnico dirigido](02_inventario_consultas_funciones.md): buscar una función concreta; no leerlo entero por defecto.
6. [Visión conceptual](06_agente_conceptual.md) y [pendientes](07_vacios_preguntas.md): separar propuesta de implementación.

Entrada general: [documentación vigente](../README.md). No asumir que un inventario sea un instalador ni que una referencia léxica pruebe ejecución o autorización.

## Alcance del inventario Markdown actualizado

Se examinaron 99 archivos no test de Operaciones/Reportes; 111 nombres locales citados y 142 nombres alcanzados por expansión textual de cuerpos candidatos. El índice enlaza fuentes actuales y evita duplicar cuerpos SQL completos. No es un parser PostgreSQL ni un grafo completo de triggers, SQL dinámico o sobrecargas.

## JSON y evidencia anteriores

inventario.json conserva su corte original del07/11. No se modificó porque esta tarea está limitada a Markdown. Sus hashes, firmas o cuerpos no prueban vigencia actual; usar este inventario Markdown y los archivos fuente. Si se necesita actualizar/verificar el JSON, hacerlo en una tarea explícita posterior.
Se preservaron copias de los Markdown previos fuera del contexto activo. Las afirmaciones históricas de producción o pruebas se mantienen en sus informes originales; no se reejecutaron al actualizar esta auditoría.
