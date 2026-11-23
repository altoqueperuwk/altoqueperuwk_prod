# 10 · Referidos

Ruta: `/compensaciones/referidos`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `evidencias/referidos-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| DNI | `documento_referido_snapshot` | DNI | ya es común |
| Cliente | `nombre_referido_snapshot` | Cliente | ya es común |
| Efectivizaciones | `operaciones` | Efectivizaciones | ya es común |
| Subido por | `referente_nombre` | **Registrado por** | G3 |
| Banco | `banco` | Banco | ya es común |
| Monto Vinculado | `monto` | **Monto efectivizado** | G14 |
| Comisión referido | `importe_aprobado` | **Monto** | G12 |
| Estado | `estado_referido` | Estado | ya es común |
| Subido | `fecha_referencia` | **Fecha de registro** | G7 |
| Notas | `observacion` | Notas | ya es común |

## `evidencias/referido-historial.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Fecha | `fecha_evento` | Fecha | ya es común |
| Banco | `banco` | Banco | ya es común |
| Monto | `monto` | **Monto efectivizado** | G14 |
| Mes | `periodo_imputacion` | **Periodo** | G8 |
| Comisión | `importe_aprobado` | **Monto** | G12 |
| Estado | `estado_evento` | Estado | ya es común |

