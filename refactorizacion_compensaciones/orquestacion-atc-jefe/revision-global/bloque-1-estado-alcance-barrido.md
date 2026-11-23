# Revisión global · Bloque 1 · Estado, alcance y barrido estático (18/11/2026)

Los 3 bloques: **1** estado/alcance/barrido y pruebas · **2** revisión visual por ruta y perfil · **3** backend/SQL, riesgos y cierre.

## Resultado
- `npx tsc --noEmit`: limpio.
- Paso 0 aplicado: `CompensacionPanel` renderiza cabecera con línea por defecto; la variante en capas solo existe como `variant="layered"` y **no se usa en ninguna pantalla**. (Falta `informes/paso-0.md`.)
- Seguimiento: ninguna opción marcada ✅. Todas 🔄 por capturas o filas reales.
- Opción 01 Registro Nuevo: sin informe ni entrada en el seguimiento (no se evidenció su ejecución).
- Capturas en JPG: 02 (7), 03 (13), 04 (9), 05 (7). 06 tiene 16 según el seguimiento pero no hay imágenes en su carpeta. 07 a 14: ninguna.

## Brechas reales del barrido (los avisos de `CompensacionPanel` son falsos positivos tras el Paso 0)
| # | Brecha | Dónde |
| --- | --- | --- |
| 1 | Botón `Actualizar` | `evidencias-page.tsx:551` (opción 09 / Admin) |
| 2 | Buscador con etiqueta `Buscar` (no separado) | `evidencias-page.tsx:772`, `caza-errores-option-page.tsx:193`, `centro-trabajo-page.tsx:91` (esta es búsqueda de opciones, revisar) |
| 3 | `Limpiar` en `primary` | `evidencias-page.tsx:856` |
| 4 | Aviso viejo `role="alert"` en confirmación inline | `cuentas-deposito-dialog.tsx:46` |
| 5 | Archivos > 500 líneas | `evidencias-page.tsx` 1035, `incidencia-popup.tsx` 766, `incidencia-detail-modal.tsx` 707, `colaborador-popup.tsx` 594, `incidencias-equipo-page.tsx` 541 |
| 6 | D4 no ejecutado: `LegacyAtencionesPage` (con `Actualizar` en `atenciones-page.tsx:371`) e `incidencia-popup.tsx` siguen presentes; `incidencias-page.tsx` aún referencia el popup | `atenciones/`, `incidencias/` |

## Pruebas (`npx vitest run src/features/compensaciones src/components`)
Resultado: **8 fallos, 1816 correctas, 14 omitidas** (línea base del 17/11: 0 fallos). Repetidos por separado fallan igual: **no son timeouts**, y los informes los llamaron "ajenos"; no lo son.
| Archivo | Fallos | Causa |
| --- | --- | --- |
| `referido-bcp.test.tsx` | 6 | busca el texto `Efectivizacion · BCP`; la pantalla ya lo muestra normalizado/distinto (prueba sin actualizar) |
| `bandejas-operativas.test.tsx` | 1 | espera el botón `Actualizar` de Llamadas, eliminado a propósito por el estándar (prueba sin actualizar) |
| `actividad-session.test.tsx` | 1 | espera el botón `Actualizar` en captura de actividad (comprobar si el botón debía conservarse o la prueba actualizarse) |

## Alcance
- Cambios fuera de Compensaciones en el árbol (operaciones, reportes, sistema, providers, lib, supabase, implementacion_reportes): son tuyos o de otros trabajos; no atribuibles a este agente y no se tocan.
- `/operaciones/*`: no se revisó autoría; confirmado por ti que lo editas tú.

## Brechas a cerrar (Bloque 1)
1. Corregir las 3 pruebas rotas (8 tests).
2. Quitar `Actualizar`, `Buscar` y `Limpiar` primary en `evidencias-page.tsx` y `Buscar` en `caza-errores-option-page.tsx`.
3. Sustituir `role="alert"` de `cuentas-deposito-dialog.tsx` por el patrón de avisos.
4. Ejecutar D4 (o decidir conservar) y dividir los 5 archivos > 500 líneas.
5. Opción 01 Registro Nuevo: informe y seguimiento faltantes; `informes/paso-0.md` faltante.
6. Imágenes: faltan capturas de 01 y 06 a 14 en sus carpetas.
