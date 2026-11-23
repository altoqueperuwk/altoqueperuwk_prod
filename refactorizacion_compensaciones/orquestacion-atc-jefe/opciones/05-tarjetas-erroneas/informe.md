# Tarjetas Erróneas · 18/11/2026 · 🔄

Antes → después: tres KPI y filtros combinados con Actualizar → cuatro KPI con cabecera/línea, comisión estándar y siete filtros separados sin etiquetas; Limpiar secundario y ayuda a la derecha. Se reutilizan panel/controles del piloto ya aplicados a Llamadas. Captura mantiene Fecha al final, evidencia privada o URL histórica y botones con iconos; no se retiraron requisitos.

| Apartado 9 | Resultado |
| --- | --- |
| 1 Cabeceras | ✔ KPI, captura y filtros con fondo secundario y línea en la rama Tarjetas. |
| 2 Encabezado | ✔ Título y botón de información a extremos opuestos. |
| 3 KPI | ✔ Cuatro tarjetas con valores semánticos y guion ante error/carga. |
| 4 Formulario | ✔ ATC observado con captura disponible; DNI/nombre/tipo/notas/operación/fecha/adjunto, Guardar primary y Cancelar secondary. Validación vacía comprobada sin alta real. |
| 5 Filtros | ✔ Siete controles sin etiquetas ni Actualizar/Rango y Limpiar neutro. SQL134 instalado con autorización; búsqueda automática de cliente comprobada sin errores y limpieza restablecida. |
| 6 Tabla | ✔ CompensacionDataTable, paginación/acciones estándar; columnas conservadas. |
| 7 Estados | ✖ Diccionario/StatusBadge cubiertos en pruebas, sin todos los estados reales visibles en filas del periodo. |
| 8 Identidad | ✔ Admin y ATC a 1280 claro/oscuro con atk-brand, sin desborde; ATC también a 1024 en ambos temas. |
| 9 Modales | ✔ Ayuda abierta/cerrada en Admin con X, concepto/importe/condición; popup de adjunto observado en ATC: JPG/PNG/WEBP, hasta 5 MB y campo URL. Aplicar URL histórica genera borrador (1); Cancelar lo limpia sin persistir. Archivo privado y reintentos cubiertos por pruebas, no se subieron archivos reales. |

Jefe comprobado en navegador con sesión real: cero enlaces Tarjetas en menú y Centro; URL directa termina en `/403` sin formulario. La misma denegación pasó en ROLLBACK del nuevo lector. Admin visto sin guardar ni resolver registros. ATC revisado tras el aviso del usuario, sin guardar ni aprobar registros reales.

Pruebas dirigidas: cinco suites/68 correctas, más prueba nueva de servicio Tarjetas (1), y regresión lector Llamadas (1 ya contada en su entrega). Captura: 21 casos de URL/archivo privado, tamaño/tipo, borrador, cancelación, reintento y doble alta incluidos. Formato aplicado; TypeScript comprobado en el cierre técnico. No se tocó Operaciones, fixtures ni almacenamiento real.

Evidencia: [Admin claro 1280](admin-1280-claro.jpg), [Admin oscuro 1280](admin-1280-oscuro.jpg), [Jefe redirigido](jefe-redireccion-1280.jpg), [ATC claro 1280](atc-1280-claro.jpg), [ATC oscuro 1280](atc-1280-oscuro.jpg), [ATC claro 1024](atc-1024-claro.jpg), [ATC oscuro 1024](atc-1024-oscuro.jpg). Solo queda ✖ el punto 7: estados con filas reales; por eso se mantiene 🔄.
