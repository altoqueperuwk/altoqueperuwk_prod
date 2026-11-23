# 15 · Control de Pagos

Ruta: `/compensaciones/resumen?vista=control-pagos`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `pagos/pagos-control-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| DNI | `dni` | DNI | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Operación | `codigo` | Operación | ya es común |
| Monto Operado | `monto` | **Monto efectivizado** | G14 |
| Fecha de Pago | `fecha` | **Fecha de pago** |  |
| Límite | `limite` | **Vence** | G9 |
| Cierre | `cierre_estado` | **Fecha de cierre** | G7 |
| Voucher | `voucher_estado` | Voucher | ya es común |
| Concepto | `concepto` | Concepto | ya es común |
| Fecha | `fecha` | Fecha | ya es común |
| Detalle | `motivo` | Detalle | ya es común |
| Estado de Incidencia | `estado` | **Estado** | G17 |
| Descuento | `importe` | **Monto** | G12 |

