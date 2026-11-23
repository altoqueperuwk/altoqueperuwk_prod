# Llamadas · 18/11/2026 · 🔄

Antes → después: tres KPI con bordes superpuestos → cuatro paneles con cabecera y línea, valores semánticos y comisión separada; captura con cabecera; filtros separados sin etiquetas, sin Actualizar/Rango y Limpiar secundario. Título y ayuda a extremos opuestos; identidad marino/dorado activada en el componente raíz. Rama Llamadas integrada por el orquestador en página/servicio compartidos (pedido documentado), conservando las otras categorías.

| Apartado 9 | Resultado |
| --- | --- |
| 1 Cabeceras con línea | ✔ KPI, Registrar Llamada y Filtros usan separación visible. |
| 2 Encabezado y ayuda | ✔ Nombre e información a la derecha. |
| 3 KPI | ✔ Cuatro paneles de pendiente/aprobada/rechazada/comisión; datos del servidor y guion ante error/carga. |
| 4 Formulario | ✔ DNI/nombre/celular y Guardar primary/Cancelar secondary; validación vacía observada sin alta real. |
| 5 Filtros | ✔ Siete controles sin etiquetas ni Actualizar, Limpiar neutro; SQL133 instalado tras autorización. Búsqueda automática por cliente y limpieza observadas con Jefatura sin errores. Fechas/estado/mes sin filtros personales conservan lector anterior. |
| 6 Tabla | ✔ CompensacionDataTable, paginación 20/50/100 y ButtonUtility; sin tabla propia. |
| 7 Estados | ✖ Diccionario y badges en código/pruebas; no hay filas en el periodo visual para comprobar todos los estados reales. |
| 8 Identidad | ✔ `atk-brand` observado a 1280 claro/oscuro; sin desborde también a 1024 claro. |
| 9 Modales | ✔ Ayuda abierta con X, monto/condición/pasos; sin Fuente/ESQUEMA ni Cerrar grande. |

Checklist adicional: servicio de operación/canal N/A porque una llamada no se vincula a operación pagada. ATC sin edición/anulación cubierto por prueba dedicada; acciones de revisión continúan dependiendo de contexto y propiedad. Jefe y Admin revisados a 1280 en ambos temas; sesión iniciada por el agente con autorización expresa, sin persistir credenciales. Ayuda y carga correctas, sin desborde. Éxito/error con mocks, no se guardaron ni aprobaron datos reales ni se verificaron acciones de filas ausentes.

Verificación dirigida: cinco suites, 53 pruebas iniciales correctas; control de acciones ampliado 17/17 (54 casos únicos). Primer test nuevo confundió «sin aprobar» del tooltip con una acción; se corrigió el selector y pasó. Prettier aplicado; tsc de aplicación comprobado. Capturas comparativas a 1280 reales:

| Tema | Registro Nuevo | Llamadas |
| --- | --- | --- |
| Claro | ![Modelo](modelo-1280-claro.jpg) | ![Llamadas](llamadas-1280-claro.jpg) |
| Oscuro | ![Modelo](modelo-1280-oscuro.jpg) | ![Llamadas](llamadas-1280-oscuro.jpg) |

La opción permanece 🔄 por los ✖ indicados; no se declara finalizada.

Revisión posterior: [Jefe claro](jefe-1280-claro.jpg), [Jefe oscuro](jefe-1280-oscuro.jpg), [Admin claro](admin-1280-claro.jpg), [Admin oscuro](admin-1280-oscuro.jpg). Solo permanece ✖ la comprobación visual de todos los estados con filas reales (punto 7).
