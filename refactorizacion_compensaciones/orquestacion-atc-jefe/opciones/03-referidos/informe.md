# Referidos · corrección visual · 18/11/2026 · 🔄

Referencia: `especificacion-visual-atenciones.md`. Ambas rutas abiertas en pestañas y capturadas a 1280 px reales. Antes: cabeceras superpuestas, buscador único con etiquetas, Actualizar y Limpiar dorado. Después: cabeceras con línea, filtros separados sin etiquetas, aplicación automática y Limpiar secundario; KPI semánticos, ayuda a la derecha y formulario horizontal.

| Apartado 9 | Resultado comprobado |
| --- | --- |
| 1 Cabeceras y línea | ✔ KPI, Registrar Referido y Filtros tienen fondo secundario y división visible. |
| 2 Encabezado e información | ✔ Título y botón al extremo derecho como el piloto. |
| 3 KPI | ✔ Cuatro tarjetas con icono/ayuda; valores ámbar, verdes y rojo. Carga/error conserva guion. |
| 4 Formulario | ✔ Una fila a 1280, campos requeridos, Guardar dorado y Cancelar neutro con iconos. |
| 5 Filtros | ✔ DNI, Cliente, Colaborador, Estado, Desde, Hasta, Periodo y Limpiar secundario; sin Actualizar ni etiquetas. Búsqueda y limpieza vistas; combinación remota probada con SQL132. |
| 6 Tabla | ✔ CompensacionDataTable, cabecera fija, paginación 20/50/100 y ButtonUtility existentes. Columnas propias conservadas. |
| 7 Estados | ✖ Diccionario y StatusBadge pasan pruebas; sin filas del periodo no se comprobaron visualmente todos los estados reales. |
| 8 Identidad | ✔ Marino/dorado claro/oscuro; Limpiar neutro. |
| 9 Modales | ✔ Ayuda abierta con X, concepto/tarifa/condición/pasos/nota, sin Fuente/ESQUEMA. Resto de diálogos conserva chrome y tests. |

Pruebas: cinco suites, **78 correctas**, tsc de aplicación limpio y formato aplicado. Sesión visual ATC. Sin registros ni aprobaciones reales. SQL132 instalado solo en desarrollo tras aprobación, con 14 casos y paridad por perfil. El punto 7 mantiene 🔄.

| Tema | Registro Nuevo (1280 px) | Referidos (1280 px) |
| --- | --- | --- |
| Claro | ![Modelo](visual-atenciones-1280-claro.jpg) | ![Referidos](visual-referidos-1280-claro.jpg) |
| Oscuro | ![Modelo](visual-atenciones-1280-oscuro.jpg) | ![Referidos](visual-referidos-1280-oscuro.jpg) |

Modal: [captura de ayuda](visual-referidos-modal-1280.jpg).
