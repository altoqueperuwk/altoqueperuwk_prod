# 17 · Reportes

Ruta: `/compensaciones/reportes`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `reportes/reportes-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Reporte | `type` | Reporte | ya es común |
| Formato | `format` | Formato | ya es común |
| Archivo | `file` | Archivo | ya es común |
| Registros | `rows` | Registros | ya es común |
| Estado | `status` | Estado | ya es común |
| Generado | `date` | **Fecha de generación** | G7 |
| Colaborador | `colaborador_nombre` | Colaborador | ya es común |
| Documento | `colaborador_documento` | **DNI** | G1 |
| Sede | `sucursal_nombre` | Sede | ya es común |
| Sueldo | `total_sueldo` | Sueldo | ya es común |
| Bonos | `total_bonos` | Bonos | ya es común |
| Bonos por Comisión | `total_comisiones` | Bonos por Comisión | ya es común |
| Penalidades | `total_descuentos` | Penalidades | ya es común |
| Total | `total_pagar` | **Total a pagar** | G16 |
| Pagado | `total_pagado` | Pagado | ya es común |
| Pendiente | `total_pendiente` | **Saldo pendiente** | G16 |
| Colaboradores | `total_colaboradores` | Colaboradores | ya es común |
| Código | `concepto_codigo` | Código | ya es común |
| Concepto | `concepto_nombre` | Concepto | ya es común |
| Categoría | `categoria` | Categoría | ya es común |
| Naturaleza | `naturaleza` | **Tipo** | G11 |
| Líneas | `total_lineas` | Líneas | ya es común |
| Monto | `importe_total` | Monto | ya es común |
| Días pagables | `dias_pagables` | Días pagables | ya es común |
| Completos | `dias_completos` | Completos | ya es común |
| Con tardanza | `dias_con_tardanza` | Con tardanza | ya es común |
| Min. tardanza | `minutos_tardanza` | **Min. tarde** | G25 |
| Min. extra | `minutos_extra` | Min. extra | ya es común |
| Incompletos | `dias_incompletos` | Incompletos | ya es común |
| Registrados | `clientes_registrados` | Registrados | ya es común |
| Convertidos | `clientes_convertidos_7_dias` | Convertidos | ya es común |
| Conversión | `porcentaje_conversion_7_dias` | Conversión | ya es común |
| Operaciones | `operaciones_pagadas_atribuidas` | Operaciones | ya es común |
| Calificaciones | `calificaciones_aprobadas` | Calificaciones | ya es común |
| Movimiento | `tipo_movimiento` | Movimiento | ya es común |
| Componente | `componente` | Componente | ya es común |
| Monto neto | `monto_neto` | Monto neto | ya es común |
| Fecha | `fecha_pago` | Fecha | ya es común |
| Medio | `medio_pago` | Medio | ya es común |
| Referencia | `referencia` | Referencia | ya es común |
| Sueldo bruto | `total_sueldo_bruto` | Sueldo bruto | ya es común |
| Total a pagar | `total_pagar` | Total a pagar | ya es común |
| Total pagado | `total_pagado` | Total pagado | ya es común |
| Saldo pendiente | `total_pendiente` | Saldo pendiente | ya es común |

## `reportes/reportes-portada.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Colaborador | `colaborador_nombre` | Colaborador | ya es común |
| Sede | `sucursal_nombre` | Sede | ya es común |
| Registrados | `clientes_registrados` | Registrados | ya es común |
| Efectivizados | `clientes_convertidos_7_dias` | Efectivizados | ya es común |
| Efectivización | `porcentaje_conversion_7_dias` | Efectivización | ya es común |
| Operaciones pagadas | `operaciones_pagadas_atribuidas` | Operaciones pagadas | ya es común |
| Calificaciones | `calificaciones_aprobadas` | Calificaciones | ya es común |
| Colaboradores | `total_colaboradores` | Colaboradores | ya es común |
| Sueldo bruto | `total_sueldo` | Sueldo bruto | ya es común |
| Bonos | `total_bonos` | Bonos | ya es común |
| Bonos por Comisión | `total_comisiones` | Bonos por Comisión | ya es común |
| Penalidades | `total_descuentos` | Penalidades | ya es común |
| Total a pagar | `total_pagar` | Total a pagar | ya es común |

