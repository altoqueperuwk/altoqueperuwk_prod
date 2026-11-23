# Facturación · estado actual

Perfil: rol 5, cargo `FACTURACION`. Requiere cargo vigente y no es administrador (lo valida el servidor).

## Menú real (sesión de desarrollo)

| Grupo | Opciones |
|---|---|
| Operaciones (fuera de Compensaciones, no se toca) | BCP, BBVA, Scotiabank, BanBif, Interbank, SafetyPay, Cierre de Caja |
| Compensaciones | Centro de Trabajo, Dashboard, Asistencia, Colaboradores, Referidos, Puntualidad y Disciplina, Propuesta de Innovación, **Mis Bonos y Penalidades**, Auditoría de Pagos, Incidencias del equipo, Evidencias |

Rutas permitidas por `facturacion-route-policy.ts`: resumen, colaboradores, asistencia, mis-bonos-descuentos, incidencias, evidencias, referidos, bono_puntualidad, auditoria-activa, propuesta_innovacion.

## Conceptos del catálogo (servidor)

| Código | Concepto | Tipo | Esquema 12 |
|---|---|---|---|
| BONO_PUNTUALIDAD | Bono Puntualidad y Disciplina | Bono | S/ 50 |
| BONO_DETECCION_ERROR_PAGO | Detección de Error de Monto o Cuenta | Bono | S/ 20 |
| BONO_OPERACION_EXTRA | Operación Real No Registrada | Bono | S/ 0.20 |
| BONO_INNOVACION | Propuesta de Innovación | Bono | S/ 50 |
| COMISION_REFERIDO | Referido | Bono | 0.40 % |
| PENALIDAD_TARDANZA | Tardanza | Penalidad | S/ 0.70 por minuto |
| FAC_ERROR_SOLUCION | Error con Solución | Penalidad | S/ 100 |
| FAC_ERROR_SIN_SOLUCION | Error sin Solución | Penalidad | S/ 200 |
| FAC_UNIFORME | Falta de Uniforme Completo | Penalidad | S/ 10 |
| FAC_INDISCIPLINA | Indisciplina Recurrente Activa | Penalidad | S/ 15 |

Los diez conceptos del Esquema 12 ya existen en el catálogo; no falta ninguno.

## Pantallas vistas

| Pantalla | Cabeceras | Observación |
|---|---|---|
| Dashboard | Fecha · Concepto · Tipo · Origen · Detalle · Estado · Monto · Acciones | Origen vacío ("—") |
| Mis Bonos y Penalidades | Concepto · Tipo · Cantidad · Pendientes · Monto · Detalle | Repite el Dashboard con otro formato |
| Auditoría de Pagos | DNI · Cliente · Reporte · Fecha · Estado · **Estado de operación** · Operación · Monto efectivizado · Monto · Acciones | Formulario "Registrar Reporte" con tipo Error de Pago u Operación Extra; filtro de Estado incluye **Liquidado** |

## SQL y código

SQL 66–69, 86–87 (auditoría tipada, fuentes y versiones, revisión, importes por cronología), 96–97. Código: `evidencias/facturacion-auditoria*`, `resumen/facturacion-page.tsx`, `shared/facturacion-route-policy.ts`.
