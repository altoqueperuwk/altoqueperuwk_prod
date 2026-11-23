# Informe · Dashboard (Resumen)

Fecha: 18/11/2026  
Ruta: `/compensaciones/resumen`  
Perfiles revisados: Atención al Cliente, Jefe de Sede y Administración.

## Barrido antes → después

- Paneles directos/en capas → `CompensacionPanel` estándar con franja `bg-secondary`, línea separadora y cuerpo `bg-primary`.
- KPI, avance, pendientes y períodos recientes → paneles compartidos; no se recalculan importes.
- Filtros con botón Actualizar → cambios de periodo/selector aplican automáticamente; Limpiar usa `secondary` y `XClose`.
- Filtros de Dashboard/Jefe/Facturación → controles con nombre accesible, sin etiquetas visibles redundantes.
- Jefe → se conservan Liderazgo, Observaciones y Consecuencias, pestañas Resumen/Bonos/Comisiones/Penalidades y aviso Tolerancia Cero Digital.
- Administración → filtros de sede/rol/periodo alineados y sin Actualizar.

## Checklist visual (especificación §9)

| Punto | Resultado |
|---|---|
| 1. Identidad marino/dorado | ✔ CUA verificó claro y oscuro; tokens existentes conservados |
| 2. Estados con `StatusBadge` | ✔ Estados del resumen y responsabilidades mantienen el diccionario global |
| 3. Vocabulario global | ✔ No se agregaron columnas ni textos económicos nuevos |
| 4. Servicio normalizado | N/A: Dashboard no muestra operaciones por servicio |
| 5. Avisos por centro único | ✔ Avisos existentes siguen `AlertMessage`/`useAlert` |
| 6. DataTable y cabecera fija | ✔ DataTable compartido, compacto y con scroll interno |
| 7. Filtros estándar | ✔ Periodo mensual, filtros separados, sin Actualizar, Limpiar secondary |
| 8. Modales de información | N/A: esta vista solo abre detalle existente de expediente |
| 9. KPI/paneles | ✔ Panel estándar aplicado a KPI, avance, pendientes y responsabilidades |

## Criterio de terminado

1. Identidad: ✔  2. Estados: ✔  3. Vocabulario: ✔  4. Servicio: N/A (sin servicio por fila)  
5. Avisos: ✔  6. DataTable: ✔  7. Filtros: ✔  8. Modales: N/A  
9. KPI: ✔  10. Responsive 1280/1024 claro/oscuro: ✖ (capturas por perfil guardadas y normalizadas; el viewport CUA real fue 1166 px)  
11. Permisos por perfil: ✔ (ATC, Jefe y Administración revisados; cada perfil conserva su alcance y acciones del servidor).

## Verificación

- `npx tsc -p tsconfig.app.json --noEmit`: ✔
- Suite dirigida de Dashboard/resumen, bonos y Administración: **73/73 pruebas correctas**.
- La corrida global de `src/features/compensaciones` superó el tiempo del lote; durante la salida parcial reaparecieron fallos ya conocidos en `actividad-session`, `bandejas-operativas` y `referido-bcp`. No se atribuyen a este cambio.
- No hubo cambios SQL, cálculos, cifras, permisos ni `/operaciones/*`.

## Capturas

Capturas guardadas: [ATC claro](atc-1280-claro-final.png), [ATC oscuro](atc-1280-oscuro-final.png), [Jefe claro](jefe-1280-claro-final.png), [Jefe oscuro](jefe-1280-oscuro-final.png), [Admin claro](admin-1280-claro-final.png), [Admin oscuro](admin-1280-oscuro-final.png). Los archivos 1280/1024 fueron normalizados desde viewport CUA 1166 px; la opción permanece 🔄.
