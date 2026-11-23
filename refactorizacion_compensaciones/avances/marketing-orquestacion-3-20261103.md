# Marketing — Bloque 3

Fecha: 03/11/2026. **Instalado y verificado en desarrollo**, SQL93 sobre SQL91/92. No acredita instalación en producción ni adjudicación de casos reales.

## Reglas Confirmadas

- Uniforme/indisciplina: primer hecho confirmado pierde el bono mensual; solo hechos posteriores generan multa. Se evalúa cronología del hecho, no orden de aprobación. Uniforme se cobra una vez por persona/día. Una tardanza confirmada previa también constituye pérdida del bono, conservando la política laboral compartida.
- Recuperación, Referido y LIVE pueden acumularse si cada concepto cumple sus propios requisitos. No se paga dos veces el mismo concepto/hecho. Esto no convierte un cliente antiguo en cliente nuevo LIVE ni omite sus requisitos de alta.
- Tarifas, porcentajes y mínimos provienen de la configuración histórica. No se cambiaron importes reales ni se fijaron tarifas en frontend.

## Resultado Funcional

| Concepto de ESQUEMA 12, página 7 | Implementación |
| --- | --- |
| Puntualidad y Disciplina | Fuente Asistencia y hechos confirmados, sin captura manual de premio. Uniforme/indisciplina inicial pueden retirar el bono aun con descuento monetario cero. |
| Video Viral | Tres mínimos simultáneos y evidencia revisada; canonicalización de enlaces YouTube/TikTok/Instagram conocidos para no repetir una publicación. Revisión del mes de publicación. |
| Recuperación | Más de 60 días de inactividad, campaña registrada antes del retorno y operación final pagada. Se imputa al mes del pago. Revalida la fuente antes de consolidar. |
| Alerta Temprana | Un expediente, aviso interno al jefe de la sede, revisión independiente y consecuencias enlazadas: ingreso del detector y contrapartida del asesor. |
| Referido | Fuente pagada vigente y snapshots operativos; tasa elegible del 1% según contrato compartido. No incluye operaciones eliminadas. |
| TikTok Live | Alta con evidencia y primera operación final pagada dentro de 168 horas; fuente automática compartida y pendientes visibles para Marketing. |
| Innovación | Aprobación e implementación comprobada; fuente no implementada no entra como ingreso. |
| Uniforme / Indisciplina | Helper cronológico por cargo y fecha, snapshot de penalidad, cálculo al resolver y al preliquidar. Descargo propio sin habilitar gestión de incidencias a Marketing. |

## Revisión, Avisos y Duplicados

- Jefatura solo consulta/revisa Alertas de su equipo histórico de sede, con la ruta exacta asignada y cargo vigente. No captura casos ni accede por ello a Videos/Recuperaciones.
- El registrador, beneficiario o responsable no resuelve su propio caso. Administración interviene cuando no existe revisor independiente de sede.
- El aviso se registra en las revisiones existentes, con destinatario, fecha y canal `BANDEJA_INTERNA`. No se enviaron correos, mensajes ni avisos externos.
- Un solo premio/contrapartida por conversación, responsable y día. Cambiar el motivo no permite duplicar ese expediente.
- Si existe penalidad confirmada equivalente para ese hecho, no se suma otra contrapartida de alerta. Una penalidad distinta de la misma conversación no se considera equivalente.
- Una consecuencia ya consolidada no se sobrescribe: las correcciones requieren ajuste autorizado. No se crea una segunda incidencia para el mismo expediente.
- Revisión financiera requiere periodo abierto existente; orden de bloqueo periodo → evento. El ejecutor de pruebas bloquea periodos en orden cronológico antes de DDL/fixtures para coordinar con el job mensual.

## Fuentes, Reversas y Consolidación

- La vigencia se identifica por flujo y atribución histórica, no solo por rol actual del usuario.
- Fuente inválida: se retira el ingreso provisional, se presenta **En Revisión** y se bloquea la consolidación. No se muestra un importe verde habilitado por conservar el valor previamente aprobado.
- Administración puede anular un aprobado no consolidado con motivo; se retiran las dos consecuencias de Alerta. No puede reescribir importes de liquidaciones aprobadas, parcialmente pagadas o pagadas.
- Dashboard/Liquidado conserva los detalles guardados al aprobar, incluso si cambia después la fuente. La vista de casos distingue **Consolidado** del estado actual de la operación.
- No se agregaron tablas económicas, ALTER TABLE ni DROP ejecutados. SQL93 incorpora/actualiza 22 funciones, con ACL privadas y consulta DROP informativa final.

## Verificación

- Pruebas de servidor con transacción y rollback: capturas, permisos, revisión por jefe, duplicados, cronología laboral, alerta/contrapartida, acumulación y cadena financiera.
- **13 grupos de servidor aprobados**. [Resultado de instalación y pruebas](../ejecuciones/marketing-bloque-3-sql93-2026-11-03T21-58-10-485Z/resultado.json). Hash SQL93: `f84e0e666be626a689446374c666d50bfe42115cb042db6242307d93a566f9ac`.
- Acumulación probada: Recuperación S/5 + Referido S/4 y LIVE S/1 + Referido S/4 para operaciones sintéticas de S/1000 al 1%, manteniendo fuentes y conceptos distintos. La captura LIVE sigue exigiendo cliente nuevo; no se fuerza que un cliente antiguo recuperado cumpla esa condición.
- La cadena financiera usa matriz, usuario, campaña, operaciones y asistencia sintéticos de un mes completo: cálculo por RPC, aprobación por otra persona, fuente obsoleta rechazada, snapshot congelado, pago parcial/total y reversa autorizada.
- No se realizaron pagos reales ni se conservaron campañas, acusaciones, permisos o usuarios de prueba.
- DOM de Marketing: cabecera y columna Validación, capturas propias y tabla de Alertas/Campañas. Móvil 390 px sin desbordamiento horizontal de página; la tabla conserva su desplazamiento interno. Evidencia en `capturas/marketing-bloque-3-20261103`.
- Regresión de Compensaciones: 1075 aprobadas, 14 omitidas, cero fallos; además 29 pruebas focalizadas de Marketing aprobadas tras reforzar el estado `EN_REVISION`. TypeScript y Vite correctos; permanece el aviso previo de bundle grande.

## Condiciones Externas

- Pancake y redes aún no tienen una fuente real disponible. Métricas/comentarios y alertas se sustentan con evidencia y revisión humana; no se atribuye una certificación automática mediante una API inexistente.
- Los expedientes genéricos históricos sin evidencia tipada se conservan y requieren auditoría antes de reconocer un importe. No se migraron a casos certificados automáticamente.
- Alertas históricas aprobadas sin snapshot de contrapartida quedan fuera del importe provisional y en revisión; no se paga al detector dejando una consecuencia incompleta.
- Los enlaces abreviados no resolubles localmente siguen necesitando revisión; no se promete identificación universal de todos los alias de una publicación.
- Producción requiere su instalación y validación independientes.
