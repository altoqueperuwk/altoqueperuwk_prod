# 08 · Seguimiento

Estado: ⬜ pendiente · 🔄 en curso · ✅ hecho · ⛔ bloqueado. Lo rellena el orquestador durante la ejecución.

## Ola 0 · Fundaciones

| Tarea | Estado | Notas |
| --- | --- | --- |
| O0-1 Foto inicial | ✅ | estado-inicial.txt y diff-inicial.txt |
| O0-2 Política de rutas | ✅ | Quitadas mis-bonos-descuentos y evidencias de facturacion-route-policy.ts; pruebas actualizadas |
| O0-3 Redirección de Mis Bonos / URL de Evidencias | ✅ | Mis Bonos redirige a Resumen; Evidencias da 403 (compensacion-route-guard.tsx y pruebas) |
| O0-4 Mapa de Origen y validador | ✅ | 6 conceptos nuevos en compensacion-origen.ts, campo valida y ayudaDeConcepto en la ayuda del concepto; los otros 4 ya eran compartidos |
| O0-5 Eliminar vista antigua | ✅ | Borrados facturacion-page.tsx y su prueba; Facturación siempre abre el Dashboard; nueva compensaciones-resumen-entry.test.tsx |
| O0-6 Menú "Mi ficha" | ✅ | Menú (facturacionConceptMenus) y Centro de Trabajo |
| O0-7 Orden del menú | ✅ | Ya cumplía General/Personal/Registros/Bonos/Control (definición compartida); sin cambios |
| O0-8 Verificación (tsc + pruebas) | ✅ | tsc sin errores; vitest shared, resumen, centro-trabajo, bonos-descuentos y components: 707 pasadas, 1 omitida |

## Ola 1 · Carriles

| Carril | Tarea | Estado | Notas |
| --- | --- | --- | --- |
| A | A1 Filtro de Estado | ✅ | Solo Pendiente, Aprobado, Rechazado |
| A | A2 Aprobado incluye liquidados | ✅ | El servidor filtra por igualdad exacta; el servicio pide APROBADO y LIQUIDADO y los une (sin tocar SQL) |
| A | A3 Marca de liquidación | ✅ | Columna Liquidación Sí/No; LIQUIDADO se ve como Aprobado |
| A | A4 Quitar "Estado de operación" | ✅ | La operación queda como código, servicio y Monto efectivizado |
| A | A5 Cabeceras del glosario | ✅ | DNI, Cliente, Reporte, Fecha, Estado, Liquidación, Operación, Monto efectivizado, Monto |
| A | A6 Validador | ✅ | "Valida: Gerencia" en el formulario (ambos tipos) |
| A | A7 Una acción por fila | ✅ | Un botón con tooltip y un solo modal |
| A | A8 Dividir la página | ✅ | Página 98 líneas; hook, formulario, filtros, columnas; todo < 250 |
| A | A9 Pruebas | ✅ | 27 pruebas verdes (3 archivos); Administrador cubierto con es_admin |
| B | B1 Asistencia | ✅ | |
| B | B2 Mi ficha | ✅ | |
| B | B3 Referidos | ✅ | |
| B | B4 Puntualidad | ✅ | |
| B | B5 Innovación | ✅ | |
| B | B6 Incidencias de lectura | ✅ | |
| B | B7 Estándar y pruebas | ✅ | |
| C | C1 Origen y flechas | ✅ | 8 de 10 correctas; Uniforme e Indisciplina van a ?concepto= (pedido C-1); prueba dashboard-personal.test.tsx |
| C | C2 Centro de Trabajo y accesos | ✅ | Mi ficha, Incidencias (consulta) y Puntualidad en Centro de Trabajo; resumen-personal filtra por política de Facturación |
| C | C3 Filtros del Dashboard | ✅ | Concepto sin duplicados verificado con datos simulados; Estado de Origen e "Importe" requieren pedido C-2 (archivo congelado) |
| C | C4 Pruebas | ✅ | resumen, centro-trabajo, bonos-descuentos: 90 pasadas + 3 expected-fail ligadas a pedidos |

## Ola 2 · Integración y QA

| Paso | Estado | Notas |
| --- | --- | --- |
| Verificación técnica (06 §1) | ✅ | |
| Matriz de perfiles (06 §2) | ✅ | |
| Informe de cierre | ✅ | |

## Pedidos a compartidos

| Pedido | Carril | Estado |
| --- | --- | --- |
| C-1 Origen de Uniforme/Indisciplina sin ?concepto= (compensacion-origen.ts) | C | abierto |
| C-2 Dashboard: "Importe" y estados de filtro (bonos-descuentos-page.tsx) | C | abierto |
| B-1 Cabeceras Trabajador/Asesor (incidencia-columns.tsx, no asignado) | B | abierto |

## Bloqueos y decisiones abiertas

Pendiente de confirmar: validadores de uniforme, indisciplina y referido (asumidos por analogía; no se muestran). Confirmar en navegador que la URL directa a Mis Bonos y Evidencias se comporta como se espera para Facturación.

## Compartidos congelados (19/11/2026, fin de Ola 0)

`compensacion-origen.ts`, `compensaciones-navigation.ts`, `facturacion-route-policy.ts`, `compensacion-route-guard.tsx`, `compensaciones-resumen-page.tsx` y `bonos-descuentos-page.tsx` (solo ayuda del concepto). Los carriles no los editan: crean un pedido en `pedidos/<carril>-<n>.md`.

## Pedidos atendidos (19/11/2026)

- C-1 aplicado: FAC_UNIFORME y FAC_INDISCIPLINA apuntan a `/compensaciones/incidencias`.
- C-2 punto 1 aplicado ("Monto" en lugar de "Importe" en KPI y tooltip). Punto 2 (filtro de Estado del Dashboard solo Pendiente/Aprobado/Rechazado) **abierto**: la RPC filtra por códigos de seguimiento, no por APROBADO/RECHAZADO; necesita decisión. La prueba `it.fails` sigue ligada a eso.
- B-1 aplicado: cabecera "Colaborador" en Incidencias (prueba de tablas-operativas ajustada).
- Verificación tras integrar A, B y C: `tsc` limpio; `vitest src/features/compensaciones --testTimeout=30000`: todo verde salvo el ajuste anterior; con timeout por defecto hay timeouts por carga.

## Ola 2 (19/11/2026)

Verificación técnica y matriz de perfiles hechas; ver `informes/cierre.md`. Abiertos: filtros de Estado con etiquetas repetidas (Dashboard, Referidos, Puntualidad, Innovación) y probar con datos reales.

Filtros de Estado sin etiquetas repetidas en Referidos, Puntualidad, Innovación y Dashboard (`opcionesEstado`); verificado en navegador y con pruebas. Abierto: mapeo del Dashboard a Pendiente/Aprobado/Rechazado (C-2 punto 2).

## Mapeo del Dashboard a tres estados (19/11/2026)

Decidido: agrupar por significado (Pendiente = Pendiente, En revisión, Sin operación, Operación pendiente, Provisional, En implementación; Aprobado = Cumple, Aprobado, Pago parcial, Pagado; Rechazado = No cumple, Rechazado, Anulado). El pago queda como dato en la ayuda de la celda.
- SQL `backend/backend_implementacion/139.compensaciones_dashboard_estado_grupos.sql`: `p_estado` acepta GRUPO_PENDIENTE/APROBADO/RECHAZADO. Verificado con ROLLBACK (`scripts/verificar-dashboard-estado-grupos.cjs`); **instalado en desarrollo**.
- Frontend: la tabla y el filtro del Dashboard (todos los perfiles) muestran los tres grupos; `grupoDeEstado` en `compensacion-estados.ts` espeja la función SQL. C-2 punto 2 cerrado.
