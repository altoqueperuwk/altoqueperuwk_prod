# 08 · Calificaciones (Atención calificada)

Ruta: `/compensaciones/calificaciones`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `evidencias/calificaciones-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Sede | `sede` | Sede | ya es común |
| DNI | `clienteDni` | DNI | ya es común |
| Operaciones | `operaciones` | Operaciones | ya es común |
| Acciones | `acciones` | Acciones | ya es común |

## `evidencias/calificacion-operaciones-modal.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| DNI | `dni` | DNI | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Servicio | `servicio` | Servicio | ya es común |
| Código | `codigo` | Código | ya es común |
| Fecha | `fecha` | Fecha | ya es común |
| Monto | `monto` | **Monto efectivizado** | G14 |

## `evidencias/colaborador-mes-personal-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Fecha | `fecha_atencion` | Fecha | ya es común |
| Operación | `codigo` | Operación | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Servicio | `servicio` | Servicio | ya es común |
| Estado | `resultado` | Estado | ya es común |
| Fecha | `fechaEvento` | Fecha | ya es común |
| Estrellas | `estrellas` | Estrellas | ya es común |
| DNI del cliente | `dni` | **DNI** | G1 |
| Comentario | `descripcion` | **Notas** | G22 |
| Estado | `estado` | Estado | ya es común |

## `evidencias/bono-mes-admin-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Puesto | `puesto` | **Cargo** | G6 |
| Colaborador | `nombre` | Colaborador | ya es común |
| Sede | `sede` | Sede | ya es común |
| Atenciones | `atenciones` | Atenciones | ya es común |
| Calificaciones 4–5 | `calificaciones_4_5` | Calificaciones 4–5 | ya es común |
| Min. tarde | `minutos_tarde` | Min. tarde | ya es común |
| Bono | `importe_referencia` | **Monto** | G12 |
| Estado | `resultado` | Estado | ya es común |

