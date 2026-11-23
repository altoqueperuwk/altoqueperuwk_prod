# 01. Mapa funcional de Operaciones

> Corte: 19/11/2026. **Verificado** significa comprobado en el código local, no ejecutado en desarrollo o producción. **Inferido**, **Propuesto** y **Pendiente** señalan expresamente otros niveles de evidencia.


## 1. Navegación y contexto

[src/main.tsx](../../../src/main.tsx) registra las rutas bancarias `bcp`, `bbva`, `scotiabank`, `banbif`, `interbank` y `safetypay` con `BancariaPage`; `pos` y `linkpago` con `AsistidaPage`; `deuda`, `pago-deuda` y `pagodeuda` con `PagoDeudaPage`. `/operaciones/` identifica aquí una familia de rutas, no se ha supuesto una pantalla índice adicional.

La ruta `/reportes/cierre-caja` monta **ReporteCierreCajaOperationalPage**. El archivo anterior `reporte-cierre-caja-page.tsx` también existe, pero no es el componente conectado a esa ruta en este corte.

En [src/features/operaciones/efectivizacion/bancaria/pages/bancaria-page.tsx](../../../src/features/operaciones/efectivizacion/bancaria/pages/bancaria-page.tsx), el contexto se resuelve con [src/features/operaciones/efectivizacion/shared/hooks/use-route-companies.ts](../../../src/features/operaciones/efectivizacion/shared/hooks/use-route-companies.ts) y [src/features/operaciones/efectivizacion/shared/hooks/use-active-company.ts](../../../src/features/operaciones/efectivizacion/shared/hooks/use-active-company.ts): ruta → empresas habilitadas → empresa/cuenta activa → caja. **Empresa de ingreso, empresa de salida y empresa del POS no son sinónimos**. Interbank puede reunir el workspace `interbank+safetypay`; al escoger SafetyPay cambia la ruta operativa activa aunque la URL continúe siendo Interbank. Auditar únicamente la URL omitiría esa diferencia.

## 2. Cadena de recuperación

```mermaid
flowchart LR
  R[Ruta + empresa + cuenta + caja] --> H[Hooks de bandeja / KPI]
  H --> S[Servicios RPC]
  S --> F[Funciones PostgreSQL]
  F --> T[Procesos + movimientos + cajas + catálogos]
  T --> X[JSON / registros]
  X --> U[Filtros y transformación frontend]
  U --> D[DataTable / KPI / PDF / Excel]
```

Las lecturas financieras trazadas pasan por `supabase.rpc(fn, params)` en [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts) y [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts). No se identificaron SELECT directos `.from('tabla')` ni invocaciones Edge en estas raíces. El SELECT real está dentro del cuerpo de cada RPC, documentado en [02](02-inventario-consultas-funciones.md). Esto no afirma que todo el proyecto prescinda de Edge Functions.

## 3. Pestañas bancarias: existencia y visibilidad

[src/features/operaciones/efectivizacion/bancaria/components/bancaria-operational-tabs.tsx](../../../src/features/operaciones/efectivizacion/bancaria/components/bancaria-operational-tabs.tsx) declara ocho claves: `Unificado`, `Pago Deuda`, `Movimientos`, `Eliminados`, `Efectivizacion`, `Derivados`, `POS`, `Retenidos`.

Las cuatro primarias son Unificado, Pago Deuda, Movimientos y Eliminados. Sus rótulos principales son **Efectivización TC**, **Pago Deuda TC**, **Movimientos** y **Eliminados**. En modo compacto otras vistas se ofrecen según la configuración de navegación. `requestedTabs` puede restringirlas; un contexto de billetera digital devuelve una lista diferente (sin estas pestañas). SafetyPay admite Unificado, Movimientos, Eliminados, Efectivizacion y Retenidos, sin Pago Deuda TC. En las otras rutas, Retenidos depende de la ruta o de empresas con retención. No hay ocho pestañas visibles permanentemente.

## 4. Matriz de bandejas y DataTables

Todas las filas bancarias se coordinan en [src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-bandeja.ts](../../../src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-bandeja.ts); las celdas usan [src/features/operaciones/efectivizacion/bancaria/components/bancaria-efectivizacion-table.tsx](../../../src/features/operaciones/efectivizacion/bancaria/components/bancaria-efectivizacion-table.tsx) y [src/features/operaciones/efectivizacion/shared/components/operation-table.tsx](../../../src/features/operaciones/efectivizacion/shared/components/operation-table.tsx), con configuración y acciones del componente de pestañas.

| Vista | Finalidad / lectura | Contexto y aparición | Transformaciones / salida |
|---|---|---|---|
| Efectivización TC (`Unificado`) | `f_get_tb_operacion_bandeja_unificada`, `p_tab=UNIFICADO` | Ruta, empresa y cuenta; estado, documento, código y fechas. Reúne efectivizaciones, derivados atendidos/enviados y POS destinados a esa cuenta. Excluye eliminados. | Etiqueta de flujo por origen/destino; filtro de flujo Todos/Efectivizacion/Derivados Atendidos/Derivados Enviados/POS. POS Solicitado se presenta como Pendiente. |
| Pago Deuda TC | `f_get_tb_pago_deuda_bandeja` | Ruta y empresa/cuenta **de salida**; DNI/código, fecha de cierre en histórico. Excluye retenidos y flujo RETORNO en el tratamiento de esta vista. | Sólo servicio Pago Deuda, ruta de destino compatible; selección, estado y distribución de devoluciones. No representa toda la familia del módulo global. |
| Movimientos | `f_get_tb_operacion_caja` | Caja activa, o empresa si no hay caja; DNI y rango de fecha de cierre histórico. | Se excluye RETENIDO y luego se agrupa por proceso. Hay registros independientes sin proceso. No equivale a un listado bruto de asientos. |
| Eliminados | Lector de procesos o lector de retención según ruta | Estado ID 10, servicio/flujo y empresa/cuenta del contexto. No aparece en la bandeja activa ordinaria. | Etiqueta Eliminado; no debe interpretarse como Pendiente aunque la presentación de otros estados tenga fallback. |
| Efectivizacion (vista específica) | `f_get_tb_operacion_proceso` o `f_get_tb_operacion_retencion_bandeja` | Ruta/contexto; no equivale al agregado Unificado. El lector no-retención puede recuperar orígenes adicionales. | Unión y deduplicación por ID cuando se agregan orígenes. |
| Derivados | Lector de procesos o retención según ruta | Transferencia de atención entre rutas/cuentas, con banderas/origen/destino; no copiar el criterio POS. | Clasificación atendido/enviado por empresa/cuenta y ruta; conserva origen. |
| POS (vista específica) | Mismo mecanismo de lector de procesos | Operación originada en POS y destinada al banco/cuenta; depende de filtros y contexto. | Empresa POS y empresa bancaria son campos distintos. |
| Retenidos | `f_get_tb_operacion_retencion_bandeja` cuando aplica | `flag_retenido=true`, no fuera de horario, cuenta de ingreso. Visibilidad condicionada por reglas/ruta. | Disponibilidad comercial distinta de estado Pagado; liberación no acredita pago al cliente. |

### Parámetros y filtros compartidos

El hook construye parámetros del contrato, no SELECTs del navegador: `p_ruta`, empresa/cuenta de ingreso/salida según vista, `p_nombre_estado`, `p_dni_cliente`, `p_codigo_operacion`, fechas de depósito o cierre y `p_tab` cuando procede. Los nombres y tipos completos por RPC están en 02; no todos se envían a todas las vistas.

Las fechas de día del navegador se expanden a `T00:00:00-05:00` y `T23:59:59-05:00`. Este límite con segundos debe comprobarse frente a registros con fracciones de segundo al final del día. Un filtro de depósito no equivale al filtro de registro o de cierre.

Los badges usan consultas independientes ([src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-tab-badges.ts](../../../src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-tab-badges.ts)); no se debe exigir igualdad automática entre badge, número de asientos, filas agrupadas y filas filtradas por el usuario. El hook reconcilia objetos de filas para evitar cambios visuales innecesarios: esa reconciliación de UI no es conciliación bancaria.

### Estados almacenados y presentados

[src/features/operaciones/efectivizacion/bancaria/utils/bancaria-estado-label.ts](../../../src/features/operaciones/efectivizacion/bancaria/utils/bancaria-estado-label.ts) devuelve Eliminado para ID 10/nombre Eliminado, Pagado para nombre Pagado y Pendiente como fallback para las otras filas que usan esa utilidad. El filtro añade específicamente POS Solicitado (ID 7) a Pendiente. **No generalizar esa equivalencia a Pago Deuda**.

| Dato del sistema | Lectura funcional comprobada |
|---|---|
| Pendiente (habitualmente ID 3) | Operación aún no finalizada como pagada; puede haber ingreso reconocido y/o retención. |
| Pagado (habitualmente ID 4) | Paso de pago registrado internamente. Requiere evidencia externa para conciliación bancaria. |
| Solicitado (ID 7 en POS) | Solicitud asistida; en banco puede visualizarse Pendiente. |
| Procesado en Pago Deuda | Transferencia inicial registrada; no equivale al cobro final de comisión. |
| Retenido / Fuera de horario | Banderas/clasificación temporal además del estado; no deben reducirse a una única etiqueta. |
| Eliminado (ID 10) | Exclusión operativa con tratamiento y evidencia de eliminación. No implica devolución bancaria. |
| Devuelto / Rechazado | Estados incluidos en exclusiones de determinados KPI. Validar por función, no por una traducción global. |

## 5. Acciones, permisos y efectos

[src/features/operaciones/efectivizacion/shared/utils/action-rules.ts](../../../src/features/operaciones/efectivizacion/shared/utils/action-rules.ts) habilita acciones por pestaña, selección y contexto; el servidor vuelve a validar estados, cierres y relaciones. Los botones no constituyen una ACL por sí mismos.

| Acción | Vistas / alcance de UI | Efecto y validación que debe conservarse |
|---|---|---|
| Pagar / derivar / reiniciar | Vistas de proceso: Efectivizacion, Unificado, Pago Deuda, Derivados, POS | Cambia estado/atención o revierte una fase; puede crear o revertir movimientos y actualizar caja. Guardas particulares en cada RPC. |
| Directo | Efectivizacion y Unificado | Clasifica atención directa a caja; no sumar otra vez como transferencia ordinaria. |
| Modalidad | Efectivizacion y Unificado | Modifica modalidad de depósito/reglas aplicadas según contrato. |
| Empresa ingreso / reasignar | Vista Efectivizacion | Cambia atribución; exige contexto y selección. |
| Empresa salida | Vistas de proceso | Cambia cuenta de atención; no confundir con comercio POS. |
| Transferencia / Match | Pago Deuda en reglas de toolbar; también modal de match desde retorno elegible | Enlace de familia/devolución, con validación de importe, DNI, banco, plazo y cierre. |
| Eliminar operación / Excel | Efectivizacion y Unificado, con guardas específicas | Soft-delete/rollback de carga elegible; no borrar historial sin condiciones. |
| Eliminar movimiento | Movimientos | Sólo filas sin proceso, de origen OTROS o TRANSFERENCIA INTERNA bajo condiciones del componente. Directo Caja tiene reversión propia. |
| Reabrir postcierre | Casos específicos | La UI limita a efectivizaciones pagadas con cierre en BanBif/Scotiabank/Interbank; RPC valida el alcance. No es una edición libre del pasado. |
| Descargar / consultar histórico | Página bancaria y Reportes | Lectura/exportación; no ejecuta un cierre ni acredita un movimiento bancario. |

En contexto histórico se pasa `readOnly` y se bloquean acciones operativas del renderer. Los controles de configuración incluyen empresas/cuentas de ruta, caja/saldo inicial, reglas de efectivización y abono; algunas acciones de configuración **escriben**, aunque se llamen reconciliación o sincronización.

## 6. POS y Link Pago globales

[src/features/operaciones/efectivizacion/asistida/components/asistida-operational-board.tsx](../../../src/features/operaciones/efectivizacion/asistida/components/asistida-operational-board.tsx) consume `f_get_tb_operacion_asistida_bandeja` y KPI asistidos. Filtros: ruta, fecha **de registro**, estado, código, DNI, entidad de tarjeta/banco cliente, cuatro dígitos de tarjeta, monto y usuario solicitante/consulta.

Administrador y jefe de tienda pueden consultar un ámbito más amplio en UI; otros perfiles envían usuario solicitante. La función usa el usuario de consulta para evaluar el rol. **Pendiente:** demostrar que todas las rutas de acceso vinculan ese parámetro a `auth.uid()`; no asumir que un control frontend evita suplantar un ID.

El lector admite estados 3, 4 y 7; 10 sólo al pedir Eliminado. Solicitar POS/LinkPago no debe confundirse con pagar: `f_post_tb_operacion_asistida` crea solicitud y calcula reglas, sin generar por sí misma el movimiento de caja de pago. Existe un flujo POS «sin envío» separado.

La tabla muestra POS, Empresa del POS, entidad/tarjeta, depósito/comisión, empresa/cuenta de atención, transferencia, estado, hora y acciones. [src/features/operaciones/efectivizacion/asistida/utils/asistida-delete-permission.ts](../../../src/features/operaciones/efectivizacion/asistida/utils/asistida-delete-permission.ts) permite eliminar POS Pagado a administrador/jefe; LinkPago tiene regla propia. La confirmación muestra datos relevantes y advierte irreversibilidad. La RPC verifica actor y cierres, conserva evidencia y revierte movimientos abiertos elegibles: no cancela un pago externo del proveedor POS.

## 7. Pago Deuda global

[src/features/operaciones/pago-deuda/components/pago-deuda-board.tsx](../../../src/features/operaciones/pago-deuda/components/pago-deuda-board.tsx) recupera solicitudes y familias con [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts). La empresa/banco solicitado, la cuenta que transfiere al cliente, la cuenta que recibe el retorno y la cuenta de comisión pueden ser distintas.

Presentación de estado: comisión registrada → Pagado; devolución confirmada → Devuelto; Procesado/Pagado sin esos hitos → Transferido; de lo contrario → Solicitado. La secuencia visual de pasos no es otra tabla independiente de estados.

Acciones: registrar solicitud, seleccionar cuenta de salida, transferir, editar datos/condiciones permitidas, localizar retornos, match individual/múltiple, directo, registrar comisión, finalizar, reiniciar transferencia o eliminar bajo guardas. La selección múltiple concilia un retorno contra 2–20 deudas compatibles; la pill de conciliación no convierte cada deuda en un ingreso completo del retorno. Ver [ciclo de vida](05-ciclo-vida.md).

## 8. Reporte de cierre y descargas

[src/features/reportes/reporte-cierre-caja-operational-page.tsx](../../../src/features/reportes/reporte-cierre-caja-operational-page.tsx) selecciona banco/fecha y consume bandeja de cajas/cierres; reutiliza pestañas bancarias en lectura con Unificado/Pago Deuda y clasificación Efectivizacion/Deuda/Derivados/POS. [src/features/reportes/services/reporte-cierre-caja.service.ts](../../../src/features/reportes/services/reporte-cierre-caja.service.ts) arma el histórico y [src/features/reportes/services/reporte-cierre-caja-download.tsx](../../../src/features/reportes/services/reporte-cierre-caja-download.tsx) descarga archivos; si hay varios cierres seleccionados puede generar ZIP.

El PDF oficial compartido es [src/features/operaciones/efectivizacion/bancaria/components/bancaria-reporte-cierre-pdf-oficial.tsx](../../../src/features/operaciones/efectivizacion/bancaria/components/bancaria-reporte-cierre-pdf-oficial.tsx). La sección POS conserva: Cod. Op. → POS → Empresa POS → DNI → Depósito → % Comisión → S/ Comisión → Empresa → Cuenta → Transferencia → Estado → Fecha. Empresa POS es comercio, Empresa es cuenta bancaria de atención; ausentes antiguos se muestran como «—». El total de Transferencia usa índice 9. Otros exportadores de solicitudes tienen sus propios contratos; no confundir cualquier reporte con el cierre oficial.

No se descargaron archivos ni se comprobó DOM en esta etapa; se verificaron rutas de código y transformaciones. Las reglas de inclusión actual/histórica y la cobertura temporal están en 04.
