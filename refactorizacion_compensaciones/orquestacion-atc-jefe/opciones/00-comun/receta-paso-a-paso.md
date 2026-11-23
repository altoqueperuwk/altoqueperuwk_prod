# Receta paso a paso (aplicar en cada opción, en este orden)

Complementa [especificacion-visual-atenciones.md](especificacion-visual-atenciones.md) (qué debe verse) con **cómo encontrarlo y cómo corregirlo**. No saltes pasos ni los des por hechos porque "ya estaba aplicado": cada paso termina con una comprobación en pantalla. Si un paso no aplica, escribe `N/A: motivo` en el informe.

Preparación (una vez por opción)
1. Inicia sesión tú con `refactorizacion_compensaciones/scripts/credenciales-dev.local` (perfil que toque) y abre **en dos pestañas** `/compensaciones/atenciones` (modelo) y la ruta de la opción, ambas a 1280 px.
2. Lee la sección "Brechas detectadas hoy" del `README.md` de tu opción y `00-comun/auditoria-estatica.md`. Son tu lista mínima de trabajo.
3. Ejecuta el barrido de §0 abajo sobre tus archivos y guarda el resultado "antes" en el informe.

## 0. Barrido estático (antes y después)
Sobre tus archivos propios (no tests), busca y deja en 0 (o justifica):
```
CompensacionPanel | pt-3 pb-5 | Actualizar | label="Buscar" | Nombre o DNI de cliente
<table | <Badge | addToast | useToast | InlineAlert | role="alert" | purple- | violet-
text-gray-NNN / bg-gray-NNN | Estado bono | >Cerrar< | Archivos > 500 líneas
```

## 1. Títulos de sección con cabecera y línea (el punto que más se está saltando)
Qué se ve: cada bloque es UNA tarjeta; el título va en una franja `bg-secondary` con **línea inferior**, y el contenido va debajo en el mismo bloque. NO se usa el estilo "en capas" (título detrás y contenido en una segunda tarjeta redondeada encima, que es lo que hace `CompensacionPanel` hoy y lo que se ve en Referidos y Calificaciones).

Cómo encontrarlo: busca `CompensacionPanel`, `pt-3 pb-5` y cualquier `<h2>` de sección que no tenga `border-b border-secondary bg-secondary`.

Cómo corregirlo:
- Si el panel es `CompensacionPanel`: el cambio se hace **una sola vez en el componente compartido** (ver [paso-0-panel-compartido.md](paso-0-panel-compartido.md)). No lo parchees por pantalla. Cuando el paso 0 esté hecho, tu opción solo debe usar `CompensacionPanel` sin pasar clases propias que reintroduzcan las capas.
- Si el título es un `<h2>` suelto: reemplázalo por la cabecera estándar:
```tsx
<section className="min-w-0 overflow-hidden rounded-2xl border border-secondary bg-primary shadow-xs">
    <h2 className="border-b border-secondary bg-secondary px-4 py-3 text-xs font-medium text-tertiary">Título</h2>
    <div className="px-4 py-4">{/* contenido */}</div>
</section>
```
- Si el bloque está dentro del `toolbar` de la tabla (filtros): cabecera `h2` con `rounded-t-2xl border-b border-secondary bg-secondary px-3 py-3 text-xs font-medium text-tertiary`, como en `clientes-nuevos-filtros.tsx`.
- Con `trailing` (icono o botón a la derecha del título): `flex items-center justify-between gap-3` en la misma cabecera, con la línea.

Comprueba en pantalla: junto al modelo, la franja de título tiene fondo distinto y una línea que la separa del contenido; sin esquinas redondeadas superiores en el contenido.

## 2. Encabezado de pantalla y botón de información
`CompensacionHeading` con el nombre de la opción; icono de información a la derecha **solo** si hay datos trazables a regla/SQL (D6). Modal con `CompensacionInfoDialog`.

## 3. Tarjetas de resumen (KPI)
Franja de título con línea (paso 1), valor `text-display-xs font-semibold tabular-nums` en color semántico, texto de ayuda `text-xs text-tertiary`. Sin datos o error: "—". Vocabulario del diccionario global.

## 4. Formulario de registro
Mismo bloque con cabecera con línea; campos `size="sm"` en fila con etiqueta encima; obligatorios con asterisco; **Guardar** `color="primary"` + `Save01`; **Cancelar** `color="secondary"` + `XClose`. Avisos con `useAlert`.

## 5. Filtros (en el `toolbar` de la tabla)
1. Cabecera "Filtros de Búsqueda" (paso 1).
2. Controles `size="sm"` sin etiqueta visible (placeholder + `aria-label`), en este orden y solo los que aplican: DNI (`w-32`, 9 dígitos), Nombre Cliente (`w-56`), Nombre o DNI Colaborador (`w-56`), Estado (`Select` `w-52`, "Todos los estados"), Desde, Hasta (`CompensacionDatePicker hideLabel`, `w-44`), Periodo (`MonthPicker hideLabel`), filtros propios de la ruta (p. ej. Estrellas, Comentario), y **al final** `Limpiar`.
3. **Prohibido** un buscador único, etiquetas "Buscar"/"Estado" sobre los campos y el botón **Actualizar**.
4. `Limpiar`: `color="secondary"` + `XClose`; en TikTok Live `primary`.
5. Los filtros se aplican al escribir/seleccionar. Si la ruta recarga con un botón, elimínalo y haz que el efecto de carga dependa de los filtros (con espera corta en los campos de texto).
6. Comprueba que el orden y el ancho coinciden con atenciones y que no hay saltos raros de línea a 1280 px.

## 6. Tabla
`CompensacionDataTable`; migra `<table>` propias (salvo excepción D7 documentada); acciones con `ButtonUtility size="xs" color="tertiary"` con tooltip; paginación 20/50/100; mensaje vacío corto; celdas estándar (`NombreCell`, `CompensacionFechaCell`, formato es-PE); Comisión a la izquierda.

## 7. Estados y badges
Todo estado con `StatusBadge` (rectangular, sin negritas); vocabulario global; sin columna "Estado bono"; servicio normalizado. Sustituye `Badge` directo.

## 8. Avisos
Solo `useAlert`/`ValidationAlert` con tipo y título fijos y una oración. Elimina toasts, `InlineAlert` y `<p role="alert">`.

## 9. Modales
Cabecera con X (`CompensacionDialogHeader onClose`), sin botón "Cerrar" grande, sin "Fuente".

## 10. Identidad
Sin `purple-`/`violet-`/grises crudos; usa tokens semánticos (`text-primary`, `bg-secondary`, `border-secondary`…). Verifica `html.atk-brand` activo.

## 11. Tamaño y limpieza
Divide archivos > 500 líneas; elimina código muerto y duplicado; prettier; `tsc`; `vitest` de la carpeta.

## 12. Verificación final (obligatoria)
1. Repite el barrido de §0: debe quedar en 0 o con justificación.
2. Captura 1280 px claro y oscuro de tu ruta **y** de `/compensaciones/atenciones` lado a lado.
3. Rellena en el informe, uno a uno, los 9 puntos de `especificacion-visual-atenciones.md` §9 y los 11 de `criterio-de-terminado.md` con ✔ / N/A / ✖.
4. Si algún punto queda ✖, la opción NO está terminada: corrige y repite. No cierres con "pendiente".
