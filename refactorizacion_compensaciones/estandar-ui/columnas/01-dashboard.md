# 01 · Dashboard (Resumen)

Ruta: `/compensaciones/resumen`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `bonos-descuentos/bonos-descuentos-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Criterio de Origen | `concepto_origen` | **Concepto** | G10 |
| DNI | `documento` | DNI | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Fecha | `fecha` | Fecha | ya es común |
| Detalle | `descripcion` | Detalle | ya es común |
| Operación | `operacion` | Operación | ya es común |
| Estado | `estado` | Estado | ya es común |
| Monto | `importe` | Monto | ya es común |
| Concepto | `concepto_nombre` | Concepto | ya es común |
| Tipo | `tipo` | Tipo | ya es común |
| Acción | `acciones` | **Acciones** | G27 |
| Periodo | `periodo` | Periodo | ya es común |
| Concepto | `concepto` | Concepto | ya es común |
| Cantidad | `cantidad` | Cantidad | ya es común |
| Pendientes | `pendientes` | Pendientes | ya es común |
| Estado del Resumen | `estado_agregado` | **Estado** | G17 |
| Detalle | `detalle` | Detalle | ya es común |

## `bonos-descuentos/tardanza-detail.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Fecha | `fecha` | Fecha | ya es común |
| Entrada Programada | `entrada_programada` | **Entrada programada** |  |
| Entrada Real | `entrada_real` | **Entrada** | G24 |
| Tardanza | `minutos_tardanza` | **Min. tarde** | G25 |
| Pen. por Min. Tarde | `tarifa` | **Penalidad por minuto** | G26 |
| Descuento | `importe` | **Monto** | G12 |

## `resumen/compensaciones-resumen-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Período | `nombre` | **Periodo** | G8 |
| Estado | `estadoPeriodo` | Estado | ya es común |
| Cálculo | `numeroCalculo` | Cálculo | ya es común |
| Liquidaciones | `totalLiquidaciones` | Liquidaciones | ya es común |
| Pendientes | `liquidacionesPendientes` | Pendientes | ya es común |
| Total | `totalPagar` | **Total a pagar** | G16 |
| Pagado | `totalPagado` | Pagado | ya es común |

## `resumen/jefatura-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Concepto | `concepto` | Concepto | ya es común |
| Tipo | `tipo` | Tipo | ya es común |
| Referencia Configurada | `referencia` | **Tarifa** | G15 |
| Flujo | `flujo` | Flujo | ya es común |
| Opción | `route` | **Concepto** | G10 |

## `resumen/facturacion-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Concepto | `concepto` | Concepto | ya es común |
| Tipo | `tipo` | Tipo | ya es común |
| Referencia Configurada | `referencia` | **Tarifa** | G15 |
| Flujo | `flujo` | Flujo | ya es común |
| Opción | `route` | **Concepto** | G10 |

## `administracion/admin-dashboard-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Tipo | `tipo` | Tipo | ya es común |
| Rol | `rol` | Rol | ya es común |
| Sede | `sede` | Sede | ya es común |
| Pendientes | `pendientes` | Pendientes | ya es común |
| Otro Revisor | `otro_revisor` | Otro Revisor | ya es común |

