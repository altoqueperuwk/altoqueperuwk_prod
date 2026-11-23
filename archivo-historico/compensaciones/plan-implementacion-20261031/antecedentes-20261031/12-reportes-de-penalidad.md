> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 12. Reportes de Penalidad

Plan de implementación · 31/10/2026 · Fase F3. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Un expediente de incidencias por causa, con personas reportante/responsable/revisor y efectos por rol claramente separados.

- Nombre transversal de menú: **Reportes de Penalidad**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/incidencias`.
- Situación: Existente; conservar ruta y renombrar menú Incidencias al nombre legacy.
- Criterio de acceso: Jefe: ATC de sede; Mkt: reportes propios; Admin.
- Alcance funcional: Catálogo transversal de incidencias por rol. Usuario afectado consulta y pide revisión desde Dashboard; no necesita un menú por cada descuento.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Reportes de penalidad**. Recibidos, Enviados, Nuevo Reporte e Historial; seis tipos ATC. No figura indisciplina recurrente en el catálogo visible.

Elementos abiertos durante el levantamiento: Recibidos; Enviados; Historial; Nuevo reporte, sin enviar. Scroll/pie: Formulario: 793 px; pie comprobado en 126 px. Listas consultadas vacías.

Límite de evidencia: Tipos: Error de datos; Abandono chat; Mal flujo CMR/Safety; Dejar conversación/proceso al aire; Error registro manual/código; Falta de uniforme. Texto: propia sede aprueba directo, otra sede requiere decisión del jefe. Sin casos consultables; no se probó esa regla ni tarifas para todos los cargos. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe de Tienda | Sí | Reporta/revisa ATC asignado; conflictos/propios/solidarios a Admin. |
| Facturación | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe Superior de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Operador de Alta Demanda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Encargada de Cartera Media | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Asistente Virtual de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Diseño y Marketing | Sí | Registra alerta temprana propia y consulta su resultado, sin decidir ni ver ajenos. |
| Administrador | Sí | Gestiona catálogo/decisiones/descargos globales con segregación. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R07 · Puntualidad e incidencias | P+I | Horario vigente y tolerancia 5 minutos donde aplica; fuera de tolerancia, cobrar minutos desde inicio. Primer hecho pierde bono; uniforme/indisciplina posteriores requieren confirmación. Virtual sin tarifa por minuto. |
| R12 · Incidencias y hallazgos | P+I | Reporte + evidencia + revisión independiente. Sin descuento por denuncia pendiente; sin autoaprobación. Un caso puede tener responsable, jefe y detector distintos solo si cada regla del PDF lo permite. |


Estas son las **26 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C018 | Atención al Cliente | Falta de Uniforme Completo | Penalidad (-) | S/ 10.00 | PDF: descuento diario una vez perdido el bono mensual. (p. 2). | Confirmar evidencia y presencia. Primer hecho pierde bono mensual; hechos posteriores al que lo quitó generan una penalidad por día, sin duplicar reportes. [P+I; R07] |
| C019 | Jefe de Tienda | Falta de Uniforme (Jefatura) | Penalidad (-) | S/ 20.00 | PDF: descuento diario una vez perdido el bono mensual. (p. 3). | Confirmar evidencia y presencia. Primer hecho pierde bono mensual; hechos posteriores al que lo quitó generan una penalidad por día, sin duplicar reportes. [P+I; R07] |
| C020 | Facturación | Falta de Uniforme Completo | Penalidad (-) | S/ 10.00 | PDF: descuento diario una vez perdido el bono mensual. (p. 4). | Confirmar evidencia y presencia. Primer hecho pierde bono mensual; hechos posteriores al que lo quitó generan una penalidad por día, sin duplicar reportes. [P+I; R07] |
| C021 | Jefe Superior de Pagos | Falta de Uniforme Completo | Penalidad (-) | S/ 30.00 | PDF: descuento diario una vez perdido el bono mensual. (p. 5). | Confirmar evidencia y presencia. Primer hecho pierde bono mensual; hechos posteriores al que lo quitó generan una penalidad por día, sin duplicar reportes. [P+I; R07] |
| C022 | Operador de Alta Demanda | Falta de Uniforme Completo | Penalidad (-) | S/ 30.00 | PDF: descuento diario una vez perdido el bono mensual. (p. 6). | Confirmar evidencia y presencia. Primer hecho pierde bono mensual; hechos posteriores al que lo quitó generan una penalidad por día, sin duplicar reportes. [P+I; R07] |
| C023 | Encargada de Cartera Media | Falta de Uniforme Completo | Penalidad (-) | S/ 30.00 | PDF: descuento diario una vez perdido el bono mensual. (p. 6). | Confirmar evidencia y presencia. Primer hecho pierde bono mensual; hechos posteriores al que lo quitó generan una penalidad por día, sin duplicar reportes. [P+I; R07] |
| C024 | Asistente Virtual de Pagos | Falta de Uniforme Completo | Penalidad (-) | S/ 30.00 | PDF: descuento diario una vez perdido el bono mensual. (p. 6). | No aplica en home office. Solo un encargo presencial documentado con obligación de uniforme activa la regla común; conservar monto PDF como referencia, no cargo remoto. [P+I; R07] |
| C025 | Diseño y Marketing | Falta de Uniforme Completo | Penalidad (-) | S/ 10.00 | PDF: descuento diario una vez perdido el bono mensual. (p. 7). | Confirmar evidencia y presencia. Primer hecho pierde bono mensual; hechos posteriores al que lo quitó generan una penalidad por día, sin duplicar reportes. [P+I; R07] |
| C026 | Atención al Cliente | Indisciplina Recurrente Activa | Penalidad (-) | S/ 15.00 | PDF: descuento por incidencia, una vez perdido el bono mensual. (p. 2). | Una penalidad por incidencia distinta confirmada posterior a perder el bono. No cobrar otra vez el hecho que generó la primera pérdida; revisión independiente. [P+I; R07, R12] |
| C027 | Jefe de Tienda | Indisciplina Recurrente Activa | Penalidad (-) | S/ 15.00 | PDF: descuento por incidencia, una vez perdido el bono mensual. (p. 3). | Una penalidad por incidencia distinta confirmada posterior a perder el bono. No cobrar otra vez el hecho que generó la primera pérdida; revisión independiente. [P+I; R07, R12] |
| C028 | Facturación | Indisciplina Recurrente Activa | Penalidad (-) | S/ 15.00 | PDF: descuento por incidencia, una vez perdido el bono mensual. (p. 4). | Una penalidad por incidencia distinta confirmada posterior a perder el bono. No cobrar otra vez el hecho que generó la primera pérdida; revisión independiente. [P+I; R07, R12] |
| C029 | Jefe Superior de Pagos | Indisciplina Recurrente Activa | Penalidad (-) | S/ 40.00 | PDF: descuento por incidencia, una vez perdido el bono mensual. (p. 5). | Una penalidad por incidencia distinta confirmada posterior a perder el bono. No cobrar otra vez el hecho que generó la primera pérdida; revisión independiente. [P+I; R07, R12] |
| C030 | Operador de Alta Demanda | Indisciplina Recurrente Activa | Penalidad (-) | S/ 40.00 | PDF: descuento por incidencia, una vez perdido el bono mensual. (p. 6). | Una penalidad por incidencia distinta confirmada posterior a perder el bono. No cobrar otra vez el hecho que generó la primera pérdida; revisión independiente. [P+I; R07, R12] |
| C031 | Encargada de Cartera Media | Indisciplina Recurrente Activa | Penalidad (-) | S/ 40.00 | PDF: descuento por incidencia, una vez perdido el bono mensual. (p. 6). | Una penalidad por incidencia distinta confirmada posterior a perder el bono. No cobrar otra vez el hecho que generó la primera pérdida; revisión independiente. [P+I; R07, R12] |
| C032 | Asistente Virtual de Pagos | Indisciplina Recurrente Activa | Penalidad (-) | S/ 40.00 | PDF: descuento por incidencia, una vez perdido el bono mensual. (p. 6). | Una penalidad por incidencia distinta confirmada posterior a perder el bono. No cobrar otra vez el hecho que generó la primera pérdida; revisión independiente. [P+I; R07, R12] |
| C033 | Diseño y Marketing | Indisciplina Recurrente Activa | Penalidad (-) | S/ 15.00 | PDF: descuento por incidencia, una vez perdido el bono mensual. (p. 7). | Una penalidad por incidencia distinta confirmada posterior a perder el bono. No cobrar otra vez el hecho que generó la primera pérdida; revisión independiente. [P+I; R07, R12] |
| C076 | Jefe de Tienda | Comisión de Auditoría Activa (Caza-Errores) | Comisión (+) | S/ 1.00 | PDF: el jefe detecta, reporta y hace corregir errores antes de escalar a Pagos/Facturación. (p. 3). | S/1 por hallazgo propio del jefe, reportado y corregido antes de escalar a Pagos/Facturación. Administración valida su premio; no se autoaprueba. [P+I; R12] |
| C087 | Diseño y Marketing | Bono Co-Fiscalización / Alerta Temprana | Comisión (+) | S/ 0.50 | PDF: alerta al jefe sobre error de datos o chat abandonado; importe a cargo del asesor responsable. (p. 7). | S/0.50 por alerta temprana confirmada. Financiar del descuento de la misma falta, sin sumar otro cargo duplicado al asesor; Administración valida el premio. [P+I; R12] |
| C106 | Atención al Cliente | Error de Datos | Penalidad (-) | S/ 2.00 | PDF: dato errado en formulario detectado por Facturación o el jefe. (p. 2). | S/2 por error de formulario confirmado por Jefe/Facturación. Clasificar un solo tipo por causa; no duplicar con Error Manual por el mismo dato. [P+I; R12] |
| C107 | Atención al Cliente | Abandono Chat | Penalidad (-) | S/ 2.00 | PDF: chat sin respuesta por más de veinte minutos, o dejar en visto/ignorar comprobantes. (p. 2). | S/2 por abandono &gt;20 min acreditado y atribuible; excluir espera del banco/cliente y fuera de jornada. Reporte pendiente no es multa. [P+I; R12] |
| C108 | Jefe de Tienda | Abandono Chat (Solidario) | Penalidad (-) | S/ 2.00 | PDF: su personal deja chats sin responder por más de veinte minutos en Pancake. (p. 3). | S/2 al jefe responsable vigente solo si se confirma abandono del equipo y omisión de supervisión. Línea separada del caso; no heredar cualquier multa del personal. [P+I; R12] |
| C109 | Atención al Cliente | Mal Flujo CMR / Safety | Penalidad (-) | S/ 2.00 | PDF: omitir protocolo obligatorio o responder con textos rápidos genéricos. (p. 2). | S/2 por protocolo omitido confirmado con evidencia del flujo. No generar multas por cuotas, márgenes o filtrado no definidos. [P+I; R12] |
| C110 | Atención al Cliente | Dejar Conversación / Proceso al Aire | Penalidad (-) | S/ 2.00 | PDF: abandonar el proceso sin registrar datos obligatorios; detectado por Pagos. (p. 2). | S/2 por proceso dejado incompleto que Pagos acredita; distinguir abandono de conversación de espera legítima y no cobrar dos veces la misma causa. [P+I; R12] |
| C111 | Atención al Cliente | Error en Registro Manual o Código | Penalidad (-) | S/ 2.00 | PDF: DNI, nombre, celular, correo o comunidad incorrectos antes de transferir. (p. 2). | S/2 por dato/código incorrecto detectado por Pagos antes de transferir. Vincular al registro, corrección y hallazgo; no duplicar Error de Datos. [P+I; R12] |
| C112 | Jefe de Tienda | Error Supervisión | Penalidad (-) | S/ 2.00 | PDF: error del personal que pasa su filtro y detecta Facturación. (p. 3). | S/2 al jefe por error que superó su revisión y detectó Facturación; probar cadena de revisión y responsabilidad vigente. Administración decide. [P+I; R12] |
| C113 | Jefe de Tienda | Queja Tardía / Omisión de Reporte | Penalidad (-) | S/ 50.00 | PDF: queja antigua que el jefe no resolvió ni reportó oportunamente. (p. 3). | S/50 solo con queja previa conocida y omisión de resolver/reportar acreditada; Gerencia decide con fechas. No inventar días límite que el PDF no fija. [P+I; R12] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Recibidos Pendientes \| Enviados Pendientes \| Confirmados \| Rechazados; no presentar denuncias como descuentos definitivos. |
| Filtros | Bandeja Recibidos/Enviados/Historial \| Buscar \| Tipo \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar. |
| Datatable | Fecha \| Responsable \| Sede \| Tipo \| Motivo \| Reportante \| Estado \| Importe Confirmado \| Acciones; documento secundario para personal, DNI \| Cliente cuando la tabla sea de clientes. |
| Registro / Editor | Nuevo Reporte: Sede/Responsable autorizados \| Tipo \| Fecha \| Referencia Cliente/Operación según tipo \| Motivo expandible \| Evidencia \| Guardar/Enviar según estado. No importar automáticamente la misma-sede-aprueba del legacy. |
| Detalle / Acciones | Detalle con evidencia, descargo, antes/después y decisión motivada. Uniforme/indisciplina son tipos, no menús. Revisión del afectado accesible desde Dashboard sin conceder la bandeja completa. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Capturar hechos y evidencia, resolver responsable/jefe vigentes a fecha del hecho.
2. Asignar revisor independiente; mismo origen/sede no aprueba automáticamente multa o bono.
3. Validar descargo y tipificar una causa sin duplicar Error Datos/Manual ni multa inicial/recurrente.
4. Confirmar efectos permitidos por PDF: afectado, responsabilidad solidaria acreditada y premio del detector cuando aplique.
5. Publicar solo efecto confirmado; observación/rechazo no descuentan; reversión abierta o ajuste posterior al cierre.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Catálogo por rol con tarifas/fases: primer hecho que quita bono y posteriores sanciones distintas.
- Caso raíz + líneas económicas únicas; S/0.50 Marketing se financia del descuento, no suma otra penalidad de la misma causa.
- No propagar toda multa del ATC a su jefe: solo tipos solidarios explícitos y revisión de omisión.
- Autorizar descargo/detalle propio sin abrir listado global; registrar actor, evidencia, decisión y versión.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_tb_compensacion_incidencia`
- `f_get_tb_compensacion_incidencia_catalogo`
- `f_patch_tb_compensacion_incidencia`
- `f_post_tb_compensacion_incidencia`
- `f_post_tb_compensacion_incidencia_anular`
- `f_post_tb_compensacion_incidencia_descargo`
- `f_post_tb_compensacion_incidencia_enviar`
- `f_post_tb_compensacion_incidencia_observar`
- `f_post_tb_compensacion_incidencia_resolver`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/incidencias/incidencias-page.tsx](../../../src/features/compensaciones/incidencias/incidencias-page.tsx)
- [src/features/compensaciones/incidencias/incidencia-popup.tsx](../../../src/features/compensaciones/incidencias/incidencia-popup.tsx)
- [src/features/compensaciones/incidencias/incidencia-detail-modal.tsx](../../../src/features/compensaciones/incidencias/incidencia-detail-modal.tsx)
- [src/features/compensaciones/incidencias/incidencias.service.ts](../../../src/features/compensaciones/incidencias/incidencias.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql](../../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql)
- [backend/backend_implementacion/65.compensaciones_jefatura_descuentos.sql](../../../backend/backend_implementacion/65.compensaciones_jefatura_descuentos.sql)
- [backend/backend_implementacion/69.compensaciones_facturacion_descuentos.sql](../../../backend/backend_implementacion/69.compensaciones_facturacion_descuentos.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Reportes de Penalidad», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Reporte pendiente de abandono no anula por sí solo bono ni descuenta S/2.
- [ ] Jefe beneficiario de Caza-Errores no aprueba su premio; Admin independiente resuelve.
- [ ] Primer uniforme pierde bono; un duplicado de ese mismo hecho no agrega sanción recurrente.
- [ ] Marketing crea alerta propia pero no ve expedientes ajenos ni define el monto del descuento.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Asistencia](../03-asistencia.md), [Colaboradores](../05-colaboradores.md), [Administración](../17-administracion.md), [Grupos por DNI](../18-grupos-por-dni.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
