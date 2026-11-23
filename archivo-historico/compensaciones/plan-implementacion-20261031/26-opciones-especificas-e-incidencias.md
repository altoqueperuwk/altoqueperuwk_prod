# 26. Páginas Específicas y Registro Compartido de Incidencias

Actualizado: 02/11/2026. **Plan de implementación pendiente; no acredita despliegue ni cambios ejecutados.**

[Índice vigente](README.md) · [Contrato transversal](00-contrato-transversal.md) · [Planes por rol](roles/README.md)

## Diseño de Navegación

Incidencias es el agrupador del menú; no otra página genérica de alta. Las páginas específicas se mantienen como opciones de menú y cards. Que compartan backend no obliga al usuario a elegir un tipo entre todos los conceptos.

| Página específica | Conceptos relacionados |
| --- | --- |
| Falta de Uniforme Completo | Falta de Uniforme Completo |
| Indisciplina Recurrente Activa | Indisciplina Recurrente Activa |
| Error de Datos | Error de Datos |
| Abandono de Chat | Abandono Chat, Bono por Reporte de Abandono Comercial |
| Mal Flujo CMR / Safety | Mal Flujo CMR / Safety |
| Dejar Conversación / Proceso al Aire | Dejar Conversación / Proceso al Aire |
| Error en Registro Manual o Código | Error en Registro Manual o Código, Detección de Error en Datos Manuales / Códigos |
| Error de Supervisión | Error Supervisión |
| Queja Tardía / Omisión de Reporte | Queja Tardía / Omisión de Reporte |
| Descuadre | Descuadre |
| Cierre Diario Incompleto | Penalidad por Cierre Diario Incompleto |
| Retraso de Vouchers | Retraso Vouchers |
| Errores de Pago | Detección Error Pago, Error de Pago Crítico |
| Error con Solución | Error con solución |
| Error sin Solución | Error sin solución |
| Error en Cuadro de Comisiones | Error en Cuadro de Comisiones |
| Auditoría Antifraude | Regla de Tolerancia Cero Digital (Auditoría Antifraude) |
| Cuadre Perfecto | Cuadre Perfecto |
| Auditoría del Equipo | Comisión de Auditoría Activa (Caza-Errores) |
| Alerta Temprana | Bono Co-Fiscalización / Alerta Temprana |

## Formulario y Tabla

Reutilizar un shell de página, componentes de campos, evidencia privada y tabla compacta. El destino fija el concepto o familia autorizada en servidor. En errores de pago, el hallazgo puede ser una detección sin ser crítico: revisión clasifica la consecuencia; no imponer automáticamente la penalidad crítica.

| Página | Captura específica mínima |
| --- | --- |
| Falta de Uniforme Completo / Indisciplina | Colaborador del equipo, fecha, descripción y evidencia. Estado previo del bono se consulta; no se manipula desde el formulario. |
| Error de Datos / Error Manual o Código | Cliente/operación cuando exista, dato erróneo, responsable, corrección y momento del hallazgo. |
| Abandono de Chat / Proceso al Aire | Conversación/caso, tiempo, omisión, responsable y evidencia; no presumir integración Pancake. |
| Descuadre | Conciliación, operación/cartera, diferencia, documento bancario, justificación y responsable. |
| Errores de Pago | Operación, monto/cuenta afectados, ejecución, corrección/pérdida y evidencia; separar detector y ejecutor. |
| Cierre Diario Incompleto / Retraso de Vouchers | Responsable/cartera/día, obligación y plazo vigentes, documento faltante/entregado y justificación. |
| Auditoría Antifraude | Hechos, fuentes, evidencia, afectados, descargo y decisión autorizada; datos mínimos y acceso restringido. |

## Caso Único y Consecuencias

1. Captura crea/presenta un caso; card, menú y auditoría no son tres canales de creación del mismo hecho.
2. Resolver afectados, detector y jefe vigente. Un supervisor laboral no adquiere por ello facultad de auditoría financiera global, ni un detector facultad para descontar.
3. Asignar revisión conforme a Cuadro N:U y sus excepciones. Caso del jefe o beneficio/conflicto del revisor → Administración; sin revisor válido, pendiente de asignación.
4. Registrar decisión motivada por efecto. Separar pérdida del bono, descuento y eventual premio; no descontar por reporte pendiente ni propagar responsabilidad solidaria sin evidencia.
5. Guardar líneas económicas idempotentes por caso/afectado/concepto; prueba de dos envíos simultáneos. Cambios de versión no habilitan doble pago.
6. Corrección, rechazo, anulación y reversa actualizan resultados abiertos; periodos cerrados requieren ajuste trazable. No borrar fuentes o evidencia para simplificar menú.

## Backend y Seguridad a Contrastar

Revisar servicios actuales de Incidencias y Auditoría antes de extender RPC. Mantener origen autenticado, control de versión, transacción de decisión y storage privado. Toda consulta es de lectura; no generar sanciones al abrir cards, tablas o detalles. El ID estable permite abrir el mismo caso desde la captura, Auditoría de Pagos, Dashboard o Sueldos según permiso.

## Aceptación

- [ ] Formulario ya identificado: no selector global de 40 conceptos.
- [ ] Dos accesos al mismo caso no duplican evidencia, sanción o premio.
- [ ] ATC no registra su propia multa; jefe solo su equipo; Facturación/Pagos solo hechos autorizados por función.
- [ ] Uniforme del jefe escala a Administración. Virtual no recibe multa de uniforme ni bono de cumplimiento por inferencia no confirmada.
- [ ] Primer hecho, recurrencia y base económica pendientes impiden consolidar solo el efecto dependiente, no registrar evidencia del hecho.
