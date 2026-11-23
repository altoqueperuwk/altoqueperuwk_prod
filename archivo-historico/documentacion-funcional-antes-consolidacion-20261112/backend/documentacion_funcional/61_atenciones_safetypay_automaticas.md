# SafetyPay: vinculación automática a Atenciones

Entrada ATC vigente: **Gestión comercial → Meta SafetyPay → Registrar SafetyPay**. El modal y la tabla personal se agregan con el script 48 y la documentación 62. ATC no necesita permiso a Interbank para registrar; el formulario bancario y sus RPC siguen siendo el mecanismo operativo reutilizado por backend.

El script 47 agrega un trigger AFTER INSERT sobre `tb_operacion_proceso`. La pantalla bancaria y las RPC de registro/pago se reutilizan sin cambios. En `/operaciones/interbank`, la pestaña SafetyPay ya envía la ruta operativa `safetypay`.

Se vincula únicamente una operación raíz de tipo EFECTIVIZACION y ruta de origen safetypay, creada por un usuario ATC activo cuyo `auth_user_id` coincide con `auth.uid()`. La atribución queda en `id_usuario_asesor`, tomada del creador `id_usuario`; cambiar el gestor al pagar no la traslada a Pagos. Otros perfiles, otras rutas, derivadas y sesiones sin identidad coincidente no generan vínculos.

El trigger crea una fila VIGENTE en la tabla existente de Atenciones, con el mismo ID de operación raíz y la fecha exacta de depósito. `id_operacion_pagada` conserva el ID de esa misma operación, inicialmente pendiente; el nombre histórico de la columna no determina su validez. Las consultas actuales resuelven en vivo si la operación está pagada y no eliminada. Por eso la fila pendiente se visualiza sin contar y, al pagarse, cuenta para el mes del depósito en America/Lima. Esto incorpora una atención al contador del reconocimiento mensual; no concede automáticamente el premio ni paga un bono sin las demás validaciones existentes.

La snapshot incluye los datos originales de la operación y `fuente_vinculo=SAFETYPAY_AUTOMATICO_V1`. Se conserva la semántica histórica de snapshot: los cambios posteriores de datos económicos no reescriben esa evidencia. El estado/validez sí se consulta en vivo. Al abrir Atenciones o usar Actualizar se refleja el pago; no se agrega una suscripción en tiempo real.

Una operación ATC/SafetyPay sin `fecha_deposito_cliente` produce un error explícito que revierte el INSERT: no se inventa una fecha ni se deja una operación sin vínculo. La fecha ya es obligatoria en el formulario existente. El índice único vigente y ON CONFLICT evitan duplicaciones. La función del trigger es privada y no ejecutable por clientes; tampoco cambia permisos de menú ni permite acceso directo a la tabla.

El trigger solo funciona en INSERT. No reconstruye registros históricos ni reactiva vínculos liberados por administración. El registro manual actual sigue disponible para operaciones pagadas sin vínculo vigente, incluso después de una liberación. El seguimiento del bono y la selección administrativa mensual continúan usando las mismas funciones.

## Instalación y verificación

- Dependencias: scripts 01, 03 y 44; script 43 para el seguimiento mensual del bono.
- Aplicar `47.compensaciones_atenciones_safetypay_auto.sql` dentro de una transacción. Se crean/reemplazan exclusivamente la nueva función y su trigger. No hay ALTER TABLE, cambio de firmas ni migración de filas históricas. El DROP TRIGGER recrea únicamente el trigger de esta integración; el SELECT final genera el inventario DROP FUNCTION, sin ejecutarlo.
- `node refactorizacion_compensaciones/scripts/atenciones-safetypay-development.cjs <ruta-al-modulo-pg>` valida con rollback por defecto. `--apply-development` confirma solo el nuevo trigger/función después de revertir los datos de prueba. El helper exige `DATABASE_ENVIRONMENT=development`; no se utiliza para producción.
- El ejecutor conserva SHA-256, resultado y definición previa del trigger/función en `refactorizacion_compensaciones/ejecuciones/atc-perfil-safetypay-auto-*`. El respaldo privado está cubierto por la regla existente de gitignore.
- Para repetir Vitest, establecer `ATENCIONES_TEST_PG` con la ruta al módulo pg y ejecutar `npm test -- src/features/compensaciones/atenciones`. La batería PostgreSQL instala el script dos veces dentro de una transacción y siempre revierte. Necesita dos ATC, un administrador y un usuario de Pagos con autenticación; el ATC de prueba necesita asignación y acceso al seguimiento mensual, y SafetyPay requiere caja/regla configuradas.
- `backend/backend_pruebas/23.validar_atenciones_safetypay_auto.sql` verifica registro y pago mediante las RPC reales, mes de depósito frente al mes del pago, contador del bono, aislamiento, liberación, reintento manual, exclusión de otras rutas/perfiles/derivadas y rechazo sin fecha. Ejecutarlo únicamente desde los ejecutores transaccionales de desarrollo.

Para retirar la integración se elimina primero `trg_compensacion_atencion_safetypay_insertar` y después su función privada. Los vínculos ya registrados se conservan como historial; no se eliminan datos de operaciones ni de atenciones. Producción requiere ejecutar el script 47 por el procedimiento normal de despliegue; esta implementación no aplica cambios allí.

## Constancia de desarrollo

Aplicado solo en desarrollo mediante el ejecutor anterior. Artefacto: `refactorizacion_compensaciones/ejecuciones/atc-perfil-safetypay-auto-2026-10-19T04-06-48-448Z`. SHA-256 del script 47: `fe3d793262aefe4c90fdc570bc3b5de96407a2f59fb0282ebc8aed79f717cbab`. El resultado acredita fixtures revertidos y definiciones existentes sin cambios. La batería focalizada de Atenciones obtuvo 12 pruebas aprobadas, incluida la integración con PostgreSQL real. Producción pendiente.

Build completo (`tsc -b && vite build`) aprobado, con advertencia de tamaño de bundle. Se verificaron sin cambios los SHA-256 de la página bancaria, su formulario manual y el script 03 respecto al inicio de esta implementación.
