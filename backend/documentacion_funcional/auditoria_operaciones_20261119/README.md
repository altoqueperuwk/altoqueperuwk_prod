# Operaciones y Cierre de Caja — levantamiento al 19/11/2026

> Corte: 19/11/2026. **Verificado** significa comprobado en el código local, no ejecutado en desarrollo o producción. **Inferido**, **Propuesto** y **Pendiente** señalan expresamente otros niveles de evidencia.


Este corte documenta el árbol de trabajo local de Al Toque. No se modificó React, SQL, componentes, Edge Functions ni datos; no se instalaron dependencias ni se eligió proveedor o arquitectura para IA. Tampoco se ejecutaron consultas contra una base de datos. Las consultas se analizaron como definiciones SQL y contratos RPC.

## Orden de lectura

1. [Mapa funcional](01-mapa-funcional.md): rutas, bandejas, parámetros, transformaciones, acciones y estados.
2. [Inventario de consultas y funciones](02-inventario-consultas-funciones.md): contratos exactos, consumidores, lecturas, escrituras y evidencia por función.
3. [Modelo de datos](03-modelo-datos.md): entidades, campos, claves declaradas, relaciones lógicas y evolución DDL.
4. [Reglas financieras y cierre](04-reglas-financieras-cierre.md): fórmulas, atribución temporal, retenciones y reportes.
5. [Ciclo de vida](05-ciclo-vida.md): registro, pago, derivación, retorno, eliminación y cierre.
6. [Visión conceptual del agente](06-vision-agente.md): objetivos, escenarios y límites; no es un diseño aprobado.
7. [Vacíos y preguntas](07-vacios-preguntas.md): límites de evidencia y decisiones necesarias antes de implementar.

## Cobertura y método

Se rastrearon 84 archivos TS/TSX de Operaciones y Reportes, 11 servicios de catálogo utilizados y 14 archivos SQL activos. Se detectaron 117 nombres RPC referenciados; siguiendo dependencias y funciones de abono/corte se alcanzaron 150 nombres con 152 definiciones, incluidas sobrecargas. No quedaron nombres sin definición dentro de ese rastreo. Un método declarado en un servicio puede no ejecutarse en todas las pantallas: el inventario distingue la referencia del consumo efectivo descrito en el mapa.

El rastreo es estático, no un registro de llamadas. No certifica funciones compiladas, ACL/RLS efectivas, configuración, jobs instalados ni importes de producción. El árbol puede contener cambios locales respecto a Git. [El manifiesto](fuentes-verificadas.json) conserva rutas y SHA-256 del material analizado. No se exploró `archivo-historico/`.

Se tomó la navegación de `src/main.tsx`, se siguieron componentes → hooks → servicios → RPC → helpers → tablas, y se contrastaron transformaciones y exportaciones. Las fichas SQL ofrecen firma y resultado exactos, relaciones léxicas y extractos; el enlace al archivo completo conserva el contexto que no cabe en cada ficha. Los extractos nunca sustituyen el predicado completo.

## Hallazgos que condicionan cualquier conciliación

- Una fila visible no equivale necesariamente a un asiento: Movimientos agrupa por operación, y Pago Deuda conserva una familia de registros.
- «Pagado» es un estado del sistema; por sí solo no acredita una transferencia bancaria externa.
- «Pendiente» bancario incluye POS almacenados como Solicitado. «Eliminado» es una condición distinta.
- El día de depósito, el día de registro y el ciclo de caja pueden diferir. Ingreso y salida tienen atribuciones de cierre independientes.
- Saldo Banco de la interfaz tiene una fórmula distinta de `saldo_actual` persistido y de `caja_actual` del KPI v2.
- Coexisten reglas configurables de abono y condiciones de retención hardcodeadas. No se comprobó que todas las rutas usen una única autoridad de reglas.
- Ganancias de Pago Deuda se atribuyen a comisiones cobradas en la cuenta receptora, no al principal devuelto.
- En históricos hay consultas de filas por fecha de cierre y consultas KPI por ID de cierre. Más de un cierre en el día exige verificación adicional.
- El cálculo histórico de ganancias no replica el complemento de comisiones cobradas del KPI vivo; sus contadores tampoco usan los mismos filtros de atribución que los importes. Se registró como diferencia de código pendiente de contraste con datos.

## Continuar en otro chat

Leer este README y el documento del área solicitada. Para una función concreta, buscar su nombre en el documento 02 y abrir la fuente enlazada; contrastar cambios posteriores al manifiesto. No ejecutar SQL ni corregir hallazgos automáticamente a partir de esta auditoría. La visión del documento 06 no autoriza desarrollo, tablas nuevas, proveedores, pagos ni cambios de estado.

La auditoría anterior `backend/documentacion_funcional/auditoria_operaciones_20261107/` permanece intacta. Este corte evita tratar su JSON de inventario anterior como reflejo actualizado del código.
