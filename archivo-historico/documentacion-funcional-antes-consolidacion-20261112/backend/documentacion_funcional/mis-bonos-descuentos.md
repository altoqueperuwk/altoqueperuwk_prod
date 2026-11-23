# Mis Bonos y Descuentos — ATC

Ruta vigente: `/compensaciones/mis-bonos-descuentos`, con permiso propio de consulta personal. Desde SQL61, Liquidaciones es exclusiva de administración; el enlace antiguo `liquidaciones?vista=bonos-descuentos` redirige al resumen únicamente si ATC posee el nuevo permiso. No habilita acceso a la página administrativa.

El detalle operativo usa `fecha_atribucion` y `codigo_operacion` del motor, para mostrar la fecha real y la referencia comercial, conservando los importes originales. Verificación adicional en `mis-bonos-detalle-fecha-development.cjs`, sin crear fixtures.

## Rendimiento de consulta — 28/10/2026

La comprobación de clientes pendientes podía resolver el estado financiero de operaciones ajenas al cliente antes de aplicar la correlación. El plan medido ejecutó el helper 1.087 veces. Ahora dos CTE `MATERIALIZED` acotan primero las operaciones del cliente y resuelven cada estado una sola vez en esa comprobación; se mantienen las condiciones originales de pago, eliminación y ventana de 168 horas.

`mis-bonos-performance-development.cjs` compara las respuestas completas antes/después en una misma transacción `REPEATABLE READ`, sin crear datos de prueba. Medición directa de PostgreSQL en desarrollo: resumen interno **7.840 → 1.305 ms**, detalle TikTok **8.136 → 1.242 ms**. Liquidado conserva su ruta de consulta independiente. Los tiempos del navegador también dependen de red y autenticación; estas cifras no garantizan una latencia fija.

Aplicado únicamente el helper `f_private_compensacion_mis_bonos_datos(date,text)` en desarrollo, con respaldo y reporte en `refactorizacion_compensaciones/ejecuciones/mis-bonos-performance-*`. Sin cambios de tarifas, reglas, permisos, tablas ni producción.

## Acceso y alcance

Ambas RPC son exclusivamente de consulta. Resuelven identidad mediante `f_private_compensacion_contexto('MIS_BONOS','CONSULTAR')`; exigen alcance `PROPIO`, rol 4 y un colaborador que pertenezca al usuario autenticado. No reciben identificadores de usuarios ni colaboradores. Helpers privados sin EXECUTE para authenticated/anon; RPC públicas solo authenticated. No se cambian tablas, liquidaciones, aprobaciones, pagos ni registros de captura.

## Contrato final

- Resumen: `f_get_compensacion_mis_bonos_descuentos(p_mes date,p_vista text='SEGUIMIENTO',p_tipo text=null,p_concepto text=null,p_pagina integer=1,p_tamano integer=20)`.
- Detalle: `f_get_compensacion_mis_bonos_descuentos_detalle(p_mes date,p_vista text,p_concepto text,p_pagina integer=1,p_tamano integer=20)`.
- Tipos: `BONO`, `COMISION`, `DESCUENTO`; vistas: `SEGUIMIENTO`, `LIQUIDADO`. Filtros opcionales se envían como null, no cadena vacía. Paginación 20/50/100, desde página 1.
- Resumen: `items [{codigo,concepto,tipo,cantidad,pendientes,importe}]`, `total`, `pagina`, `tamano_pagina`, `total_paginas`, `conceptos [{codigo,concepto,tipo}]`, `kpis {bonos,comisiones,descuentos,neto,pendientes}`, `disponible`, `aviso`, `periodo_disponible`, `liquidacion_disponible`, `vista`, `periodo`, `advertencias []`.
- Detalle: `items [{id,clave,codigo,fecha,descripcion,estado,cantidad,importe,pendiente,origen,documento,cliente,operacion}]`, `total`, `pagina`, `tamano_pagina`, `total_paginas`, `codigo`, `concepto`, `vista`, `periodo`, flags de disponibilidad y advertencias. `id` deriva de la clave económica o de seguimiento; no es una PK editable.
- Los KPI suman el conjunto filtrado, antes de paginar. Importe de fila null cuando solo hay pendientes, o falta el periodo/la liquidación oficial. Sin movimientos y con fuente disponible se muestra cero. Los KPI financieros disponibles usan cero cuando no hay importes; no convierten importes pendientes en dinero. Sin fuente disponible usan null.

## Vistas independientes

`SEGUIMIENTO` consume exclusivamente los importes de `f_private_compensacion_liquidacion_simular` del SQL30, filtrando el catálogo ATC y excluyendo sueldo. Sus líneas se identifican como `PROVISIONAL`; no acreditan pago ni aprobación definitiva de nómina. Los bloqueos/observaciones del motor se devuelven en `advertencias` y se explican en `aviso`, sin silenciarlos ni modificar reglas.

Los contadores pendientes se obtienen por separado: eventos PENDIENTE propios y clientes nuevos aún dentro de la ventana de 168 horas, sin operación final pagada. Sus importes son siempre null; una incidencia pendiente, rechazada o anulada nunca se carga como descuento. El evento de captura automática de TikTok se excluye de la cuenta genérica: el helper automático aporta un solo pendiente y deja de aportarlo al habilitarse la operación. Los borradores, rechazados, anulados y clientes expirados no se contabilizan como pendientes económicos.

`LIQUIDADO` consume exclusivamente detalles de la liquidación vigente propia en estado `APROBADA`, `PAGO_PARCIAL` o `PAGADA`. El índice único parcial del SQL19 garantiza una sola versión activa por colaborador/periodo; se excluyen borradores, calculadas, observadas, anuladas y reemplazadas. Se usan importes y nombres de concepto de snapshots oficiales; `estado` mantiene el estado real de la liquidación. No se recalcula ni combina con seguimiento. Liquidado significa incorporado a una liquidación aprobada, no necesariamente pagado totalmente: el estado del detalle permite distinguirlo.

**Nunca sumar las dos vistas:** pueden representar el mismo hecho en distintos momentos.

## Periodos y conceptos

Los importes siguen el **mes económico** del simulador (pago final válido, imputación de evento, asistencia o ajuste). Un cliente registrado en septiembre y pagado en octubre dentro de siete días genera importe en octubre. Los pendientes sin hecho económico se agrupan por **mes de registro/imputación provisional**, en Lima. Por ello el pendiente puede desaparecer de septiembre y el importe aparecer en octubre; no se cambia la fecha original de registro. Un mes sin periodo configurado no se crea automáticamente y devuelve `disponible:false` con aviso.

El catálogo agrupa 18 conceptos: Puntualidad y Disciplina; Colaborador del Mes; Innovación; Seguridad Tarjeta; Meta de Área; Registro Nuevo y Efectivización; Atención Presencial Calificada; Referido; Llamada / Contacto; TikTok Live; Tardanza y los siete descuentos manuales definidos para ATC. Los siete descuentos usan el código del tipo de incidencia para separar las líneas que el motor denomina `PENALIDAD_GENERICA`. No se inventan deducciones cuando no existe una línea económica reconocida por el motor.

Colaborador del Mes agrupa las líneas ya adjudicadas por el motor para atenciones/calificaciones; no convierte cada atención o estrella en un nuevo bono. Meta de Área agrupa las variantes actuales de área/sede. No modifica las reglas existentes de acumulación de esas variantes.

**Límite de negocio preservado:** actualmente SQL30 evalúa Registro Nuevo y Efectivización para todos los clientes creados por el usuario y SQL58 evalúa TikTok por su captura adicional. Por ello un mismo cliente puede producir una línea de cada uno de estos conceptos si cumple ambas reglas publicadas. Este resumen conserva exactamente ese comportamiento, sin duplicar dentro de un concepto ni introducir exclusión mutua por cuenta propia. Cambiar la compatibilidad de ambos incentivos requiere una definición de negocio y modificar el motor, fuera de este backend de consulta.

## Verificación y aplicación en desarrollo

Script: `refactorizacion_compensaciones/scripts/mis-bonos-descuentos-development.cjs`.

Usa `db-development.cjs`, que exige `DATABASE_ENVIRONMENT=development`. Instala únicamente SQL59 dos veces para comprobar idempotencia y abre SAVEPOINT antes de crear fixtures. Toda fixture (eventos, cliente, evidencia, operación, liquidaciones y cambios de estados/versiones) se revierte antes de COMMIT. Sin `--apply-development` revierte también las funciones; con esa opción conserva exclusivamente las cuatro funciones nuevas y sus privilegios. No ejecuta SQL30 ni aplica cambios pendientes de otros archivos. No se aplica en producción.

Comandos:

```
node refactorizacion_compensaciones/scripts/mis-bonos-descuentos-development.cjs
node refactorizacion_compensaciones/scripts/mis-bonos-descuentos-development.cjs --apply-development
```

La fixture de cruce de mes necesita una asignación y una regla publicadas vigentes al inicio del mes de prueba. Dado que los datos reales de desarrollo empiezan a mitad de mes, el script amplía temporalmente la asignación y añade una copia transaccional de las reglas publicadas actuales para ese escenario. Ambos cambios se revierten; no se publica ninguna regla retroactiva ni se cambia el importe real. El helper confirmó que, sin esa precondición, una operación pagada sin regla efectiva no genera importe, que es el comportamiento correcto.

Resultado de la ejecución con `--apply-development`: `development:true`, `applied:true`, `fixturesReverted:true`; **23 verificaciones correctas**. Incluyen idempotencia, 18 conceptos sin sueldo, paridad de ingresos con el simulador, avisos de bloqueo, filtros y entradas inválidas, periodo inexistente, pendientes sin cobro, descuentos aprobados/rechazados/anulados, aislamiento por propietario, TikTok sin doble pendiente y pagado una sola vez, cruce de mes económico, elegibilidad canónica de Registro Nuevo, ejecución con rol authenticated, liquidación oficial vigente sin versiones reemplazadas/anuladas ni sueldo, separación de vistas, pago parcial/pagada, calculada no oficial y rechazo de administrador/anónimo/helpers privados.
