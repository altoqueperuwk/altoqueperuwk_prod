> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 23. Marketing

Plan de implementación · 31/10/2026 · Fase F2. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Reunir videos, campañas y recuperaciones en un módulo funcional, sin un menú por cada bono.

- Nombre transversal de menú: **Marketing**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/marketing`.
- Situación: Ruta propuesta; ampliación con capturas reutilizadas y conversiones enlazadas.
- Criterio de acceso: Marketing: propio; Admin: validar.
- Alcance funcional: Evidencia de videos, campañas y reactivaciones. Conversión TikTok se vincula al registro común; no duplicar cliente ni crear un menú aparte por incentivo.

## Estructura Legacy y Diferencias del Destino

**Ampliación respecto a las veinte opciones legacy.** No se presenta como una opción independiente verificada en aquella sesión. Se conserva orientación y flujo de registro/seguimiento del legacy donde aplica; la necesidad funcional procede del PDF y del mapeo adoptado. Reutilizar datos y componentes existentes, sin duplicar el catálogo de clientes u operaciones.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe de Tienda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Facturación | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe Superior de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Operador de Alta Demanda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Encargada de Cartera Media | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Asistente Virtual de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Diseño y Marketing | Sí | Registra campañas y videos propios, vincula recuperaciones y consulta conversiones. |
| Administrador | Sí | Revisa métricas y causalidad; confirma o rechaza con motivo y sin autoaprobación. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R15 · TikTok y duplicados | P+A+I | Canal TikTok en Todos los Registros, con evidencia al alta. Paga según aporte documentado ATC/jefe/Pagos/Marketing y tarifa PDF; general y LIVE son alternativas para una misma captación del mismo beneficiario. |
| R16 · Marketing | P+I | Video: los tres umbrales del PDF dentro del mes. Recuperación: &gt;60 días sin operar, campaña previa y pago atribuible; una comisión por reactivación, no por cada operación posterior. |


Estas son las **2 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C104 | Diseño y Marketing | Bono por Video Viral | Bono (+) | S/ 50.00 | PDF: 10 000 vistas, 500 reacciones y cinco comentarios reales dentro del mes. (p. 7). | S/50 por video distinto del responsable que cumpla en el mes &gt;=10,000 vistas, &gt;=500 reacciones y &gt;=5 comentarios reales; evidencia verificable y aprobación. [P+I; R16] |
| C105 | Diseño y Marketing | Recuperación | Bono (+) | S/ 5.00 | PDF: cliente inactivo por más de sesenta días que vuelve a operar por una campaña. (p. 7). | S/5 por reactivación pagada tras &gt;60 días sin operar, con campaña atribuida antes del retorno. Una recompensa por reactivación; no por cada operación posterior. [P+I; R16] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Campañas Activas \| Videos en Revisión \| Recuperaciones Válidas \| Comisión Habilitada. |
| Filtros | Buscar \| Tipo \| Campaña \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar. |
| Datatable | Videos: Fecha \| Publicación \| Vistas \| Reacciones \| Comentarios Reales \| Estado \| Comisión \| Acciones. Recuperaciones: DNI \| Cliente \| Campaña \| Último Pago Previo \| Nuevo Pago \| Estado \| Comisión \| Acciones. |
| Registro / Editor | Pestañas Videos y Campañas/Recuperaciones; captura inline compacta según tipo, descripción con NoteField. Alta de cliente LIVE reutiliza Todos los Registros, no crea cliente duplicado. |
| Detalle / Acciones | Métricas con evidencia de fecha y fuente; atribución previa de campaña, historia de pagos y enlace a registro/op autorizada. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Crear campaña/publicación propia y registrar evidencias de métricas.
2. Validar los tres umbrales del mismo video y mismo mes: 10000 vistas, 500 reacciones y cinco comentarios reales.
3. Para recuperación, comprobar >60 días desde pago previo y campaña anterior al regreso pagado.
4. Gerencia confirma métricas, causalidad y unicidad del beneficio.
5. Mostrar atribución LIVE de registro compartido sin pagar dos veces la misma captación o reactivación.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- S/50 por video original distinto que cumple todos los umbrales; no sumar métricas de varios videos para habilitar uno.
- S/5 por recuperación atribuible una vez por reactivación, no por todas las operaciones posteriores.
- Conservar IDs de publicación/campaña, fecha de medición y evidencia; sin integración externa asumir carga controlada y revisión, no datos inventados.
- Co-fiscalización S/0.50 se gestiona desde Reportes de Penalidad, no como multa nueva en Marketing; se financia de penalidad confirmada existente.
- Proteger clientes/campañas ajenas y no dar a Marketing permiso para confirmar un pago bancario.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_compensacion_calificaciones`
- `f_get_compensacion_evidencia_colaboradores`
- `f_get_compensacion_llamada_contexto`
- `f_get_compensacion_llamadas_contexto`
- `f_get_compensacion_tarjeta_contexto`
- `f_get_compensacion_tiktok_clientes`
- `f_get_compensacion_tiktok_cuota`
- `f_get_compensacion_tiktok_operaciones`
- `f_get_tb_compensacion_evento`
- `f_get_tb_compensacion_evento_tipo`
- `f_patch_compensacion_calificacion_administrar`
- `f_post_compensacion_llamada_contacto`
- `f_post_compensacion_meta_jefatura_resolver`
- `f_post_compensacion_tarjeta_tercero`
- `f_post_compensacion_tiktok_cliente`
- `f_post_compensacion_tiktok_cuota_resolver`
- `f_post_tb_compensacion_evento`
- `f_post_tb_compensacion_evento_anular`
- `f_post_tb_compensacion_evento_enviar`
- `f_post_tb_compensacion_evento_observar`
- `f_post_tb_compensacion_evento_resolver`
- `f_put_compensacion_calificacion_validez`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/evidencias/evidencias-page.tsx](../../../src/features/compensaciones/evidencias/evidencias-page.tsx)
- [src/features/compensaciones/evidencias/evidencias.service.ts](../../../src/features/compensaciones/evidencias/evidencias.service.ts)
- [src/features/compensaciones/atenciones/clientes-nuevos.service.ts](../../../src/features/compensaciones/atenciones/clientes-nuevos.service.ts)
- [src/features/compensaciones/evidencias/tiktok-clientes.service.ts](../../../src/features/compensaciones/evidencias/tiktok-clientes.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql)
- [backend/backend_implementacion/43.compensaciones_atc_bonos_seguimiento.sql](../../../backend/backend_implementacion/43.compensaciones_atc_bonos_seguimiento.sql)
- [backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql](../../../backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes reutilizables y crear la ruta propuesta; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Marketing», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Video con 10000 vistas y 500 reacciones, pero cuatro comentarios reales, no habilita S/50.
- [ ] Cliente con exactamente 60 días no cumple >60; nuevo pago sin atribución previa no habilita recuperación.
- [ ] Repetir el mismo ID de video o reactivación no duplica comisión.
- [ ] Marketing ve conversiones autorizadas propias sin cuentas/salarios de terceros.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Colaboradores](../05-colaboradores.md), [Todos los Registros](../11-todos-los-registros.md), [Administración](../17-administracion.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
