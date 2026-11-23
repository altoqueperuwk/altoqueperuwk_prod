# 13 · Puntualidad, Tardanza, Liderazgo, Bono automático y Calidad diaria

Ruta: `/compensaciones/otros-bonos/*`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `evidencias/puntualidad-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Colaborador | `nombre` | Colaborador | ya es común |
| Sede | `sede` | Sede | ya es común |
| Horario | `horarios` | Horario | ya es común |
| Tardanzas | `tardanzas` | Tardanzas | ya es común |
| Minutos tarde | `minutos_tarde` | **Min. tarde** | G25 |
| Salida anticipada | `minutos_salida_anticipada` | Salida anticipada | ya es común |
| Bono puntualidad | `importe` | **Monto** | G12 |
| Estado | `estado` | Estado | ya es común |

## `evidencias/tardanza-personal-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Fecha | `fecha` | Fecha | ya es común |
| Entrada programada | `entrada_programada` | Entrada programada | ya es común |
| Entrada registrada | `entrada_real` | **Entrada** | G24 |
| Minutos de tardanza | `minutos` | **Min. tarde** | G25 |

## `evidencias/liderazgo-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Colaborador | `nombre` | Colaborador | ya es común |
| Puntualidad y Disciplina | `bono_puntualidad` | Puntualidad y Disciplina | ya es común |
| Estado | `estado` | Estado | ya es común |
| Aporte a Liderazgo | `aporte` | **Monto** | G12 |
| Motivo del Resultado | `motivo` | **Motivo** | G21 |

## `evidencias/bono-automatico-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Fecha | `fechaEvento` | Fecha | ya es común |
| Estado | `estado` | Estado | ya es común |
| Monto aprobado | `importeAprobado` | **Monto** | G12 |

## `evidencias/calidad-diaria-panel.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Colaborador | `nombre` | Colaborador | ya es común |
| Sede | `sede` | Sede | ya es común |
| Mensajes | `mensajes` | Mensajes | ya es común |
| Respuestas | `respuestas` | Respuestas | ya es común |
| Calidad | `calidad_conforme` | Calidad | ya es común |
| Resultado Diario | `cumple` | Resultado Diario | ya es común |
| Sustento | `notas` | **Notas** | G22 |

## `pancake-adjudicacion/pancake-adjudicacion-panel.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Colaborador | `nombre` | Colaborador | ya es común |
| Pancake | `atenciones` | Pancake | ya es común |
| Calificaciones | `calificaciones` | Calificaciones | ya es común |
| Presenciales | `presenciales` | Presenciales | ya es común |
| Elegibilidad | `puntualidad` | **Estado** | G17 |
| Posición | `puesto` | Posición | ya es común |

