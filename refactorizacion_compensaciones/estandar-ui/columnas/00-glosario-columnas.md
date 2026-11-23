# Glosario común de cabeceras de datatable (Compensaciones)

Objetivo UI/UX: un mismo concepto se llama igual en todas las opciones, de modo que el usuario o el administrador reconozca cada columna al pasar de una pantalla a otra.

Base del levantamiento: **18 opciones, 378 cabeceras** declaradas en código (carpeta `columnas/`, un `.md` por opción). **108 cabeceras (29 %)** hoy no usan el nombre común. **Estado: aprobado y aplicado en el código (107 renombres en 40 archivos, mismas claves de datos).** Los `.md` por opción conservan el levantamiento *previo* a la aplicación (columna "Cabecera actual").

## Reglas generales

| Regla | Definición |
|---|---|
| **R1. Formato** | Mayúscula solo en la primera palabra: "Estado de pago", no "Estado De Pago". Siglas en mayúsculas (DNI, ATC). Se unifica "Periodo" sin tilde |
| **R2. Una palabra por concepto** | Un concepto tiene un único nombre; los sinónimos de la tabla siguiente quedan prohibidos |
| **R3. Vocabulario global** | Solo existen **Bono (+)** y **Penalidad (−)**. No hay columnas "Comisión" ni "Descuento" como tipo; el valor se llama **Monto** y el signo lo da **Tipo** |
| **R4. Sin abreviaturas** | Única excepción permitida: "Min." (minutos). Nada de "Pen.", "Cód." ni "Nro." |
| **R5. Un solo estado** | "Estado" muestra solo Pendiente, Aprobado o Rechazado (ver [definicion-estados-esquema-12.md](../definicion-estados-esquema-12.md)). Los estados de operación, pago y asistencia llevan su calificativo |
| **R6. Orden fijo de columnas** | Identidad (DNI, Cliente, Colaborador, Sede) → Hecho (Fecha, Concepto, Tipo, Detalle) → Importes → Estado → Acciones |

## Cabeceras comunes

### Identidad

| Cabecera | Definición | Reemplaza |
|---|---|---|
| **DNI** | Documento de identidad de la persona (cliente o colaborador) | DNI del cliente, Documento |
| **Cliente** | Nombre del cliente atendido | — |
| **Colaborador** | Trabajador de ATK al que corresponde el registro o el importe | Persona, Asesor, ATC, Usuario, Nombre completo |
| **Registrado por** | Quien cargó, solicitó, reportó o detectó el registro (no es el beneficiario) | Subido por, Reportante, Enviado por, Solicitado por, Detectado por |
| **Jefe** | Jefe a cargo del colaborador | Jefe responsable |
| **Cargo** | Puesto del colaborador | Puesto |
| **Sede** | Sede del colaborador o del registro | — |

### Tiempo

| Cabecera | Definición | Reemplaza |
|---|---|---|
| **Fecha** | Fecha del hecho principal de la fila. Se usa sola cuando la tabla tiene una única fecha | Fecha de atención, Fecha detectada |
| **Fecha de registro** | Cuándo se registró o cargó el dato | Registro, Subido, Solicitado |
| **Fecha de pago** | Cuándo se pagó | — |
| **Fecha de cierre / de confirmación / de generación** | Fecha de ese evento concreto | Cierre, Confirmado, Generado |
| **Periodo** | Mes de compensación (mes y año) | Período, Mes |
| **Desde / Hasta** | Inicio y fin de una vigencia | — |
| **Vence** | Fecha límite para actuar | Límite |

### Qué es y por qué

| Cabecera | Definición | Reemplaza |
|---|---|---|
| **Concepto** | Bono o penalidad del esquema que origina la fila (por ejemplo, Tardanza o Registro Nuevo) | Actividad, Criterio de origen, Opción |
| **Tipo** | Bono (+) o Penalidad (−). Otros "tipos" se nombran con su calificativo (Tipo de cuenta) | Naturaleza |
| **Detalle** | Descripción del hecho: qué pasó | Descripción |
| **Motivo** | Razón de una solicitud, penalidad o resultado | Motivo del resultado |
| **Notas** | Observación libre escrita por una persona | Nota, Comentario, Sustento |
| **Operación** | Código de la operación del cliente | Cód. operación |

### Importes

| Cabecera | Definición | Reemplaza |
|---|---|---|
| **Monto** | Soles que suma (Bono) o resta (Penalidad) al colaborador. Es el único nombre para el valor de un registro; el signo y el color indican si gana o pierde | Comisión, Comisión referido, Comisión / Bono, Bono, Bono puntualidad, Recompensa, Monto aprobado, Descuento, Descuento aprobado, Penalidad, Aporte a liderazgo, Monto (del colaborador) |
| **Monto previsto** | Monto estimado aún sin confirmar | Comisión prevista, Bono previsto |
| **Monto efectivizado** | Dinero de la operación del cliente (no es lo que gana el colaborador) | Monto (de operación), Monto vinculado |
| **Tarifa** | Valor de referencia configurado por concepto | Tarifa de referencia, Referencia configurada |
| **Valor** | Monto o porcentaje configurado | Monto / porcentaje |
| **Bonos / Penalidades** | Totales separados en resúmenes financieros | — |
| **Total a pagar · Pagado · Saldo pendiente** | Trío fijo de liquidación y cierre | Total, Pendiente |

### Estado y respuesta

| Cabecera | Definición | Reemplaza |
|---|---|---|
| **Estado** | Pendiente, Aprobado o Rechazado | Estado bono, Estado de incidencia, Estado del resumen, Validación, Aprobación, Resultado, Elegibilidad |
| **Estado de operación** | Situación de la operación del cliente (efectivización) | Estado operación |
| **Estado de validación** | Resultado del cálculo automático de Marketing (fuente, revisión) | Validación |
| **Estado de pago** | Situación del pago al colaborador | — |
| **Respuesta** | Texto de quien revisó y decidió | Respuesta de la sede, Resultado de revisión, Resultado (Marketing) |

### Asistencia

| Cabecera | Definición | Reemplaza |
|---|---|---|
| **Entrada programada** | Hora de entrada que corresponde por horario | Entrada Programada |
| **Entrada · Salida** | Hora marcada | Entrada real, Entrada registrada |
| **Min. tarde** | Minutos de retraso | Tardanza (minutos), Minutos tarde, Minutos de tardanza, Min. tardanza |
| **Min. extra** | Minutos trabajados fuera de horario | — |
| **Penalidad por minuto** | Tarifa por minuto de tardanza | Pen. por min. tarde |

### Otras

| Cabecera | Definición | Reemplaza |
|---|---|---|
| **Cantidad** | Conteo genérico. Los conteos de una entidad usan su nombre en plural (Colaboradores, Operaciones, Registros) | — |
| **Acciones** | Botones o enlaces de la fila, siempre la última columna | Acción, Opción |

## Excepciones aprobadas

- **Monto efectivizado**: es el dinero de la operación del cliente (SafetyPay, Calificaciones, Referidos, Incidencias, Control de Pagos). No se confunde con **Monto**, que es lo que gana o pierde el colaborador.
- **Fecha**: cuando una tabla tiene dos fechas, ambas llevan calificativo (Fecha de registro y Fecha de pago).
- Cabeceras específicas de un solo módulo (Título, Propuesta, Métricas, Banco, Servicio, Tarjeta, Código, Comunidad, Depósito, Voucher, Horario, Posición, etc.) no tienen sinónimos y se mantienen.

## Hallazgos a decidir

1. **"Comisión" como cabecera**: 5 pantallas la muestran. Pasa a **Monto** con Tipo Bono, según el vocabulario global.
2. **"Operaciones" vs "Operación"**: se mantienen distintas (conteo vs código).
3. **Columnas dinámicas de Reportes**: sus nombres vienen de configuración en `reportes-page.tsx`; ya usan Bonos, Penalidades y Total, pero "Total" pasa a "Total a pagar".
4. **Columna "Tipo"**: el Dashboard ya la muestra (Bono / Penalidad) y es el modelo a replicar en las demás pantallas con importes.

## Resumen por opción

| N.º | Opción | Cabeceras | Cambian |
|---|---|---|---|
| 01 | [Dashboard (Resumen)](01-dashboard.md) | 45 | 14 |
| 02 | [Mi sueldo / Liquidaciones](02-mi-sueldo.md) | 18 | 1 |
| 03 | [Asistencia](03-asistencia.md) | 21 | 6 |
| 04 | [Colaboradores](04-colaboradores.md) | 15 | 2 |
| 05 | [Incidencias](05-incidencias.md) | 24 | 10 |
| 06 | [Atenciones (Clientes nuevos)](06-atenciones.md) | 11 | 4 |
| 07 | [Chats por DNI](07-chats-dni.md) | 6 | 2 |
| 08 | [Calificaciones](08-calificaciones.md) | 28 | 5 |
| 09 | [Llamadas, Tarjetas, Otros y Todos los registros](09-llamadas-tarjetas-otros.md) | 17 | 9 |
| 10 | [Referidos](10-referidos.md) | 16 | 7 |
| 11 | [SafetyPay y Meta de sede](11-safetypay.md) | 21 | 3 |
| 12 | [Auditoría activa y Detecciones de Pagos](12-auditoria-activa.md) | 17 | 7 |
| 13 | [Puntualidad, Tardanza, Liderazgo y Calidad diaria](13-puntualidad-liderazgo.md) | 33 | 9 |
| 14 | [Marketing (Capturas)](14-marketing.md) | 12 | 7 |
| 15 | [Control de Pagos](15-control-pagos.md) | 13 | 6 |
| 16 | [Cierres](16-cierres.md) | 16 | 5 |
| 17 | [Reportes](17-reportes.md) | 57 | 6 |
| 18 | [Configuración](18-configuracion.md) | 8 | 5 |
| | **Total** | **378** | **108** |

## Nota de método

Las cabeceras se extrajeron del código fuente (`header:`, `<th>`, etiquetas de columnas de Reportes y columnas de importes). La columna "Clave de datos" muestra la clave más cercana en el código y puede no ser exacta cuando varias columnas comparten una definición. Quedan fuera las cabeceras que no están escritas como texto fijo en el código.
