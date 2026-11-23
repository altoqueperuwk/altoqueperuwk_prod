# Referidos: registro operativo y aprobación administrativa

Fecha: 10/10/2026. Solo desarrollo.

- Atención al cliente y jefatura conservan el registro del referido, que se guarda pendiente, sin exigir una operación elegible para darlo de alta.
- Solo administrador recibe acciones de validar/rechazar, tanto para el registro inicial como para las efectivizaciones adicionales del historial.
- La pantalla usa un contexto específico de Referidos; no hereda el permiso de aprobación que jefatura mantiene para Tarjetas/Llamadas.
- El helper de alcance de eventos bloquea APROBAR/REVISAR de la categoría REFERIDO para no administradores. Protege también las RPC genéricas y la resolución adicional, no solo la interfaz.
- No se modificaron las reglas monetarias (fecha posterior, tasa, servicio elegible), las operaciones del cliente, los roles o los permisos de Sistema.

## Pruebas

Runner `scripts/referidos-roles.cjs`: 12 comprobaciones PostgreSQL con cuentas reales y ROLLBACK de todos los registros.

1. Jefatura: puede registrar, no revisar/aprobar; alta pendiente del DNI 99862002 revertida.
2. Atención al cliente: puede registrar, no aprobar; alta pendiente del mismo DNI revertida.
3. Jefatura: bloqueados rechazo especializado, rechazo genérico, aprobación genérica y resolución adicional.
4. Administrador: contexto con revisión/aprobación, helper interno permite el alcance administrativo y rechazo especializado correcto, revertido.
5. La autorización de jefatura para Tarjetas sigue intacta. No se aprobó ningún bono ni se ejecutó una operación financiera.

Las llamadas públicas se prueban con rol PostgreSQL authenticated y claims del usuario real. Para comprobar directamente el helper privado se retira únicamente el SET LOCAL ROLE manteniendo los claims; no se concedió EXECUTE a authenticated ni se alteró su ACL.

El DNI 99862002 no quedó atribuido a ningún referente por estas pruebas. El POS pagado permanece intacto.

Despliegue selectivo: helper de alcance de SQL 27 y archivo SQL 38 (contexto/consulta). Sin ALTER TABLE, DROP COLUMN o DROP FUNCTION ejecutados; PostgREST recargado.
