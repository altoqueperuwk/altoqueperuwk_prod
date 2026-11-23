# 6. Visión conceptual de auditoría y conciliación

**Propuesto, no implementado.** Un administrador revisaría la jornada y los ciclos
de las cuentas antes del cierre definitivo, comparando dos fuentes bancarias
independientes: recaudaciones y transferencias/salidas. Podrían llegar en momentos
distintos; la falta de un archivo o de cobertura temporal debe quedar visible.

## Qué queremos resolver

| Evidencia disponible | Resultado conceptual |
|---|---|
| Ingreso bancario y operación compatible atendida, importes e identidad verificados | Conciliable con explicación de evidencias |
| Ingreso y operación pendiente | Pendiente de revisión; evaluar retención y fecha de disponibilidad |
| Ingreso sin operación identificable | Observación; no afirmar pérdida ni fraude |
| Operación y movimiento con diferencia de importe | Diferencia cuantificada, coincidencia no confirmada |
| Varios candidatos para un movimiento | Ambigüedad; conservar candidatos y motivo |
| Operación pagada con salida bancaria compatible | Conciliar salida, independientemente de conciliar el ingreso |
| Pagado sin salida identificada en archivo | Evidencia incompleta o discrepancia; evaluar cuenta y cobertura |
| Salida sin operación o asociada a pendiente | Revisión de contexto, estado y secuencia; no cambiar estado automáticamente |
| Múltiples deudas/una devolución o pagos agrupados/parciales | Conciliación del conjunto, conservando asignación y remanentes |
| Repetición aparente | Posible duplicado; igualdad de importe no basta |

Conciliar la recaudación no prueba la transferencia. Conciliar un movimiento no
prueba que toda la familia esté completada. Caja Recaudación, Saldo Banco,
pendiente de transferencia y saldo persistido tienen reglas y no pueden tratarse
como sinónimos. El resultado debe indicar a qué evidencia y período se refiere.

## Papel conceptual de IA

Las comparaciones de importes, identidad, cardinalidades y reglas deben ser
reproducibles y trazables. La IA podría explicar resultados, resumir observaciones,
priorizar revisiones y responder preguntas contextualizadas. No sería fuente de
verdad de una transferencia ni autorizaría pagos o cambios de estado.

Ejemplos: qué depósitos BCP siguen pendientes; por qué una recaudación está
retenida; qué salidas no tienen correspondencia dentro de la cobertura aportada;
qué parte de una devolución múltiple explica cada deuda; qué diferencias afectan
el cierre y cuáles son simples diferencias de período.

Cada respuesta debería distinguir hecho, inferencia y ausencia de información,
mostrar operación/cuenta/período/movimiento y regla utilizada, y permitir revisión
por un usuario autorizado. Explicar un caso no equivale a resolverlo.

## Límites para la siguiente fase

No se selecciona proveedor de IA, arquitectura, nuevas tablas, nuevas RPC ni
integración. Tampoco se fija todavía una puntuación o umbral de coincidencia.
Se deberán definir con evidencia real de ambos tipos de archivo y validación del
negocio. Acceso administrativo y confidencialidad son requisitos conceptuales;
su mecanismo técnico y autorizaciones actuales requieren evaluación posterior.

La investigación y las respuestas deben minimizar exposición de documentos,
cuentas y datos financieros; cualquier acceso futuro tendrá que preservar alcance
por usuario, evidencia de consulta y aprobación humana. No enviar datos a un
proveedor externo durante esta fase.
