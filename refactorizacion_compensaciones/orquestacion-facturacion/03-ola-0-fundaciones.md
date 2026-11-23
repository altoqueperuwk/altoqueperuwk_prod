# 03 · Ola 0 · Fundaciones (orquestador)

Objetivo: dejar lo compartido listo para que los carriles trabajen sin tocarlo. Una sesión corta. Cada punto es una tarea con criterio de verificación.

| # | Tarea | Archivos | Criterio |
| --- | --- | --- | --- |
| O0-1 | Foto inicial: `git status --short > estado-inicial.txt`, `git diff --stat > diff-inicial.txt` | `orquestacion-facturacion/` | Archivos creados |
| O0-2 | **Política de rutas:** quitar `mis-bonos-descuentos` y `evidencias` de `facturacionRoutes`. Se conserva `colaboradores` | `shared/facturacion-route-policy.ts` y su test | Test: ambas rutas denegadas; las demás siguen permitidas; `/sistema/*` sigue denegado |
| O0-3 | **Redirección:** que `/compensaciones/mis-bonos-descuentos` lleve a Resumen también para Facturación (como ya hace `advisorRouteRedirect` con asesores). Verificar `evidencias`: URL directa denegada | `shared/atc-route-policy.ts` o la guarda de rutas correspondiente | Navegar a la URL como Facturación no muestra la pantalla |
| O0-4 | **Mapa de Origen:** agregar los 10 conceptos de Facturación (matriz 01) con módulo, destino y regla; agregar el campo opcional `valida` y mostrarlo como ayuda del concepto ("Valida: Gerencia") junto a la regla | `shared/compensacion-origen.ts` (+ test), `bonos-descuentos/bonos-descuentos-page.tsx` | Test: cada código devuelve destino; Dashboard de Facturación muestra Origen y flecha en todas las filas con concepto del catálogo |
| O0-5 | **Eliminar vista antigua:** borrar `resumen/facturacion-page.tsx` y `facturacion-page.test.tsx`; en `compensaciones-resumen-page.tsx` quitar la rama `facturacion ? <FacturacionPage />` de `vista=responsabilidades` (la rama de Jefatura no cambia); `vista=responsabilidades` en Facturación cae en el Dashboard personal | `resumen/` | `tsc` limpio; sin referencias a `FacturacionPage` ni a `facturacionConcepts` |
| O0-6 | **Menú "Mi ficha":** en el menú de Facturación la opción `/compensaciones/colaboradores` se llama "Mi ficha"; el mismo texto en la tarjeta de Centro de Trabajo (ya dice "Consulta tu ficha de colaborador") | `shared/compensaciones-navigation.ts` (`facturacionConceptMenus`), `centro-trabajo-page.tsx` | Menú y Centro de Trabajo muestran "Mi ficha" solo para Facturación; ATC, Jefe y Admin conservan "Colaboradores" |
| O0-7 | **Ordenar el menú** con el patrón de ATC y Jefe: General, Personal, Registros, Bonos, Control | `shared/compensaciones-navigation.ts` | Orden del menú = tabla de 00 §2 |
| O0-8 | Verificación: `npx tsc --noEmit -p tsconfig.app.json` y `npx vitest run src/features/compensaciones/shared src/features/compensaciones/resumen src/features/compensaciones/centro-trabajo src/features/compensaciones/bonos-descuentos src/components` | — | Todo en verde |

## Congelación

Terminada la Ola 0, los archivos de 02 §4 quedan congelados. El orquestador anota en [08](08-seguimiento.md) la hora y el resultado de `tsc`.

## Fuera de la Ola 0

La limpieza de textos ("Importe"), estados y columnas de cada pantalla es de los carriles. La Ola 0 no toca Auditoría de Pagos ni las páginas personales.
