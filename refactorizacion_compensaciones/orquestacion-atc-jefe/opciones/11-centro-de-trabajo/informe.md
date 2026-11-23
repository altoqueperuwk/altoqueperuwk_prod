# Informe · Centro de Trabajo

Fecha: 18/11/2026  
Ruta: `/compensaciones/resumen?vista=centro`  
Perfiles: Atención al Cliente y Jefe de Sede.

## Barrido antes → después

- Panel en capas → `CompensacionPanel` estándar con franja `bg-secondary`, línea separadora y cuerpo `bg-primary`.
- Destinos mezclados con accesos heredados → intersección estricta entre rutas asignadas por servidor y política del perfil.
- Jefatura → las tres capturas independientes permanecen como opciones; la ruta legado de incidencias no agrega una cuarta tarjeta.
- Orden → Dashboard primero y Asistencia después cuando ambos están autorizados.
- Búsqueda → placeholder corto y directo (`Buscar opción`) sin etiqueta redundante.

## Checklist visual §9

| Punto | Resultado |
|---|---|
| 1. Cabeceras con línea | ✔ `CompensacionPanel` estándar en Opciones Disponibles |
| 2. Encabezado e información | N/A: Centro de Trabajo solo presenta accesos; no hay regla económica trazable que requiera modal informativo |
| 3. KPI | N/A: esta vista es un catálogo de accesos |
| 4. Formulario inline | N/A: no registra datos |
| 5. Filtros | N/A: solo búsqueda local de opciones |
| 6. DataTable | N/A: la salida es una cuadrícula de tarjetas, no una tabla |
| 7. Estados | N/A: no se muestran estados de negocio |
| 8. Identidad marino/dorado | ✔ tokens semánticos y acentos de marca |
| 9. Modales | N/A: no se abren modales |

## Criterio de terminado

- Identidad: ✔ (revisado en ATC local).
- Estados, vocabulario, servicio, tabla, modales y KPI: N/A por ser accesos rápidos.
- Avisos: ✔ `AlertMessage` para navegación; no hay cajas de error propias.
- Filtros: N/A; búsqueda local con `aria-label`.
- Responsive: ✖ capturas ATC/Jefe/Admin claro/oscuro persistidas y normalizadas; el viewport CUA real fue 1166 px.
- Permisos: ✔ pruebas de política y componente; el Centro solo muestra rutas asignadas y autorizadas. El guard de `/resumen` mantiene la autorización independiente del menú.

## Verificación

- `npx tsc -p tsconfig.app.json --noEmit --pretty false`: ✔
- Suite dirigida Centro/Navegación/Políticas/Admin: **58/58 pruebas correctas**, incluida la matriz de 13 opciones autorizadas para Jefatura.
- Navegador: ATC, Jefe y Admin abrieron `/compensaciones/resumen?vista=centro`; se conservaron sus catálogos y alcances. No se alteraron cálculos, permisos de servidor ni `/operaciones/*`.
- Capturas: [ATC claro](atc-1280-claro-final.png), [ATC oscuro](atc-1280-oscuro-final.png), [Jefe claro](jefe-1280-claro-final.png), [Jefe oscuro](jefe-1280-oscuro-final.png), [Admin claro](admin-1280-claro-final.png), [Admin oscuro](admin-1280-oscuro-final.png). La opción permanece 🔄 por viewport nativo pendiente.
