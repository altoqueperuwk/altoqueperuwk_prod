# 05. Ciclo de vida de una operación

> Corte: 19/11/2026. **Verificado** significa comprobado en el código local, no ejecutado en desarrollo o producción. **Inferido**, **Propuesto** y **Pendiente** señalan expresamente otros niveles de evidencia.


## 1. Efectivización bancaria

```mermaid
flowchart TD
  A[Archivo / registro manual] --> B[Mapeo + validación + duplicidad]
  B --> C[Proceso y reglas aplicadas]
  C --> R[Retenido / fuera de horario según ruta]
  C --> P[Pendiente elegible]
  R --> P
  P --> D[Derivar atención]
  P --> S[Registrar pago]
  D --> S
  P --> Q[Match Pago Deuda / Directo según condiciones]
  S --> M[Movimientos + deltas de caja]
  Q --> M
  M --> H[Atribución y cierre por pierna]
  H --> E[Histórico + PDF / Excel]
```

Las flechas resumen rutas posibles, no un autómata que permita cualquier transición. Cada RPC impone condiciones, cierres, estado y actor. El diagrama no implica que toda fila importada genere exactamente el mismo asiento en todos los servicios.

### Captura y normalización

[src/features/operaciones/efectivizacion/bancaria/components/bancaria-excel-upload.tsx](../../../src/features/operaciones/efectivizacion/bancaria/components/bancaria-excel-upload.tsx) utiliza [src/features/operaciones/efectivizacion/shared/utils/excel-parser.ts](../../../src/features/operaciones/efectivizacion/shared/utils/excel-parser.ts); convierte cabeceras/formatos a campos y entrega payload al backend por el servicio. Un contador de filas detectadas es resultado de precarga, no prueba de registros insertados; procesados, omitidos y errores son etapas distintas.

El parser admite rutas/formatos específicos, incluido TXT BCP, XLS/XLSX y formatos HTML bancarios. BCP histórico tiene mapeo por Descripción operación con filtro EFECTIVO y número/hora de operación; el TXT tiene tratamiento dirigido de documento/trama. No extender reglas BCP a otros bancos.

En SafetyPay el mapeo actual toma **Referencia** para código de operación. Mantiene alias de documento e importe y fecha Fecha/Pagado; Pagado es encabezado de fecha/hora, no el campo Estado. El formato nuevo con fecha localizada y AM/PM tiene tratamiento distinto del legado. Se preserva texto/cero inicial en las ramas específicas; el backend filtra estados bancarios admitidos (Pagado/Compra Completada) en vez de considerar cualquier fila válida por tener cabeceras.

### Duplicidad

La clave no incorpora empresa/cuenta bancaria en el predicado revisado: además del DNI, esas dimensiones quedan fuera de esa comprobación concreta. Revisar con negocio el alcance de unicidad del identificador antes de reutilizar esta validación como regla de conciliación externa. El cast de fecha directo a date depende de la zona horaria de la sesión si el valor es timestamptz; no fija explícitamente Lima en ese predicado.

En [backend/backend_implementacion/03.operacion_proceso_y_excel.sql](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql) se compara servicio + código de operación + monto a dos decimales. **No incluye DNI**. La ventana es fecha de depósito candidata ±7 días inclusivos: hasta 15 fechas calendario, no «los últimos siete días desde ahora».

Para servicio SafetyPay, códigos enteramente decimales se comparan quitando ceros iniciales; todo ceros normaliza a 0. Se mantiene cadena, no conversión a Number; alfanuméricos conservan su semántica. Se normaliza tanto entrada como comparación almacenada y se usa bloqueo advisory transaccional con clave compatible. Los demás servicios no heredan esta regla de ceros. Se conserva el código original almacenado.

**Pendiente crítico:** cambiar el origen de Operación/Id. de operación a Referencia puede cambiar el identificador semántico, no sólo su formato. Quitar ceros no iguala dos identificadores diferentes del mismo movimiento. Antes de una auditoría con histórico mixto hacen falta archivos pareados y política de equivalencias; no se modificaron registros en este análisis.

### Registro y reglas

El proceso conserva cliente/documento, código y fecha de banco, carga, servicio, comunidad/modalidad, tasas, resultados, ingreso/salida y ruta. La selección de reglas y cuentas puede ocurrir en distintos helpers; no recalcular pasado con el catálogo actual. Los movimientos enlazados alimentan caja y KPI con las exclusiones de 04.

### Atención, derivación y pago

La atención puede seguir en la cuenta inicial o derivarse; quedan origen y destino. El pago actualiza estado/fecha, crea o ajusta movimiento de salida y recalcula/delta caja según rama. El banco que recibió recaudación y el que pagó no tienen por qué ser iguales.

POS Solicitado aparece como Pendiente en el banco que lo atenderá. Ese rótulo no modifica el estado almacenado. Reiniciar, Directo y rollback son operaciones diferentes con guardas; no deben interpretarse como «deshacer cualquier transferencia bancaria».

## 2. POS y Link Pago

En [src/features/operaciones/efectivizacion/asistida/components/asistida-solicitud-form.tsx](../../../src/features/operaciones/efectivizacion/asistida/components/asistida-solicitud-form.tsx) y [src/features/operaciones/efectivizacion/asistida/components/asistida-operational-board.tsx](../../../src/features/operaciones/efectivizacion/asistida/components/asistida-operational-board.tsx), la solicitud contiene proveedor/comercio, datos de cliente/tarjeta, depósito, comisión y cuenta de atención. `f_post_tb_operacion_asistida` registra la solicitud; no equivale a pago ni añade por sí misma el asiento de pago a caja. La opción POS sin envío usa una función separada.

Al ser atendida desde el banco sigue las guardas de pago y posterior cierre. Los reportes deben conservar proveedor/Empresa POS y empresa/cuenta bancaria separadamente. Eliminar POS Pagado requiere administrador/jefe y validaciones backend de actor y cierres: revierte movimientos abiertos elegibles y conserva evidencia; no cancela pago en proveedor ni devuelve dinero al cliente.

## 3. Pago Deuda: familia y fases

[backend/backend_implementacion/04.pago_deuda.sql](../../../backend/backend_implementacion/04.pago_deuda.sql) y [src/features/operaciones/pago-deuda/components/pago-deuda-board.tsx](../../../src/features/operaciones/pago-deuda/components/pago-deuda-board.tsx) modelan varias filas relacionadas:

| Fase | Evidencia interna / efecto | Qué no demuestra |
|---|---|---|
| SOLICITUD | Pedido del cliente, importe, condiciones, cuenta de comisión y actor. | Que ya se transfirió dinero. |
| BANCO / transferido | Fila de atención de la deuda y salida del principal; estado Procesado en el flujo. | Que el cliente devolvió o pagó comisión. |
| RETORNO | Efectivización enlazada y reclasificada; ingreso de devolución. | Que todo el principal es ganancia. |
| Comisión cobrada | Movimiento PAGO_DEUDA_COMISION en cuenta configurada y flag de registro. | Que toda solicitud del día se cobró en ese banco. |
| Finalización | Estado/pasos internos de operación completada bajo guardas. | Prueba independiente del extracto bancario. |
| DIRECTO_CAJA / RETORNO_DIRECTO | Alternativas explícitas con reglas de movimientos y exclusiones propias. | Equivalencia con una transferencia ordinaria o con otro retorno adicional. |

El helper de familia ordena bloqueos; el de cajas reserva únicamente las cajas implicadas con orden estable y timeout. La concurrencia entre empresas no desaparece si comparten una caja involucrada. Los reintentos acotados atienden 55P03 en funciones permitidas, no errores arbitrarios ni una transferencia externa.

### Match individual

[backend/backend_implementacion/04.pago_deuda.sql:2597](../../../backend/backend_implementacion/04.pago_deuda.sql#L2597) resuelve solicitud a hijo bancario cuando corresponde; reserva retorno/familia; exige efectivización pendiente sin otro match ni salida incompatible, documento coincidente y depósito dentro de ±24 h del hito de deuda. Si el retorno ya estaba enlazado al mismo destino, contempla idempotencia.

Actualiza importes/enlaces de deuda y padre; convierte el retorno en Pago Deuda/RETORNO/Pagado con transferencia equivalente a depósito y comisión comercial cero. Si existía ingreso de efectivización lo reclasifica/reutiliza y corrige gasto/ganancia previos; si no, crea el ingreso mediante helper. El efecto esperado es un único principal entrante. Excepciones dentro de la transacción evitan publicar pasos parciales.

### Match múltiple

[backend/backend_implementacion/04.pago_deuda.sql:2847](../../../backend/backend_implementacion/04.pago_deuda.sql#L2847):

1. Exige entre 2 y 20 IDs sin nulos ni repetidos; ordena y bloquea retorno, deudas y familias.
2. Reintento con la misma distribución ya existente devuelve resultado; con otros IDs, rechaza.
3. Retorno: Efectivizacion Pendiente, positivo, fecha de depósito, sin match/cierre y máximo dos decimales.
4. Deudas: Pago Deuda, flujo BANCO, Procesado, abiertas, saldo pendiente positivo, familias distintas y mismo DNI del retorno.
5. Banco de cada deuda compatible con banco de ingreso del retorno y plazo ±24 h; suma exacta de pendientes = depósito del retorno.
6. Reutiliza una vez el flujo contable individual; inserta distribuciones por saldo y actualiza deudas/padres en la misma transacción.

Ejemplo funcional: pendientes S/1,000 y S/2,000 + retorno S/3,000 → un ingreso de S/3,000 y atribuciones S/1,000/S/2,000. La marca de conciliación describe el enlace; no sumar S/3,000 en ambas deudas ni tratarlo como ganancia. No es un matcher libre de pagos parciales arbitrarios: la suma seleccionada debe coincidir.

## 4. Movimientos manuales y directos

Ingreso/salida manual permite registrar otros conceptos y transferencias internas según configuración. Su proceso puede ser nulo; los KPI v2 sólo toman determinadas categorías manuales (OTROS), mientras el listado puede mostrar otras. Por ello, sumar toda la tabla Movimientos sin filtrar no reproduce necesariamente un KPI.

Directo Caja y sus reversiones tienen funciones propias. Eliminar movimiento sin proceso, eliminar operación asistida y rollback Excel recorren guardas distintas. Mantener motivo, usuario, carga y cierres para explicar el origen de un cambio; no inferir que una eliminación de UI es DELETE físico de toda evidencia.

## 5. Cierre y consulta posterior

Se fija snapshot, se asignan cierres por ingreso/salida y se abre un ciclo nuevo con acumulados reiniciados. Retenidos o fases no elegibles pueden continuar; una salida posterior no vuelve a crear recaudación del ciclo anterior. Reportes construye histórico por caja, fecha y/o ID de cierre según lector.

La operación que desaparece de la bandeja abierta puede seguir existiendo en histórico, otro contexto de cuenta, Retenidos, Eliminados o una familia enlazada. Investigar identidad y todos los vínculos antes de concluir que se perdió. Las exclusiones y excepciones se describen en 04; falta probarlas con fixtures/consultas de un entorno autorizado en una fase posterior.
