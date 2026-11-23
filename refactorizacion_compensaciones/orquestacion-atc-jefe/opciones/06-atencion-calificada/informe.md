# Atención Calificada · 18/11/2026 · 🔄

Antes → después: búsqueda combinada, filtros acoplados y paneles en capas → filtros independientes, paneles con franja de título y línea separadora, consulta automática al servidor, Limpiar secondary e identidad marino/dorado. Se conserva el QR/enlace de ATC y Jefatura, y el vínculo de operaciones del mismo DNI; no hay input Pancake.

| Criterio | Resultado |
| --- | --- |
| 1. Cabeceras de sección con separador | ✔ KPI, Distribución de Estrellas, Mi Enlace y QR y Filtros de Búsqueda usan una franja `bg-secondary` con línea inferior; se eliminó la capa visual interna por defecto de `CompensacionPanel`. |
| 2. Encabezado e información | ✔ Título de ruta e icono de información integrados. |
| 3. KPI | ✔ Cuatro valores, distribución y ranking provienen del resumen de servidor. |
| 4. Formulario inline | N/A: la calificación se registra desde el formulario público del QR/enlace; no hay alta interna. |
| 5. Filtros | ✔ Orden fijo: DNI, Nombre Cliente, Colaborador, Estrellas, Estado, Desde, Hasta, Periodo, Comentario y Limpiar al final; sin Actualizar, Limpiar secondary. |
| 6. Tabla | ✔ CompensacionDataTable, paginación estándar y acciones por fila. |
| 7. Estados | ✖ No hay calificaciones en el periodo visible para revisar estados en una fila real; el código usa el diccionario global. |
| 8. Identidad marino/dorado | ✔ Vista observada en ambos temas; ✖ el viewport nativo disponible fue 1166 px y los archivos 1280/1024 se normalizaron para el expediente. |
| 9. Modales | ✔ Encabezado con X, ayuda compartida y modal de operaciones cubiertos por pruebas; edición no pide enlace Pancake. |
| 10. Responsive | 🔄 Sin desborde observado en el viewport disponible; ✖ no se pudo medir nativamente 1280/1024 px. |
| 11. Perfiles | ✔ ATC, Jefatura y Administración abren la ruta; Jefatura alterna entre Mi Atención y Mi Sede. No hubo filas para revisar acciones reales. |

Pruebas dirigidas: tsc --noEmit limpio; 10 suites, 84 pruebas correctas y 3 omitidas; modal de operaciones 5/5. La búsqueda con filtros sintéticos regresó el estado vacío sin error. No se crearon calificaciones de prueba. La pasada global de cierre terminó con 171 archivos aprobados, 1815 pruebas correctas, 14 omitidas y 0 fallos.

Capturas comparativas de 1280 y 1024 px. Cada ruta se divide en cabecera/KPI y filtros/tabla; se omite el cuerpo del QR en los archivos para no exponer el enlace privado. El QR y sus acciones sí se verificaron en pantalla.

| Tema | Atención Calificada | Referencia Atenciones |
| --- | --- | --- |
| Claro | [Superior](capturas/calificaciones-light-01-superior.png) · [Filtros y tabla](capturas/calificaciones-light-02-filtros-tabla.png) | [Superior](capturas/atenciones-light-01-superior.png) · [Filtros y tabla](capturas/atenciones-light-02-filtros-tabla.png) |
| Oscuro | [Superior](capturas/calificaciones-dark-01-superior.png) · [Filtros y tabla](capturas/calificaciones-dark-02-filtros-tabla.png) | [Superior](capturas/atenciones-dark-01-superior.png) · [Filtros y tabla](capturas/atenciones-dark-02-filtros-tabla.png) |

| 1024 claro | [Superior](capturas/calificaciones-light-1024-superior.png) · [Filtros](capturas/calificaciones-light-1024-filtros.png) | [Superior](capturas/atenciones-light-1024-superior.png) · [Filtros](capturas/atenciones-light-1024-filtros.png) |
| 1024 oscuro | [Superior](capturas/calificaciones-dark-1024-superior.png) · [Filtros](capturas/calificaciones-dark-1024-filtros.png) | [Superior](capturas/atenciones-dark-1024-superior.png) · [Filtros](capturas/atenciones-dark-1024-filtros.png) |

**Estado 🔄:** queda sin verificación visual una fila real con estados/acciones del periodo. La suite cubre modal, restricciones de ATC y filtros.

Capturas de Fase 7 por perfil y referencia común: [ATC claro](atc-1280-claro-final.png), [ATC oscuro](atc-1280-oscuro-final.png), [Jefe claro](jefe-1280-claro-final.png), [Jefe oscuro](jefe-1280-oscuro-final.png), [Admin claro](admin-1280-claro-final.png), [Admin oscuro](admin-1280-oscuro-final.png), [Atenciones claro](modelo-atenciones-1280-claro-final.png) y [Atenciones oscuro](modelo-atenciones-1280-oscuro-final.png). También están las parejas 1024 claro/oscuro; todas fueron normalizadas desde 1166 px.
