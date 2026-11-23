> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 11. Todos los Registros

Plan de implementación · 31/10/2026 · Fase F2. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Un módulo común para cliente nuevo y su conversión pagada en siete días, diferenciando aportes de cada rol.

- Nombre transversal de menú: **Todos los Registros**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/atenciones`.
- Situación: Existente; cambiar etiqueta Registro de Clientes por Todos los Registros; integrar canal TikTok.
- Criterio de acceso: ATC/Jefe/Pagos: según aporte; Fact/Mkt: función.
- Alcance funcional: Registro general y canal TikTok en un módulo. Clientes nuevos, siete días, operación pagada y roles de captación/procesamiento/atribución, sin duplicar el mismo aporte.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Todos los Registros**. Registro/Operación, validación y edición de modalidad, plataforma y notas. El canal TikTok y el enlace a operación pagada no quedaron comprobados.

Elementos abiertos durante el levantamiento: Filtros Registro y Operacion; Editar registro, cancelado; Pie y paginación. Scroll/pie: 1591 px; pie comprobado en 923 px.

Límite de evidencia: Cliente, DNI y registro deshabilitados al editar; permite tipo, fecha de operación, Virtual/Presencial, Web/Drive y notas. Eliminar/Rechazar/Validar/Guardar no se ejecutaron. Reportes describe siete días; no se vio canal TikTok, evidencia específica ni comprobación del paso final de Pago Deuda. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | Sí | Registra cliente nuevo propio/canal LIVE, edita antes de vínculo y plazo; consulta. |
| Jefe de Tienda | Sí | Captura propia y revisión de ATC asignado; comisión del captador según rol. |
| Facturación | Sí | Audita registros/operaciones autorizados sin apropiarse de captación. |
| Jefe Superior de Pagos | Sí | Audita nuevo registro efectivamente, no recibe0.70 por solo procesar. |
| Operador de Alta Demanda | Sí | Captura real propia o procesamiento LIVE documentado según aporte. |
| Encargada de Cartera Media | Sí | Captura real propia o procesamiento LIVE documentado según aporte. |
| Asistente Virtual de Pagos | Sí | Captura real propia o apoyo/procesamiento remoto acreditado. |
| Diseño y Marketing | Sí | Atribuye sus campañas/LIVE y consulta conversiones; no recibe captación general no prevista. |
| Administrador | Sí | Gestión global, conciliación y ajustes trazables, sin cambiar retrospectivamente el titular. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R09 · Nuevo cliente y siete días | P+A+I | Documento único validado contra historia. Primera operación pagada dentro de 168 horas habilita una comisión; Pago Deuda exige comisión cobrada/paso 4. Sin operación al vencer: No Cumple. |
| R15 · TikTok y duplicados | P+A+I | Canal TikTok en Todos los Registros, con evidencia al alta. Paga según aporte documentado ATC/jefe/Pagos/Marketing y tarifa PDF; general y LIVE son alternativas para una misma captación del mismo beneficiario. |


Estas son las **13 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C044 | Atención al Cliente | Registro Nuevo y efectivización | Comisión (+) | S/ 0.70 | PDF: cliente nuevo que opera dentro de sus primeros siete días. (p. 2). | Cliente nuevo histórico; primera operación pagada en 168 horas habilita una comisión del captador, con tarifa del rol. Sin pago al vencer: No Cumple; sin registro manual del bono. [P+A+I; R09] |
| C045 | Jefe de Tienda | Registro Nuevo y efectivización | Comisión (+) | S/ 0.30 | PDF: cliente nuevo que opera dentro de sus primeros siete días. (p. 3). | Cliente nuevo histórico; primera operación pagada en 168 horas habilita una comisión del captador, con tarifa del rol. Sin pago al vencer: No Cumple; sin registro manual del bono. [P+A+I; R09] |
| C046 | Jefe Superior de Pagos | Auditar los nuevos registros y efectivización. | Comisión (+) | S/ 0.30 | PDF: siete días. Pág. 5 indica auditar y S/0.30; pág. 6 indica registrar y S/0.70. (p. 5). | S/0.30 por auditoría efectiva y trazable del nuevo registro con pago en siete días; no otorgar S/0.70 solo por procesar ni por ser jefe. [P+I; R09] |
| C047 | Operador de Alta Demanda | Registro Nuevo y efectivización | Comisión (+) | S/ 0.70 | PDF: siete días. Pág. 5 indica auditar y S/0.30; pág. 6 indica registrar y S/0.70. (p. 6). | Cliente nuevo histórico; primera operación pagada en 168 horas habilita una comisión del captador, con tarifa del rol. Sin pago al vencer: No Cumple; sin registro manual del bono. [P+A+I; R09] |
| C048 | Encargada de Cartera Media | Registro Nuevo y efectivización | Comisión (+) | S/ 0.70 | PDF: siete días. Pág. 5 indica auditar y S/0.30; pág. 6 indica registrar y S/0.70. (p. 6). | Cliente nuevo histórico; primera operación pagada en 168 horas habilita una comisión del captador, con tarifa del rol. Sin pago al vencer: No Cumple; sin registro manual del bono. [P+A+I; R09] |
| C049 | Asistente Virtual de Pagos | Registro Nuevo y efectivización | Comisión (+) | S/ 0.70 | PDF: siete días. Pág. 5 indica auditar y S/0.30; pág. 6 indica registrar y S/0.70. (p. 6). | Cliente nuevo histórico; primera operación pagada en 168 horas habilita una comisión del captador, con tarifa del rol. Sin pago al vencer: No Cumple; sin registro manual del bono. [P+A+I; R09] |
| C067 | Atención al Cliente | TIKTOK LIVE | Comisión LIVE (+) | S/ 0.70 | PDF: registro y operación dentro de los primeros siete días. Soporte en registro y guía de efectivización. (p. 2). | Canal LIVE con evidencia al alta y pago dentro de siete días. Paga tarifa del rol solo al aporte documentado; no duplica la captación general del mismo beneficiario. [P+A+I; R09, R15] |
| C068 | Jefe de Tienda | TIKTOK LIVE | Comisión LIVE (+) | S/ 0.30 | PDF: registro y operación dentro de los primeros siete días. Cuota de efectivización en sede. (p. 3). | Canal LIVE con evidencia al alta y pago dentro de siete días. Paga tarifa del rol solo al aporte documentado; no duplica la captación general del mismo beneficiario. [P+A+I; R09, R15] |
| C069 | Jefe Superior de Pagos | TIKTOK LIVE | Comisión LIVE (+) | S/ 1.00 | PDF: registro y operación dentro de los primeros siete días. Procesamiento y validación de la operación. (p. 5). | Canal LIVE con evidencia al alta y pago dentro de siete días. Paga tarifa del rol solo al aporte documentado; no duplica la captación general del mismo beneficiario. [P+A+I; R09, R15] |
| C070 | Operador de Alta Demanda | TIKTOK LIVE | Comisión LIVE (+) | S/ 1.00 | PDF: registro y operación dentro de los primeros siete días. Procesamiento y validación de la operación. (p. 6). | Canal LIVE con evidencia al alta y pago dentro de siete días. Paga tarifa del rol solo al aporte documentado; no duplica la captación general del mismo beneficiario. [P+A+I; R09, R15] |
| C071 | Encargada de Cartera Media | TIKTOK LIVE | Comisión LIVE (+) | S/ 1.00 | PDF: registro y operación dentro de los primeros siete días. Procesamiento y validación de la operación. (p. 6). | Canal LIVE con evidencia al alta y pago dentro de siete días. Paga tarifa del rol solo al aporte documentado; no duplica la captación general del mismo beneficiario. [P+A+I; R09, R15] |
| C072 | Asistente Virtual de Pagos | TIKTOK LIVE | Comisión LIVE (+) | S/ 1.00 | PDF: registro y operación dentro de los primeros siete días. Procesamiento y validación de la operación. (p. 6). | Canal LIVE con evidencia al alta y pago dentro de siete días. Paga tarifa del rol solo al aporte documentado; no duplica la captación general del mismo beneficiario. [P+A+I; R09, R15] |
| C073 | Diseño y Marketing | TIKTOK LIVE | Comisión LIVE (+) | S/ 1.00 | PDF: registro y operación dentro de los primeros siete días. Supervisión y conversión de campaña. (p. 7). | Canal LIVE con evidencia al alta y pago dentro de siete días. Paga tarifa del rol solo al aporte documentado; no duplica la captación general del mismo beneficiario. [P+A+I; R09, R15] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | En Seguimiento \| Bono Habilitado \| No Cumple \| Comisión; distinguir Operación Pendiente de Estado Bono. |
| Filtros | Buscar \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar; sin Tipo Doc. en filtros. Buscar admite documento y nombre. |
| Datatable | DNI \| Cliente \| Registro \| Vence \| Canal \| Operación \| Monto Operado \| Estado Operación \| Comisión \| Estado Bono \| Acciones. |
| Registro / Editor | Registrar Cliente Nuevo inline: Tipo Doc. \| Nro. Documento \| Nombre \| Whatsapp \| Comunidad \| Guardar \| Cancelar. Comunidad ATK1 preseleccionada y editable; sin Estado. Canal LIVE añade evidencia al alta, no otra página. |
| Detalle / Acciones | Editar Cliente popup: Tipo/Nro; Nombre; Whatsapp/Comunidad; botones a derecha. Solo antes del vínculo/vencimiento. Documento automático: popup Cliente Apto/Ya Existe; éxito de guardado por toast. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Al completar DNI8/CE9, validar con250ms e invalidar resultados antiguos al cambiar tipo/documento.
2. Guardar cliente realmente nuevo con unicidad en servidor; fecha/hora automática y evidencia LIVE cuando corresponda.
3. Buscar pago por documento y periodo: Efectivización, POS, Link Web o Pago Deuda con comisión cobrada/paso4.
4. Primera operación pagada entre registro y +168h habilita una comisión; conservar operador/beneficiario/canal distintos.
5. Mostrar rol y aporte: ATC0.70, Jefe0.30; SuperiorPagos auditoría0.30, otrosPagos captación0.70 solo si realmente captaron. LIVE según tabla PDF por aporte.
6. Consolidar tiktok_live como alias/filtro de canal, sin duplicar captación General/LIVE ni contadores.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Alta/validación atómica contra histórico completo, no solo lista del mes; identidad por tipo/doc/empresa.
- Operación canónica y fecha real de pago, no fecha de registro bancario o pago de nómina.
- Regla inclusiva168h, reversas y tarea de recuperación idempotente; edición no puede apropiarse de operación o cambiar captador tras habilitar.
- Eliminar/retirar candado manual de cuota TikTok no sustentado por las decisiones; evidencia al alta sí se conserva.
- Consultas filtradas/paginadas en servidor e índices por documento/fecha/estado; no escanear todo el mes por cada fila.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_compensacion_cliente_nuevo_validar`
- `f_get_compensacion_clientes_nuevos`
- `f_get_compensacion_tiktok_clientes`
- `f_patch_compensacion_cliente_nuevo`
- `f_post_compensacion_cliente_nuevo`
- `f_post_compensacion_tiktok_cliente`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/atenciones/atenciones-page.tsx](../../../src/features/compensaciones/atenciones/atenciones-page.tsx)
- [src/features/compensaciones/atenciones/clientes-nuevos-page.tsx](../../../src/features/compensaciones/atenciones/clientes-nuevos-page.tsx)
- [src/features/compensaciones/atenciones/cliente-nuevo-form.tsx](../../../src/features/compensaciones/atenciones/cliente-nuevo-form.tsx)
- [src/features/compensaciones/atenciones/clientes-nuevos.service.ts](../../../src/features/compensaciones/atenciones/clientes-nuevos.service.ts)
- [src/features/compensaciones/evidencias/tiktok-clientes.service.ts](../../../src/features/compensaciones/evidencias/tiktok-clientes.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql](../../../backend/backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql)
- [backend/backend_implementacion/56.compensaciones_cliente_nuevo_edicion.sql](../../../backend/backend_implementacion/56.compensaciones_cliente_nuevo_edicion.sql)
- [backend/backend_implementacion/57.compensaciones_cliente_nuevo_operacion_final.sql](../../../backend/backend_implementacion/57.compensaciones_cliente_nuevo_operacion_final.sql)
- [backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql](../../../backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Todos los Registros», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] 09:00 día1 a09:00 día8 habilita; +1 segundo no. Casos con fecha real de pago documentada se comparan correctamente.
- [ ] Registrar DNIexistente o doble alta concurrente no crea dos captaciones.
- [ ] Dos operaciones pagadas del mismo cliente no duplican la comisión de captación.
- [ ] Validación antigua no habilita Guardar tras cambiar documento; ATK1 se conserva por defecto y permite cambio.
- [ ] General/LIVE del mismo beneficiario no suman dos veces por el mismo aporte.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Colaboradores](../05-colaboradores.md), [Administración](../17-administracion.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
