# 06 · Aplicar el estándar a una ruta (plantilla reutilizable)

Lee primero `00-contexto-maestro.md`. Haber completado 01 a 05 (o al menos las piezas que esta ruta necesite).

## Cómo usar la plantilla

Reemplaza `{RUTA}` y `{CARPETA}` y ejecútala una vez por pantalla. Rutas y carpetas salen de `src/features/compensaciones/shared/compensaciones-navigation.ts` (verifica la carpeta real antes de empezar).

> **Prompt:** Aplica el estándar UI de Compensaciones a la ruta `{RUTA}` (carpeta `src/features/compensaciones/{CARPETA}`), siguiendo `refactorizacion_compensaciones/estandar-ui/00-contexto-maestro.md`. No modifiques nada bajo `/operaciones/*`, no hagas commit y trabaja solo con la base de desarrollo.

## Pasos

1. **Leer** la página, sus diálogos, su servicio y sus pruebas. Abrir la ruta en `http://localhost:5173{RUTA}` con un rol que la vea y tomar captura "antes".
2. **Reporte previo (corto)**: qué avisos, estados, columnas, filtros y modales tiene hoy y qué cambiaría en cada uno. Sin aplicar nada todavía si hay decisiones de producto (vocabulario de estados, columnas a eliminar). Presentarlas como opciones y esperar respuesta.
3. **Aplicar en este orden** (cada paso verificable por separado):
   1. Avisos → `01-avisos.md`
   2. Estados y badges → `02-estados-y-badges.md`
   3. Tabla y celdas → `03-tablas.md`
   4. Filtros y formularios → `04-filtros-y-formularios.md`
   5. Modales e información → `05-modales-e-informacion.md`
   6. Identidad: llamar `useAtkBrand()` en la página raíz **solo si el usuario lo aprobó** para esta ruta.
4. **Columnas redundantes:** si dos columnas comunican lo mismo (como "Estado bono" frente a "Comisión"), proponer eliminar una; no eliminar sin aprobación.
5. **Pruebas:** actualizar las de la carpeta; `tsc` limpio.
6. **Verificar en el navegador** y adjuntar captura "después" y resultado del checklist (`07-checklist-verificacion.md`).
7. **Informe final** (máx. 12 líneas): qué cambió, qué quedó sin migrar y por qué, decisiones pendientes del usuario.

> **La lista autoritativa de rutas es `08-inventario-rutas.md`** (todas las de `/compensaciones/*`, con su estado). La tabla siguiente solo sugiere el orden por carpeta; si una ruta no aparece aquí, búscala en el inventario.

## Orden sugerido (de menor a mayor riesgo)

| # | Carpeta | Rutas | Notas |
| --- | --- | --- | --- |
| 1 | `evidencias` | Referidos, Llamadas, Tarjetas Erróneas, TikTok Live, Colaborador del Mes, Puntualidad y Disciplina | Vecinas del piloto; `tiktok-clientes-page` ya comparte `ClientesNuevosPage` |
| 2 | `incidencias` | Reportes de Penalidad, Falta de Uniforme, Indisciplina Recurrente | Bloqueo conocido: Jefe + Uniforme/Indisciplina depende de SQL `110`/`126` |
| 3 | `bonos-descuentos` | Mis Bonos y Descuentos | Contiene "En Seguimiento", "Esperando operación" en otro vocabulario |
| 4 | `asistencia` | Asistencia | Revisar `asistencia-status-badge.tsx` |
| 5 | `colaboradores`, `administracion`, `configuracion` | Colaboradores, Administración | Formularios largos; aplicar `04` con cuidado |
| 6 | `liquidaciones`, `cierres`, `pagos`, `reportes`, `resumen`, `centro-trabajo` | Sueldos, Cierre Mensual, Control de Pagos, Reportes, Dashboard, Centro de Trabajo | Impacto económico: no tocar cálculos ni permisos, solo presentación |
| 7 | `marketing`, `chats-dni`, `pancake-adjudicacion` | Campañas, Chats, Pancake | Revisar con el usuario antes de empezar |

Pendiente aparte: `LegacyAtencionesPage` (en `atenciones/atenciones-page.tsx`) conserva 3 mensajes `<p role="alert">` antiguos; no los usan los roles actuales, migrarlos solo si se decide mantener esa pantalla.

## No hacer

No migrar dos rutas a la vez. No mezclar cambios de lógica de negocio con cambios visuales. No extender `atk-brand` sin aprobación.
