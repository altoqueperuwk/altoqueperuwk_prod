# Informe · Propuesta de Innovación

Fecha: 18/11/2026  
Ruta: `/compensaciones/otros-bonos/propuesta_innovacion`  
Perfiles revisados en código: ATC, Jefe y Administración.

## Barrido antes → después

- `CompensacionPanel` en capas → la variante estándar del panel compartido usa cabecera, fondo y línea separadora. Innovación ya no pasa por la variante `layered` en su registro inline.
- Etiquetas visibles `Buscar`/`Estado` → filtros de innovación sin etiqueta visible, con `placeholder` y `aria-label` descriptivos.
- `Actualizar` → eliminado para Innovación; los filtros se aplican automáticamente con una espera corta.
- `Limpiar` primary → `secondary` con `XClose`, restaura el periodo mensual y vacía la búsqueda.
- C4-1 → el encabezado de la ruta conserva el botón de información con tooltip y `compensationTableActionClass`.
- Título y descripción siguen obligatorios; `Borrador`, `Guardar`, `Cancelar`, editar, enviar y eliminar conservan sus validaciones y confirmaciones del flujo existente. Administración fija el importe de Jefatura y el dato se explica en la ficha informativa.
- El archivo compartido `evidencias-page.tsx` continúa superando 500 líneas (1034) porque reúne varias rutas y está congelado fuera de C4-1; queda como deuda técnica explícita.

## Checklist visual (§9 de la especificación)

| Punto | Estado | Evidencia |
| --- | --- | --- |
| 1. Cabeceras con línea | ✔ | KPI, registro y filtros muestran franja `bg-secondary` con `border-b`. |
| 2. Encabezado e información | ✔ | Botón «Información de Propuesta de Innovación» abre el modal trazable. |
| 3. KPI semánticos | ✔ | Cuatro KPI con icono, valor, ayuda y tonos semánticos. |
| 4. Registro inline | ✔ | Título, descripción y fecha; Guardar primary, Borrador/Cancelar secundarios e iconos. |
| 5. Filtros | ✔ | Búsqueda de título/descripción, estado, Desde, Hasta, Periodo y Limpiar secondary; sin Actualizar. |
| 6. Tabla | ✔ | `CompensacionDataTable`, acciones `ButtonUtility`, estados, tabla compacta y paginación 20/50/100. |
| 7. Estados | ✔ | Se conserva la clave de estado y se presenta mediante `CompensacionEstado`/diccionario. |
| 8. Identidad | ✔ | Verificación visual en tema claro y oscuro, con identidad marino/dorado y tokens semánticos. |
| 9. Modales | ✔ | Cabecera con X, modal informativo sin «Fuente» y confirmaciones de envío/eliminación. |

## Criterio de terminado

| Punto | Estado | Nota |
| --- | --- | --- |
| 1. Marino/dorado | ✔ | Revisado visualmente en claro y oscuro en el navegador local. |
| 2. StatusBadge | ✔ | Las filas usan estado normalizado; no se creó una etiqueta libre nueva. |
| 3. Vocabulario global | ✔ | KPI y estados usan textos del flujo de compensaciones. |
| 4. Servicio normalizado | N/A | La opción no muestra una columna de operación/servicio. |
| 5. Avisos | ✔ | Registro y filtros usan `useAlert`/`AlertMessage`. |
| 6. DataTable | ✔ | Tabla compartida con paginación y acciones compactas. |
| 7. Filtros estándar | ✔ | Periodo mensual, fechas, búsqueda automática y Limpiar secondary. |
| 8. Modales | ✔ | X arriba, información trazable, sin «Fuente». |
| 9. KPI | ✔ | Resumen se alimenta del `resumen` del servicio. |
| 10. 1280/1024 claro/oscuro | ✖ | Capturas claras/oscuras de ATC, Jefe y Admin guardadas y normalizadas a 1280/1024; el viewport nativo fue 1166 px. |
| 11. Perfiles | ✔ | ATC, Jefe y Admin cuentan con captura de la ruta; el Admin no muestra captura inline por su flujo de consulta. |

## Verificación ejecutada

- `npx tsc -p tsconfig.app.json --noEmit`: correcto.
- Pruebas dirigidas de Innovación/UX: 48 correctas.
- `npx prettier --check` sobre los archivos de la opción: correcto.
- Suite completa de `src/features/compensaciones/evidencias`: 535 correctas, 7 omitidas y 8 fallos preexistentes/ajenos a esta ruta (actividad-session, bandejas-operativas y referido-bcp; dos esperan el botón Actualizar de rutas ya migradas).
- No se modificó SQL, permisos, cálculos ni `/operaciones/*`.

La opción queda en `🔄` por el ✖ de viewport nativo y los estados reales aún no representados; no se marca como lista.
