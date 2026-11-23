> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 13. Auditoría de Pagos

Plan de implementación · 31/10/2026 · Fase F3. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Unificar hallazgos sobre pagos, registros omitidos y errores corregidos, separando recompensa del detector y responsabilidad del afectado.

- Nombre transversal de menú: **Auditoría de Pagos**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/auditoria-activa`.
- Situación: Existente; homologar nombre visible y ampliar alcance funcional de Pagos.
- Criterio de acceso: Pagos/Fact: hallazgos; Jefe/Admin: decisión competente.
- Alcance funcional: Errores reportados por Pagos y auditoría financiera de Facturación. Mantener separados el premio del detector y la responsabilidad del afectado; no autoaprobarse.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Auditoría de pagos**. Solicitudes Pagos→jefatura; el texto muestra S/1 al reportante y S/2 de descuento. Sin solicitudes para comprobar sus tipos o decisiones.

Elementos abiertos durante el levantamiento: Resumen de reglas; Filtros y tabla de solicitudes. Scroll/pie: Sin desbordamiento: panel completo de 668 px.

Límite de evidencia: El error reportado por Pagos requiere aprobación de la jefa del asesor según la pantalla. Había cero solicitudes; no se pudo abrir una real ni verificar tipos, formulario o aplicar los distintos errores de Facturación/Pagos del PDF. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe de Tienda | Sí | Reporta/revisa ATC de sede; su premio y su responsabilidad los resuelve Administración. |
| Facturación | Sí | Audita operaciones asignadas y presenta hallazgos; no confirma su premio. |
| Jefe Superior de Pagos | Sí | Consulta/reporta y revisa dentro de su cartera sin autoaprobarse. |
| Operador de Alta Demanda | Sí | Reporta hallazgos de su operación/cartera y consulta resultado. |
| Encargada de Cartera Media | Sí | Reporta hallazgos propios de cartera. |
| Asistente Virtual de Pagos | Sí | Reporta hallazgos de operación remota autorizada. |
| Diseño y Marketing | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Administrador | Sí | Resuelve conflictos, sanciones críticas y premios con evidencia; no autoaprobación. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R12 · Incidencias y hallazgos | P+I | Reporte + evidencia + revisión independiente. Sin descuento por denuncia pendiente; sin autoaprobación. Un caso puede tener responsable, jefe y detector distintos solo si cada regla del PDF lo permite. |
| R13 · Porcentajes y errores críticos | P+I | Cuadro: 30/60/90% por 1/2/3+ errores confirmados, como ajuste mensual único. Error crítico: propuesta 100% de comisión individual de operación afectada, mínimo S/40; nunca capital del cliente o sueldo base. |
| R19 · Antifraude | P+I | Fraude confirmado por Gerencia aplica regla del PDF sobre comisiones del mes; no por alerta automática. Un 100% reemplaza otros porcentajes sobre la misma base para evitar doble descuento. |


Estas son las **21 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C077 | Facturación | Detección Error Pago | Bono (+) | S/ 20.00 | PDF: hallar un error de monto o cuenta antes o después de ejecutarse el pago. (p. 4). | S/20 por error de monto/cuenta confirmado por Gerencia, con operación y evidencia antes/después; una recompensa por hallazgo distinto, no por duplicar reporte. [P+I; R12] |
| C078 | Facturación | Operación Extra | Bono (+) | S/ 0.20 | PDF: hallar operaciones reales no registradas por tienda o Pagos. (p. 4). | S/0.20 por operación real omitida que Facturación identifica y regulariza; verificar existencia y no pagar por crear un duplicado de una ya registrada. [P+I; R12] |
| C079 | Jefe Superior de Pagos | Bono por Reporte de Abandono Comercial | Bono (+) | S/ 1.00 | PDF: Pagos detecta chat abandonado por más de veinte minutos y reporta la falta. (p. 5). | S/1 a Pagos por abandono &gt;20 min comprobado en horario de atención y atendido/reportado; jefe decide caso ATC y Admin el premio si hay conflicto. [P+I; R12] |
| C080 | Operador de Alta Demanda | Bono por Reporte de Abandono Comercial | Bono (+) | S/ 1.00 | PDF: Pagos detecta chat abandonado por más de veinte minutos y reporta la falta. (p. 6). | S/1 a Pagos por abandono &gt;20 min comprobado en horario de atención y atendido/reportado; jefe decide caso ATC y Admin el premio si hay conflicto. [P+I; R12] |
| C081 | Encargada de Cartera Media | Bono por Reporte de Abandono Comercial | Bono (+) | S/ 1.00 | PDF: Pagos detecta chat abandonado por más de veinte minutos y reporta la falta. (p. 6). | S/1 a Pagos por abandono &gt;20 min comprobado en horario de atención y atendido/reportado; jefe decide caso ATC y Admin el premio si hay conflicto. [P+I; R12] |
| C082 | Asistente Virtual de Pagos | Bono por Reporte de Abandono Comercial | Bono (+) | S/ 1.00 | PDF: Pagos detecta chat abandonado por más de veinte minutos y reporta la falta. (p. 6). | S/1 a Pagos por abandono &gt;20 min comprobado en horario de atención y atendido/reportado; jefe decide caso ATC y Admin el premio si hay conflicto. [P+I; R12] |
| C083 | Jefe Superior de Pagos | Detección de Error en Datos Manuales / Códigos | Bono (+) | S/ 1.00 | PDF: detectar y corregir datos mal ingresados antes de transferir. (p. 5). | S/1 al operador que detecta y corrige datos antes de transferir; guardar valor previo/corrección y tiempo. Un caso y primer hallazgo válido, sin autoaprobación. [P+I; R12] |
| C084 | Operador de Alta Demanda | Detección de Error en Datos Manuales / Códigos | Bono (+) | S/ 1.00 | PDF: detectar y corregir datos mal ingresados antes de transferir. (p. 6). | S/1 al operador que detecta y corrige datos antes de transferir; guardar valor previo/corrección y tiempo. Un caso y primer hallazgo válido, sin autoaprobación. [P+I; R12] |
| C085 | Encargada de Cartera Media | Detección de Error en Datos Manuales / Códigos | Bono (+) | S/ 1.00 | PDF: detectar y corregir datos mal ingresados antes de transferir. (p. 6). | S/1 al operador que detecta y corrige datos antes de transferir; guardar valor previo/corrección y tiempo. Un caso y primer hallazgo válido, sin autoaprobación. [P+I; R12] |
| C086 | Asistente Virtual de Pagos | Detección de Error en Datos Manuales / Códigos | Bono (+) | S/ 1.00 | PDF: detectar y corregir datos mal ingresados antes de transferir. (p. 6). | S/1 al operador que detecta y corrige datos antes de transferir; guardar valor previo/corrección y tiempo. Un caso y primer hallazgo válido, sin autoaprobación. [P+I; R12] |
| C114 | Jefe de Tienda | Error en cuadro de comisiones | Penalidad (-) | 30% / 60% / 90% | PDF: descuento escalonado sobre sus comisiones por errores en reportes. (p. 3). | 1/2/3+ errores confirmados del mes: 30/60/90% de comisiones del responsable, como ajuste único. No sumar escalones ni tocar sueldo/bonos; decisión Gerencia. [P+I; R13] |
| C115 | Jefe Superior de Pagos | Error en cuadro de comisiones | Penalidad (-) | 30% / 60% / 90% | PDF: descuento escalonado sobre sus comisiones por errores en reportes. (p. 5). | 1/2/3+ errores confirmados del mes: 30/60/90% de comisiones del responsable, como ajuste único. No sumar escalones ni tocar sueldo/bonos; decisión Gerencia. [P+I; R13] |
| C116 | Operador de Alta Demanda | Error en cuadro de comisiones | Penalidad (-) | 30% / 60% / 90% | PDF: descuento escalonado sobre sus comisiones por errores en reportes. (p. 6). | 1/2/3+ errores confirmados del mes: 30/60/90% de comisiones del responsable, como ajuste único. No sumar escalones ni tocar sueldo/bonos; decisión Gerencia. [P+I; R13] |
| C117 | Encargada de Cartera Media | Error en cuadro de comisiones | Penalidad (-) | 30% / 60% / 90% | PDF: descuento escalonado sobre sus comisiones por errores en reportes. (p. 6). | 1/2/3+ errores confirmados del mes: 30/60/90% de comisiones del responsable, como ajuste único. No sumar escalones ni tocar sueldo/bonos; decisión Gerencia. [P+I; R13] |
| C118 | Asistente Virtual de Pagos | Error en cuadro de comisiones | Penalidad (-) | 30% / 60% / 90% | PDF: descuento escalonado sobre sus comisiones por errores en reportes. (p. 6). | 1/2/3+ errores confirmados del mes: 30/60/90% de comisiones del responsable, como ajuste único. No sumar escalones ni tocar sueldo/bonos; decisión Gerencia. [P+I; R13] |
| C119 | Facturación | Error con solución | Penalidad (-) | S/ 100.00 | PDF: Gerencia detecta un error operativo que Facturación no vio en su filtro. (p. 4). | S/100 por error no detectado por Facturación que Gerencia confirma y clasifica recuperable, con solución documentada. No acumular con Sin Solución por el mismo hecho. [P+I; R12] |
| C120 | Facturación | Error sin solución | Penalidad (-) | S/ 200.00 | PDF: Gerencia detecta un error crítico que Facturación no vio en su filtro. (p. 4). | S/200 por error crítico no detectado por Facturación e irrecuperable confirmado por Gerencia. Revisión y motivo; no aplicar también Error con Solución. [P+I; R12] |
| C121 | Jefe Superior de Pagos | Error de Pago Crítico | Penalidad (-) | 100% | PDF: 100%, con descuento mínimo de S/40. Base exacta del porcentaje por confirmar. (p. 5). | Base inferida: 100% de comisión individual de la operación afectada, mínimo S/40. Facturación evidencia y Gerencia confirma; nunca monto del cliente ni sueldo base. [P+I; R13] |
| C122 | Operador de Alta Demanda | Error de Pago Crítico | Penalidad (-) | 100% | PDF: 100%, con descuento mínimo de S/40. Base exacta del porcentaje por confirmar. (p. 6). | Base inferida: 100% de comisión individual de la operación afectada, mínimo S/40. Facturación evidencia y Gerencia confirma; nunca monto del cliente ni sueldo base. [P+I; R13] |
| C123 | Encargada de Cartera Media | Error de Pago Crítico | Penalidad (-) | 100% | PDF: 100%, con descuento mínimo de S/40. Base exacta del porcentaje por confirmar. (p. 6). | Base inferida: 100% de comisión individual de la operación afectada, mínimo S/40. Facturación evidencia y Gerencia confirma; nunca monto del cliente ni sueldo base. [P+I; R13] |
| C124 | Asistente Virtual de Pagos | Error de Pago Crítico | Penalidad (-) | 100% | PDF: 100%, con descuento mínimo de S/40. Base exacta del porcentaje por confirmar. (p. 6). | Base inferida: 100% de comisión individual de la operación afectada, mínimo S/40. Facturación evidencia y Gerencia confirma; nunca monto del cliente ni sueldo base. [P+I; R13] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Hallazgos Pendientes \| Corregidos \| Confirmados \| Comisión Habilitada; separar sanciones del premio. |
| Filtros | Buscar \| Tipo de Hallazgo \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar; cartera/sede según autorización. |
| Datatable | Fecha \| Operación \| DNI \| Cliente \| Tipo \| Detector \| Responsable \| Estado \| Comisión \| Acciones. |
| Registro / Editor | Registro inline de hallazgo con operación buscable, tipo, corrección y evidencia; editor/detalle en popup, no registrar una operación bancaria ficticia. |
| Detalle / Acciones | Línea temporal, datos antes/después, causa raíz, responsable, aportes y resolución independiente. Ocultar cuentas completas y campos privados. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Buscar operación autorizada y comprobar que el hallazgo no está reportado.
2. Guardar evidencia y enviar; el reporte por sí solo no habilita premio ni descuenta al afectado.
3. Pagos puede reportar abandono o datos incorrectos corregidos antes de transferir; Facturación detecta errores de pago y operaciones reales omitidas.
4. Revisor competente confirma causa, responsabilidad y corrección; conflictos o premios propios pasan a Administración.
5. Emitir efectos económicos separados y enlazados al caso; reversión posterior conserva historia.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Extender catálogo y DTO por función; no reutilizar acceso de Facturación como permiso global para todos los operadores.
- Error crítico: 100% de comisión individual de operación afectada, mínimo S/40, sujeto a Gerencia; base desconocida queda En Revisión, nunca usar capital del cliente.
- Error en cuadro: ajuste mensual único 30/60/90% por 1/2/3+ errores confirmados; no sumar los porcentajes ni aplicarlos al sueldo base.
- Fraude ATC solo con confirmación de Gerencia; 100% sustituye porcentajes concurrentes sobre la misma base. No generar sanción automática por alerta.
- Conservar un caso raíz compartido con Reportes de Penalidad: dos vistas funcionales no producen dos multas por el mismo hecho.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_compensacion_facturacion_auditoria`
- `f_get_compensacion_facturacion_auditoria_contexto`
- `f_get_compensacion_facturacion_auditoria_operaciones`
- `f_post_compensacion_facturacion_auditoria_guardar`
- `f_post_compensacion_facturacion_auditoria_resolver`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/evidencias/facturacion-auditoria-page.tsx](../../../src/features/compensaciones/evidencias/facturacion-auditoria-page.tsx)
- [src/features/compensaciones/evidencias/facturacion-auditoria-route.tsx](../../../src/features/compensaciones/evidencias/facturacion-auditoria-route.tsx)
- [src/features/compensaciones/evidencias/facturacion-auditoria.service.ts](../../../src/features/compensaciones/evidencias/facturacion-auditoria.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql](../../../backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql)
- [backend/backend_implementacion/69.compensaciones_facturacion_descuentos.sql](../../../backend/backend_implementacion/69.compensaciones_facturacion_descuentos.sql)
- [backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql](../../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Auditoría de Pagos», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Un detector no confirma su premio ni la sanción de su propia actuación.
- [ ] Tres errores de cuadro producen 90% sobre la base mensual de comisiones, no 180%.
- [ ] Error crítico no descuenta el monto transferido al cliente ni convierte la ausencia de base en S/40 automático.
- [ ] Una operación omitida ya existente se regulariza sin duplicar operación o premio.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Colaboradores](../05-colaboradores.md), [Todos los Registros](../11-todos-los-registros.md), [Administración](../17-administracion.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
