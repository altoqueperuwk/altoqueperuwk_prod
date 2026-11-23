# 01 · Matriz de rutas del perfil Pagos

Tamaños del árbol del 19/11/2026. "Compartida con" indica qué otros perfiles usan la misma página: cada cambio se prueba también con ellos.

| Ruta | Opción | Archivos principales | Líneas | Compartida con | Carril |
| --- | --- | --- | ---: | --- | --- |
| `/compensaciones/resumen` | Dashboard | `resumen/dashboard-personal.tsx`, `bonos-descuentos/bonos-descuentos-page.tsx`, `shared/compensacion-origen.ts` | — | todos | **Ola 0** (mapa de Origen) y **C** (verificación) |
| `/compensaciones/resumen?vista=centro` | Centro de Trabajo | `centro-trabajo/centro-trabajo-page.tsx`, `shared/compensacion-destinos.ts` | — | todos | **C** |
| `/compensaciones/resumen?vista=control-pagos` | Control de Pagos | `pagos/pagos-control-page.tsx`, `pagos-control.service.ts`, `pagos-control-page.test.tsx`, `resumen/compensaciones-resumen-route.tsx` | 466 + 73 | Administrador (vista Control) | **A** (+ **D** para Actividad) |
| `/compensaciones/asistencia` | Asistencia | `asistencia/asistencia-page.tsx` | 482 | todos | **C** (solo verificar; el Asistente Virtual no ve Tardanza por minuto) |
| `/compensaciones/calificaciones` | Atención Calificada | `evidencias/calificaciones-page.tsx` | 397 | ATC, Admin | **C** (verificar) |
| `/compensaciones/atenciones` | Registro Nuevo | `atenciones/clientes-nuevos-page.tsx` | 442 | ATC, Jefe, Admin | **C** (verificar) |
| `/compensaciones/referidos` | Referidos | `evidencias/referidos-page.tsx` | 384 | todos | **C** (verificar; ya estandarizado en Facturación) |
| `/compensaciones/otros-bonos/tiktok_live` | TikTok Live | `evidencias/otros-bonos-page.tsx`, `evidencias-content.tsx` | 123 + | ATC, Marketing, Admin | **C** (verificar) |
| `/compensaciones/otros-bonos/propuesta_innovacion` | Propuesta de Innovación | igual | — | todos | **C** (verificar) |
| `/compensaciones/otros-bonos/bono_puntualidad` | Puntualidad y Disciplina (**nueva** para Pagos) | `evidencias/puntualidad-page.tsx`, `tardanza-personal-page.tsx` | 343 + | todos | **C** (verificar que abre con Pagos) |
| `/compensaciones/auditoria-activa` | Auditoría de Pagos (captura de errores manuales) | `evidencias/pagos-detecciones-page.tsx`, `pagos-detecciones.service.ts`, `-test`, `facturacion-auditoria-route.tsx` (solo lectura del desvío) | 448 + 32 | Admin (`?vista=pagos`) | **B** |
| `/compensaciones/otros-bonos/reporte_abandono` | Abandono Comercial | mismo `pagos-detecciones-page.tsx` con tipo `REPORTE_ABANDONO` | — | solo Pagos | **B** |
| `/compensaciones/incidencias` | Incidencias (**nueva**, lectura) | `incidencias/incidencias-page.tsx`, `incidencia-columns.tsx` | 451 + | ATC, Jefe, Facturación, Admin | **B** (variante de solo lectura ya existe para Facturación: extenderla a Pagos) |
| `/compensaciones/mis-bonos-descuentos` | **Retirada** de la política | `shared/pagos-route-policy.ts` (la guarda ya redirige) | — | ATC, Jefe, Facturación, Marketing | **Ola 0** |

## Propiedad de archivos

| Dueño | Archivos |
| --- | --- |
| Orquestador | `shared/pagos-route-policy.ts` (+ test), `shared/compensacion-origen.ts` (+ test), `shared/compensaciones-navigation.ts`, `shared/compensacion-destinos.ts`, `centro-trabajo/centro-trabajo-page.tsx` (solo la rama Pagos), `resumen/compensaciones-resumen-page.tsx`, `bonos-descuentos/bonos-descuentos-page.tsx` y todo lo congelado (ver [02](02-arquitectura-orquestacion.md) §4) |
| Carril A | `pagos/**` y piezas nuevas que salgan de dividir `pagos-control-page.tsx` (p. ej. `pagos-actividad-*.tsx`, `pagos-equipo-*.tsx`) |
| Carril B | `evidencias/pagos-detecciones-*`, `evidencias/facturacion-auditoria-route.tsx`, `incidencias/incidencias-page.tsx` y `incidencia-columns.tsx` (solo la rama de lectura) |
| Carril C | `resumen/dashboard-personal.tsx`, pruebas del Dashboard y del Centro de Trabajo de Pagos; **solo verifica** las páginas compartidas (cambios en ellas van por pedido) |
| Carril D | `backend/backend_implementacion/140.*.sql`, `scripts/verificar-pagos-actividad.cjs`, datos de prueba |

Contrato A↔D: A consume la RPC con la forma de [05](05-backend.md) §2; mientras D no termina, A trabaja contra un servicio simulado.
