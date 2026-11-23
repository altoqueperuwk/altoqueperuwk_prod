# 04. Reglas financieras y cierre de caja

> Corte: 19/11/2026. **Verificado** significa comprobado en el código local, no ejecutado en desarrollo o producción. **Inferido**, **Propuesto** y **Pendiente** señalan expresamente otros niveles de evidencia.


## 1. Dimensiones para interpretar un importe

Toda comparación debe fijar servicio, empresa, cuenta, banco, ruta activa, dirección, estado, período y fuente. Recaudación, transferencia, gasto y ganancia tienen granos distintos. No comparar automáticamente el total de depósitos de un Excel con Ganancias, ni una tabla filtrada por depósito con un KPI del ciclo de registro/pago.

| Fecha / límite | Uso observado | Consecuencia |
|---|---|---|
| Depósito cliente | Archivo bancario, retención, duplicidad, reglas especiales de ganancias | Puede ser de ayer aunque se registre hoy. |
| Registro interno | Ingresos del ciclo, filtros asistidos | Atribuye actividad ingresada después de la apertura. |
| Pagado | Reconocimiento de salida en varias ramas | Puede ocurrir en otro ciclo que el depósito. |
| Pendiente / registro de deuda | Ventana de compatibilidad de match (±24 h) | No equivale a ventana de duplicados. |
| Apertura de caja | Inicio del ciclo operativo mutable | No tiene por qué ser 00:00. |
| Cierre y sus IDs por pierna | Congelación/atribución histórica | Una operación puede aportar ingreso a un cierre y salida a otro. |
| Día Lima seleccionado | Rango usado por bandejas/reportes | Puede incluir más de un ID de cierre del mismo día. |

## 2. Cálculo de efectivización

Las funciones de cálculo se encuentran en [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4416](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4416), [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4464](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4464) y [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4516](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4516).

### Servicio

- Si depósito < mínimo de depósito, comisión = comisión mínima.
- En caso contrario, comisión = tasa de servicio / 100 × depósito.
- Si extra > 0, se suma al resultado.
- Transferencia = máximo(depósito − comisión calculada, 0).
- El resultado y la transferencia se redondean a dos decimales. En el umbral exacto se usa la rama porcentual, no la rama «menor que».

No asumir que comisión del servicio es ganancia neta: faltan gastos bancarios. Tampoco asumir que transferencia resta otra vez las comisiones de banco; éstas se registran en resultados separados.

### Banco de ingreso

ITF implementado = floor(max(depósito,0)/1000) × 0.05. Se cobra por bloques completos de S/1,000. El parámetro de ITF permanece en la firma, pero esta fórmula usa el valor fijo del cuerpo.

Si `flag_por_sol` es verdadero: resultado = ITF + comisión fija. En la otra rama: comisión porcentual con mínimo, se suma ITF y se aplica IGV porcentual a ese subtotal si corresponde. El IGV no se aplica de la misma forma en ambas ramas. Se redondea a dos decimales.

### Banco de salida

ITF usa el monto de transferencia y los mismos bloques completos. Si existe cuenta de salida, se recuperan sus tasas: banco destino del cliente igual al banco de salida → comisión propia, interbancaria cero; distinto → propia cero, interbancaria de la cuenta. Resultado = ITF + las comisiones efectivas, redondeado a centavos. No sumar simultáneamente ambas tasas cuando la selección de cuenta ya eligió una rama.

Las reglas aplicadas se copian al proceso; cambiar una regla actual no demuestra que deban cambiar operaciones pasadas. Los parámetros exactos y sus consumidores constan en 02.

## 3. KPI bancario vivo: lectura y presentación

[src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-kpis.ts](../../../src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-kpis.ts) tiene habilitado el lector v2 y complementa gastos de salida y, para cuentas específicas, ganancias especiales. SafetyPay usa otro hook/función. El antiguo lector y funciones de sincronización siguen en el repositorio; no confundir existencia con tarjeta activa.

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:7893](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L7893) construye agregados por empresa/cuenta y apertura de caja:

| Magnitud | Criterio económico del v2 vivo |
|---|---|
| Caja Inicial | Suma separada de saldos iniciales de cajas del contexto; no se incorpora a toda fórmula SQL de caja actual. |
| Caja Recaudación / total_recaudado | Depósitos del ingreso, registro desde apertura, cierre de ingreso abierto y estado elegible; evita Directo Caja. Las reglas por derivación permiten atribución aunque haya otro cierre global. |
| Ingresos visibles | Movimientos manuales OTROS sin proceso + directos a caja. No equivale a toda la recaudación comercial. |
| Salidas | Transferencias elegibles por contexto de salida y fecha de pago desde apertura; incluye salida de Pago Deuda Procesado cuando existe movimiento; incorpora manuales OTROS. Hay ramas que evitan duplicar principal de deuda entre proceso y movimiento. |
| Gastos | Comisión bancaria de ingreso reconocida en el ingreso + salida reconocida en su período + gastos manuales aplicables. |
| Ganancias | Depósito − transferencia − gasto de ingreso − gasto de salida de procesos elegibles; excluye Directo/Retorno/Retorno Directo y todo Pago Deuda de esa fórmula. Añade ganancia del movimiento PAGO_DEUDA_COMISION Pagado, de ingreso, del ciclo abierto. |
| Pendiente Transferencia | Importes positivos por contexto de salida excluyendo Eliminado, Pagado, Procesado, Devuelto y Rechazado. |
| Retenido | Cálculo por cuenta/ventana/banderas y estados; no equivale a sumar cualquier fila visible como Pendiente. |

En efectivización se restringe a estados ID 3/4; otras familias tienen sus condiciones propias. No reemplazar la expresión SQL por una regla universal «todos menos eliminados». La ganancia comercial del ciclo puede incluir operación Pendiente elegible; no se define globalmente como sólo pagadas.

La fórmula **SQL** de `caja_actual` usa ingresos comerciales elegibles + directos + ingresos manuales − salidas comerciales − salidas de deuda − salidas manuales. Caja Inicial queda separada en ese retorno. La tabla de caja persistida mantiene acumulados mediante movimientos/deltas. Ninguno debe asumirse idéntico al Saldo Banco mostrado sin comparar fórmulas y período.

### Saldo Banco del frontend

[src/features/operaciones/efectivizacion/bancaria/utils/saldo-banco.ts](../../../src/features/operaciones/efectivizacion/bancaria/utils/saldo-banco.ts) aplica:

```text
recaudación disponible = 0 si la tupla empresa:banco:cuenta está en el conjunto fijo
                        caja_recaudacion (o total_recaudado) en los demás casos
Saldo Banco = Caja Inicial + Ingresos + recaudación disponible − Salidas
```

El conjunto fijo contiene `5:3:33, 8:3:7, 7:4:16, 5:2:4, 6:2:5, 4:2:3, 11:2:12, 12:2:14`. **Su orden es empresa:banco:cuenta**. Esta exclusión es por cuenta completa; no evalúa fila por fila la disponibilidad actual. No cambia la tarjeta Caja Recaudación. Un saldo negativo con caja inicial cero puede ser resultado de esta fórmula y no prueba por sí mismo un error de suma o falta de dinero real.

### Gastos y ganancias complementarios

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:8700](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L8700) separa comisión bancaria de salida, excluye flujos Directo/Retorno/Retorno Directo, conserva contexto de salida y cambia atribución entre vivo e histórico. No añadirlo ciegamente otra vez si Gastos ya incluye esa pierna.

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:1534](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L1534) aplica a Scotiabank empresa/cuenta 5/33 y 8/7, y BanBif 7/16. Trabaja con depósito del día anterior a consulta (lunes resta dos días, domingo resta uno: ambos apuntan a sábado). Modalidad Mismo Día exige pago en fecha del depósito; Día Siguiente, en fecha consultada; sólo pagadas y ganancia no negativa. En vivo agrega comisión de deuda cobrada, en histórico no agrega ese complemento. No usa aquí un calendario general de feriados. No convertir esta excepción en fórmula de todos los bancos.

## 4. SafetyPay

[src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-safetypay-kpi.ts](../../../src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-safetypay-kpi.ts) consume [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:4317](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L4317). La ruta activa puede ser SafetyPay bajo URL Interbank.

La función separa `ingreso_periodo`, `salida_periodo` y `pendiente_actual`. Para vivo, ingreso sin cierre de ingreso, registrado desde apertura, y global abierto o derivado; salida pagada desde apertura con sus condiciones de cierre/derivación; pendiente conserva cierre global abierto. Excluye retenidas, eliminadas y flujos directos/retornos indicados en el cuerpo.

Recaudación y ganancia se reconocen en el período de ingreso; salidas y gasto de salida, en el período de pago. Esto evita arrastrar como nueva recaudación cualquier operación que aún deba salir. Histórico admite IDs de cierre global/ingreso/salida y un fallback por día Lima del cierre. **Total Transferencia cuenta transferencias, no soles.** Empresas Derivadas agrupa importes de salidas pagadas por destinatario.

Si no hay nuevos ingresos después de la apertura, no se justifica que el KPI vuelva a sumar todo el histórico por el simple hecho de existir operaciones pasadas. Confirmar con filas, fechas y cuerpo remoto antes de diagnosticar una incidencia de producción.

## 5. Retención y abono: autoridades que coexisten

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:1479](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L1479) clasifica ocho tuplas. **Su orden conceptual es empresa:cuenta:banco**, distinto del conjunto frontend. BCP usa ventana del día calendario en Lima desde 00:00, sin calendario hábil en ese helper. Scotiabank/BanBif usan ciclo móvil con límite 21:00 según la hora actual. Ese helper devuelve fuera de horario falso y no consulta reglas de abono. Lo usan registro/importación en las ramas trazadas.

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:1350](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L1350) y [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:1407](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L1407) siguen coexistiendo. La variante por ruta conserva una ventana ayer 21:00 → hoy 21:00 diferente de la ventana móvil del helper hardcodeado. Identificar el consumidor antes de explicar por qué una fila está retenida.

[backend/backend_implementacion/12.recaudacion_cortes_abonos.sql](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql) introduce calendario, reglas de abono, lotes y operaciones de lote. Las reglas contienen ruta/empresa/cuenta, hora de corte, base DEPOSITO/CORTE, días hábiles, hora de liberación, automatización y estado. El cálculo de días hábiles usa calendario administrado y fallback lunes-viernes.

La migración declara valores iniciales: SafetyPay dos días hábiles a las 14:00; Scotiabank/BCP cero días; BanBif uno; corte/liberación 21:00 y base CORTE para Scotia/BanBif; BCP 00:00 y base CORTE. **Son valores del script, no lectura de la configuración instalada de todas las cuentas.** No afirmar que «BCP siempre libera al día siguiente» o que «BanBif siempre usa exactamente la misma ventana» sin contrastar el camino activo, lote y configuración.

El archivo contiene programación de cierre a las 22:30 Lima (`30 3 * * *` UTC), y funciones de corte/liberación. No se verificó instalación, estado o ejecuciones de cron. Que exista configuración de abono no demuestra que todos los KPI y el Saldo Banco dejen de usar listas fijas.

## 6. Pago Deuda: principal, retorno y comisión

Transferido crea salida del principal; devolución/match registra o reclasifica ingreso de retorno; cobro de comisión crea su movimiento específico en la cuenta habilitada receptora. La ganancia de comisión se atribuye a **esa cuenta**, que puede diferir del banco solicitado por el cliente y del banco que recibió su devolución.

No sumar el principal devuelto como ganancia. La corrección transversal del KPI v2 excluye Pago Deuda de depósito−transferencia y usa `monto_ganancia` de PAGO_DEUDA_COMISION Pagado. La suma de comisiones de solicitudes todavía no cobradas o cobradas en otra cuenta no tiene por qué igualar Ganancias de Habita–BBVA.

El match individual reserva familia/retorno, valida DNI y ±24 h, y reutiliza el ingreso de efectivización si ya existe. Al reclasificarlo como PAGO_DEUDA_DEVOLUCION se eliminan gastos/ganancia comerciales previos que no correspondan, sin insertar de nuevo el ingreso completo. Match múltiple distribuye el único retorno en tabla puente. Detalle y guardas en 05 y contratos en 02.

## 7. Cierre de caja y atribución

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3453](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L3453):

1. Reserva la caja con FOR UPDATE NOWAIT; contención puede retornar `CIERRE_EN_PROCESO`. No confundir con todos los errores 55P03.
2. Determina fecha de cierre del servidor y lee KPI v2 antes de congelar; combina snapshot con datos económicos calculados por servidor.
3. Persiste `tb_caja_operativa_cierre` con apertura/cierre, importes, conteos y snapshot.
4. Ejecuta [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3351](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L3351) para distinguir ingreso y salida; trata familias de deuda, derivados y retenciones.
5. Asocia movimientos elegibles; no cierra indiscriminadamente ingresos retenidos ni movimientos de procesos pendientes/rechazados excluidos por las guardas.
6. Pone acumulados **incluido saldo inicial** a cero y mueve `fecha_apertura` a ahora. No se verificó un arrastre automático universal de caja actual a caja inicial; esta función no debe describirse así.
7. Sincroniza metadatos de ruta/histórico y devuelve resultado. Tiene una rama idempotente cuando no hay nueva actividad desde el último cierre.

La asociación de Pago Deuda distingue SOLICITUD por ingreso, BANCO por salida y RETORNO por ingreso. Las ramas de BANCO contemplan devolución o estados Procesado/Pagado con enlaces/importe devuelto suficientes. No deducir elegibilidad únicamente del nombre Pagado.

Una operación con ingreso ya cerrado puede seguir pendiente de pago; su salida pertenece a otro ciclo. Un depósito de ayer registrado hoy puede formar parte de la recaudación/ganancia actual. El histórico no debe reconstruirse sumando sólo depósitos del día.

Hay funciones de cierre por ruta y reapertura con guardas, inventariadas en 02. Su presencia no autoriza al futuro agente a usarlas ni garantiza cierre uniforme por calendario para todas las cuentas.

## 8. Histórico y exportación

### Diferencias del lector histórico que requieren contraste

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:8367](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L8367) **no es una copia congelada del lector vivo**. Devuelve Caja Inicial y Caja Actual desde el cierre persistido, reconstruye importes con atribución y fallback global para registros antiguos, y fija Pendiente Transferencia/Pendiente Depositar en cero en su proyección.

En el cuerpo revisado, Ganancias histórico conserva la expresión comercial por proceso; no aparece la misma exclusión general de Pago Deuda ni el agregado de movimientos PAGO_DEUDA_COMISION del v2 vivo. Las cuentas especiales pueden recibir además un reemplazo frontend de ganancias por fecha. **No está verificada la paridad entre vivo, snapshot y reconstrucción histórica de comisiones de deuda.** Se necesita un caso controlado con comisión cobrada en ese cierre; no afirmar que la corrección viva ya se aplica idénticamente al histórico.

Los contadores históricos de Total Efectivizacion y Total Pago Deuda se calculan con COUNT/FILTER de servicio sobre el conjunto de procesos por ruta/cuenta; esos filtros no exigen las banderas de atribución del cierre que sí condicionan importes. **Riesgo inferido:** el conteo puede abarcar un ámbito mayor al cierre seleccionado. Debe contrastarse con datos; no es evidencia de movimientos de dinero duplicados.

En la página bancaria actual se usa `f_get_reporte_cierre`; para histórico, [src/features/reportes/services/reporte-cierre-caja.service.ts](../../../src/features/reportes/services/reporte-cierre-caja.service.ts) ensambla datos con varias RPC. En Reportes, el componente operacional también toma ese ensamblador histórico. No documentar el servicio histórico como simple llamada única a `f_get_reporte_cierre`.

La construcción histórica combina:

- Bandeja unificada y Pago Deuda con límites **por fecha de cierre** en Lima.
- Movimientos por caja y fecha de cierre; excluye retenidos y aplica agrupación de UI.
- KPI v2 de cierre y gastos por **ID de cierre**.
- Ganancias especiales por fecha/contexto cuando aplica; SafetyPay por ID con sus propias reglas.
- Deduplicación por ID de proceso, clasificación de flujo y separación de secciones/pagados/pendientes. Conserva nombres POS y Empresa POS.

`f_get_tb_reporte_cierre_caja_bandeja` puede devolver todos los cierres del día, no sólo uno. **Riesgo a comprobar:** con dos cierres de una cuenta el mismo día, filas filtradas por día pueden abarcar ambos mientras KPI consulta uno. No se ha demostrado un error de datos, pero una comparación financiera debe resolver ese ámbito antes de declarar conciliación.

El reporte contiene secciones de efectivización, derivados, POS, deuda y movimientos; las estructuras históricas también conservan pendientes. No asumir que todos los exportadores incluyen únicamente Pagado: revisar sección y consumidor. Las columnas de comercio POS son descriptivas y no cambian importes o reglas de inclusión.

## 9. Agrupación de Movimientos y evidencia

[src/features/operaciones/efectivizacion/bancaria/utils/bancaria-bandeja-data.ts](../../../src/features/operaciones/efectivizacion/bancaria/utils/bancaria-bandeja-data.ts) agrupa por `id_operacion_proceso` y toma con `find` el primer INGRESO y la primera SALIDA del grupo, no la suma de todos los asientos del mismo signo. Los manuales sin proceso permanecen separados. **Inferencia de riesgo:** si un proceso tiene más de un ingreso/salida del mismo signo, el monto mostrado podría no representar su total bruto. No se comprobó si ocurre en datos reales; la conciliación debe conservar el detalle antes de agrupar.

«Pendiente Transferencia» es un pasivo operativo estimado por reglas de procesos; no existe evidencia aquí para equipararlo sin más a «depósitos pendientes de ingresar al banco». Definir ese segundo término con el negocio antes de crear otro indicador.
