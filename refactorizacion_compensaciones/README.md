# Compensaciones — Entrada Única

Actualizado: 12/11/2026. Este es el punto de entrada para continuar el módulo. Leer solo el área solicitada; no explorar el archivo histórico para recuperar contexto.

## Continuar una tarea

1. Leer [AGENTS.md](../AGENTS.md), [reglas vigentes](contexto-actual/01-reglas-y-flujos.md) y [cierres y pendientes](contexto-actual/08-cierre-y-pendientes.md).
2. Localizar la opción en el [mapa técnico](contexto-actual/02-mapa-tecnico.md) y consultar únicamente su sección del [inventario de frontend/RPC/SQL](contexto-actual/04-inventario-generado.md).
3. Si cambia una regla económica, consultar el [cruce PDF/desarrollo](contexto-actual/05-cobertura-pdf-legacy.md) y la fuente del rol correspondiente.

La [guía de traspaso](contexto-actual/09-traspaso-agente.md) explica cómo retomar el trabajo. El [detalle del dossier](contexto-actual/README.md) documenta fuentes, límites y comandos para regenerar los mapas.

## Estructura vigente

| Carpeta | Uso |
| --- | --- |
| [contexto-actual](contexto-actual/README.md) | Reglas, estado, mapas técnicos, cobertura y fuentes PDF/UI. 01 y 08 prevalecen sobre el diario de entregas 03. |
| [avances](avances/README.md) | Informes fechados de instalación y verificación. Son evidencia, no instrucciones nuevas ni aceptación productiva. |
| [scripts](scripts/README.md) | Herramientas conservadas porque tienen consumidores activos o regeneran pruebas. |
| fixtures | Datos de referencia consumidos por pruebas locales. |
| [ejecuciones](ejecuciones/README.md) | Evidencia seleccionada y dependencias de pruebas/instaladores. Leer un resultado concreto cuando corresponda. |

Los antiguos planes, diagnósticos, manuales y herramientas puntuales están archivados. Legacy quedó fuera del contexto activo. No leer ni indexar `archivo-historico/` por defecto; sus propuestas pueden estar sustituidas. La reorganización conserva archivos y hashes, sin ejecutar SQL ni cambiar reglas de negocio.

Para otras áreas de la web: [documentación funcional backend](../backend/documentacion_funcional/README.md) e [índice SQL](../backend/backend_implementacion/00.indice_backend_implementacion.md).
