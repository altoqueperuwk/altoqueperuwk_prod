# Referidos registrados después de la efectivización

Fecha: 10/10/2026. Aplicado y probado exclusivamente en desarrollo.

## Regla solicitada

El pago de una operación puede ser anterior al registro del referido, sin límite de diferencia de horas o días. Registrar sigue dejando el referido pendiente. Solo el administrador puede aprobar, tras contrastar la operación.

Se retiró la comparación de fecha de pago >= fecha de registro del referido del helper común de elegibilidad. Se mantiene su firma para no romper los callers. La consulta de candidatos, validación inicial y efectivizaciones adicionales comparten ese helper.

Se conservan las demás reglas: mismo cliente, efectivización pagada al 1%, sin comisión extra ni derivación, exclusiones de tipos no elegibles, operación no consumida, periodos abiertos y prohibición de autoaprobación. No se cambian fechas originales ni las reglas de imputación contable del pago.

## Verificación

- 33 pruebas frontend correctas (referidos, evidencia y seis casos BCP).
- 67 comprobaciones backend correctas con `scripts/referidos-bcp.cjs`.
- Cada caso permite registrar después del pago, se muestra como seleccionable y es aprobado por administrador dentro de una transacción de prueba.
- ATC y Jefatura no pueden aprobar; un segundo intento de resolver la misma solicitud queda bloqueado.
- La elegibilidad también se verificó con fecha de registro hipotética un año después del pago, sin modificar datos.
- Todas las escrituras de prueba se revirtieron. Las seis operaciones originales conservan sus snapshots completos.

| DNI BCP | Base real | Bono calculado en prueba revertida |
| --- | --- | --- |
| 74349643 | S/ 212.00 | S/ 0.85 |
| 75530746 | S/ 2,550.00 | S/ 10.20 |
| 76763506 | S/ 2,000.00 | S/ 8.00 |
| 70021564 | S/ 3,500.00 | S/ 14.00 |
| 70362416 | S/ 3,000.00 | S/ 12.00 |
| 46028120 | S/ 1,980.00 | S/ 7.92 |

Los importes no quedaron aprobados permanentemente; son resultados de pruebas transaccionales. No se añadieron nuevos registros persistentes ni se alteraron los tres registros QA anteriores.

## Carga visible posterior solicitada por el usuario

Después de las pruebas transaccionales, el usuario solicitó ver los seis casos BCP en la tabla. Se guardaron mediante `f_post_compensacion_referido_declaracion`, alternando ATC (24) y Jefatura (15), sin aprobarlos:

| DNI | ID referido | ID evento | Estado |
| --- | --- | --- | --- |
| 74349643 | 79 | 339 | PENDIENTE |
| 75530746 | 80 | 340 | PENDIENTE |
| 76763506 | 81 | 341 | PENDIENTE |
| 70021564 | 82 | 342 | PENDIENTE |
| 70362416 | 83 | 343 | PENDIENTE |
| 46028120 | 84 | 344 | PENDIENTE |

Las notas dicen «QA BCP persistente». Los clientes existentes no tenían nombre disponible: se usó el rótulo de presentación «QA BCP [DNI]» únicamente en la declaración, sin modificar tb_cliente. Los importes declarados corresponden a las operaciones reales BCP y sus snapshots completos permanecen intactos.

Verificación DOM como administrador tras Actualizar: Referidos (9), 8 pendientes de validación y comisión validada S/ 0.00. Se conservaron las tres filas QA anteriores. Los seis nuevos registros quedan guardados en desarrollo para revisión manual.
