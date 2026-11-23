# 02 · Vocabulario global de estados y `StatusBadge`

Lee primero `00-contexto-maestro.md` (secciones 4, 5 y 10).

## Objetivo

Un solo diccionario de estados para todo Compensaciones, con pocos valores y significado de color fijo, pensado para personas sin experiencia en sistemas. Piloto ya hecho en Registro Nuevo; ahora se generaliza.

## Tareas

1. **Inventario de estados.** Recorre `src/features/compensaciones/**` y lista cada columna o chip que muestre un estado (busca `Badge`, `BadgeWithDot`, `StatusDot`, `labels`, `estado`). Para cada una: pantalla, valores crudos que llegan (consulta el SQL/RPC y, en la base de **desarrollo**, los valores distintos reales), texto actual y color actual.
2. **Proponer el diccionario global** en una tabla `valor crudo → texto → tono`, respetando:
   - Verde = terminó bien · Ámbar = falta algo o decidir · Rojo = terminó mal · Gris = dato/no empieza.
   - Mínimo de valores por columna. Dos estados que el usuario no distingue se fusionan.
   - Si dos columnas dicen lo mismo, se elimina una.
   - Sentence case, una o dos palabras.
   Presenta la tabla al usuario y espera su aprobación **antes** de aplicar (es una decisión de producto).
3. **Centralizar.** Crear `src/features/compensaciones/shared/compensacion-estados.ts` con el diccionario (`Record<string,{label,tone}>` por dominio: operación, aprobación, pago, asistencia, incidencia…) y una función `estadoVisual(dominio, valorCrudo)` que devuelva `{label,tone}` con un valor por defecto seguro (ámbar "Pendiente"). `StatusBadge` ya existe en `src/components/shared/status-badge.tsx`; no duplicarlo.
4. **Migrar** las pantallas: reemplazar `Badge`/`BadgeWithDot`/`StatusDot` locales por `<StatusBadge tone=…>{label}</StatusBadge>` usando el diccionario. `asistencia-status-badge.tsx` es un caso existente a reconciliar.
5. **Datos sucios:** normalizar al mostrar (como `serviceLabel`), nunca modificando tablas ajenas ni `/operaciones`.
6. **Tooltips:** el motivo o detalle largo va en tooltip del badge, no en el texto.

## Criterios de aceptación

- Ninguna pantalla migrada define textos o colores de estado propios.
- Rojo solo aparece para rechazo o incumplimiento.
- Sin negritas en badges; `whitespace-nowrap`.
- Pruebas actualizadas a los nuevos textos y diccionario con prueba unitaria propia (`compensacion-estados.test.ts`: cada valor crudo conocido, valor desconocido → ámbar "Pendiente").

## No hacer

No inventar un estado nuevo sin aprobación. No usar píldora (`pill-color`) para estados de Compensaciones. No colorear datos neutros (canal, tipo de servicio).
