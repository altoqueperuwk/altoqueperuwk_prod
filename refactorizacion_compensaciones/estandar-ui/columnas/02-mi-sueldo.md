# 02 · Mi sueldo / Liquidaciones

Ruta: `/compensaciones/liquidaciones`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `liquidaciones/liquidacion-columns.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Colaborador | `persona` | Colaborador | ya es común |
| Estado de pago | `estado` | Estado de pago | ya es común |
| Sueldo | `sueldo` | Sueldo | ya es común |
| Bonos | `bonos` | Bonos | ya es común |
| Bonos por Comisión | `comisiones` | Bonos por Comisión | ya es común |
| Penalidades | `descuentos` | Penalidades | ya es común |
| Total a pagar | `total` | Total a pagar | ya es común |
| Pagado | `pagado` | Pagado | ya es común |
| Saldo pendiente | `saldo` | Saldo pendiente | ya es común |

## `liquidaciones/descuento-personal-table.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Fecha | `fecha` | Fecha | ya es común |
| Motivo | `motivo` | Motivo | ya es común |
| Estado | `estado` | Estado | ya es común |
| Descuento aprobado | `importe` | **Monto** | G12 |

## `liquidaciones/comprobante-sueldo.ts`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Concepto | — | Concepto | ya es común |
| Monto | — | Monto | ya es común |
| Fecha | — | Fecha | ya es común |
| Movimiento | — | Movimiento | ya es común |
| Referencia | — | Referencia | ya es común |

