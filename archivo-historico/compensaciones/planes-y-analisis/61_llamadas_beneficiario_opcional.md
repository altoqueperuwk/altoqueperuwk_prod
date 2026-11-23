# Llamadas: beneficiario opcional

- Jefatura y administrador ven «Para mí» como selección inicial. No necesitan seleccionar un colaborador para registrar sus propias llamadas.
- Solo al registrar en nombre de otra persona se envía un beneficiario explícito. El servidor valida el alcance de sede o global existente.
- «Para mí» envía el beneficiario nulo; la RPC existente lo resuelve mediante la ficha activa del usuario autenticado, sin confiar en un identificador enviado por el navegador.
- Atención al cliente mantiene el formulario simple y registra para sí.
- El registro permanece pendiente de aprobación por otro usuario autorizado; no se habilita autoaprobación.
- El administrador de desarrollo (usuario 20) no tiene ficha de colaborador. Se explica en pantalla que necesita vincular una ficha activa para recibir bonos a su nombre; puede seguir registrando para otros colaboradores. No se crea una ficha laboral automáticamente.

## Verificación

- 20 pruebas de formulario/acciones y una prueba de integración PostgreSQL aprobadas.
- Integración: jefatura registra sin beneficiario explícito, administrador aprueba y el bono positivo queda a nombre de jefatura; rollback final sin datos persistentes.
- DOM con jefe_lince: «Para mí» inicial, selección de otro colaborador de Lince y regreso a «Para mí» verificados, sin crear llamadas.
- No requiere cambios SQL ni modificaciones de permisos.
