# 01 · Matriz de rutas del perfil Marketing

Tamaños del árbol del 19/11/2026. "Compartida con" indica qué otros perfiles usan la misma página: cada cambio se prueba también con ellos.

| Ruta | Opción | Archivos principales | Líneas | Compartida con | Carril |
| --- | --- | --- | ---: | --- | --- |
| `/compensaciones/resumen` | Dashboard | `resumen/dashboard-personal.tsx`, `bonos-descuentos/bonos-descuentos-page.tsx`, `shared/compensacion-origen.ts` | — | todos | **Ola 0** (mapa de Origen) y **C** (verificación) |
| `/compensaciones/resumen?vista=centro` | Centro de Trabajo | `centro-trabajo/centro-trabajo-page.tsx`, `shared/compensacion-destinos.ts` | — | todos | **C** |
| `/compensaciones/asistencia` | Asistencia | `asistencia/asistencia-page.tsx` | 482 | todos | **C** (verificar que no muestra Tardanza) |
| `/compensaciones/referidos` | Referidos | `evidencias/referidos-page.tsx` | 384 | todos | **C** (verificar) |
| `/compensaciones/otros-bonos/tiktok_live` | TikTok Live | `evidencias/otros-bonos-page.tsx`, `evidencias-content.tsx` | 123 + | ATC, Pagos, Admin | **C** (verificar) |
| `/compensaciones/otros-bonos/propuesta_innovacion` | Propuesta de Innovación | igual | — | todos | **C** (verificar) |
| `/compensaciones/otros-bonos/bono_puntualidad` | Puntualidad y Disciplina (**nueva**) | `evidencias/puntualidad-page.tsx`, `liquidaciones/descuento-personal-table.tsx` | 343 + | todos | **C** (vista personal y tablas MKT_*; pedido si hace falta) |
| `/compensaciones/otros-bonos/video_viral` | Video Viral (**separada**) | `marketing/marketing-capturas-page.tsx` + piezas nuevas | 742 | Admin (lectura) | **A** |
| `/compensaciones/otros-bonos/recuperacion_cliente` | Recuperación (**separada**) | igual | — | Admin (lectura) | **A** |
| `/compensaciones/otros-bonos/alerta_temprana` | Alerta Temprana | `marketing/marketing-capturas-page.tsx` (o página propia) y `marketing.service.ts` | 742 + 74 | Jefe de Sede (revisa) | **B** |
| `/compensaciones/incidencias` | Incidencias (**nueva**, lectura) | `incidencias/incidencias-page.tsx`, `incidencia-columns.tsx` | 455 + | ATC, Jefe, Facturación, Pagos, Admin | **B** (extender `soloLectura` a Marketing) |
| `/compensaciones/mis-bonos-descuentos` | **Retirada** de la política | `shared/marketing-route-policy.ts` | — | ATC, Jefe, Facturación, Pagos | **Ola 0** |

## Propiedad de archivos

| Dueño | Archivos |
| --- | --- |
| Orquestador | `shared/marketing-route-policy.ts` (+ test), `shared/compensacion-origen.ts` (+ test), `shared/compensaciones-navigation.ts`, `shared/compensacion-destinos.ts`, `shared/compensacion-estados.ts`, `shared/compensacion-route-guard.tsx`, `centro-trabajo/centro-trabajo-page.tsx` (solo la rama Marketing), `resumen/compensaciones-resumen-page.tsx`, `bonos-descuentos/bonos-descuentos-page.tsx` y todo lo congelado ([02](02-arquitectura-orquestacion.md) §4) |
| Carril A | `marketing/` — Video Viral y Recuperación (piezas nuevas que salgan de dividir la página) |
| Carril B | Alerta Temprana (`marketing/` pieza propia) y `incidencias/incidencias-page.tsx` + `incidencia-columns.tsx` + `incidencia-detail-content.tsx` (solo la rama de lectura) |
| Carril C | `resumen/dashboard-personal.tsx`, pruebas del Dashboard y del Centro de Trabajo de Marketing; **solo verifica** las páginas compartidas |
| Carril D | `backend/backend_implementacion/144.*.sql` en adelante, verificadores en `scripts/`, datos de prueba |

Los carriles A y B comparten `marketing-capturas-page.tsx`: **A la divide primero** (A1) y publica las piezas; B no edita ese archivo hasta que A marque A1 como hecho en [08](08-seguimiento.md). Mientras, B empieza por Incidencias (B2–B3).
