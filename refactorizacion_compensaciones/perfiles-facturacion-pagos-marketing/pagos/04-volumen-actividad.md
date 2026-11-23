# Pagos · volumen y actividad (desde `/operaciones/bcp`)

El Esquema 12 organiza a Pagos "en función de la carga transaccional, los bancos asignados, el soporte transversal y la modalidad". Esa carga no está escrita en el documento como regla de dinero: es la **actividad real** que ya se registra en Operaciones. Este archivo define cómo leerla. Solo lectura; no se toca nada de `/operaciones/*`.

## Qué atiende Pagos en esa pantalla

La pantalla `/operaciones/bcp` agrupa tres flujos por banco: **Efectivización**, **Pago Deuda** y **POS** (más Efectivización TC y Pago Deuda TC). Cada fila de la tabla es una operación con:

| Dato | Para qué sirve como medida de actividad |
|---|---|
| Flujo | Separar efectivización, pago de deuda y POS |
| Facturación (Boleta/Factura) | Operación emitida |
| Derivó | Si la operación se pasó a otro (soporte cruzado) |
| Monto, Comisión, Transferencia | Valor movido |
| Estado (Pendiente, Pagado, …) y Hora | Operaciones **pagadas** por día |
| Cierre (Sin Cierre de Caja / cerrado) y Caja Inicial, Saldo Banco, Salidas, Ganancias | Cierre diario y cuadre |

En desarrollo hay una sola operación de ejemplo (BCP, efectivización de S/ 1,000, pagada el 16/11): suficiente para ver la estructura, no para medir volumen.

## De dónde sale cada dato en la base

La tabla `tb_operacion_proceso` ya guarda quién procesa y quién deriva: `id_usuario`, `id_usuario_gestor`, `id_usuario_reasignado`, `flag_derivado`, `id_usuario_deriva`, `tipo_servicio`, banco de la empresa de salida y estado. SQL 88 ya crea índices para **atribuir la actividad operativa a un usuario** (usa `COALESCE(id_usuario_gestor, id_usuario)`). No hace falta captura nueva.

## Indicadores propuestos (informativos, no pagan)

| Indicador | Definición | Por quién se ve |
|---|---|---|
| Operaciones pagadas | Cantidad de operaciones en estado Pagado por colaborador, banco y flujo en el periodo | Cada persona; el Jefe Superior ve a todos |
| Monto pagado | Suma de Transferencia de esas operaciones | Igual |
| Derivadas / recibidas | Operaciones que derivó o recibió de otro | Jefe Superior |
| Días con cierre a tiempo | Días con cierre y vouchers dentro de las 48 horas | Ya existe en Control de Pagos |
| Carga por cartera | Operaciones del banco asignado frente al total de la sede | Jefe Superior |

## Dónde mostrarlo

Una sección **Actividad** dentro de Control de Pagos (misma opción, no una nueva). Cada fila lleva una flecha "Ver en Operaciones" que abre el banco y flujo correspondiente. Se evita una opción más en el menú.

## Lo que esto no hace (decidido: solo informa)

No crea un bono ni una penalidad por volumen. El Esquema no define montos por carga; si se quisiera pagar por volumen sería una regla nueva que Administración debe aprobar (ver pendientes).

## Cómo contrastar el cargo con la actividad

| Cargo | Se espera ver |
|---|---|
| Jefe Superior | BBVA (incluye SafetyPay BBVA) más soporte a cualquier cartera: derivadas y recibidas altas |
| Operador Alta Demanda | BCP con volumen alto; derivaciones a SafetyPay y tarjetas |
| Encargada Cartera Media | Varios bancos (Interbank, Scotiabank, BanBif); distribución dinámica |
| Asistente Virtual | Scotiabank y BanBif, volumen bajo, sin tardanza por minuto |

Si la actividad real no coincide con el cargo, el Jefe Superior lo ve y ajusta la asignación en Operaciones; Compensaciones no reasigna carteras.
