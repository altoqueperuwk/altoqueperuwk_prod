# Informe · Incidencias del equipo

## Resultado

La ruta `/compensaciones/incidencias` concentra los hallazgos de Mal Flujo SafetyPay, Conversación al Aire y Error en Registro o Código. El formulario de Jefatura conserva los siete tipos existentes, adjunta operaciones por DNI/código y no modifica montos, cálculos ni reglas. Uniforme e Indisciplina siguen sujetos al bloqueo D3; no se habilitaron rutas por concepto.

## Barrido antes → después

- Formulario: panel estándar con franja, línea separadora y `Registrar Incidencia`; los detalles CAZA se muestran como checkboxes visibles, con máximo dos filas por columna.
- Filtros: DNI, colaborador, código, estado, Desde, Hasta, Periodo y dirección; consulta automática, sin `Actualizar`; `Limpiar` usa secondary.
- Tabla: `CompensacionDataTable`, celdas con salto de línea, pills semánticos y cabecera fija dentro del scroll.
- Navegación: las tres rutas antiguas redirigen a `/compensaciones/incidencias` y dejaron de aparecer en menú, Centro de Trabajo y política de Jefe.
- Archivos congelados: `incidencia-popup.tsx`, `incidencia-detail-modal.tsx` y la pantalla administrativa antigua no se reescribieron; quedan documentados en el pedido D4.

## Checklist

| Criterio                                         | Resultado                                                                       |
| ------------------------------------------------ | ------------------------------------------------------------------------------- |
| Paneles con cabecera/línea                       | ✔                                                                               |
| KPI y estados semánticos                         | ✔                                                                               |
| Formulario y acciones                            | ✔                                                                               |
| Filtros separados y periodo mensual              | ✔                                                                               |
| DataTable, paginación y cabecera fija            | ✔                                                                               |
| Avisos por `useAlert`                            | ✔                                                                               |
| Modales con cierre y sin evidencia obligatoria   | ✔                                                                               |
| Montos, permisos y reglas sin cambios            | ✔                                                                               |
| D3 Uniforme/Indisciplina bloqueado               | ✔                                                                               |
| D4 división de archivos heredados                | N/A — pedido separado; son componentes congelados fuera del alcance seguro      |
| Capturas PNG persistentes a 1280 px claro/oscuro | ✖ — capturas ATC 403, Jefe y Admin guardadas y normalizadas; viewport CUA real 1166 px |

No se marca ✅ porque existe un ✖ pendiente.

## Verificación

- `npx tsc -p tsconfig.app.json --noEmit --pretty false`: correcto.
- `npx vitest run src/features/compensaciones/incidencias`: 9 archivos, 82 pruebas correctas.
- Suites de navegación y Centro de Trabajo: 4 archivos, 112 pruebas correctas.
- Navegador: Administración y Jefatura comprobadas en `/compensaciones/incidencias`; el enlace `/compensaciones/mal-flujo-safetypay` terminó en la ruta unificada. La vista mostró filtros separados, periodo, Limpiar secondary, tabla y formulario administrativo. Capturas: [Jefe claro](jefe-1280-claro-final.png), [Jefe oscuro](jefe-1280-oscuro-final.png), [Admin claro](admin-1280-claro-final.png), [Admin oscuro](admin-1280-oscuro-final.png), [ATC 403 claro](atc-1280-claro-final.png), [ATC 403 oscuro](atc-1280-oscuro-final.png).
