# 11 · SafetyPay y Meta de sede

Ruta: `/compensaciones/safetypay`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `evidencias/safetypay-columns.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| DNI | `documento` | DNI | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Código cliente | `codigo_cliente` | Código cliente | ya es común |
| Tarjeta | `tarjeta` | Tarjeta | ya es común |
| Banco | `banco` | Banco | ya es común |
| Código | `codigo` | Código | ya es común |
| Monto | `monto` | **Monto efectivizado** | G14 |
| Operación | `operacion` | Operación | ya es común |
| Colaborador | `colaborador` | Colaborador | ya es común |
| Fecha | `fecha` | Fecha | ya es común |
| Estado | `estado` | Estado | ya es común |

## `evidencias/safetypay-registro.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Operación | `codigo` | Operación | ya es común |
| Documento | `documento` | **DNI** | G1 |
| Monto | `monto` | **Monto efectivizado** | G14 |
| Comunidad | `comunidad` | Comunidad | ya es común |
| Depósito | `fecha_atencion` | Depósito | ya es común |
| Estado | `estadoVisible` | Estado | ya es común |

## `evidencias/meta-sede-revision-modal.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Solicitud | `fecha_solicitud` | Solicitud | ya es común |
| Motivo | `motivo` | Motivo | ya es común |
| Estado | `estado` | Estado | ya es común |
| Respuesta | `respuesta` | Respuesta | ya es común |

