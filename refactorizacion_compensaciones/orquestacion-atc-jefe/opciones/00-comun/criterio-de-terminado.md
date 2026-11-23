# Criterio de "terminado" (paridad con /compensaciones/atenciones)

**Antes de nada, aplica al pie de la letra [especificacion-visual-atenciones.md](especificacion-visual-atenciones.md)** (títulos con línea, filtros separados, sin Actualizar, Limpiar secundario, KPI, formulario, tabla). Una opción solo se da por finalizada si, abierta en http://localhost:5173, **se ve y se comporta como Registro Nuevo** (`/compensaciones/atenciones`). Ese es el modelo visual. Si un punto no aplica a la ruta, se escribe "N/A porque…" en el informe; nunca se omite en silencio.

## Checklist visible (frontend)

| # | Punto | Cómo se comprueba |
| --- | --- | --- |
| 1 | **Identidad marino/dorado** (`atk-brand`): botones, KPIs, foco, enlaces y acentos en dorado; nada en morado | Captura claro y oscuro; `html.atk-brand` activo |
| 2 | **Estados con `StatusBadge`**: rectangular, sin negritas, `font-normal`, sin partir línea; color solo para estado, gris para datos neutros | Captura de la tabla |
| 3 | **Vocabulario global**: Estado operación (vacío / Pendiente / Pagado); Aprobación (Por aprobar / Aprobado / Rechazado, nunca "—"); Comisión (monto verde alineado a la izquierda; sin monto → gris Pendiente / No aplica); Operación (código + servicio gris; sin operación → Pendiente); Canal gris. **Sin columna "Estado bono"** | Revisar columnas y textos |
| 4 | **Servicio normalizado** en etiqueta (Efectivización, POS, Link de pago, Link web, Pago de deuda), no en mayúsculas crudas | Columna Operación |
| 5 | **Avisos** solo con `useAlert` / `ValidationAlert`: tipos fijos, título fijo, una oración. Sin toasts ni `<p role="alert">` sueltos | Provocar un error y un éxito |
| 6 | **Tabla `DataTable`** + celdas estándar; cabecera fija si es larga; sin `<table>` propia (salvo excepción documentada D7) | Captura |
| 7 | **Filtros estándar** (barra, selector de periodo mensual, Limpiar/Actualizar) | Captura |
| 8 | **Modales**: cabecera con X arriba a la derecha, sin botón Cerrar grande; **modal "Información de…"** (concepto, tipo, monto, observación, pasos, nota) solo con datos trazables a regla/SQL; sin textos tipo "ESQUEMA 12" ni "Fuente" | Abrir el modal |
| 9 | **KPI / tarjetas** con el mismo estilo del piloto y vocabulario del diccionario | Captura |
| 10 | Sin desborde ni badges partidos a 1280 y 1024 px, claro y oscuro | Capturas |
| 11 | Por perfil: no se muestran acciones que el servidor niega | Probar con ATC / Jefe / Admin (el usuario inicia sesión) |

## Checklist de backend / datos (estados y contrato)

| # | Punto | Cómo se comprueba |
| --- | --- | --- |
| B-a | Los **estados llegan al frontend como claves estables** (no solo etiquetas libres) y el diccionario `compensacion-estados.ts` las mapea a la etiqueta global. Si el RPC devuelve otro texto, se mapea en el front **sin** cambiar el backend, o se abre ticket | Leer la salida del RPC de la opción |
| B-b | Búsqueda por **nombre o DNI** donde la ruta busca personas (patrón SQL127–131) | Probar con nombre parcial y con DNI exacto |
| B-c | **KPI y totales vienen del servidor**, no se suman páginas en el cliente | Revisar el servicio |
| B-d | Servicio (`tipo_servicio`) con clave estable; la etiqueta la pone el front | Revisar salida |
| B-e | Sin cambios de montos, tarifas, plazos, permisos ni estados de flujo | Diff de SQL |

Si ningún punto de backend exige cambios, el informe dice **"Sin backend: B-a…B-e verificados"** con qué se leyó. No es "no se miró": es "se miró y está bien".

## Cierre
La opción NO se marca ✅ hasta tener: informe con este checklist rellenado (✔ / N/A / ✖ con motivo), capturas 1280 px claro/oscuro y, si el usuario lo pide, su visto bueno en pantalla. Un ✖ deja la opción en 🔄, no en ✅.
