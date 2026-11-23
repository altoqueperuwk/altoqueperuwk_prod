# 02 · Frontend: retiro y ajustes

Base: `src/`. Corte 22/11/2026, sin cambios aplicados. Los conteos salen del repositorio actual.

## 1. Se eliminan

| Ubicación | Alcance | Contenido |
| --- | --- | --- |
| `src/features/compensaciones/asistencia/` | 23 archivos (11 de prueba) | Carga de huellero, correcciones, solicitudes, revisión masiva, badges |
| `src/features/compensaciones/liquidaciones/` | 19 archivos (10 de prueba) | Liquidaciones, comprobante de sueldo, descuento personal, fecha de pago |
| `src/features/compensaciones/cierres/` | 11 archivos (5 de prueba) | Cierre mensual, detalle, popup de ajustes |
| `evidencias/puntualidad-page.tsx`, `puntualidad.service.ts` | 2 | Pantalla de Puntualidad y Disciplina |
| `evidencias/tardanza-personal-page.tsx`, `bonos-descuentos/tardanza-detail.tsx` | 2 | Vistas de tardanza |
| `evidencias/liderazgo-page.tsx`, `liderazgo.service.ts` | 2 | Bono Liderazgo |
| `colaboradores/cuenta-pago-popup.tsx`, `cuentas-deposito-dialog.tsx`, `cuentas-ficha.tsx` | 3 | Cuentas de depósito |

Se borran también las pruebas (`*.test.ts(x)`) de lo eliminado y los `*-backend.test.ts` que prueban funciones SQL retiradas (`asistencia-huellero-backend.test.ts`, `asistencia-integral-backend.test.ts`).

## 2. Se editan

| Ubicación | Qué se quita o cambia |
| --- | --- |
| `src/main.tsx` | Rutas `/compensaciones/asistencia`, `liquidaciones`, `cierres`; ruta nueva de Bonos del mes |
| `src/components/application/breadcrumb.tsx` | Etiquetas de las rutas retiradas |
| `src/components/application/sidebar-navigation.tsx` | Reglas de menú de Liquidaciones y Mis Bonos |
| `shared/compensaciones-navigation.ts` | Secciones *Personal › Asistencia*, *Bonos › Puntualidad y Disciplina / Bono Liderazgo* y *Liquidaciones*; grupo nuevo en *Gestión de Bonos* |
| `shared/compensacion-destinos.ts` | Destinos de Asistencia |
| `shared/atc-route-policy.ts`, `jefatura-route-policy.ts`, `facturacion-route-policy.ts`, `pagos-route-policy.ts`, `marketing-route-policy.ts` | Rutas `asistencia` y `otros-bonos/bono_puntualidad`; redirecciones de Puntualidad y Liderazgo en ATC |
| `shared/compensacion-origen.ts`, `compensacion-estados.ts`, `compensacion-heading.tsx` | Orígenes de Puntualidad, Tardanza y Liderazgo; `JEFE_ERROR_CUADRO` pasa de *Cierres* a *Bonos del mes* |
| `administracion/admin-destinos.ts`, `admin-dashboard*.ts(x)` | Grupo *Sueldos y Cierre*, destinos de Asistencia y Puntualidad |
| `colaboradores/colaborador-*`, `colaboradores.service.ts`, `colaboradores.types.ts` | `sueldoMensualReferencia`, `sueldoRegla`, `importes` de sueldo/puntualidad/tardanza, jornada |
| `configuracion/configuracion-operativa.tsx` | `SUELDO_BASE`, `PENALIDAD_TARDANZA`, `BONO_PUNTUALIDAD`, textos de sueldo personal |
| `reportes/*` (columnas, exportación, portada, servicio) | Sueldo, asistencia y liquidación; el reporte pasa a bonos y penalidades |
| `resumen/*` (`compensaciones-resumen*`, `jefatura-page`, `resumen-personal`, `dashboard-personal`) | Bloques de sueldo, asistencia y tardanza |
| `centro-trabajo/centro-trabajo-page.tsx` | Accesos a asistencia y puntualidad |
| `bonos-descuentos/*` | Detalle de tardanza y efecto sobre sueldo |
| `evidencias/bono-mes-admin-page.tsx`, `colaborador-mes-personal-page.tsx` | Lectura de puntualidad; el administrador confirma el requisito |
| `evidencias/bono-automatico-page.tsx`, `bono-automatico.service.ts` | Revisar: se quedan si sirven a bonos distintos de puntualidad |
| `evidencias/facturacion-auditoria-*`, `referido-review.tsx`, `pancake-adjudicacion/pancake-adjudicacion-panel.tsx` | Referencias menores a sueldo o liquidación |

## 3. Se construye

| Ubicación | Contenido |
| --- | --- |
| `src/features/compensaciones/bonos-mes/` | Página, tabla por colaborador, panel de descuentos, confirmación y servicio (detalle en [05](05-pantalla-bonos-del-mes.md)) |

## 4. Se mantiene

Atenciones, Calificaciones, Chats DNI, Referidos, Llamadas, Tarjetas, SafetyPay, Otros bonos (Innovación, TikTok, Video Viral, Recuperación, Alerta Temprana, Abandono, Colaborador del mes), Auditoría de Pagos, Incidencias, Centro de Trabajo, Control de Pagos, Mis Bonos y Penalidades (ajustado), Colaboradores (ajustado), Configuración (ajustada), Reportes (ajustado), Adjudicación Pancake y Evidencias.

## 5. Cómo se ejecuta

1. Se crea Bonos del mes (Fase 1) antes de borrar nada.
2. Se quitan rutas y menú primero: así lo retirado deja de ser alcanzable sin romper los imports.
3. Se borran carpetas y archivos con `git rm`, y se corrige lo que deje de compilar. El criterio lo da `npm run build` (TypeScript + Vite).
4. Se ajustan los archivos de la sección 2 de lo más externo (rutas, menú) a lo más interno (servicios, tipos).
5. Se corre `npm run build` y las pruebas de Compensaciones, y se revisa en el navegador cada perfil.

## 6. Verificación de este bloque

- `npm run build` sin errores de tipos ni imports huérfanos.
- Búsqueda en `src/` de `asistencia`, `liquidacion`, `cierre`, `sueldo`, `puntualidad`, `tardanza`, `liderazgo`: solo quedan menciones en textos de ayuda justificados (por ejemplo, la nota de que la puntualidad la confirma el administrador).
- Cada perfil entra a su Centro de Trabajo y ve exactamente las opciones de la hoja *Opciones entregadas*.
- Las rutas retiradas devuelven la pantalla de "no encontrada" y no quedan enlaces a ellas.
