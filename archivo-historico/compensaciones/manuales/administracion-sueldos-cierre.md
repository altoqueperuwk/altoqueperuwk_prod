# Administración: Sueldos y Cierre

Guía de operación basada en el contrato de SQL98 (`98.compensaciones_administracion_sueldos_cierre.sql`) y en el código actual de Liquidaciones/Sueldos y Cierres. No acredita instalación, pruebas funcionales, aceptación ni disponibilidad en producción.

## Secuencia de trabajo

| Paso | Acción en pantalla | Antes de continuar |
| --- | --- | --- |
| 1. Seleccionar | En **Sueldos**, elige **Mes visible**; usa Buscar y Estado para localizar al colaborador. | Comprueba mes, persona y estado del período. |
| 2. Calcular | Pulsa **Calcular sueldos** y abre el detalle. | Revisa desglose guardado, bonos, comisiones, descuentos y bloqueos. Calcular no aprueba ni paga. |
| 3. Revisar | Otro administrador examina **Revisión de Fuentes** y decide **Aprobar**, **Observar** o **Rechazar**, con fundamento de al menos diez caracteres en **Comentario u Observación**. | Las acciones dependen de las capacidades del servidor. El revisor no puede ser quien calculó ni el beneficiario. Una observación requiere corregir, **Recalcular** y otra revisión independiente. |
| 4. Registrar pago | Completa **Qué se Paga**, Monto, **Fecha/hora (Lima)**, Referencia y Medio de Pago; agrega comentario opcional, marca **Confirmo el pago…** y pulsa **Confirmar Pago**. | Comprueba destinatario, componente, saldo y desembolso real. El beneficiario no puede pagar su propia ficha. Registrar no ordena una transferencia bancaria. |
| 5. Prevalidar cierre | En **Cierres**, selecciona **Mes a cerrar**, define la **Política de pago** y actualiza la consulta. | Resuelve **Pendientes Antes de Cerrar** y revisa totales, bloqueos y advertencias. |
| 6. Cerrar | Con prevalidación vigente y sin bloqueos, pulsa **Cerrar mes** y **Confirmar cierre**. | Confirma mes, política, cantidad de liquidaciones e importe. El cierre conserva una versión de los importes; no equivale a pagar. |

## Pagos y reintentos

En **Qué se Paga**, usa **Sueldo** (`SUELDO`) para ese saldo, **Comisiones y Bonos** (`COMISIONES`) para ese componente, o **Total** (`TOTAL`) para el saldo conjunto. No mezcles pagos por total con pagos separados en una misma liquidación. La pantalla limita las opciones según la modalidad existente; el monto debe ser positivo, con un máximo de dos decimales, y no exceder el saldo del componente. Si cambias los datos del pago, confirma nuevamente la casilla.

Cada desembolso necesita una referencia única. Ante un error de conexión o una respuesta incierta, pulsa **Actualizar** y consulta **Movimientos de Pago** y el saldo antes de reintentar. SQL98 reutiliza el pago registrado por ese contrato cuando la referencia y todos los datos de la solicitud coinciden: liquidación, componente, monto, fecha/hora, medio, cuenta y comentario. Si cambian, rechaza la referencia reutilizada. No inventes otra referencia para superar el rechazo ni interpretes la reutilización como un nuevo desembolso. Usa una referencia nueva únicamente para un desembolso diferente.

Para corregir un pago registrado, abre **Reversar pago**, indica **Referencia de Reversa** única y **Motivo de Reversa** de al menos diez caracteres, y confirma. La reversa conserva el pago original y añade un movimiento que recompone el saldo; no borres el historial ni la interpretes como devolución bancaria automática. Un pago congelado por el cierre requiere reabrir el período. Bajo cuentas por pagar, SQL98 permite reversar pagos posteriores al cierre con sus restricciones. Consulta los movimientos antes de repetir una reversa; la reutilización exige una solicitud idéntica. La fecha implícita del servidor no cambia la identidad de esa solicitud.

## Política de cierre y correcciones

- **Exigir pago total:** los saldos pendientes bloquean el cierre.
- **Permitir cuentas por pagar:** admite saldos como obligaciones pendientes, con advertencia; no los convierte en pagos ni elimina otros bloqueos. Permite registrar esos pagos después del cierre.

La prevalidación considera liquidaciones faltantes o sin aprobar, solicitudes de asistencia, eventos monetarios y ajustes pendientes, y conceptos aprobados todavía no incorporados. SQL98 entrega una versión vinculada al mes, la política y sus datos. Cambiar mes o política exige una nueva prevalidación; si los datos cambian antes de confirmar, el servidor rechaza la versión anterior y debes actualizar. Si falta la versión o falla la consulta, no continúes.

Para una corrección posterior, registra **Nuevo Ajuste Posterior** en un período destino que admita ajustes: colaborador, concepto, monto positivo con máximo dos decimales, motivo de al menos diez caracteres y enlace de sustento cuando corresponda. La naturaleza proviene del concepto. Otro administrador, distinto del solicitante y del beneficiario, debe revisar el ajuste. Aprobar, rechazar o anular requiere justificación de al menos diez caracteres. Un ajuste aprobado exige recalcular e incorporar el resultado a una liquidación aprobada; no genera un pago por sí solo. Ante respuesta incierta, consulta los ajustes antes de crear otra solicitud.

Si corresponde modificar el mes cerrado, un administrador autorizado abre el detalle del cierre vigente y utiliza **Reabrir período**, con motivo de al menos diez caracteres. SQL98 no exige que sea distinto de quien cerró ni establece un segundo revisor para esta reapertura. El cierre anterior queda **Revertido** y auditable; la reapertura no borra pagos ni historial. Después de corregir, vuelve a calcular/revisar lo necesario y prevalidar antes de un nuevo cierre. **Reabrir revisión** en Sueldos es otra acción: exige independencia del calculador y del beneficiario, liquidación aprobada sin movimientos de pago y período admitido por el servidor.

## Problemas frecuentes

| Problema | Qué hacer |
| --- | --- |
| Cálculo desactualizado o con bloqueo | Corrige la fuente indicada, recalcula y solicita revisión independiente. No apruebes para omitir el bloqueo. |
| No se pudo consultar el saldo, las fuentes o la revisión | Pulsa **Actualizar** en el detalle. Las decisiones y movimientos quedan bloqueados hasta completar la consulta. |
| Referencia duplicada o respuesta incierta | Consulta los movimientos y concilia el desembolso; no cambies la referencia para forzar otro registro. |
| Modalidad incompatible o monto excesivo | Conserva TOTAL o componentes según los movimientos existentes y ajusta al saldo correspondiente. |
| La ficha o la prevalidación cambió | Actualiza, revisa nuevamente los datos y confirma con la versión vigente. No repitas la decisión anterior a ciegas. |
| Cierre deshabilitado | Resuelve bloqueos, revisa la política y actualiza. Si sigue faltando la versión, comunica el error; SQL98 sí la contempla. |
| No hay datos o falló el catálogo | Reintenta la consulta; un error no significa saldo cero ni ausencia de pendientes. |

## Límites y Controles

El código actual de Sueldos ya consulta capacidades y fuentes y utiliza decisiones versionadas. SQL98 incorpora la segregación del beneficiario, del calculador al revisar sueldos y del solicitante al decidir ajustes, además de la versión de prevalidación/cierre. Las discordancias anteriores sobre esos puntos quedan retiradas por lectura de código.

La aprobación de ajustes muestra **Motivo** y valida diez caracteres. La reversa sin fecha explícita conserva una solicitud estable: repetir referencia, pago y motivo devuelve el mismo movimiento. Cambiar su contenido con la misma referencia se rechaza. Ante respuesta incierta, consulta el historial; no inventes otra referencia para el mismo hecho.

Un sueldo aprobado conserva sus importes aunque cambien después las fuentes operativas. El pago autorizado usa ese importe aprobado; una diferencia posterior corresponde a un ajuste. Las RPC antiguas de decisión y cierre quedan como delegados internos: la interfaz utiliza las versiones verificadas. Cierres tiene su propio catálogo de períodos y no necesita consultar el catálogo salarial de Sueldos.

PanCake mantiene el límite conocido de fuente ausente: no deduzcas importes ni confirmes conciliación completa a partir de su ausencia. La aceptación del bloque y su puesta en producción siguen pendientes y quedan fuera de las automatizaciones de este flujo.
