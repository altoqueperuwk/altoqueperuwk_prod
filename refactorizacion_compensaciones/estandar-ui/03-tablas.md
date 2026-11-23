# 03 · Tablas estándar

Lee primero `00-contexto-maestro.md` (secciones 4, 5 y 10). Requiere haber hecho `02-estados-y-badges.md`.

## Objetivo

Que cualquier tabla de Compensaciones se vea y se comporte como la de Registro Nuevo, sin copiar y pegar lógica de celdas.

## Tareas

1. **Extraer celdas reutilizables** a `src/features/compensaciones/shared/compensacion-cells.tsx` (ya existe; revisar antes de duplicar) y a un archivo `compensacion-formato.ts` para funciones puras:
   - `titleCaseSiMayusculas(valor)` (solo si el texto está TODO en mayúsculas).
   - `NombreCell` (con `title` del original).
   - `MontoCell` (alineado a la derecha, `S/` con `Intl.NumberFormat("es-PE")`, `tabular-nums`).
   - `VenceCell` (rojo si faltan < 24 h; reutiliza `CompensacionFechaCell`).
   - `serviceLabel` (hoy en `clientes-nuevos-page.tsx`).
   Mover desde `clientes-nuevos-page.tsx` sin cambiar comportamiento, y que ese archivo las importe. Pruebas unitarias de cada función pura.
2. **`DataTable`:** conservar `align`, `rowAccent`, `density`, `wrapText`. Documentar en un comentario de cabecera. Evaluar con el usuario la cabecera fija (hoy imposible por `overflow-x-auto`): proponer 2 alternativas (contenedor con altura máxima y scroll propio, o `position: sticky` con el scroll en el documento) y **esperar decisión**.
3. **Aplicar a cada tabla** de `src/features/compensaciones/**` que use `DataTable` o `<table>` propia:
   - Cifras a la derecha; todo lo demás a la izquierda.
   - Estados con `StatusBadge`; datos neutros en badge gris solo si son categorías (canal, tipo), texto plano si son valores libres.
   - Acciones como iconos con tooltip (`compensationTableActionClass`).
   - `rowAccent` activado en tablas de registros navegables.
4. **Responsive:** comprobar a 1280 px y a 1024 px que los badges no se parten en mitad de palabra (`whitespace-nowrap`) y que la tabla hace scroll horizontal en lugar de romperse.
5. **Estado vacío y de error:** mensaje corto ("Aún no hay registros en este periodo."), nunca un `0` engañoso cuando falló la consulta (la tabla/tarjetas muestran "—" si hubo error).

## Criterios de aceptación

- Las funciones de formato viven en un solo lugar y tienen pruebas.
- Cada tabla migrada se ve igual de sobria que Registro Nuevo (captura antes/después en el informe).
- `npx vitest run src/components src/features/compensaciones/<carpeta>` en verde.

## No hacer

No tocar tablas bajo `/operaciones/*`. No añadir librería de tablas nueva. No cambiar contratos de datos (RPC) para esto.
