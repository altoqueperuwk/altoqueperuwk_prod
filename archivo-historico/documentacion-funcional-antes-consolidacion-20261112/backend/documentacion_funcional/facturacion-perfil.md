> Plan de trabajo actualizado el 02/11/2026: [03-facturacion.md](../../refactorizacion_compensaciones/plan-implementacion-20261031/roles/03-facturacion.md). El cuerpo siguiente conserva su contexto y evidencia histórica; las inferencias o menús anteriores no sustituyen el nuevo contrato, las páginas específicas ni las responsabilidades acordadas. Esta nota no declara nuevos cambios desplegados.

# Perfil de Facturación

Fuente: ESQUEMA 12.pdf, página 4, Área de Facturación. El rol del sistema es **5**, diferente de Área de Pagos (2). El alcance de Compensaciones es personal; no se infiere un equipo ni se concede administración de planillas.

## Conceptos y opciones

| Concepto del PDF | Opción | Flujo |
|---|---|---|
| Bono Puntualidad y disciplina | Personal → Puntualidad | Cálculo desde asistencia confirmada e incidencias revisadas. |
| Bono por Detección de Error de Pago | Control → Auditoría de Operaciones | Reporte de monto/cuenta con operación real y evidencia, antes o después de pagar. Administración revisa. |
| Bono por Operación Extra | Control → Auditoría de Operaciones | Reporte previo de comprobante omitido; después se vincula la operación real con el mismo código y DNI. Administración revisa. |
| Bono por Propuesta de Innovación | Propuesta de Innovación | Propuesta propia; aprobación independiente. |
| Referido | Referidos | Tasa y condiciones desde la configuración vigente, con trazabilidad operativa. |
| Tardanza | Mi Asistencia | Cálculo por minuto según configuración. |
| Error con Solución | Mis Incidencias / Mis Bonos y Descuentos | Incidencia sustentada, descargo y decisión independiente. |
| Error sin Solución | Mis Incidencias / Mis Bonos y Descuentos | Incidencia sustentada, descargo y decisión independiente. |
| Falta de Uniforme Completo | Puntualidad / Mis Incidencias | Primer hecho pierde el bono; descuento posterior una vez por persona/día. |
| Indisciplina Recurrente Activa | Puntualidad / Mis Incidencias | Primer hecho pierde el bono; descuento por hechos posteriores confirmados. |

Los importes se obtienen de la configuración efectiva o de la tarifa congelada al registrar. El panel identifica un borrador sin presentarlo como un derecho adquirido. Este cambio no publica matrices, cambia tarifas ni paga sueldos.

## Reportes de Auditoría

- Facturación registra a su propio nombre. No elige beneficiario ni se autoaprueba.
- Error de Pago exige DNI de ocho dígitos, operación final real y error de monto o cuenta. No impone automáticamente una sanción a otra persona.
- La consulta y vinculación respetan las rutas operativas asignadas al usuario. Administración conserva la revisión global; este cambio no concede permisos a bancos.
- Operación Extra exige evidencia y código externo antes de que exista la operación. No basta elegir una operación ya ingresada. La operación posterior debe coincidir en DNI y código; se excluyen pasos intermedios de Pago Deuda y cuotas de planes.
- Estado inicial Pendiente; Administración puede aprobar o rechazar con justificación. Una operación no puede remunerarse dos veces por el mismo concepto.
- Identidad, comprobante y evidencia inicial permanecen inmutables. La edición de pendientes permite precisar la descripción y vincular la operación omitida.
- El importe aprobado entra una sola vez al simulador y al resumen personal. Aprobado no significa desembolsado.
- Se conservan los reportes de Auditoría de Jefatura en su flujo existente; Administración puede consultarlos con `?vista=jefatura`.

## Alcance y presentación

Resumen, ficha propia, asistencia propia y solicitudes de corrección, puntualidad, innovación, referidos, registros propios, incidencias personales, auditoría y Mis Bonos y Descuentos. Se bloquean por ruta y RPC las opciones de otros perfiles y la gestión de liquidaciones, cierres y configuración. Los permisos operativos de bancos no se modifican.

Se reutilizan paneles, KPI, filtros, tablas compactas, fechas y componentes Untitled UI del proyecto. Las tablas de clientes comienzan por DNI y Cliente. Las acciones de fila usan iconos y tooltip. La información de la ficha laboral debe existir realmente; no se crea una asignación para disimular datos faltantes.

## Instalación y verificación

Usar `refactorizacion_compensaciones/scripts/facturacion-development.cjs`, limitado por la configuración `DATABASE_ENVIRONMENT=development`. El ejecutor respalda las definiciones previas, instala solo funciones afectadas y migración de permisos, prueba con fixtures transaccionales y las revierte antes de conservar definiciones. La instalación de producción queda pendiente.

Orden: SQL66, SQL69, funciones afectadas de SQL20/29/59, SQL67, simulador SQL30 y migración SQL68 con actor administrativo. No ejecutar completos los archivos históricos para actualizar unas funciones.

## Resultado del 29/10/2026

Aplicado únicamente en desarrollo. Reporte verificable: `refactorizacion_compensaciones/ejecuciones/facturacion-2026-10-29T21-04-26-631Z/report.json`, con estado `passed`, `applied=true` y `fixturesReverted=true`. Los respaldos de definiciones, ACL y permisos están en esa carpeta y deben conservarse localmente.

- Frontend: 781 pruebas aprobadas, 14 omitidas por la suite, ninguna fallida. TypeScript y build Vite aprobados.
- Ajuste final de Puntualidad: 15 pruebas específicas aprobadas, incluidas las nuevas consultas FAC de uniforme/indisciplina y la conservación del endpoint ATC. Las tablas de Facturación reutilizan el detalle del resumen personal; no llaman a la RPC exclusiva de ATC.
- Auditoría en PostgreSQL aislado: ocho escenarios aprobados, incluidos permisos bancarios, identidad, duplicados, cronología, aprobación independiente y cierre.
- Contratos de resumen/descuentos y regresión de Jefatura: 35 pruebas aprobadas.
- Base de desarrollo: aislamiento propio, diez conceptos, ACL, permisos bancarios, bloqueo de mutaciones genéricas, recompensas de 20/0.20 desde configuración, cálculo único, primer hecho sin multa, uniforme diario y conservación del estado económico tras revertir fixtures.

Limitación: pruebas de una sola sesión; no se realizó una prueba de carga concurrente. El rollback de fixtures no revierte secuencias PostgreSQL. No se publicó matriz, desembolsó dinero ni modificó producción.

Revisión por navegador con la sesión Facturación: panel con diez conceptos y tarifas configuradas; menú personal; formularios de Error de Pago/Operación Extra; resumen económico; asistencia sin importación administrativa; innovación con usuario propio y descripción ampliable; tres tablas personales de Puntualidad; Liquidaciones redirige a 403. No se guardaron reportes reales durante esta revisión.

Datos pendientes del perfil de prueba: el motor informa `ASISTENCIA_INCOMPLETA` por tres jornadas esperadas sin consolidar en octubre de 2026. Debe completarse desde el proceso administrativo real de asistencia; los importes provisionales no son una confirmación de pago.
