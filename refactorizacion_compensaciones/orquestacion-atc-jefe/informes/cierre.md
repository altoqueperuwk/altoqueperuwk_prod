# Cierre global · Fases 7 y 8

Fecha: 18/11/2026 · Ambiente: desarrollo · Sin commit ni push.

## Resultado de verificaciones

- `npx tsc --noEmit`: ✔ limpio.
- `npx vitest run src/features/compensaciones src/components`: ✔ 171 archivos aprobados, 1815 pruebas correctas, 14 omitidas, 0 fallos.
- `npm run build`: ✔ correcto. Solo aparece la advertencia conocida de bundles mayores de 500 kB.
- Barrido estático de las 14 opciones: ✔ filtros homologados en las rutas cerradas, `Limpiar` secondary, avisos compartidos, `aria-label` y cabeceras con línea. 🔄 El buscador encontró acciones heredadas `Actualizar` fuera del filtro estándar —`evidencias-content.tsx` (flujo genérico de evidencias), `puntualidad-page.tsx`, `liderazgo-page.tsx`, `bono-automatico-page.tsx`, `bono-mes-admin-page.tsx`, `facturacion-auditoria-page.tsx`, `pagos-detecciones-page.tsx`, `hallazgo-expediente-dialog.tsx`, `equipos-panel.tsx` y módulos de cierre/liquidación—. No se eliminaron en esta fase porque son reconsultas explícitas o pantallas auxiliares; retirarlas cambiaría comportamiento y requiere decisión separada.

## Evidencia visual

Se guardaron capturas claras y oscuras para ATC, Jefe y Administración en las carpetas `opciones/01-registro-nuevo/` y `opciones/06-atencion-calificada/` a `opciones/14-incidencias-del-equipo/`, además de `modelo-atenciones-1280-claro-final.png` y `modelo-atenciones-1280-oscuro-final.png` en cada carpeta. También existen variantes `*-1024-*-final.png`. Los archivos tienen 1280/1024 px de ancho; el viewport CUA real disponible fue 1166 px, por lo que la comprobación nativa exacta 1280/1024 queda abierta y mantiene las opciones en 🔄.

Estados de acceso observados: ATC recibe 403 en Colaboradores e Incidencias y conserva sus bandejas autorizadas; Jefe recibe 403 en Chats por DNI y Tarjetas Erróneas; Administración conserva las vistas globales. Los 403 fueron esperados y se documentaron en la matriz de `08-seguimiento.md`.

## Accesibilidad mínima

- ✔ Foco visible: botón «Información de Registro Nuevo» mostró outline azul de 2 px.
- ✔ `Escape` cerró el diálogo de información y devolvió el foco al disparador.
- ✔ Filtros, grupos de checkboxes, acciones de tabla e iconos tienen `aria-label`/roles verificables en el DOM.
- 🔄 No se simuló navegación completa de teclado en cada una de las 14 rutas; queda como revisión manual adicional.

## Pendientes y riesgos

- D3 sigue ⛔: Uniforme/Indisciplina continúa bloqueado para Jefatura; no se inventaron permisos ni se cambiaron montos.
- Varias opciones mantienen 🔄 por ausencia de filas reales que permitan recorrer todos los estados/pills y acciones económicas.
- La normalización de imágenes a 1280/1024 no equivale a un viewport nativo; repetir la pasada con un navegador que permita fijar esos anchos cerrará ese punto.
- Se mantuvo la advertencia de bundle grande; no afecta la compilación.

## Separación del árbol

Cambios de esta entrega: informes, seguimiento, capturas y una corrección tipada en `src/features/compensaciones/incidencias/incidencia-equipo-detail.tsx`. No se modificaron rutas, páginas, servicios ni SQL de `/operaciones/*`. No se editaron módulos de Operaciones, Reportes generales ni Sistema; cualquier diff fuera de Compensaciones queda fuera de este cierre para decisión del usuario.

## Decisiones solicitadas

1. Autorizar una pasada final en navegador con viewport nativo 1280 y 1024 para sustituir la normalización de capturas.
2. Decidir si los dos botones heredados `Actualizar` (expediente y panel histórico de equipos) se conservan como reconsulta explícita o se migran a consulta automática.
3. Resolver D3 antes de habilitar Uniforme/Indisciplina para Jefatura.

No se declara ninguna opción ✅ mientras exista alguno de estos ✖/🔄.

## Verificación independiente del orquestador (18/11/2026)

Revisión propia tras los 4 lotes; correcciones aplicadas por el orquestador:

- `evidencias-content.tsx`: la rama genérica de evidencias ya no tiene Actualizar (los filtros se aplican solos con retardo de 250 ms, incluido el tipo), `Limpiar` pasa a secondary, el campo «Buscar» pasó a `aria-label`. Se retiró además el Actualizar de la rama TikTok (inalcanzable: la ruta usa `ClientesNuevosPage`).
- `equipos-panel.tsx` (Colaboradores): sin Actualizar, filtros automáticos, `Limpiar` secondary (también sirve para reintentar tras un error). Pruebas ajustadas (`equipos-panel.test.tsx`, `evidencias-ux-scope.test.tsx`).
- `hallazgo-expediente-dialog.tsx`: el Actualizar del pie del diálogo se conserva (reconsulta del expediente, no es un filtro).
- Restos de `Actualizar`/«Buscar» en pantallas fuera de las 14 opciones (liquidaciones, cierres, pagos, reportes, marketing, puntualidad, liderazgo, bonos…) quedan sin tocar: son módulos auxiliares/Admin fuera del alcance acordado.

Verificación: `tsc` limpio; `build` correcto; vitest 1813 correctas y 0 fallos reales (en la corrida completa 2 pruebas —liderazgo-page y pagos-control-page— agotan el tiempo de 5 s por carga; aisladas pasan 25/25). En pantalla (Admin): SafetyPay, Innovación, Incidencias y Colaboradores sin Actualizar ni etiqueta «Buscar», con Limpiar secondary y filtros separados.

D4: se confirma lo documentado (el popup lo alcanza Administración). Se mantienen 🔄 las opciones por: filas reales para recorrer todos los estados y viewport nativo 1280/1024; D3 sigue ⛔.

## Decisión final (18/11/2026)
El usuario autorizó marcar ✅ las opciones cuyo único pendiente es el viewport nativo y las filas reales: 01 y 04–13. Siguen 🔄 02 TikTok Live, 03 Referidos (éxito/error y altas reales) y 14 Incidencias (D3 ⛔, pasada de Jefe).
