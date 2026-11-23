> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 07. SafetyPay

Plan de implementación · 31/10/2026 · Fase F2. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Replicar bloques funcionales del legacy con alcance comercial por sede y registro operativo real en Interbank → SafetyPay.

- Nombre transversal de menú: **SafetyPay**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/otros-bonos/meta_sede_safetypay`.
- Situación: Existente; conservar ruta técnica y nombre de menú SafetyPay.
- Criterio de acceso: ATC: propio; Jefe: sede; Admin: global.
- Alcance funcional: Una pantalla con captura y metas. Dos beneficios separados: bolsa de sede al 80% y S/200 del jefe al 100%. Sumar operaciones realmente pagadas de sede comercial, no códigos solo registrados.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Safetypay**. Captura, metas, reparto, auditoría Excel, duplicados y distribuciones. «Registrado» es el estado visible del código; no demuestra pago bancario.

Elementos abiertos durante el levantamiento: Registrar código, sin guardar; Códigos registrados y Metas por sede; Reparto de la bolsa de sede; Metas y administración; Auditoría mensual; Resumen y controles de duplicados; Distribuciones; Detalles del código y editor, cancelado; Duplicados de riesgo; Ajustes de metas: abre Administración. Scroll/pie: Secciones abiertas: 2754 px; pie comprobado en 2086 px. También se abrió la captura inline.

Límite de evidencia: Captura DNI, tarjeta (4 dígitos), código cliente (6), CMR/IBK/IO, código ATK1, monto y operación. Administración muestra umbral compartido 80%, bolsa S/300 y bono jefe S/200; reparto observado entre ATC y Jefe. Auditoría sin archivo ReporteTransaccionesMP; riesgo=0. No se cargó Excel ni se probó el cotejo ni qué estado bancario alimenta la meta. Candado de calidad no acreditado. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | Sí | Captura, edita o elimina operación propia solo pendiente; consulta sede y solicita revisión. |
| Jefe de Tienda | Sí | Consulta sede/equipo y su bono; captura propia autorizada, no se autoaprueba revisión. |
| Facturación | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe Superior de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Operador de Alta Demanda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Encargada de Cartera Media | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Asistente Virtual de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Diseño y Marketing | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Administrador | Sí | Consulta global, metas/configuración y resolución de revisión con independencia. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R05 · SafetyPay | P+A+I | Bolsa S/300 al 80% entre ATC y jefe comercial elegibles, como legacy; no S/300 por persona. Jefe: S/200 personal al 100% sin descuido confirmado; reporte pendiente retiene revisión. |


Estas son las **2 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C001 | Atención al Cliente | Meta de Área | Bono (+) | S/ 300.00 | PDF: 80% de meta; bolsa de S/300 compartida en la sede. (p. 2). | Bolsa única de sede al 80%, repartida entre equipo comercial elegible (ATC y Jefe), no S/300 por persona. Solo pagos efectivos; detalle propio en Dashboard. [P+I; R05] |
| C002 | Jefe de Tienda | Bono por Meta de Sede (SafetyPay) | Bono (+) | S/ 200.00 | PDF: 100% de meta y calidad. Bono de jefatura. (p. 3). | S/200 personal al 100% y sin descuido confirmado. Caso pendiente: En Revisión. Sin cuotas/margen/filtrado; conserva aparte su cuota de bolsa comercial. [P+A+I; R05] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Primero Meta de Sede propia; después Códigos Visibles, Duplicados de Riesgo y beneficios separados. Bancos por Monto \| Códigos por Monto \| Ranking por Cantidad: anillos aprox. 30% menores, leyenda al costado y misma altura, total centrado. |
| Filtros | Buscar \| Banco \| Código \| Desde \| Hasta \| Riesgo \| Limpiar \| Descargar Excel; mes global controla KPI y valores por defecto, rango de tabla no altera KPI silenciosamente. |
| Datatable | DNI \| Cliente \| Código Cliente \| Tarjeta Enmascarada \| Banco \| Código/Comunidad \| Monto \| Operación \| Colaborador \| Fecha \| Estado Operación \| Acciones. Código con pill, monto semántico, DNI sin pill; sin ojo redundante. |
| Registro / Editor | KPI arriba → registro inline arriba de tabla. Código de Operación (visual 16) \| Documento (DNI8/CE9) \| Código Cliente6 \| Tarjeta4 \| Banco \| Monto (&lt;100,000) \| Comunidad \| Fecha \| Guardar. Conservar ceros iniciales. |
| Detalle / Acciones | Editar popup: Operación/Documento; Código Cliente/Tarjeta/Banco; Monto/Comunidad/Fecha; Guardar y Cancelar a la derecha. En Meta de Sede: Solicitar Revisión \| Resultado de Revisión, misma altura; formulario de motivo y resultado enlazados al expediente. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Consultar contexto/identidad/sede autorizada; ATC ve solo su meta y registros, Jefe sede, Admin global.
2. Guardar crea operación operativa en Interbank → SafetyPay, no un evento duplicado desconectado.
3. Permitir al ATC editar todos los campos o eliminar solo su operación PENDIENTE; servidor revalida en el instante de escribir.
4. Meta suma operaciones realmente pagadas de sede comercial; separar bolsa S/300 al80% de S/200 personal al100%.
5. Descuido confirmado afecta bono del jefe, pendiente requiere revisión; mantener fuera cuotas/margen/filtrado.
6. Consulta de revisión no concede bono por enviar; resolución independiente y trazable.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Vínculo estable código-operación-cliente-sede comercial; idempotencia al reintentar guardado.
- Bloqueo de fila/versionado evita que una operación pagada entre validación y edición sea modificada.
- Un código REGISTRADO no equivale a PAGADO; normalizar banco/comunidad por catálogo y conservar campos legacy incompletos como datos por revisar.
- Reparto comercial ATC+jefe con lista elegible vigente congelada al cierre; no aplicar el candado del jefe a la bolsa ATC.
- Exportación con mismo filtro/ámbito, y auditoría de Excel opcional solo para rol autorizado sin modificar silenciosamente la meta.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_delete_compensacion_atc_safetypay_codigo`
- `f_get_compensacion_atc_safetypay_panel`
- `f_get_compensacion_meta_sede_revisiones`
- `f_get_compensacion_safetypay_operaciones`
- `f_get_compensacion_safetypay_registro_contexto`
- `f_patch_compensacion_atc_safetypay_codigo`
- `f_post_compensacion_atc_safetypay_codigo`
- `f_post_compensacion_meta_sede_revision`
- `f_post_compensacion_safetypay_operacion`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/evidencias/safetypay-meta-page.tsx](../../../src/features/compensaciones/evidencias/safetypay-meta-page.tsx)
- [src/features/compensaciones/evidencias/safetypay-registro.tsx](../../../src/features/compensaciones/evidencias/safetypay-registro.tsx)
- [src/features/compensaciones/evidencias/safetypay-pie-chart.tsx](../../../src/features/compensaciones/evidencias/safetypay-pie-chart.tsx)
- [src/features/compensaciones/evidencias/meta-sede-revision-modal.tsx](../../../src/features/compensaciones/evidencias/meta-sede-revision-modal.tsx)
- [src/features/compensaciones/evidencias/safetypay-panel.service.ts](../../../src/features/compensaciones/evidencias/safetypay-panel.service.ts)
- [src/features/compensaciones/evidencias/safetypay-registro.service.ts](../../../src/features/compensaciones/evidencias/safetypay-registro.service.ts)
- [src/features/compensaciones/evidencias/meta-sede-revision.service.ts](../../../src/features/compensaciones/evidencias/meta-sede-revision.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/48.compensaciones_safetypay_registro_atc.sql](../../../backend/backend_implementacion/48.compensaciones_safetypay_registro_atc.sql)
- [backend/backend_implementacion/53.compensaciones_safetypay_panel_sede.sql](../../../backend/backend_implementacion/53.compensaciones_safetypay_panel_sede.sql)
- [backend/backend_implementacion/54.compensaciones_safetypay_edicion_pendiente.sql](../../../backend/backend_implementacion/54.compensaciones_safetypay_edicion_pendiente.sql)
- [backend/backend_implementacion/70.compensaciones_meta_sede_chats.sql](../../../backend/backend_implementacion/70.compensaciones_meta_sede_chats.sql)
- [backend/backend_implementacion/71.compensaciones_meta_sede_revision.sql](../../../backend/backend_implementacion/71.compensaciones_meta_sede_revision.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «SafetyPay», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] ATC intenta editar operación ajena o que pasó a Pagado: denegación y UI actualizada.
- [ ] Meta85% habilita bolsa compartida, no S/200; meta100% sin descuido habilita ambos beneficios independientes.
- [ ] Código/importe duplicado no se contabiliza dos veces ni se atribuye a sede del operador central.
- [ ] Solicitar/Resultado misma altura; formulario no agrega otra fila innecesaria de botones en escritorio.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Colaboradores](../05-colaboradores.md), [Administración](../17-administracion.md), [Grupos por DNI](../18-grupos-por-dni.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
