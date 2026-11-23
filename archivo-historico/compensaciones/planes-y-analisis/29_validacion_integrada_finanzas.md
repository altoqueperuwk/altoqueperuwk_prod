# Bloque 14 — Validación financiera integrada

Fecha: 5 de octubre de 2026. Entorno: desarrollo exclusivamente.

## Diagnóstico y datos disponibles

La consulta de períodos funcionaba con la cuenta administradora. La ausencia de meses no era un problema del selector: había cero períodos, liquidaciones, pagos y cierres, junto con cinco fichas ficticias existentes.

Se preparó **[FICTICIO DOM] Octubre 2026 — prueba financiera**, período 9, abierto. Se agregaron 100 jornadas manuales sintéticas a cuatro fichas presenciales para completar el calendario del ensayo. Incluyen fechas futuras del mes: **no son marcaciones ni asistencia real**. Las jornadas originales, incluidas las dos marcaciones incompletas, se conservaron.

Las RPC existentes generaron tres liquidaciones sin aprobación:

| Ficha ficticia | Sueldo calculado | Resultado |
| --- | ---: | --- |
| General Puntual | S/ 1,250.00 | Por revisar |
| Operador Tarde | S/ 2,500.00 | Por revisar |
| Virtual sin Marcación | S/ 1,500.00 | Por revisar |
| Part-time mañana | — | Bloqueada por marcación incompleta |
| Part-time tarde | — | Bloqueada por marcación incompleta |

Total: **S/ 5,250.00**. Bonos, comisiones, descuentos y pagos: cero en este ensayo. Los importes proceden de las asignaciones ficticias; no certifican la nómina real ni la política completa de bonos.

## Seguridad del ensayo

- Se verificó el destino mediante la huella del manifiesto ficticio anterior y `DATABASE_ENVIRONMENT=development`.
- Se exigió que no existieran períodos antes de preparar el ensayo. El script no permite repetir la carga sobre el mes creado.
- Se realizó primero un ensayo con rollback; las secuencias pueden consumir identificadores incluso al revertir.
- La carga final usó transacción serializable, bloqueo de ejecución y comprobaciones de integridad. Pasaron 19 comprobaciones.
- No se modificaron usuarios, accesos, fichas originales, asignaciones ni reglas. Se conservaron sus huellas y las de pagos/cierres.
- **No se aprobaron sueldos, registraron pagos ni cerraron meses. No se tocó producción.**
- No se modificaron funciones, tablas ni archivos SQL. La preparación emplea scripts de prueba y las RPC ya existentes.

Scripts:

- [Diagnóstico de meses](scripts/diagnostico-meses-dom.cjs): consulta de solo lectura, ejecutada bajo identidad administradora sin publicar credenciales.
- [Preparación ficticia](scripts/fixtures-finanzas-dom.cjs): rollback por defecto; únicamente `--seed-development` confirma la carga.
- [Manifiesto confirmado](ejecuciones/DOM-FINANZAS-2026-10-05T14-21-05-476Z/resultado.json): identificadores y huellas de las filas agregadas.

No se realizó limpieza. Para retirar las pruebas hay que respetar las dependencias financieras antes de retirar el fixture original; no ejecutar la limpieza antigua de colaboradores sin revisar primero las liquidaciones, detalles, tramos y nuevas jornadas de este manifiesto.

## Validación en la aplicación real

Se recorrieron las rutas normales autenticadas, con consultas al backend, no la vista aislada del bloque 13.

| Pantalla | Comprobación |
| --- | --- |
| Sueldos | Tres filas, total S/ 5,250.00, pagado cero, saldos y estado «Por revisar». |
| Detalle | Desglose guardado separado de la estimación; no aparece formulario de pago para el cálculo sin aprobar. |
| Cierres | Botón «Cerrar mes» deshabilitado; tres bloqueos: estado abierto, dos fichas sin liquidación y tres liquidaciones sin aprobar. |
| Reportes | Tres filas financieras; total y saldo S/ 5,250.00. Lince S/ 3,750.00 y Norte S/ 1,500.00. |

El resumen de Cierres **solo incluye liquidaciones aprobadas, con pago parcial o pagadas**, según el contrato SQL existente. Por eso muestra cero en este ensayo aunque la tabla incluya los tres cálculos por revisar. Se aclararon los textos; no se alteró el cálculo ni se sumaron importes no aprobados.

## Ajustes derivados de la prueba

- «Bloqueos previos» pasó a «Solicitudes pendientes»: esa tarjeta cuenta solicitudes de asistencia y eventos, no todos los impedimentos para calcular.
- Cierres identifica «Total aprobado» y «Resumen aprobado», con explicación sobre los sueldos por revisar.
- Descuentos cero no se presentan con signo negativo.
- El detalle muestra cantidad y tarifa como referencia, sin implicar una igualdad exacta al multiplicar una tarifa visual redondeada.

Capturas integradas de escritorio:

- [Sueldos poblados](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-integrado-14/sueldos-poblados.png)
- [Detalle guardado](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-integrado-14/sueldo-detalle.png)
- [Cierre bloqueado](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-integrado-14/cierre-bloqueado.png)
- [Reportes](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-integrado-14/reportes-poblados.png)
- [Tabla financiera](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-integrado-14/reportes-tabla.png)

## Verificación y límites

- Vitest de Compensaciones: **134 pruebas, 22 archivos, todos correctos**.
- TypeScript: `npx tsc --noEmit -p tsconfig.app.json --pretty false`, sin errores.
- Scripts nuevos: `node --check`, correctos. `git diff --check`, sin errores de espacios.
- No se ejecutó `npm run build`.
- **DOM móvil integrado pendiente:** se solicitó 390 × 844, pero el DOM siguió reportando 1280 px. No se guardan ni presentan capturas de escritorio como evidencia móvil; se restauraron los controles de tamaño.
- No se ejecutaron descargas ni registros de exportación en esta pasada.
- No se validaron aprobaciones, pagos ni cierre efectivo de este mes mediante DOM. No se declara aceptación funcional completa.
- Siguen pendientes conciliación con un mes real y casos financieros con bonos/comisiones/descuentos distintos de cero. Las columnas legacy sin respaldo en el contrato siguen sin inventarse.

Este bloque supera la falta de filas para la comprobación integrada de escritorio; no sustituye la aceptación del cliente ni una conciliación de nómina real.
