# B04 — Marcaciones incompletas antes de liquidar

Fecha: 2026-10-03. Entrega incremental de B1, no confundir con la fase B4 de pagos/cierres.

## Hallazgo

El control `ASISTENCIA_INCOMPLETA` comprobaba si existían todas las jornadas esperadas, pero no si las jornadas registradas tenían una marcación pendiente de resolver. Una fila `FALTA_ENTRADA`, `FALTA_SALIDA` o `PENDIENTE` podía reducir días pagables sin impedir el cálculo persistido.

Esto contradice el criterio de [decisiones beta, asistencia](../levantamiento_web_legacy/10_decisiones_cerradas_beta.md): una marcación incompleta no debe producir un descuento definitivo antes de resolverla.

## Cambio acotado

Archivo: `30.compensaciones_preliquidacion_funciones.sql`.

Función: `f_private_compensacion_liquidacion_simular(bigint, bigint)`.

- Agrega bloqueo `ASISTENCIA_MARCACION_INCOMPLETA`, identificando asignación, jornada, fecha y estado.
- Aplica a presencial con sueldo `POR_DIA` o prorrateo `DIAS_LABORABLES`/`DIAS_PAGABLES`, dentro de su calendario y tramo.
- Excluye virtuales, feriados y días fuera del calendario. No agrega obligación de marcar al personal virtual.
- No bloquea automáticamente `JUSTIFICADO`, `VACACIONES` ni `LICENCIA`; conservan el tratamiento pagable existente.
- No inventa una entrada/salida ni justifica automáticamente una ausencia. El flujo de solicitud y aprobación continúa siendo la autoridad para regularizar.
- `AUSENTE` conserva su tratamiento actual. Las excepciones monetarias aprobadas continúan bloqueadas con `EXCEPCION_NO_IMPLEMENTADA` hasta completar su implementación; no se simula una resolución inexistente.
- La simulación puede mostrar un importe provisional, pero `puede_calcular=false`. El cálculo persistido existente verifica los bloqueos y rechaza crear la liquidación. El frontend debe respetar ese estado, no presentar el importe como definitivo.

Sin nuevas tablas, `ALTER TABLE`, `DROP COLUMN` ni cambios de firmas, ACL o `tb_usuario`. No se recalculan liquidaciones, pagos ni cierres previos.

## Aplicación y reversión

[aplicar-b04.cjs](scripts/aplicar-b04.cjs) reemplaza únicamente esta función y exige desarrollo. Compara el cuerpo contra el destino excluyendo exclusivamente el bloque nuevo: cualquier diferencia ajena detiene el despliegue. Genera `baseline.json` y `rollback.sql` antes del reemplazo.

```powershell
node refactorizacion_compensaciones/scripts/aplicar-b04.cjs <ruta_pg>
node refactorizacion_compensaciones/scripts/aplicar-b04.cjs <ruta_pg> --apply-development
node refactorizacion_compensaciones/scripts/validar-base.cjs <ruta_pg>
```

Sin el argumento de aplicación se ejecutan compilación y pruebas con ROLLBACK. Se usa `SET LOCAL jit=off` exclusivamente en la transacción de pruebas para evitar compilaciones repetidas; no se modifica la configuración del servidor ni la de la función.

## Validaciones

[pruebas-b04.cjs](scripts/pruebas-b04.cjs) reutiliza la regresión B02/B03 y añade:

- Las tres marcaciones incompletas bloquean simulación y cálculo persistido.
- No se crea una liquidación ante esos bloqueos.
- Corrección aprobada mediante RPC desbloquea y restituye el sueldo esperado.
- Justificado, vacaciones y licencia no necesitan marcaciones para conservar el tratamiento pagable.
- Virtual y feriado no reciben el nuevo bloqueo.

Los fixtures y claims JWT son transaccionales y se revierten. Las secuencias pueden avanzar aunque las filas se reviertan; no se reinician. Estas pruebas no equivalen al recorrido integral de pago/cierre ni a una comprobación HTTP desde frontend.

## Orden futuro de producción

1. Obtener autorización explícita y respaldo de la función y ACL **del destino**.
2. Confirmar B01/B02/B03, firmas y dependencias; comparar cuerpos. No usar un respaldo de desarrollo para restaurar producción.
3. Reemplazar únicamente la función de simulación dentro de una transacción. La consulta generadora de `DROP FUNCTION` al final del SQL es diagnóstica; no se requiere ejecutar DROP para este cambio.
4. Ejecutar las regresiones en ensayo, revisar contratos y comprobar que el cálculo persistido rechaza la nueva condición.
5. Tras COMMIT, guardar hashes y evidencia. Si se necesita reversión, restaurar la función del respaldo del destino, sin `CASCADE`, sin tocar datos ni cierres.

## Estado y evidencia

**Aplicado y confirmado en desarrollo**, sin publicación de matriz ni filas operativas creadas.

- Primer ensayo: [fallo de fixture](ejecuciones/B04-2026-10-03T14-22-41-860Z/resultado.json). Se corrigió el tipado explícito `varchar` del parámetro de estado en las pruebas; terminó en ROLLBACK, sin cambios persistentes.
- [Ensayo válido](ejecuciones/B04-2026-10-03T14-25-33-853Z/resultado.json): 91 comprobaciones, ROLLBACK.
- [Aplicación y hashes](ejecuciones/B04-2026-10-03T14-28-26-291Z/resultado.json): **92 comprobaciones aprobadas**, COMMIT. Incluye la prueba adicional para sueldo `POR_DIA`.
- [Respaldo B03](ejecuciones/B04-2026-10-03T14-28-26-291Z/baseline.json) y [reversión B04 a B03](ejecuciones/B04-2026-10-03T14-28-26-291Z/rollback.sql). Comparar siempre el destino antes de usar una reversión, especialmente si hubo cambios posteriores.
- [Diagnóstico posterior](ejecuciones/B0-2026-10-03T14-32-05-597Z/resultado.json): **47 consultas, cero errores y cero advertencias**; 140 funciones inventariadas.
- Lectura independiente posterior: cero colaboradores, asignaciones, jornadas, solicitudes, periodos, liquidaciones y cierres; una única matriz `BORRADOR`. No quedaron fixtures.

Pendientes: excepciones monetarias, compensación específica de trabajo en feriado/descanso y recorrido integral de aprobación/pago/cierre. B2 y el rediseño frontend siguen pendientes. No se ejecutó `npm run build`.
