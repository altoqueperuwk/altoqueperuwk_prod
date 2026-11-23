# Registro de SafetyPay por ATC desde Gestión comercial

El punto de entrada es **Gestión comercial → Meta SafetyPay** (`/compensaciones/otros-bonos/meta_sede_safetypay`). El botón **Registrar SafetyPay** abre un modal con código de operación, documento DNI/CE, monto, comunidad y fecha de depósito. Se mantienen los campos del registro operativo acordado; no se incorpora código de cliente de seis dígitos ni nuevos datos de tarjeta.

Debajo del botón se muestra **Mis operaciones SafetyPay**, con paginación y el estado de pago actual. Al guardar se consulta el mes del depósito ingresado para mostrar inmediatamente la operación. También queda vinculada en Mis atenciones por el trigger 47. Pagos completa esa misma operación desde su bandeja de Interbank/SafetyPay; la atención cuenta al pagarse, conservando al asesor original y el mes del depósito.

El script 48 agrega RPC exclusivamente para el registro y consulta desde Meta. Identifica al ATC mediante auth.uid(), verifica que esté activo y tenga el permiso vigente a la ruta Meta SafetyPay. La caja, servicio, usuario y estado Pendiente se resuelven en servidor. La RPC pública de contexto solo devuelve comunidades habilitadas, sin exponer la configuración de caja. El cliente no puede enviar otro asesor, ruta, empresa ni estado. La lista solo devuelve operaciones vinculadas al asesor autenticado. No se requieren permisos a Interbank ni a Mis atenciones para usar este formulario y su tabla.

La escritura reutiliza `f_post_tb_operacion_proceso` sin alterar su firma ni implementación. El trigger 47 mantiene la vinculación y las funciones actuales de pago mantienen el desembolso. Si el registro devuelve un error, la nueva RPC lo convierte en una excepción para revertir cualquier efecto parcial de esa llamada. Duplicados, documento, monto, comunidad y fecha se validan antes de confirmar. Los datos del formulario se conservan ante un error.

## Verificación y despliegue

- Dependencias: 01, 03, 44 y 47. Aplicar 48 después de ellas dentro de una transacción. No altera tablas ni modifica las funciones existentes de Operaciones. Incluye revocaciones para helpers privados, permisos EXECUTE para RPC públicas autenticadas y NOTIFY para actualizar el esquema de PostgREST.
- Ejecutor: `node refactorizacion_compensaciones/scripts/atenciones-safetypay-development.cjs <ruta-modulo-pg> --registro-meta`. Rollback por defecto; `--apply-development` confirma exclusivamente las funciones nuevas tras revertir los fixtures.
- Pruebas PostgreSQL: `24.validar_safetypay_registro_atc.sql`, ejecutada transaccionalmente por el ejecutor y por `safetypay-registro-backend.test.ts` con `ATENCIONES_TEST_PG`. Comprueba el registro sin permisos de Interbank/Mis atenciones, operación pendiente vinculada, listado propio, duplicados sin filas extra, documento inválido y rechazo sin permiso/rol ATC.
- Pruebas de componentes: apertura del modal desde la página Meta SafetyPay, envío de los campos existentes, mensaje de éxito, validación y conservación del formulario ante duplicados. Build completo aprobado.
- Inspección DOM local: botón y modal visibles en Meta SafetyPay, comunidades cargadas y Guardar habilitado. Modal dejado abierto sin completar ni registrar una operación real.

Aplicado solo en desarrollo. Artefacto: `refactorizacion_compensaciones/ejecuciones/atc-perfil-safetypay-auto-2026-10-19T04-16-13-589Z`. SHA-256: `d90749233c03a46aba0a2ab3da7e4dbb6dac25bba7bbdcabd55948bf92efb69b`. Fixtures revertidos y funciones operativas existentes verificadas sin cambios. Producción pendiente.

Validación final: 19 pruebas aprobadas (6 archivos, incluidas ambas integraciones PostgreSQL), build completo aprobado y DOM local verificado. Los hashes de página bancaria, formulario manual y script operativo 03 coinciden con los del inicio de la implementación anterior.
