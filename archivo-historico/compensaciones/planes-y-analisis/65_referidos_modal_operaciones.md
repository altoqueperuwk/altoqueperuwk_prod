# Referidos: modal de contraste con Operaciones

Fecha: 10/10/2026. Entorno: desarrollo ouehhtlrcvcixurgonrb.

## Implementación

- Ver detalle y Agregar efectivización abren un diálogo accesible, con cierre/Escape y scroll interno, en vez de un panel inline.
- El diálogo muestra operaciones reales del mismo cliente: servicio, banco, monto, fecha, código, estado, tasa y evaluación informativa. Incluye POS, Link Pago y Pago Deuda como evidencia, aunque no sean bonificables con las reglas actuales.
- La operación elegible se distingue del historial informativo. Enviar una operación adicional requiere confirmación explícita y queda pendiente de revisión; no se aprueba al abrir el modal.
- Se conservan historial de efectivizaciones, validación del servidor, permisos, bloqueo de autoaprobación y cálculo automático. No hay montos editables de operaciones.
- También existe Consultar operaciones por DNI para contrastar evidencia sin registrar un referido ni atribuir el cliente a un colaborador.
- La nueva RPC devuelve hasta 100 operaciones recientes. Por DNI exacto respeta alcance propio, sede o global; por referido verifica el alcance del evento antes de obtener operaciones de su cliente. Sin acceso anónimo.

## Caso solicitado

Consulta real, verificada en RPC y DOM autenticado como administrador, del DNI 99862002:

- Operación 21935, POS, código DOM-POS-02.
- Banco: Tarjetas Comerciales. Monto: S/ 220. Tasa: 8%.
- Estado: Solicitado, sin fecha de pago.
- El modal indica que no está pagada y no acredita una efectivización completada.
- No se registró un referido para este cliente, no se alteró el POS ni se generó un bono.

## Alcance de las reglas

La consulta de evidencia no cambia la política monetaria. El backend existente solo admite efectivizaciones pagadas al 1%, posteriores al registro del referido, con exclusiones POS/Link Pago/Pago Deuda/comerciales y controles de reutilización. Permitir bonos por esos otros servicios es una definición de negocio distinta; no se habilita implícitamente al encontrarlos en el historial.

## Verificación

- 20 pruebas de componentes: Referidos y consulta de operaciones, incluido diálogo de validación, envío a revisión, no autoaprobación, errores, DNI, respuestas obsoletas y POS informativo.
- 9 comprobaciones PostgreSQL en desarrollo: consulta real, DNI inválido, referido inexistente, cuatro tipos de servicio, alcance ATC/jefatura/administrador, aislamiento de registros ajenos, denegación anónima y POS real intacto.
- Operaciones ficticias del runner bajo ROLLBACK. No se modificaron roles ni permisos de usuarios.
- DOM: apertura del modal de consulta, ingreso del DNI y visualización del resultado real. No se ejecutó aprobación monetaria ni un registro nuevo de referido por DOM en esta sesión.
- Publicada únicamente la nueva RPC de SQL 38 en desarrollo y recargado PostgREST. Sin ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutados.

Runner reproducible: `scripts/referidos-operaciones-consulta.cjs`, pasando la ruta del módulo pg instalado.
