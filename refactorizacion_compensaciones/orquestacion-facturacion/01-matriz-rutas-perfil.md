# 01 · Matriz de rutas del perfil Facturación

Tamaños tomados del árbol del 19/11/2026. "Compartida con" indica qué otros perfiles usan la misma página: cada cambio se prueba también con ellos.

| Ruta | Opción | Archivos principales | Líneas | Compartida con | Carril |
| --- | --- | --- | ---: | --- | --- |
| `/compensaciones/resumen` | Dashboard | `resumen/compensaciones-resumen-page.tsx`, `resumen/dashboard-personal.tsx`, `bonos-descuentos/bonos-descuentos-page.tsx` (tabla del Dashboard), `shared/compensacion-origen.ts` | 34 + (page grande) | ATC, Jefe, Pagos, Marketing, Admin | **Ola 0** (mapa de Origen) y **C** (verificación) |
| `/compensaciones/resumen?vista=centro` | Centro de Trabajo | `centro-trabajo/centro-trabajo-page.tsx`, `shared/compensacion-destinos.ts` | — | todos | **C** |
| `/compensaciones/resumen?vista=responsabilidades` | Vista antigua | `resumen/facturacion-page.tsx` (+ test) | 185 | solo Facturación | **Ola 0** (eliminar) |
| `/compensaciones/asistencia` | Asistencia | `asistencia/asistencia-page.tsx` | 482 | ATC, Pagos, Marketing, Jefe | **B** |
| `/compensaciones/colaboradores` | Mi ficha | `colaboradores/colaboradores-page.tsx`, `colaborador-card.tsx` | — | ATC, Jefe, Admin | **B** |
| `/compensaciones/referidos` | Referidos | `evidencias/referidos-page.tsx` | 384 | todos | **B** |
| `/compensaciones/otros-bonos/bono_puntualidad` | Puntualidad y Disciplina | `evidencias/puntualidad-page.tsx`, `tardanza-personal-page.tsx`, `bono-automatico-page.tsx` | 343 + | todos | **B** |
| `/compensaciones/otros-bonos/propuesta_innovacion` | Propuesta de Innovación | `evidencias/otros-bonos-page.tsx`, `evidencia-popup.tsx` | 123 + | todos | **B** |
| `/compensaciones/auditoria-activa` | Auditoría de Pagos | `evidencias/facturacion-auditoria-page.tsx`, `-route.tsx`, `.service.ts` y pruebas | 684 | Pagos (consulta), Admin | **A** |
| `/compensaciones/incidencias` | Incidencias del equipo (lectura) | `incidencias/incidencias-page.tsx`, `incidencia-detail-content.tsx` | 438 + | ATC, Jefe, Admin | **B** |
| `/compensaciones/mis-bonos-descuentos` | **Retirada** | `shared/facturacion-route-policy.ts`, `atc-route-policy.ts` (redirect) | — | ATC, Jefe, Pagos, Marketing | **Ola 0** |
| `/compensaciones/evidencias` | **Retirada** | `shared/facturacion-route-policy.ts` | — | otros perfiles la conservan | **Ola 0** |

## Propiedad de archivos

| Dueño | Archivos |
| --- | --- |
| Orquestador | `shared/facturacion-route-policy.ts` (+ test), `shared/compensacion-origen.ts` (+ test), `shared/compensaciones-navigation.ts`, `shared/compensacion-destinos.ts`, `resumen/compensaciones-resumen-page.tsx`, `bonos-descuentos/bonos-descuentos-page.tsx` y todo lo congelado (ver 02 §4) |
| Carril A | `evidencias/facturacion-auditoria-*` (página, ruta, servicio, pruebas) y piezas nuevas que salgan de dividirla |
| Carril B | `asistencia/`, `colaboradores/`, `evidencias/referidos-page.tsx`, `puntualidad-page.tsx`, `tardanza-personal-page.tsx`, `bono-automatico-page.tsx`, `otros-bonos-page.tsx`, `incidencias/incidencias-page.tsx`, `incidencia-detail-content.tsx` (solo cambios propios de Facturación; los genéricos van como pedido) |
| Carril C | `resumen/dashboard-personal.tsx`, `resumen/resumen-personal.tsx`, `centro-trabajo/` (solo pruebas y ajustes menores acordados con el orquestador) |

## Conceptos del catálogo y su destino (Origen)

| Concepto | Código | Destino | Valida |
| --- | --- | --- | --- |
| Bono Puntualidad y Disciplina | BONO_PUNTUALIDAD | Puntualidad y Disciplina | Automático al cierre |
| Detección de Error de Pago | BONO_DETECCION_ERROR_PAGO | Auditoría de Pagos | Gerencia |
| Operación Extra | BONO_OPERACION_EXTRA | Auditoría de Pagos | Gerencia |
| Propuesta de Innovación | BONO_INNOVACION | Propuesta de Innovación | Gerencia |
| Referido | COMISION_REFERIDO | Referidos | Administración |
| Tardanza | PENALIDAD_TARDANZA | Asistencia | Automático |
| Error con Solución | FAC_ERROR_SOLUCION | Incidencias del equipo | Gerencia |
| Error sin Solución | FAC_ERROR_SIN_SOLUCION | Incidencias del equipo | Gerencia |
| Falta de Uniforme Completo | FAC_UNIFORME | Incidencias del equipo | Jefe |
| Indisciplina Recurrente Activa | FAC_INDISCIPLINA | Incidencias del equipo | Jefe |

Nota: para Uniforme e Indisciplina, Facturación ve solo lectura en Incidencias del equipo; la vista por concepto (`?concepto=`) no está en su menú.
