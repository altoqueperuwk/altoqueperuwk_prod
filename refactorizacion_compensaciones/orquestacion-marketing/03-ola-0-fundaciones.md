# 03 · Ola 0 · Fundaciones (orquestador)

Antes de lanzar carriles. Todo en `src/features/compensaciones/`.

| Id | Tarea | Verificable |
| --- | --- | --- |
| O0-1 | Snapshots `informes/estado-inicial.txt` (`git status --short`) y `diff-inicial.txt` (`git diff --stat`) | Existen; sirven para limitar Prettier a archivos nuevos |
| O0-2 | `shared/marketing-route-policy.ts`: agregar `otros-bonos/bono_puntualidad` e `incidencias`; quitar `mis-bonos-descuentos`; actualizar su test | Test verde; `mis-bonos-descuentos` ya no figura en la política |
| O0-3 | Guarda: la redirección de `mis-bonos-descuentos` al Dashboard debe ir **antes** del 403 también para Marketing (`!redirect &&`), como se hizo con Pagos; prueba en `compensacion-route-guard.test.tsx` | Con Marketing, la ruta retirada redirige a `/compensaciones/resumen` |
| O0-4 | `shared/compensacion-origen.ts`: agregar los 5 conceptos. `BONO_VIDEO_VIRAL` → Video Viral (`otros-bonos/video_viral`); `BONO_RECUPERACION` → Recuperación (`otros-bonos/recuperacion_cliente`; valida: Jefe de Tienda); `COMISION_ALERTA_TEMPRANA` → Alerta Temprana (`otros-bonos/alerta_temprana`; valida: Jefe de Tienda); `MKT_UNIFORME` y `MKT_INDISCIPLINA` → Incidencias (`/compensaciones/incidencias`, sin `?concepto=`). Reglas del Esquema 12. Actualizar la prueba que hoy espera `null` para `MKT_UNIFORME` y `BONO_VIDEO_VIRAL` y agregar prueba "los 9 conceptos de rol 6 tienen Origen con ruta" | Test del mapa en verde |
| O0-5 | Menú y Centro de Trabajo: `marketingConceptMenus` con Puntualidad e Incidencias; etiqueta de Incidencias = "Incidencias" (no "del equipo"); la entrada única "Campañas de Marketing" queda como dos entradas Video Viral y Recuperación (la decisión de dónde se separa el menú: [09](09-decisiones.md) D-2). Revisar `compensacion-destinos.ts` (hoy oculta Recuperación si Video Viral está asignado: ya no debe ocurrir para Marketing) | Menú de Marketing = [00](00-alcance-y-contrato.md) §2 |
| O0-6 | `npx tsc --noEmit -p tsconfig.app.json` y `npx vitest run src/features/compensaciones/shared` en verde; marcar Ola 0 en [08](08-seguimiento.md) | Tablero |

Salida: carriles desbloqueados.
