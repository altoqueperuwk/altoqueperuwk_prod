# 03 · Ola 0 · Fundaciones (orquestador)

Antes de lanzar carriles. Todo en `src/features/compensaciones/`.

| Id | Tarea | Verificable |
| --- | --- | --- |
| O0-1 | Snapshots `informes/estado-inicial.txt` (`git status --short`) y `diff-inicial.txt` (`git diff --stat`) | Existen; sirven para limitar Prettier a archivos nuevos |
| O0-2 | `shared/pagos-route-policy.ts`: agregar `otros-bonos/bono_puntualidad` e `incidencias`; quitar `mis-bonos-descuentos`; actualizar su test | Test verde; Pagos abre ambas rutas, `mis-bonos-descuentos` redirige al Dashboard |
| O0-3 | Guarda: confirmar que `mis-bonos-descuentos` ya redirige a `/compensaciones/resumen` para `isPagos`; 403 para rutas denegadas | Prueba en `compensacion-route-guard` |
| O0-4 | `shared/compensacion-origen.ts`: agregar los 10 conceptos. `BONO_CUADRE_PERFECTO`, `PAG_CIERRE_INCOMPLETO`, `PAG_RETRASO_VOUCHER`, `PAG_DESCUADRE`, `PAG_ERROR_PAGO_CRITICO` → Control de Pagos (`/compensaciones/resumen?vista=control-pagos`). `BONO_DETECCION_ERROR_MANUAL` → Auditoría de Pagos (`/compensaciones/auditoria-activa`). `BONO_REPORTE_ABANDONO` → Abandono Comercial (`/compensaciones/otros-bonos/reporte_abandono`). `PAG_UNIFORME`, `PAG_INDISCIPLINA`, `PAG_ERROR_CUADRO` → Incidencias (`...incidencias`). Sin validador mostrado | Test del mapa: los 16 conceptos de rol 2 tienen Origen |
| O0-5 | Menú y Centro de Trabajo: tarjetas de Puntualidad y Disciplina e Incidencias para Pagos (etiqueta de Incidencias: ver decisión D-2) | Menú de Pagos = [00](00-alcance-y-contrato.md) §2 |
| O0-6 | `npx tsc --noEmit -p tsconfig.app.json` y `npx vitest run src/features/compensaciones/shared` en verde; marcar Ola 0 en [08](08-seguimiento.md) | Tablero |

Salida: carriles desbloqueados.
