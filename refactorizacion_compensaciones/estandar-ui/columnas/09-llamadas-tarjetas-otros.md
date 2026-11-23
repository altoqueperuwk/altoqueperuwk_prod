# 09 · Llamadas, Tarjetas erróneas, Otros bonos y Todos los registros

Ruta: `/compensaciones/llamadas · /tarjetas-erroneas · /otros-bonos · /evidencias`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `evidencias/evidencia-columns.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Fecha | `fecha` | Fecha | ya es común |
| Estado | `estado` | Estado | ya es común |
| Comisión | `importe` | **Monto** | G12 |
| Registrado por | `registradoPor` | Registrado por | ya es común |
| Actividad | `tipo` | **Concepto** | G10 |
| Estrellas | `estrellas` | Estrellas | ya es común |
| DNI | `clienteDni` | DNI | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Comisión | `cliente` | **Monto** | G12 |
| Detectado por | `cliente` | **Registrado por** | G3 |
| Fecha detectada | `cliente` | **Fecha** | G7 |

## `evidencias/evidencias-content.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| DNI | `clienteDni` | DNI | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Usuario | `colaborador` | **Colaborador** | G2 |
| Propuesta | `propuesta` | **Detalle** | G20 |
| Descripción | `notas` | **Detalle** | G20 |
| Comisión | `notas` | **Monto** | G12 |

