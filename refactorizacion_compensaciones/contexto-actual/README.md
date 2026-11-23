# Continuidad y Traspaso de Compensaciones

Actualizado: 12/11/2026, America/Lima. Proyecto: D:/empresa/altoqueperuwk_prod.

Documentación general: [guías funcionales consolidadas](../../backend/documentacion_funcional/README.md) e [índice SQL actualizado](../../backend/backend_implementacion/00.indice_backend_implementacion.md). Los inventarios se regeneran después de esta reorganización; sus hashes describen archivos locales, no una base instalada.

La [entrada única del módulo](../README.md) conduce a este dossier para continuar con otro modelo/agente. El dossier reúne decisiones, avance y límites, cobertura de PDF/Legacy, inventario de Compensaciones y mapa completo de archivos frontend/backend. No certifica por sí solo el estado de la base remota ni producción.

Reorganización del 12/11: Legacy, planes, análisis, manuales, scripts puntuales y ejecuciones intermedias se conservaron en archivo-historico con hashes verificados. No leer ni indexar el archivo por defecto. Las tablas económicas por rol están en fuentes/roles; scripts, fixtures y evidencia con dependencias activas mantienen sus rutas. Los avances son informes fechados, no instrucciones nuevas.

## Empezar aquí

1. Leer AGENTS.md, [reglas vigentes](01-reglas-y-flujos.md) y [cierres/pendientes](08-cierre-y-pendientes.md).
2. Usar [mapa técnico](02-mapa-tecnico.md) para localizar la opción. Consultar [cobertura PDF/Legacy](05-cobertura-pdf-legacy.md) si cambia su regla funcional.
3. Abrir solo el área pertinente del [inventario de Compensaciones](04-inventario-generado.md). El [mapa completo del proyecto](06-mapa-proyecto-generado.md) y su [JSON](mapa-proyecto.json) resuelven dependencias externas al módulo.
4. Comprobar el avance/resultado fechado en [fuentes y evidencias](07-fuentes-y-evidencias-generado.md). El [diario 03](03-estado-y-continuidad.md) conserva el historial; el resumen 08 fija qué decisiones posteriores lo sustituyen.
5. Continuar con la instrucción concreta del usuario y la [guía de traspaso](09-traspaso-agente.md), que incluye un mensaje inicial listo para copiar.

## Contenido y alcance

| Archivo | Contenido |
| --- | --- |
| 01 | Reglas, permisos, fuentes, automatización y decisiones que preservar. |
| 02 | Arquitectura y puntos de entrada por opción; evolución SQL y scripts dirigidos. |
| 03 | Diario histórico de entregas, verificaciones y correcciones. |
| 04 | Frontend/RPC/SQL de Compensaciones, incluidas definiciones repetidas. |
| 05 | Cruce de 135 filas de ocho cargos y 40 conceptos con desarrollo y brechas; contraste Legacy. |
| 06 / mapa-proyecto.json | Todos los archivos locales de src y backend, Edge Functions, scripts y configuración seleccionada; imports, RPC, definiciones SQL, rutas y hashes. Incluye pruebas y archivos sin seguimiento Git. |
| 07 | Índice de documentación y resultados de ejecución disponibles, sin copiar resultados brutos. |
| 08 | Cierres funcionales/UI por rol, estado real y pendientes priorizados. |
| 09 | Instrucciones para continuar, arquitectura, comandos y precauciones concretas del proyecto. |
| fuentes/ | PDF9/PDF12, transcripciones y snapshot portable de la skill UI, con SHA256 en manifest.json. |

## Estado que no debe perderse

Los roles y los cinco bloques administrativos tienen implementación de desarrollo según avances fechados; aceptación integral y producción siguen pendientes. SQL111 tiene instalación en desarrollo documentada el 11/11; SQL112–115 se instalaron en desarrollo el 12/11. SQL115 agrega cuota/calidad diaria auditada en SafetyPay, corrección estructurada, expediente y descargos propios en Dashboard y detalle de Liderazgo. Siete grupos SQL verificaron alcance, versiones, corrección, aprobación de comisión y penalidad/descargo/rechazo independientes con rollback; otros diez verificaron registro/envío de seis variantes. No equivale a consolidación económica integral ni integración Pancake. Ver [avance SQL115](../avances/jefatura-seguimiento-expedientes-20261112.md).

Las tres rutas directas nuevas son pantallas independientes con KPI, registro inline, filtros y tabla. Sus checkboxes se apilan sin panel/título redundante. Auditoría Activa del Equipo se retiró de Jefatura; su Centro verificado muestra 13 opciones. Administración resuelve consecuencias por separado; el trabajador ve sus resultados según alcance. Ver 08 para los demás acuerdos cerrados (Colaboradores, QR, períodos y reinicio de desarrollo).

## Fuentes y precedencia

Las decisiones expresas más recientes del usuario prevalecen sobre antecedentes. PDF12 es la referencia económica por rol; PDF9 y Legacy conservan el contexto previo. El código muestra lo implementado; un informe fechado identifica lo instalado/verificado en su entorno. Un hash local actual no prueba que una función con ese contenido esté instalada.

Los planes históricos archivados conservan propuestas/checklists que pueden estar ejecutados o sustituidos. No reabrir una pregunta resuelta ni copiar permisos de un plan antiguo. La matriz 05 enlaza la fuente completa y señala las diferencias más importantes.

Las copias de PDF/transcripciones proceden de Descargas; su manifest conserva procedencia y hashes. La matriz usa las 135 filas/observaciones extraídas sin reinterpretación a fuentes/roles y las transcripciones locales, sin nuevo cotejo visual página a página en este corte. Las capturas Legacy y antecedentes se conservan en el archivo; los resultados seleccionados mantienen sus rutas activas.

## Regenerar y mantener

Desde la raíz del proyecto:

```powershell
node refactorizacion_compensaciones/contexto-actual/generar-inventario.cjs
node refactorizacion_compensaciones/contexto-actual/generar-cobertura.cjs
node refactorizacion_compensaciones/contexto-actual/generar-mapa-proyecto.cjs
node refactorizacion_compensaciones/contexto-actual/verificar-dossier.cjs
```

Los generadores leen archivos locales y escriben documentación/JSON; no conectan a BD ni ejecutan SQL. El mapa total excluye node_modules, dist, .git, .temp y .env. Su extracción es textual: imports dinámicos, firmas/sobrecargas, contratos construidos y permisos instalados requieren lectura dirigida.

El verificador comprueba enlaces, hashes, fuentes portables y las 135 filas/40 conceptos. No sustituye pruebas de la aplicación. Para lectura habitual usar las transcripciones; los PDF originales se conservan para cotejar discrepancias y suman aproximadamente 56 MB.

Después de una regla nueva, actualizar 01/08; de un contrato/ruta, 02 y los inventarios; de una entrega, 03/08 con evidencia real. Si cambia el cruce de conceptos, actualizar generar-cobertura.cjs. Si cambia la skill instalada, sincronizar su copia y manifest. Preferencia del usuario: sin agentes adicionales por defecto y con lecturas/verificaciones dirigidas.
