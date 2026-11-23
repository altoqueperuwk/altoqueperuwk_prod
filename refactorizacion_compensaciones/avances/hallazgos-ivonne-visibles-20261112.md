# Hallazgos Persistentes para Revisión de Ivonne

12/11/2026. Desarrollo exclusivamente. El usuario solicitó conservar las pruebas en los datatables y luego abrió personalmente la sesión de Ivonne.

Seis hallazgos PENDIENTE contra atc_ivonne, reportados con el Jefe autorizado de Lince: SafetyPay (1), Abandono de chat/Proceso al aire (2), Error de datos/Registro manual/Códigos (3). Raíces 97,99,101,103,105,107. Cada uno tiene una comisión del Jefe pendiente, independiente; no se aprobaron multas ni premios y no se ejecutó liquidación.

Cliente sintético CLIENTE PRUEBA HALLAZGOS IVONNE, sin usuario registrador ni operación. No se atribuye una nueva captación a Ivonne ni al Jefe. Títulos/motivos marcan PRUEBA UI y aclaran que no es una falta real. Prefijo único QA_IVONNE_HALLAZGOS_20261112:; el script reutiliza los registros existentes con esa clave para evitar duplicación.

[Resultado persistido y comprobación personal](../ejecuciones/hallazgos-ivonne-visibles-2026-11-12T13-26-18-762Z/resultado.json). Se validó con RPC de Ivonne la visibilidad de los seis registros en cinco familias de descuento. DOM con sesión atc_ivonne: Dashboard muestra seis pendientes en revisión; detalle de Error Registro distingue dos registros Manual/Códigos. El aviso de datos incompletos refleja decisiones pendientes; no equivale a descuentos aprobados.

[Dashboard](../../tmp/ivonne-hallazgos-pendientes-20261112.png) · [Detalle de errores](../../tmp/ivonne-detalle-errores-prueba-20261112.png).

No confundir con las pruebas unitarias/integración anteriores, cuyos fixtures se revirtieron. Esta permanencia fue solicitada expresamente; conservar hasta nueva instrucción del usuario. No se cambió código de aplicación, SQL ni permisos. La creación y el envío usaron RPC reales de Jefatura; la sesión de navegador fue abierta por el usuario y verificada como Ivonne.

Ejecutor: scripts/hallazgos-ivonne-development.cjs. Por defecto prueba con ROLLBACK; --create persiste los seis casos y un cliente sintético de soporte en el servidor de desarrollo identificado.

Preferencia guardada en AGENTS.md: futuros cambios de usuario de prueba los realiza el usuario; el agente solicita login y espera el aviso. No solicita ni busca credenciales.
