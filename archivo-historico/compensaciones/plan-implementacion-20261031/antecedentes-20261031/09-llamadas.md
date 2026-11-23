> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 09. Llamadas

Plan de implementación · 31/10/2026 · Fase F2. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Premiar llamada entrante contestada y comprobable, no una venta que el concepto no exige.

- Nombre transversal de menú: **Llamadas**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/llamadas`.
- Situación: Existente; conservar captura simple y comisión pendiente legible.
- Criterio de acceso: ATC/Jefe: propias; revisor independiente.
- Alcance funcional: Identificador de llamada entrante contestada/Pancake. Una comisión por llamada verificada, sin exigir operación bancaria que el PDF no exige.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Llamadas**. Captura DNI/nombre y filtro por estado; las aprobadas están bloqueadas. No había pendientes ni rechazadas en el periodo consultado.

Elementos abiertos durante el levantamiento: Captura inline sin guardar; Filtros Pendientes, Rechazadas, Aprobadas y Todo estado. Scroll/pie: 1489 px; pie comprobado en 822 px.

Límite de evidencia: Las aprobadas muestran S/0.20 y Bloqueado. No había casos pendientes/rechazados; no se pudo comprobar su menú ni aprobar una llamada. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | Sí | Captura y consulta llamadas propias. |
| Jefe de Tienda | Sí | Captura propia y revisa ATC de sede si no es beneficiario. |
| Facturación | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe Superior de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Operador de Alta Demanda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Encargada de Cartera Media | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Asistente Virtual de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Diseño y Marketing | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Administrador | Sí | Revisión global y reversión con motivo; sin autoaprobación. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R11 · Referidos, llamadas y tarjetas | P+A+I | Referido: 0.40% del monto pagado a tarifa 1%, por operación atribuida. Llamada: entrante contestada comprobable. Tarjeta: detección documentada y operación vinculada; una aprobación y premio por evento. |


Estas son las **2 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C065 | Atención al Cliente | Llamada / Contacto | Comisión (+) | S/ 0.20 | PDF: llamada entrante contestada vía Pancake. (p. 2). | S/0.20 por llamada entrante contestada comprobable, con ID único/evidencia Pancake; aprobación independiente. No exigir venta posterior. [P+I; R11] |
| C066 | Jefe de Tienda | Llamada / Contacto | Comisión (+) | S/ 0.20 | PDF: llamada entrante contestada vía Pancake. (p. 3). | S/0.20 por llamada entrante contestada comprobable, con ID único/evidencia Pancake; aprobación independiente. No exigir venta posterior. [P+I; R11] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Pendientes \| Aprobadas \| Rechazadas \| Comisión, con patrón de dos superficies y títulos discretos. |
| Filtros | Buscar \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar. |
| Datatable | DNI \| Cliente \| Registrado Por \| Fecha \| Comisión \| Estado \| Acciones; Pendiente cuando no está habilitada, no S/0 como resultado definitivo. |
| Registro / Editor | Inline: Documento \| Nombre \| Referencia de Llamada/Evidencia si no llega integrada \| Guardar \| Cancelar. Sin extender campo de ocho dígitos a media pantalla. |
| Detalle / Acciones | Detalle solo para evidencia/motivo; aprobadas bloquean edición. Registrar no debe pedir una operación bancaria. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Integrar o acreditar ID de llamada entrante contestada con responsable y fecha.
2. Registrar una vez con estado pendiente, validar posible duplicidad antes de guardar.
3. Revisor independiente acredita participación; S/0.20 habilitado según tarifa vigente.
4. Rechazo/observación explica motivo y permite revisión sin falsear un éxito.
5. Publicar en Dashboard y bloquear edición de aprobadas salvo reversión administrativa trazable.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Idempotencia por ID externo de llamada + beneficiario/evento; no por nombre del cliente.
- Contrato específico de llamada distinto a bonificación de operación financiera.
- Implementar y probar estados pendientes/rechazados que no tenían casos visibles en la auditoría legacy.
- Control de propia/equipo en consulta y resolución; no dar permiso de aprobación por ser capturador.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_compensacion_calificaciones`
- `f_get_compensacion_evidencia_colaboradores`
- `f_get_compensacion_llamada_contexto`
- `f_get_compensacion_llamadas_contexto`
- `f_get_compensacion_tarjeta_contexto`
- `f_get_compensacion_tiktok_cuota`
- `f_get_compensacion_tiktok_operaciones`
- `f_get_tb_compensacion_evento`
- `f_get_tb_compensacion_evento_tipo`
- `f_patch_compensacion_calificacion_administrar`
- `f_post_compensacion_llamada_contacto`
- `f_post_compensacion_meta_jefatura_resolver`
- `f_post_compensacion_tarjeta_tercero`
- `f_post_compensacion_tiktok_cuota_resolver`
- `f_post_tb_compensacion_evento`
- `f_post_tb_compensacion_evento_anular`
- `f_post_tb_compensacion_evento_enviar`
- `f_post_tb_compensacion_evento_observar`
- `f_post_tb_compensacion_evento_resolver`
- `f_put_compensacion_calificacion_validez`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/evidencias/llamada-form.tsx](../../../src/features/compensaciones/evidencias/llamada-form.tsx)
- [src/features/compensaciones/evidencias/llamada-actions.tsx](../../../src/features/compensaciones/evidencias/llamada-actions.tsx)
- [src/features/compensaciones/evidencias/llamadas-filtros.tsx](../../../src/features/compensaciones/evidencias/llamadas-filtros.tsx)
- [src/features/compensaciones/evidencias/evidencias-page.tsx](../../../src/features/compensaciones/evidencias/evidencias-page.tsx)
- [src/features/compensaciones/evidencias/evidencias.service.ts](../../../src/features/compensaciones/evidencias/evidencias.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/37.compensaciones_llamadas_roles.sql](../../../backend/backend_implementacion/37.compensaciones_llamadas_roles.sql)
- [backend/backend_implementacion/50.compensaciones_llamadas_contacto.sql](../../../backend/backend_implementacion/50.compensaciones_llamadas_contacto.sql)
- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Llamadas», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Llamada respondida sin venta posterior puede habilitar S/0.20.
- [ ] Repetir ID externo con mismo titular no duplica comisión.
- [ ] Rechazo tiene motivo y no se representa con spinner o éxito.
- [ ] Aprobada permanece Bloqueada al editar desde cliente o RPC.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Colaboradores](../05-colaboradores.md), [Administración](../17-administracion.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
