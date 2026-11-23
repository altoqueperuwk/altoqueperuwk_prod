# 06 · Atenciones (Clientes nuevos)

Ruta: `/compensaciones/atenciones`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `atenciones/clientes-nuevos-columns.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| DNI | `documento` | DNI | ya es común |
| Cliente | `nombre` | Cliente | ya es común |
| Registro | `fecha_registro` | **Fecha de registro** | G7 |
| Vence | `vence` | Vence | ya es común |
| Canal | `canal` | Canal | ya es común |
| Operación | `operacion` | Operación | ya es común |
| Monto efectivizado | `monto` | Monto efectivizado | ya es común |
| Estado operación | `estado_operacion` | **Estado de operación** | G18 |
| Comisión | `ganancia` | **Monto** | G12 |
| Registrado por | `registrado_por` | Registrado por | ya es común |
| Aprobación | `estado_aprobacion` | **Estado** | G17 |

