# Período automático de Compensaciones — 08/11/2026

## Decisión y comportamiento

El inicio de mes no requiere que un administrador abra el período. El servidor usa America/Lima y crea únicamente el mes vigente faltante como ABIERTO, con numero_calculo=0, apertura_automatica=true e id_usuario_abre=NULL. Un período ya existente se devuelve sin actualizarlo, aunque esté aprobado o cerrado.

La tarea pg_cron compensaciones-periodo-actual ejecuta la comprobación cada hora (0 * * * *), incluida la medianoche de Lima; los demás horarios permiten recuperarse de interrupciones. La instalación prepara inmediatamente el mes actual. Las consultas autorizadas de Sueldos, Cierre y seguimiento personal aseguran también el mes antes de leerlo: funcionan después de una limpieza o si la tarea se retrasa. Los filtros de meses futuros o históricos no crean esos meses.

Crear el período no ejecuta cálculo persistido, aprobación, pago, cierre ni reapertura. La simulación provisional que ya hacía el seguimiento mantiene su contrato y permisos. Sueldos deja de ofrecer Abrir Período y ya no solicita apertura en su estado vacío. Se conserva la función administrativa antigua de apertura para compatibilidad; no participa en el flujo automático ni amplía permisos.

## Archivos e instalación

- SQL19: debajo de las respectivas tablas están los dos bloques marcados EVOLUCION ... (107). Añaden apertura_automatica a período e historial; permiten actor nulo de apertura solo con la marca automática mediante CHECK. No eliminan columnas ni datos ni inventan un usuario de sistema. Los snapshots existentes mantienen sus actores.
- SQL107: función privada de preparación, tres consultas actualizadas y volatilidad de los dos contratos públicos personales. Mantiene autorización antes del respaldo y las reglas completas de SQL93/98. Programa pg_cron y contiene la consulta DROP informativa al final; no se ejecutan los DROP generados.
- Frontend: liquidaciones-page.tsx elimina formulario/estado de apertura y conserva cálculo explícito y bloqueos de doble envío. liquidaciones.service.ts elimina el consumidor de la apertura manual.

Para otro entorno: habilitar pg_cron previamente; ejecutar en una transacción los dos bloques de evolución 107 de SQL19, sin reinstalar el archivo histórico, y luego SQL107. SQL107 comprueba los requisitos. No asumir que la instalación de desarrollo modifica producción.

Instalador dirigido: node scripts/aplicar-periodo-automatico.cjs verifica la identidad de desarrollo y compara los cuerpos instalados con las bases revisadas; --apply instala solo los dos bloques y SQL107, atómicamente. Permite repetir la instalación sin duplicar job ni período. La biblioteca pg puede indicarse mediante COMPENSACION_PG_MODULE; el valor por defecto reutiliza la dependencia de los verificadores previos.

## Evidencia real

Instalado exclusivamente en desarrollo, identidad 7666007964130682852. Resultado en refactorizacion_compensaciones/ejecuciones/periodo-automatico-2026-11-08T05-20-43-995Z/: tres funciones previas respaldadas y resultado de instalación. Noviembre 2026 figura ABIERTO, numero_calculo=0, apertura automática y sin actor humano. Job activo. No se ejecutaron cálculos guardados, pagos, aprobaciones ni cierres. No se afirma haber observado todavía la ejecución futura del cambio de mes del job.

- node scripts/verificar-periodo-automatico.cjs: 15 comprobaciones aprobadas. Reloj simulado antes/después de medianoche de Lima, cambio de año, febrero bisiesto, tres conexiones concurrentes con un único snapshot, idempotencia, mes cerrado intacto, recuperación tras limpieza, contratos reales ATC/Sueldos/Cierre, futuro no creado, ausencia de efectos financieros y permisos. Esquema desechable eliminado; cambios de contratos, DDL y cron de las pruebas siempre revertidos.
- Vitest: 26 pruebas aprobadas de liquidaciones-page, liquidaciones.service y cierres.service; comprobación del cálculo explícito y sin doble envío, sin apertura manual.
- npm run build: correcto; aviso existente de tamaño de bundle.
- UI local: administrador ve noviembre disponible y Calcular sueldos; no hay panel Abrir Período. No se pulsó Calcular. Captura tmp/periodo-automatico-sueldos.png.
