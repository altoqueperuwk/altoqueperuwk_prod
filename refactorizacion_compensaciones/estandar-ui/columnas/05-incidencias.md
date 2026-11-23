# 05 · Incidencias

Ruta: `/compensaciones/incidencias`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `incidencias/incidencia-columns.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Motivo | `motivo` | Motivo | ya es común |
| Enviado por | `reportante` | **Registrado por** | G3 |
| Tarifa de Referencia | `descuento` | **Tarifa** | G15 |
| Descuento aprobado | `descuentoAprobado` | **Monto** | G12 |
| Bono previsto | `bono` | **Monto previsto** | G13 |
| Estado | `estado` | Estado | ya es común |
| Fecha | `fecha` | Fecha | ya es común |

## `incidencias/incidencias-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Comisión Prevista | — | **Monto previsto** | G13 |

## `incidencias/incidencias-equipo-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Dirección | `direccion` | Dirección | ya es común |
| Colaborador | `responsable` | Colaborador | ya es común |
| Sede | `sede` | Sede | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Operación | `operaciones` | Operación | ya es común |
| Tipo | `tipo` | Tipo | ya es común |
| Motivo | `motivo` | Motivo | ya es común |
| Enviado por | `enviadoPor` | **Registrado por** | G3 |
| Respuesta de la Sede | `respuesta` | **Respuesta** | G19 |
| Estado | `estado` | Estado | ya es común |
| Fecha | `fecha` | Fecha | ya es común |

## `incidencias/operaciones-adjuntar-dialog.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Tipo | `tipo` | Tipo | ya es común |
| Cód. Operación | `codigo` | **Operación** | G23 |
| Monto | `monto` | **Monto efectivizado** | G14 |
| Fecha | `fecha` | Fecha | ya es común |

## `incidencias/caza-errores-option-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Comisión Prevista | — | **Monto previsto** | G13 |

