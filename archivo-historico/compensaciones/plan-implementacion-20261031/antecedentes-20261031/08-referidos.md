> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 08. Referidos

Plan de implementación · 31/10/2026 · Fase F2. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Registrar referente real y vincular cada operación elegible, en lugar de inferir una comisión perpetua por cliente.

- Nombre transversal de menú: **Referidos**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/referidos`.
- Situación: Existente; conservar menú y trazabilidad de efectivizaciones adicionales.
- Criterio de acceso: Todos: propios; Admin: validar.
- Alcance funcional: Captura única del referente; atribución previa y vínculo explícito a cada operación pagada elegible al 1%. No concede comisión perpetua sobre todo el historial del cliente.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Referidos**. Captura, banco, monto, estados y efectivizaciones adicionales. El menú observado ofrece «Agregar efect.» y Eliminar; no se ejecutaron.

Elementos abiertos durante el levantamiento: Nuevo referido, sin guardar; Todos, Pendientes, Aprobados y Rechazados; Más acciones del referido. Scroll/pie: Captura abierta: 1947 px; pie comprobado en 1279 px.

Límite de evidencia: Campos: nombre, DNI, monto efectivizado, banco y notas. El menú de una fila ofrece Agregar efect. y Eliminar, no Editar. No se validó, rechazó ni restableció el mes. No se comprobó enlace automático a una operación bancaria pagada. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | Sí | Registra y consulta propios. |
| Jefe de Tienda | Sí | Registra propios y consulta equipo permitido; propios no se autoaprueban. |
| Facturación | Sí | Registra y consulta propios. |
| Jefe Superior de Pagos | Sí | Registra y consulta propios. |
| Operador de Alta Demanda | Sí | Registra y consulta propios. |
| Encargada de Cartera Media | Sí | Registra y consulta propios. |
| Asistente Virtual de Pagos | Sí | Registra y consulta propios. |
| Diseño y Marketing | Sí | Registra y consulta propios. |
| Administrador | Sí | Valida/revierte con sustento y conserva historial. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R11 · Referidos, llamadas y tarjetas | P+A+I | Referido: 0.40% del monto pagado a tarifa 1%, por operación atribuida. Llamada: entrante contestada comprobable. Tarjeta: detección documentada y operación vinculada; una aprobación y premio por evento. |


Estas son las **8 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C057 | Atención al Cliente | Referido | Comisión (+) | 0.40% | PDF: 0.40%, sujeto al 1% de efectivización del referido. (p. 2). | 0.40% del monto efectivamente pagado en operación a tarifa 1%, atribuida al referente antes del pago. Una comisión por operación vinculada; no todo el historial futuro. [P+I; R11] |
| C058 | Jefe de Tienda | Referido | Comisión (+) | 0.40% | PDF: 0.40%, sujeto al 1% de efectivización del referido. (p. 3). | 0.40% del monto efectivamente pagado en operación a tarifa 1%, atribuida al referente antes del pago. Una comisión por operación vinculada; no todo el historial futuro. [P+I; R11] |
| C059 | Facturación | Referido | Comisión (+) | 0.40% | PDF: 0.40%, sujeto al 1% de efectivización del referido. (p. 4). | 0.40% del monto efectivamente pagado en operación a tarifa 1%, atribuida al referente antes del pago. Una comisión por operación vinculada; no todo el historial futuro. [P+I; R11] |
| C060 | Jefe Superior de Pagos | Referido | Comisión (+) | 0.40% | PDF: 0.40%, sujeto al 1% de efectivización del referido. (p. 5). | 0.40% del monto efectivamente pagado en operación a tarifa 1%, atribuida al referente antes del pago. Una comisión por operación vinculada; no todo el historial futuro. [P+I; R11] |
| C061 | Operador de Alta Demanda | Referido | Comisión (+) | 0.40% | PDF: 0.40%, sujeto al 1% de efectivización del referido. (p. 6). | 0.40% del monto efectivamente pagado en operación a tarifa 1%, atribuida al referente antes del pago. Una comisión por operación vinculada; no todo el historial futuro. [P+I; R11] |
| C062 | Encargada de Cartera Media | Referido | Comisión (+) | 0.40% | PDF: 0.40%, sujeto al 1% de efectivización del referido. (p. 6). | 0.40% del monto efectivamente pagado en operación a tarifa 1%, atribuida al referente antes del pago. Una comisión por operación vinculada; no todo el historial futuro. [P+I; R11] |
| C063 | Asistente Virtual de Pagos | Referido | Comisión (+) | 0.40% | PDF: 0.40%, sujeto al 1% de efectivización del referido. (p. 6). | 0.40% del monto efectivamente pagado en operación a tarifa 1%, atribuida al referente antes del pago. Una comisión por operación vinculada; no todo el historial futuro. [P+I; R11] |
| C064 | Diseño y Marketing | Referido | Comisión (+) | 0.40% | PDF: 0.40%, sujeto al 1% de efectivización del referido. (p. 7). | 0.40% del monto efectivamente pagado en operación a tarifa 1%, atribuida al referente antes del pago. Una comisión por operación vinculada; no todo el historial futuro. [P+I; R11] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Pendientes \| Aprobados \| Rechazados \| Comisión; sin presentar monto solicitado como monto pagado. |
| Filtros | Buscar \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar; usuario/sede solo para gestión autorizada. |
| Datatable | DNI \| Cliente \| Referente \| Banco \| Monto Pagado \| Comisión \| Estado \| Fecha \| Acciones. |
| Registro / Editor | Registro inline compacto: Documento \| Nombre \| Operación/Buscar Operación \| Nota \| Guardar \| Cancelar. Banco y monto vienen de la operación vinculada cuando ya existe; no permitir falsificarlos por inputs libres. |
| Detalle / Acciones | Agregar Efectivización y Ver Historial con tabla paginada; seleccionar solo operaciones permitidas del documento, no sumar por reescribir una cantidad manual. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Registrar atribución del referido antes del pago y validar documento/identidad sin exigir que sea cliente nuevo por analogía.
2. Buscar operaciones reales elegibles y vincularlas al expediente.
3. Calcular 0.40% del monto efectivamente pagado a tarifa general1%; no usar 0.40% de una comisión bancaria por error de base.
4. Revisor independiente decide; sincronizar comisión propia con Dashboard.
5. Si operación se revierte, revertir beneficio abierto o ajustar periodo posterior si cerrado.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Relación referido-operación única; guardar referente, timestamp de atribución y tarifa/version.
- Vincular por ID de operación, verificar cliente y pago desde servidor; no confiar en monto declarado.
- Evitar apropiación retroactiva de una operación ya pagada por registrar después un referido.
- Sin regla de siete días que el PDF no impone a Referidos; tampoco propiedad perpetua sobre futuras operaciones.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_compensacion_referido_contexto`
- `f_get_compensacion_referido_efectivizaciones`
- `f_get_compensacion_referido_operacion`
- `f_get_compensacion_referido_operaciones`
- `f_get_tb_compensacion_referido`
- `f_post_compensacion_referido_declaracion`
- `f_post_compensacion_referido_efectivizacion`
- `f_post_compensacion_referido_efectivizacion_resolver`
- `f_post_compensacion_referido_revertir`
- `f_post_tb_compensacion_referido_resolver`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/evidencias/referidos-page.tsx](../../../src/features/compensaciones/evidencias/referidos-page.tsx)
- [src/features/compensaciones/evidencias/referido-form.tsx](../../../src/features/compensaciones/evidencias/referido-form.tsx)
- [src/features/compensaciones/evidencias/referido-operaciones.tsx](../../../src/features/compensaciones/evidencias/referido-operaciones.tsx)
- [src/features/compensaciones/evidencias/referido-historial.tsx](../../../src/features/compensaciones/evidencias/referido-historial.tsx)
- [src/features/compensaciones/evidencias/referidos.service.ts](../../../src/features/compensaciones/evidencias/referidos.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/28.compensaciones_referidos_funciones.sql](../../../backend/backend_implementacion/28.compensaciones_referidos_funciones.sql)
- [backend/backend_implementacion/38.compensaciones_referidos_operaciones_consulta.sql](../../../backend/backend_implementacion/38.compensaciones_referidos_operaciones_consulta.sql)
- [backend/backend_implementacion/39.compensaciones_referidos_reversion.sql](../../../backend/backend_implementacion/39.compensaciones_referidos_reversion.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Referidos», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] OperaciónS/1,000 a tarifa1% => comisión S/4 al referente, una sola vez.
- [ ] Tarifa preferencial/no1% no habilita este concepto por analogía.
- [ ] Dos reintentos de vincular misma operación no duplican importe.
- [ ] Beneficiario no resuelve su propio referido.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Colaboradores](../05-colaboradores.md), [Administración](../17-administracion.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
