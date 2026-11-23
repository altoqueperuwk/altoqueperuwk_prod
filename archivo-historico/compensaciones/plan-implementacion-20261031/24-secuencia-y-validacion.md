# 24. Secuencia, Entregas y Validación

Actualizado: 02/11/2026. **Plan de implementación pendiente; no acredita despliegue ni cambios ejecutados.**

[Índice vigente](README.md) · [Contrato transversal](00-contrato-transversal.md) · [Planes por rol](roles/README.md)

## Orden por Dependencias

| Bloque | Trabajo | Salida verificable |
| --- | --- | --- |
| F0 | Identidades, permisos, equipo/vigencia y catálogo compartido de destinos. | Sin fallback de cargo/admin. Roles y permisos bancarios independientes; autoridad suplente definida. |
| F1 | Centro de Trabajo + un destino piloto ATC; menú y card comparten página. | Mismo permiso/ámbito/ruta, contadores agrupados, estados accesibles y cero mutaciones por consultar. |
| F2 | Registro de Clientes, TikTok, Calificaciones/QR, SafetyPay, Referidos, Llamadas, Tarjetas e Innovación. | Fuentes reales, revisión según concepto, pago final y reversas; sin duplicar maestro ni operaciones. |
| F3 | Jefatura: equipo, asistencia, uniforme/indisciplina, errores y auditoría del equipo. | Páginas específicas, alcance por vigencia y casos del jefe/conflictos escalados; primer descuento pendiente respetado. |
| F4 | Facturación: errores, operación extra, descuadres y controles; luego cargos de Pagos. | Caso único, detector/afectados, validación independiente y consecuencias idempotentes. |
| F5 | Marketing: campañas, recuperación y alerta; adjudicaciones con fuentes disponibles. | Métricas y atribución auditables; Pancake ausente no se simula ni concede premios. |
| F6 | Dashboard/Sueldos/reportes/cierre y migración de seis opciones retiradas. | Efectos confirmados conciliados; históricos/alias conservados; corte/ajustes sin reescribir periodos cerrados. |

La infraestructura administrativa y la revisión no se dejan para el final. El orden de roles es piloto ATC → Jefatura → Facturación → Pagos por cargo → Marketing, con Administración transversal. No bloquear una captura de evidencia por un pendiente económico, pero tampoco habilitar el cálculo dependiente.

## Ciclo de Cada Entrega

1. Confirmar fuente/permiso/condición de los conceptos del bloque; registrar qué pendiente sigue abierto.
2. Inventariar contratos reales y migración mínima. SQL: tabla en su archivo → funciones afectadas → consulta DROP generadora al final, según AGENTS.md.
3. Implementar backend y probar autorización/duplicados/revisión/reversa; después conectar formulario específico, tabla y card.
4. Validar escritorio/móvil, teclado, ambos temas, filtros y errores; pruebas apropiadas al cambio, sin espejos de CSS.
5. Actualizar evidencia del bloque indicando local/preparado/instalado en pruebas/verificado/producción. No publicar ni modificar producción desde un plan documental.

## Matriz de Aceptación Integrada

- [ ] 40 conceptos enlazados; 135 filas PDF y 124 combinaciones rol/concepto preservadas, incluidos escalones/criterios.
- [ ] 47 entradas de menú clasificadas: 40 opciones, 1 agrupador y 6 retiradas como independientes. No revivir menús de antecedentes.
- [ ] Nueve actores probados: ocho cargos PDF y Administración. Un cargo de Pagos no se deduce por username/banco.
- [ ] Menú/card/destino/contador comparten autorización de servidor y ámbito. Una URL directa no evita el control.
- [ ] Registro, aprobación, pérdida del bono, descuento y desembolso separados; un hecho con consecuencias enlazadas sin duplicación.
- [ ] Jefe solo equipo vigente; caso propio/beneficio/conflicto a Administración. Revisor inexistente deja pendiente, no autoaprobación.
- [ ] Plazo y pago final de cada servicio; Pago Deuda solicitud/transferencia/retorno no son tres beneficios. Casos especiales no califican solo por Pagado.
- [ ] Concurrencia, reintentos, reversas abiertas y ajuste después de cierre; sin eliminación de evidencia ni cambio retroactivo de tarifa.
- [ ] Primer hecho, modalidad remota, liderazgo, desempates, acumulación, cuadre, plazos y base de pérdida no resueltos por inferencia antigua.
- [ ] No integración Pancake ficticia. Datos faltantes, vacío y error son estados diferentes.
- [ ] Consultas paginadas, resumen del mismo ámbito, detalles lazy y exportación completa filtrada; no N+1 al abrir centro/popup.
- [ ] Sueldos no expuesto a usuarios ordinarios; datos operativos/personales/financieros segregados en DTO y storage.

## Estado de Esta Actualización

Solo documentación y comprobaciones de coherencia/enlaces. Sin cambios de frontend, SQL, datos, permisos o producción; las pruebas funcionales de estos bloques se ejecutarán al implementar. Ver planes por rol y pendientes de cada concepto.
