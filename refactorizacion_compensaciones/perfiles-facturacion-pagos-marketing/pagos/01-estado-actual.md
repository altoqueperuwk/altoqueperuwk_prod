# Pagos · estado actual

Perfil: rol 2. Cuatro cargos vigentes: `JEFE_SUPERIOR_PAGOS`, `OPERADOR_ALTA_DEMANDA`, `ENCARGADO_CARTERA_MEDIA` (dos personas), `ASISTENTE_VIRTUAL_PAGOS`. Requiere una asignación laboral activa, única y vigente.

## Menú real (sesión del perfil BCP en desarrollo)

| Grupo | Opciones |
|---|---|
| Operaciones (fuera de Compensaciones, no se toca) | BCP, POS, Pago Deuda; Reportes: Cierre de Caja, Métricas Bancarias |
| Compensaciones | Centro de Trabajo, Dashboard, **Control de Pagos**, Asistencia, Atención Calificada, Referidos, Registro Nuevo, Abandono Comercial, Propuesta de Innovación, TikTok Live, Auditoría de Pagos |

Las bancas visibles en Operaciones dependen de la cartera del usuario (el perfil BCP ve BCP, POS y Pago Deuda; Facturación ve todos los bancos).

## Conceptos del catálogo (servidor) frente al Esquema 12

| Concepto | Tipo | Jefe Sup. | Operador | Enc. Media | Asist. Virtual |
|---|---|---:|---:|---:|---:|
| Puntualidad y Disciplina | Bono | 150 | 100 | 75 | sujeto a evaluación |
| Cuadre Perfecto | Bono | 100 | 75 | 50 | 50 |
| Tardanza (por minuto) | Penalidad | 1.50 | 1.00 | 1.00 | no aplica |
| Cierre Diario Incompleto | Penalidad | 150 | 100 | 75 | 75 |
| Retraso de Vouchers | Penalidad | 50 | 35 | 25 | 25 |
| Reporte de Abandono Comercial | Bono | 1.00 | 1.00 | 1.00 | 1.00 |
| Detección de Error en Datos Manuales | Bono | 1.00 | 1.00 | 1.00 | 1.00 |
| Propuesta de Innovación | Bono | 50 | 50 | 50 | 50 |
| Atención / Registro Presencial | Bono | 0.30 | 0.30 | 0.30 | 0.30 |
| Referido | Comisión | 0.40 % | 0.40 % | 0.40 % | 0.40 % |
| TikTok Live | Comisión | 1.00 | 1.00 | 1.00 | 1.00 |
| Registro Nuevo / Auditar nuevos registros | Comisión | 0.30 | 0.70 | 0.70 | 0.70 |
| Error de Pago Crítico | Penalidad | 100 % (mín. 40) | igual | igual | igual |
| Descuadre | Penalidad | 5 | 5 | 5 | 5 |
| Falta de Uniforme | Penalidad | 30 | 30 | 30 | 30 |
| Indisciplina Recurrente | Penalidad | 40 | 40 | 40 | 40 |
| Error en cuadro de comisiones | Penalidad | 30/60/90 % | igual | igual | igual |

El catálogo de Pagos incluye todos estos conceptos (los de penalidad por cargo con prefijo `PAG_`). Los montos por cargo viven en la configuración, no en el front.

## Pantallas vistas

| Pantalla | Cabeceras | Observación |
|---|---|---|
| Dashboard | Fecha · Concepto · Tipo · Origen · Detalle · Estado · Monto · Acciones | Origen vacío en todas las filas |
| Control de Pagos | DNI · Cliente · Operación · Monto efectivizado · Fecha de pago · Vence · Fecha de cierre · Voucher · Acciones, y debajo "Incidencias y Descargos": Concepto · Fecha · Detalle · Estado · Monto · Acciones | Resumen: Operaciones Pagadas, Cierres Vinculados, Vouchers Validados, Cuadre Perfecto con "Solicitar Revisión". Regla: cierre y voucher en 48 horas desde el pago. Aún dice "Importe pendiente de conciliación" |
| /operaciones/bcp (solo lectura) | Flujo · Facturación · Derivó · Cód. Op. · DNI · Comunidad · Monto · Comisión · Transferencia · Estado · Hora · Acciones | Ver `04-volumen-actividad.md` |

## SQL y código

SQL 88–90 (perfil y carteras, actividad y detecciones antes del pago, cierres, vouchers, conciliación). Código: `pagos/`, `evidencias/pagos-detecciones*`, `shared/pagos-route-policy.ts`. El Esquema 9 anterior fijaba S/ 500 al Asistente Virtual; el vigente es S/ 1,500 (no migrar tarifas antiguas por inferencia).
