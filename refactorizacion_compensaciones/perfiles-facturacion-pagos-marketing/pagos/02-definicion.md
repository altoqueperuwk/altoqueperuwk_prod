# Pagos · definición de alto nivel

Principio: Dashboard solo informativo; la edición y el cambio de estado se hacen en la opción de origen.

## Qué opciones tiene

| Opción | Tipo | Qué hace para Pagos |
|---|---|---|
| Dashboard / Centro de Trabajo | compartida | Ver Bonos y Penalidades con su Origen |
| **Control de Pagos** | propia | Cierres diarios, vouchers (48 h), Cuadre Perfecto (con "Solicitar revisión") e Incidencias y Descargos. Se propone agregar la sección **Actividad** (ver `04-volumen-actividad.md`) |
| **Auditoría de Pagos** | propia / compartida con Facturación | Reportar abandono comercial y errores de datos manuales antes de transferir |
| Abandono Comercial | propia | Bono S/ 1.00 por chat abandonado reportado |
| Asistencia, Propuesta de Innovación, Referidos, TikTok Live | compartida | Igual que los demás perfiles |
| Registro Nuevo, Atención Calificada | compartida con ATC | Comisión de registro nuevo y atención presencial (S/ 0.30 / 0.70) |
| Puntualidad y Disciplina | compartida | Se agrega al menú; el bono (S/ 150 a 50) existe. Asistente Virtual: S/ 50 provisional |

## Opciones nuevas

1. **Actividad** (sección de Control de Pagos): indicadores de volumen leídos de Operaciones.
2. **Vista del Jefe Superior** (dentro de Control de Pagos): ver el cierre, los vouchers y la actividad de todo el equipo de Pagos, no solo los propios. Hoy el esquema lo describe como quien distribuye la carga; el sistema no tiene aún esa vista.

## Origen propuesto por concepto

| Concepto | Opción de destino |
|---|---|
| Cierre Diario Incompleto, Retraso de Vouchers, Cuadre Perfecto, Descuadre, Error de Pago Crítico | Control de Pagos |
| Abandono Comercial, Detección de Error en Datos Manuales | Auditoría de Pagos / Abandono Comercial |
| Registro Nuevo, Auditar nuevos registros | Registro Nuevo |
| Atención / Registro Presencial | Registro Nuevo |
| Propuesta de Innovación, Referido, TikTok Live | su opción homónima |
| Tardanza | Asistencia |
| Falta de Uniforme, Indisciplina, Error en cuadro de comisiones | Incidencias (Pagos no tiene la opción en su menú; ver pendientes) |

## Definiciones propuestas

1. **Estados de acción:** Pendiente, Aprobado, Rechazado. Los estados de cierre y voucher (por revisar, validado, observado) son del flujo de Pagos y se muestran como dato de la operación.
2. **Monto** reemplaza a "Importe" también en Control de Pagos ("Monto pendiente de conciliación").
3. **Un solo reloj de 48 horas** para cierre y voucher (el contexto menciona "dos días"; se unifica en 48 horas desde el pago).
4. **El cargo condiciona qué se muestra**, no la pantalla: el Asistente Virtual no ve Tardanza por minuto; el resto de las reglas de montos viven en la configuración.

## Qué rescatamos del legacy

| Legacy | Uso |
|---|---|
| Auditoría de pagos | Referencia de Auditoría de Pagos |
| Cierre mensual (detalle e historial) | Referencia de cierres, no de cierre diario |
| Safetypay | Referencia para operaciones SafetyPay |
| Sueldos (Días pagables · Tardanzas · Penalidades · Total · Pago) | Referencia de Sueldos |

El legacy **no tiene Cuadre Perfecto, Cierre Diario, Retraso de Vouchers ni carteras**: lo hace el sistema nuevo porque tiene la base de datos de Operaciones.
