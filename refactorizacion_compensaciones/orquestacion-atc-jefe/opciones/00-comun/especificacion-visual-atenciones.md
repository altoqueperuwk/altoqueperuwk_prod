# Especificación visual exacta: modelo `/compensaciones/atenciones`

Es la **fuente de verdad** de apariencia. Se obtuvo de la pantalla y del código (`clientes-nuevos-filtros.tsx`, `clientes-nuevos-kpis.tsx`, `cliente-nuevo-form.tsx`, `clientes-nuevos-page.tsx`, `compensacion-data-table.tsx`). Antes de empezar, abre la ruta modelo y la ruta a refactorizar lado a lado. Una opción no está terminada si alguno de estos puntos difiere.

Origen del problema (18/11/2026): Referidos quedó con un panel de filtros distinto (etiquetas "Buscar"/"Estado" sobre los campos, un único buscador, botón **Actualizar**, **Limpiar** en dorado y títulos de sección sin línea). Todo eso contradice este modelo.

## 1. Títulos de sección: caja con línea separadora
Todo bloque (KPI, formulario, filtros) es una tarjeta `rounded-2xl border border-secondary bg-primary shadow-xs` con una **cabecera propia separada por línea**:

```
<h2 className="border-b border-secondary bg-secondary px-3|px-4 py-3 text-xs font-medium text-tertiary">Título</h2>
```

- Fondo `bg-secondary` (más oscuro/claro que el cuerpo), borde inferior visible, texto `text-xs font-medium text-tertiary`.
- Nunca un título suelto sobre el fondo (como "Registrar Referido" sin línea ni cabecera).
- Títulos con nombre estándar: "Registrar <concepto>", "Filtros de Búsqueda". Sin dos puntos ni subtítulos.

## 2. Encabezado de pantalla
`CompensacionHeading` con el nombre de la opción y, a la derecha, el botón de información (icono) que abre `CompensacionInfoDialog` (solo si hay datos trazables).

## 3. KPI (tarjetas superiores)
- Rejilla `grid gap-3 sm:grid-cols-2 lg:grid-cols-4`.
- Cada tarjeta: cabecera con línea (título `text-xs font-medium text-tertiary` + icono `size-5` a la derecha con color semántico) y cuerpo con valor `text-display-xs font-semibold tabular-nums` en el color semántico y texto de ayuda `text-xs text-tertiary`.
- Colores semánticos: advertencia (amarillo) = en espera/pendiente, éxito (verde) = elegible/aprobado/comisión, error (rojo) = no cumple/rechazado. Sin datos o con error: "—".
- Vocabulario del diccionario global (En espera, Elegible, No cumple, Comisión…), nunca el vocabulario viejo.

## 4. Formulario de registro (inline)
- Tarjeta con cabecera con línea (punto 1) y campos en una sola fila horizontal con etiqueta encima (`size="sm"`).
- Campos obligatorios con asterisco dorado/ámbar.
- Botones: **Guardar** = `color="primary"` (dorado) con icono `Save01`; **Cancelar** = `color="secondary"` con icono `XClose`; ambos `size="sm"`.
- Avisos solo con `useAlert`.

## 5. Filtros de Búsqueda (dentro de la tabla, como `toolbar`)
Cabecera "Filtros de Búsqueda" con línea (punto 1) y debajo una fila de controles `size="sm"` **sin etiquetas visibles** (solo placeholder + `aria-label`):

| Control | Detalle |
| --- | --- |
| DNI | `w-32`, solo dígitos, máx. 9, placeholder "DNI" |
| Nombre Cliente | `w-56`, placeholder "Nombre Cliente" |
| Nombre o DNI Colaborador | `w-56`, placeholder "Nombre o DNI Colaborador" |
| Estado | `Select` `w-52`, primera opción "Todos los estados", opciones del diccionario |
| Desde / Hasta | `CompensacionDatePicker hideLabel` (`w-44`) |
| Periodo | `MonthPicker hideLabel allowAllMonths={false}` |
| **Limpiar** | `Button size="sm" color="secondary"` (**gris/neutro, no dorado**) con icono `XClose`; restablece mes actual y vacía los campos |

- **Los campos son separados**: DNI, Nombre Cliente y Nombre o DNI Colaborador son tres inputs distintos. Prohibido un único buscador "Nombre o DNI de cliente o colaborador".
- **No existe botón "Actualizar"**: los filtros se aplican al escribir/seleccionar (con la espera ya implementada). Si la ruta lo tiene, se elimina.
- Si la ruta no tiene un campo (por ejemplo no hay cliente), se omite ese control; no se inventan etiquetas. Los demás conservan el mismo estilo y orden: DNI → Nombre cliente → Colaborador → Estado → Desde → Hasta → Periodo → Limpiar.
- Excepción de color: `Limpiar` es `primary` **solo** en TikTok Live (decisión previa). Todas las demás opciones, `secondary`.

## 6. Tabla
- `CompensacionDataTable` (valores por defecto: `density="compact"`, `wrapText`, cabecera fija, `maxBodyHeight="60vh"`, `minColumnWidth=140`); `rowAccent` cuando hay acciones.
- Paginación inferior "Página N de M", selector 20/50/100 por página.
- Acciones por fila con `ButtonUtility size="xs" color="tertiary"` con tooltip; sin texto en los botones.
- Mensaje vacío corto ("Sin <registros> con estos filtros") y "Consulta no disponible" si hay error.
- Celdas estándar: DNI, Cliente/Colaborador con `NombreCell`, fechas con `CompensacionFechaCell`, monto es-PE, Comisión alineada a la izquierda.
- Estados siempre con `StatusBadge` (rectangular, sin negritas).

## 7. Identidad de color
`html.atk-brand`: acentos dorados (`primary` = dorado, foco, enlaces, KPIs), fondo marino. Nada en morado. Botones secundarios neutros.

## 8. Modales
Cabecera `CompensacionDialogHeader` con la X arriba a la derecha; sin botón "Cerrar" grande. Los modales de información usan `CompensacionInfoDialog` (concepto, tipo, monto, observación, pasos, nota); sin "Fuente" ni referencias a "ESQUEMA".

## 9. Comprobación punto por punto (obligatoria en el informe)
Para cada fila escribe ✔ / N/A (motivo) / ✖ y adjunta captura 1280 px claro y oscuro de la ruta **junto a** la captura de `/compensaciones/atenciones`:
1. Títulos de sección con cabecera y línea separadora.
2. Encabezado con botón de información (si hay datos trazables).
3. KPI con cabecera/icono/valor/ayuda y colores semánticos.
4. Formulario inline: Guardar primary + Cancelar secondary con iconos.
5. Filtros: campos separados, sin etiquetas, sin Actualizar, Limpiar `secondary`.
6. Tabla `CompensacionDataTable` con paginación 20/50/100 y acciones `ButtonUtility`.
7. Estados con `StatusBadge` y vocabulario global.
8. Identidad marino/dorado.
9. Modales con X y sin "Fuente".
