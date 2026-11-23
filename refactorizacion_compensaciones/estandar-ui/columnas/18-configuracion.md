# 18 · Configuración

Ruta: `/compensaciones/configuracion`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `configuracion/configuracion-operativa.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Cargo | — | Cargo | ya es común |
| Tolerancia de tardanza | — | Tolerancia de tardanza | ya es común |
| Nota | — | **Notas** | G22 |
| Concepto | — | Concepto | ya es común |
| Monto / porcentaje | — | **Valor** | G15 |
| Penalidad | — | **Concepto** | G10 |
| Monto | — | **Valor** | G15 |
| Descripción | — | **Detalle** | G20 |

