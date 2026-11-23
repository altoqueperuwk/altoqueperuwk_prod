# 14 · Marketing (Capturas)

Ruta: `/compensaciones/marketing`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `marketing/marketing-capturas-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| DNI | `dni` | DNI | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Fecha | `fecha` | Fecha | ya es común |
| Título | `titulo` | **Detalle** | G20 |
| Descripción | `descripcion` | **Detalle** | G20 |
| Métricas | `metricas` | **Detalle** | G20 |
| Asesor | `responsable` | **Colaborador** | G2 |
| Estado | `estado` | Estado | ya es común |
| Validación | `estado_calculo` | **Estado** | G17 |
| Comisión / Bono | `importe` | **Monto** | G12 |
| Evidencia | `evidencia` | Evidencia | ya es común |
| Resultado | `resultado` | **Estado** | G17 |

