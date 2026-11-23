# 06 · Referidos · Reporte Previo

17/11/2026. Primera ruta de la carpeta `evidencias`: `/compensaciones/referidos`. El usuario aprobó activar marino/dorado solo en Referidos. Este documento conserva el reporte previo; la implementación y el cierre de la brecha con SQL128 instalado en desarrollo se documentan en [verificación de la ruta](06-referidos-verificacion.md).

## Situación comprobada

Se leyeron `referidos-page.tsx`, `referidos.service.ts`, `referido-form.tsx`, `referido-review.tsx`, `referido-row-actions.tsx`, permisos y pruebas relacionadas. Se contrastó la búsqueda con la definición de `f_get_tb_compensacion_referido` en SQL 100, sin ejecutar SQL.

| Área      | Situación y ajuste previsto                                                                                                                                                                                                                                                      |
| --------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Avisos    | Centro compartido; validación al intentar guardar y bloqueo de doble envío existentes. Revisar los tres tonos pertinentes sin guardar hechos reales.                                                                                                                             |
| Estados   | Diccionario `referido`; preservar los valores enviados al servidor y distinguir comisión aprobada de monto vinculado.                                                                                                                                                            |
| Tabla     | Diez columnas de datos más Acciones. Conservarlas; normalizar nombres que llegan completamente en mayúsculas y presentar montos vinculados con tono neutro. La comisión conserva su significado económico.                                                                       |
| Filtros   | Nombre/DNI, Estado y Periodo mensual; búsqueda de 250 ms, Limpiar y Actualizar. Ajustar el ancho de controles a sus textos reales. SQL 100 busca clientes y colaboradores y admite DNI parcial; verificar su alineación con el patrón exacto del estándar antes de proponer SQL. |
| Registro  | DNI, Nombre, Monto, Banco y Notas; documento protegido y acciones inline. Conservar los campos y sus reglas.                                                                                                                                                                     |
| Modales   | Historial y acciones según contexto del servidor, con cabecera y X compartidas. Mantener revisión independiente, versión e idempotencia. La ruta no tiene botón «Información de…»; no se añadirá sin autorización.                                                               |
| Identidad | Al preparar este reporte no tenía `atk-brand`. El usuario aprobó activarlo solo en Referidos el 17/11/2026.                                                                                                                                                                      |

Navegador: sesión ya iniciada por el usuario con Jefe de Sede; consulta vacía del mes actual, sin datos personales en la captura. Vista a 1280 px sin desborde horizontal de página. Esta inspección previa no equivale a cierre del checklist de la ruta.

![Antes de migrar Referidos](verificacion/06-referidos-antes-1280-oscuro.jpg)
