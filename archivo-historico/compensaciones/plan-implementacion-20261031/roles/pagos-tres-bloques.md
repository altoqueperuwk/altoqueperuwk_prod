# Área de Pagos: Tres Bloques de Implementación

Fecha: 03/11/2026, America/Lima. **Bloques 1, 2 y 3 instalados en desarrollo, SQL88/89/90.** El bloque 3 incorpora Control de Pagos y atribución de Registro Nuevo al gestor. Ver [bloque 1](../../avances/pagos-orquestacion-1-20261103.md), [bloque 2](../../avances/pagos-orquestacion-2-20261103.md) y [bloque 3, pruebas y límites](../../avances/pagos-orquestacion-3-20261103.md). No acredita producción ni cambios de tarifas o asignaciones reales.

## Cuenta de Inicio Validada

- Usuario: `bcp_uno`, Junior Eugenio Pingo Ipanaque.
- Rol de acceso visible: **Área de Pagos**. Cargo laboral activo: **Operador de Alta Demanda**. Sede: Lince. Horario visible: 09:00–18:00.
- Menú actual: únicamente Operaciones. El editor administrativo muestra BCP, POS y Pago Deuda seleccionados; no hay permisos de Compensaciones seleccionados.
- Se revisó Administración por DOM con la autorización del usuario y se restauró la sesión de `bcp_uno` al finalizar. No se guardó el editor de permisos.
- Evidencias: [menú inicial](../../../archivo-historico/refactorizacion_compensaciones/capturas/pagos-validacion-20261103/01-menu-antes.dom.txt), [permisos iniciales](../../../archivo-historico/refactorizacion_compensaciones/capturas/pagos-validacion-20261103/02-permisos-antes.dom.txt) y [cargo validado](../../../archivo-historico/refactorizacion_compensaciones/capturas/pagos-validacion-20261103/03-asignacion-bcp-uno.txt). No se guardaron contraseñas en estos documentos.

El cargo se obtuvo de Colaboradores, no del nombre de la cuenta ni de su banco. La fila de Operador ya contiene S/ 0.70 por Registro Nuevo y Efectivización en el MD vigente; coincide con el PDF y no fue modificada.

## Hallazgo Resuelto por el Bloque 1

La validación inicial encontró que `useCompensacionPerfil` distinguía ATC, Jefatura y Facturación, pero no Pagos. SQL88 y frontend ya incorporan su perfil personal y validación de cargo vigente. Dashboard y Asistencia dejan de derivarse a la presentación general. La regresión y el DOM de `bcp_uno` verificaron la corrección.

El usuario asignó los accesos de menú antes de iniciar la implementación. Se conservaron esas filas, aplicando una política de rutas que presenta solamente el bloque personal ya listo. Los accesos operativos existentes se preservan sin añadir bancos por inferirlos del PDF.

## Los Tres Bloques

| Bloque | Opciones y Trabajo | Resultado de Cierre |
| --- | --- | --- |
| **1. Accesos y Resultados Propios** | Perfil Pagos, cargo vigente, menú, Centro de Trabajo, Dashboard y Asistencia personal. Validar RPC y ámbitos; asignar por Administración únicamente las rutas listas y autorizadas. | `bcp_uno` ve sus resultados y solicitudes sin herramientas de gestión global. Menú, cards y URL directa aplican las mismas restricciones. |
| **2. Actividad y Detecciones Operativas** | Registro de Clientes, TikTok Live, Calificaciones, Referidos, Propuesta de Innovación; Abandono de Chat y Error en Registro Manual o Código como detecciones sustentadas. Vincular fuentes reales y actor que realizó cada intervención. | Captura propia, trazabilidad por cliente/operación, revisión independiente e idempotencia; ninguna doble comisión o premio por repetir el expediente. |
| **3. Controles, Liquidación y Validación Integral** | Cierre diario, vouchers, Cuadre Perfecto y Descuadre; consecuencias de Error de Pago Crítico y Error en Cuadro de Comisiones; uniforme/indisciplina y demás resultados propios. Integración económica y pruebas de extremo a extremo. | Cálculo por cargo, consecuencias confirmadas, pagos y reversas trazables; periodos consolidados inmutables y correcciones por procedimiento autorizado. |

### Bloque 1 — Accesos y Resultados Propios

1. Separar el rol de acceso **Área de Pagos** de los cuatro cargos laborales del PDF y de la cartera/bancos autorizados. Comprobar asignaciones vigentes por fecha y evitar que todos los usuarios de Pagos reciban tarifa de Jefe Superior.
2. Reutilizar el Dashboard personal: Seguimiento/Liquidado, estado de origen, detalle, pendientes e información incompleta. No ofrecer la vista general de sueldos ni saldos de terceros.
3. Asistencia propia y solicitud de corrección; sin importar archivos, alterar marcaciones ajenas ni resolver solicitudes. Jefatura/Administración conservan la supervisión laboral.
4. Centro de Trabajo con las mismas rutas del sidebar. Asignar accesos de menú de forma acotada con Administración, conservando BCP/POS/Pago Deuda actuales. Comprobar acceso negativo por URL y RPC antes de cerrar.

### Bloque 2 — Actividad y Detecciones Operativas

**Estado:** capturas propias habilitadas con SQL89. Calificaciones genera `REGISTRO_PRESENCIAL`, no la comisión ATC. TikTok verifica que el gestor real de la operación coincida con el capturador de Pagos. Abandono y Error Manual son expedientes sustentados con revisión administrativa independiente, sin descuentos automáticos. El registro de un cliente no sustituye la intervención de un gestor; una tarifa sin fuente aplicable permanece `EN_REVISION`. La atribución compartida se mantiene pendiente para el cierre integral del bloque 3.

1. Reutilizar las capturas existentes de clientes, TikTok, calificaciones, referidos e innovación, ajustando beneficiario, cargo, reglas y permisos. No copiar tarifas de ATC ni asumir que los mismos intervinientes pueden cobrar dos veces por el mismo concepto y fuente.
2. Registro nuevo y TikTok: identificar si Pagos registró, procesó o validó; enlazar la intervención con una fuente pagada elegible y el plazo de siete días, sin fabricar un cliente nuevo por procesar una operación existente. Probar Pago Deuda final, vencimiento y reversas. La atribución compartida debe quedar explícita antes de producir un importe.
3. Atención/Registro Presencial usa Calificaciones, con su tarifa propia; no hereda por defecto los S/ 2.00 de ATC. Referido mantiene la condición de efectivización al 1%. Innovación requiere decisión e implementación según la política aplicable.
4. Abandono Comercial: sustentar chat, tiempo, atención asumida por Pagos y operación asociada cuando exista. Error Manual/Código: conservar dato original, dato corregido, responsable e intervención anterior a la transferencia.
5. Un hecho tiene un expediente, aunque genere bono del detector y penalidad de otro colaborador. Registrar no equivale a confirmar ninguna consecuencia. Sin autoaprobación ni sanciones directas de Pagos a Tienda.
6. Pancake no tiene fuente disponible confirmada: utilizar evidencia autorizada y revisión sin presentar eso como integración ni fabricar métricas automáticas.

### Bloque 3 — Controles, Consecuencias y Cierre

1. Cierre diario: vincular operaciones, totales, documentos y estado de entrega de la cartera autorizada. Reutilizar el cierre operativo existente; no duplicar tablas ni sustituir la ejecución bancaria.
2. Vouchers: documentar entrega, plazo aplicable y causa justificada. Cuadre/Descuadre: comparar fuentes reales de banco y control; una diferencia sin revisar no genera por sí sola penalidad ni Cuadre Perfecto.
3. Error de Pago Crítico y errores del cuadro de comisiones: revisión competente de Facturación/Administración, sin autoevaluación de Pagos. No calcular «100%» o escalones 30/60/90 sobre una base inventada.
4. Uniforme, indisciplina y asistencia siguen bajo Jefatura/Administración. El usuario confirmó para Pagos: primer hecho pierde el bono y únicamente los posteriores descuentan. Evaluar cronológicamente la pérdida previa; no sancionar por registrar un reporte pendiente.
5. Incorporar solo resultados elegibles/confirmados, conservando tarifa y fuente capturadas. Probar cálculo, aprobación independiente, pago parcial/total, reversa y ajuste posterior al cierre con fixtures revertidos en desarrollo.
6. Revisar las rutas con cada cargo de Pagos, móvil, teclado, temas, exportaciones y evidencia privada. Separar SQL preparado, instalado en desarrollo, validación DOM y despliegue de producción.

## Tarifas de Referencia del PDF

Fuente visual: **ESQUEMA 12.pdf, página 5 (Jefe Superior y tabla maestra) y página 6 (otros cargos y tabla maestra)**. Esta tabla es planificación, no una actualización de tarifas en base de datos.

| Cargo | Puntualidad | Tardanza por Minuto | Cierre Incompleto | Retraso de Vouchers | Cuadre Perfecto |
| --- | --- | --- | --- | --- | --- |
| Jefe Superior de Pagos | S/ 150 | − S/ 1.50 | − S/ 150 | − S/ 50 | S/ 100 |
| **Operador de Alta Demanda — bcp_uno** | **S/ 100** | **− S/ 1.00** | **− S/ 100** | **− S/ 35** | **S/ 75** |
| Encargada de Cartera Media | S/ 75 | − S/ 1.00 | − S/ 75 | − S/ 25 | S/ 50 |
| Asistente Virtual de Pagos | Sujeto a evaluación | No aplica penalidad fraccionada | − S/ 75 | − S/ 25 | S/ 50 |

Tabla maestra: abandono comercial S/ 1; detección/corrección manual S/ 1; innovación S/ 50; atención presencial S/ 0.30; referido 0.40% sujeto a efectivización al 1%; TikTok S/ 1; descuadre − S/ 5; uniforme − S/ 30 e indisciplina − S/ 40 bajo condición previa del bono. Registro nuevo: Jefe Superior S/ 0.30 (p. 5); los otros cargos S/ 0.70 (p. 6). Error crítico: referencia 100% y mínimo fijo S/ 40, cuya base debe precisarse.

## Decisiones Cerradas y Límites

- Cierre/vouchers: dos días, implementados como 48 horas desde el pago. Cuadre requiere revisión bancaria independiente; no se inventó una tolerancia monetaria.
- Registro Nuevo: gestor real, primera operación final pagada en siete días; importe histórico según cargo. No habilita duplicar conceptos por repetir una fuente.
- Uniforme/indisciplina: primer hecho pierde el bono; posteriores descuentan. Se aplica a los cargos donde exista la penalidad configurada.
- Error crítico: pérdida monetaria real sustentada, con mínimo configurado y aprobación independiente. Las cuotas requieren plan de ajustes autorizado; no existe calendario automático de fraccionamiento en este bloque.
- Error de cuadro: base comisiones del mes y tramos de la matriz, con revisión de hechos y sin duplicar ajustes explícitos.
- Pancake auténtico y aceptación con cuentas reales de los otros cargos continúan pendientes; no se fabricaron fuentes ni importes para resolverlos.

Los pendientes permiten capturar sustento y consultar el estado. El importe dependiente de una decisión no confirmada debe quedar en revisión, sin ceros inventados ni descuentos automáticos.

## Diseño y Reutilización

Aplicar el contrato de Compensaciones y la skill `compensaciones-ui`: título, KPI, captura inline, Filtros de Búsqueda y tabla compacta; nombres transversales entre roles; DNI separado de Cliente; estados con pill; fechas y horas en líneas; iconos Untitled UI, acciones con tooltip y confirmaciones de registro mediante toast. Mantener conceptos de solo consulta en Dashboard, sin crear formularios para que un usuario registre su propio descuento.

Planes detallados: [Jefe Superior](04-jefe-superior-de-pagos.md), [Operador](05-operador-alta-demanda.md), [Cartera Media](06-encargada-cartera-media.md), [Asistente Virtual](07-asistente-virtual-de-pagos.md).
