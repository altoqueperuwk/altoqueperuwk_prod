# 12 · Auditoría activa y Detecciones de Pagos

Ruta: `/compensaciones/auditoria-activa`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `evidencias/facturacion-auditoria-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| DNI | `dni` | DNI | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Reportante | `beneficiario` | **Registrado por** | G3 |
| Reporte | `tipo` | Reporte | ya es común |
| Fecha | `fecha_evento` | Fecha | ya es común |
| Estado Bono | `estado_evento` | **Estado** | G17 |
| Estado Operación | `operacion` | **Estado de operación** | G18 |
| Operación | `codigo_operacion` | Operación | ya es común |
| Monto Operado | `monto_operacion` | **Monto efectivizado** | G14 |
| Recompensa | `importe_aprobado` | **Monto** | G12 |

## `evidencias/pagos-detecciones-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| DNI | `dni` | DNI | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Operación | `codigo` | Operación | ya es común |
| Registro | `fecha` | **Fecha de registro** | G7 |
| Detalle | `detalle` | Detalle | ya es común |
| Estado | `estado` | Estado | ya es común |
| Comisión | `comision` | **Monto** | G12 |

