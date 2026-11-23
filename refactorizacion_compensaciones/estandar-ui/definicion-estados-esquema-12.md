# Estados de Compensaciones (homologados con el legacy)

Criterio aprobado: en toda **acción de aprobación** de Compensaciones solo existen tres estados, igual que en el portal legacy (`atkportal.app`):

| Estado | Tono | Significa |
|---|---|---|
| **Pendiente** | warning | Espera una decisión o una validación |
| **Aprobado** | success | Decisión a favor (incluye Validado) |
| **Rechazado** | error | Decisión en contra (incluye Anulado) |

## Qué recorrió el legacy

Se revisaron las 21 opciones del menú. Tarjetas erróneas, Calificaciones, Llamadas, Referidos, Reporte crediticio, Reportes de penalidad y Auditoría de pagos usan exactamente Pendiente / Aprobado (Validado en Referidos y Registros) / Rechazado. Las causas se muestran como texto junto al estado, no como estado.

## Equivalencias en el sistema nuevo (solo presentación)

Las claves del servidor no cambian; solo el diccionario `shared/compensacion-estados.ts`.

| Clave del servidor | Se muestra |
|---|---|
| `BORRADOR`, `PENDIENTE`, `PENDIENTE_APROBACION`, `EN_REVISION`, `REQUIERE_REVISION`, `OBSERVADO/A`, `ENCONTRADO`, `AMBIGUO`, `REQUIERE_DATOS`, `PENDIENTE_REVISION_CHATS`, `REVISAR`, `EMPATE`, `DESEMPATE_ADMINISTRATIVO`, `POR_REVISAR`, `CALCULADA` | **Pendiente** |
| `APROBADO/A`, `VALIDADO` | **Aprobado** |
| `RECHAZADO/A`, `ANULADO/A` | **Rechazado** |

## Estados que se conservan (propios del sistema, no son acciones de aprobación)

El sistema nuevo sí tiene base de datos de efectivización, por eso mantiene estados que el legacy no maneja:

- **Operación / elegibilidad:** Sin operación, Plazo vencido, Cumple, No cumple, No aplica, Provisional, Conserva, Sin asignación, Preselección.
- **Pago y liquidación:** Liquidado, Aplicado, Pago pendiente, Pago parcial, Pagado, No pagable, Reemplazada.
- **Periodo:** Abierto, Reabierto, En cálculo, En revisión, Observado, Aprobado, Cerrado.
- **Asistencia (hechos del día):** A tiempo, Tarde, Sin entrada, Falta entrada, Salida anticipada, etc.
- **Procesos internos:** importación, exportación y configuración de la matriz (Borrador, Publicada, Retirada).

## Regla para nuevos módulos

Toda acción nueva de aprobar o rechazar muestra únicamente Pendiente, Aprobado o Rechazado. Un estado nuevo solo se crea si pertenece a efectivización, pago, periodo o asistencia.
