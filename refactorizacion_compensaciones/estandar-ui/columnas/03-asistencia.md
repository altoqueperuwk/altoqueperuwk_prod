# 03 · Asistencia

Ruta: `/compensaciones/asistencia`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `asistencia/asistencia-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Fecha | `fecha` | Fecha | ya es común |
| Persona | `persona` | **Colaborador** | G2 |
| Sede | `sede` | Sede | ya es común |
| Entrada | `entrada` | Entrada | ya es común |
| Estado entrada | `estado_entrada` | Estado entrada | ya es común |
| Salida | `salida` | Salida | ya es común |
| Estado salida | `estado_salida` | Estado salida | ya es común |
| Tardanza | `tardanza` | **Min. tarde** | G25 |
| Min. extra | `extras` | Min. extra | ya es común |
| Estado del día | `estado` | Estado del día | ya es común |

## `asistencia/asistencia-solicitudes-table.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Fecha | `fecha` | Fecha | ya es común |
| Persona | `persona` | **Colaborador** | G2 |
| Solicitado por | `solicitante` | **Registrado por** | G3 |
| Actual | `actual` | Actual | ya es común |
| Cambio pedido | `cambio` | Cambio pedido | ya es común |
| Motivo | `motivo` | Motivo | ya es común |
| Estado | `estado` | Estado | ya es común |
| Resultado de Revisión | `resolucion` | **Respuesta** | G19 |

## `asistencia/asistencia-status-badge.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Archivo | `archivo` | Archivo | ya es común |
| Estado | `estado` | Estado | ya es común |
| Confirmado | `confirmado` | **Fecha de confirmación** | G7 |

