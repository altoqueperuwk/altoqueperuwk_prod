> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 21. Propuesta de Innovación

Plan de implementación · 31/10/2026 · Fase F2. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Capturar ideas compactamente y pagar solo propuestas distintas aprobadas e implementadas.

- Nombre transversal de menú: **Propuesta de Innovación**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/otros-bonos/propuesta_innovacion`.
- Situación: Existente; conservar ruta técnica y nombre transversal.
- Criterio de acceso: Todos: proponer; Gerencia: evaluar.
- Alcance funcional: Captura y seguimiento propios; aprobación e implementación verificables antes del S/50. Jefatura respeta tope conjunto con su meta.

## Estructura Legacy y Diferencias del Destino

**Ampliación respecto a las veinte opciones legacy.** No se presenta como una opción independiente verificada en aquella sesión. Se conserva orientación y flujo de registro/seguimiento del legacy donde aplica; la necesidad funcional procede del PDF y del mapeo adoptado. Reutilizar datos y componentes existentes, sin duplicar el catálogo de clientes u operaciones.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | Sí | Propone y sigue sus propias ideas. |
| Jefe de Tienda | Sí | Propone propias; consulta lo autorizado y respeta tope económico. |
| Facturación | Sí | Propone y consulta propias. |
| Jefe Superior de Pagos | Sí | Propone y consulta propias. |
| Operador de Alta Demanda | Sí | Propone y consulta propias. |
| Encargada de Cartera Media | Sí | Propone y consulta propias. |
| Asistente Virtual de Pagos | Sí | Propone y consulta propias. |
| Diseño y Marketing | Sí | Propone y consulta propias. |
| Administrador | Sí | Evalúa e informa implementación con independencia; su acceso no lo convierte en beneficiario. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R14 · Innovación | P+I | S/50 por idea distinta aprobada e implementada. Jefe: meta personal + innovación &lt;= S/400 al mes; liderazgo/bolsa compartida fuera de ese tope. Sin doble pago de la misma idea. |


Estas son las **8 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C036 | Atención al Cliente | Bono por Propuesta de Innovación. (Toda Área) | Bono (+) | S/ 50.00 | PDF: propuesta creativa validada; aprobación según el área. (p. 2). | S/50 por propuesta distinta aprobada e implementada por Gerencia; sin pago por borrador o aprobación sin ejecución. Captura propia, sin duplicar la misma idea. [P+I; R14] |
| C037 | Jefe de Tienda | Bono por Aporte e Innovación Operativa (Extra) | Bono (+) | S/ 50.00 | PDF: aporte adicional a la meta, con ganancia o ahorro validado; menciona un tope conjunto por aclarar. (p. 3). | S/50 por idea implementada. Tope mensual meta personal + innovación S/400; no incluye liderazgo ni cuota compartida. No exigir ganar la meta para proponer. [P+I; R14] |
| C038 | Facturación | Bono por Propuesta de Innovación (Toda Área) | Bono (+) | S/ 50.00 | PDF: idea que mejora el cuadre o la emisión de boletas eFac. (p. 4). | S/50 por propuesta distinta aprobada e implementada por Gerencia; sin pago por borrador o aprobación sin ejecución. Captura propia, sin duplicar la misma idea. [P+I; R14] |
| C039 | Jefe Superior de Pagos | Bono por Propuesta de Innovación (Toda Área) | Bono (+) | S/ 50.00 | PDF: propuesta creativa validada; aprobación según el área. (p. 5). | S/50 por propuesta distinta aprobada e implementada por Gerencia; sin pago por borrador o aprobación sin ejecución. Captura propia, sin duplicar la misma idea. [P+I; R14] |
| C040 | Operador de Alta Demanda | Bono por Propuesta de Innovación (Toda Área) | Bono (+) | S/ 50.00 | PDF: propuesta creativa validada; aprobación según el área. (p. 6). | S/50 por propuesta distinta aprobada e implementada por Gerencia; sin pago por borrador o aprobación sin ejecución. Captura propia, sin duplicar la misma idea. [P+I; R14] |
| C041 | Encargada de Cartera Media | Bono por Propuesta de Innovación (Toda Área) | Bono (+) | S/ 50.00 | PDF: propuesta creativa validada; aprobación según el área. (p. 6). | S/50 por propuesta distinta aprobada e implementada por Gerencia; sin pago por borrador o aprobación sin ejecución. Captura propia, sin duplicar la misma idea. [P+I; R14] |
| C042 | Asistente Virtual de Pagos | Bono por Propuesta de Innovación (Toda Área) | Bono (+) | S/ 50.00 | PDF: propuesta creativa validada; aprobación según el área. (p. 6). | S/50 por propuesta distinta aprobada e implementada por Gerencia; sin pago por borrador o aprobación sin ejecución. Captura propia, sin duplicar la misma idea. [P+I; R14] |
| C043 | Diseño y Marketing | Bono por Propuesta de Innovación (Toda Área) | Bono (+) | S/ 50.00 | PDF: campaña o copy creativo planteado y ejecutado. (p. 7). | S/50 por propuesta distinta aprobada e implementada por Gerencia; sin pago por borrador o aprobación sin ejecución. Captura propia, sin duplicar la misma idea. [P+I; R14] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Borradores \| Pendientes \| Aprobadas \| Rechazadas; mostrar implementación y Comisión Habilitada sin confundir aprobación con pago. |
| Filtros | Buscar \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar. |
| Datatable | Fecha \| Propuesta \| Descripción \| Estado \| Implementación \| Comisión \| Acciones; Usuario solo en vista de equipo autorizada. |
| Registro / Editor | Una fila adaptable Usuario* (nombre completo, ancho objetivo 35ch, ellipsis) \| Título* \| Descripción* compacta \| Fecha* \| Borrador \| Guardar. Sin Enlace de Evidencia; hora automática. |
| Detalle / Acciones | Nota expandida conserva texto/cursor; editor de decisión y constancia de implementación en popup administrativo. No incluir un panel anidado Notas y Sustento Adicional. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Preseleccionar usuario logueado; servidor impide asignar beneficiario ajeno sin permiso.
2. Guardar borrador sin comisión o Guardar para enviar propuesta con título y descripción obligatorios.
3. Gerencia revisa mérito y duplicidad, con motivo para rechazo u observación.
4. Registrar implementación comprobada y fecha; aprobación sola no libera S/50.
5. Calcular aporte una sola vez y reflejar Dashboard; Jefatura respeta tope conjunto con meta personal.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Conservar evidencia histórica existente aunque se retire el input de URL; no DROP COLUMN por un cambio visual.
- Validar título/descripción también en servidor, autoría, transiciones y control de versión de edición.
- Tarifa S/50 por idea distinta; no importar tope de ocho propuestas del legacy si el PDF no lo establece.
- Jefe: meta personal + innovación <=S/400 mensuales; no incluir liderazgo ni participación en bolsa compartida en ese tope.
- Regla antiautorización propia y unicidad por propuesta/beneficiario/concepto, no por solicitud repetida.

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

- [src/features/compensaciones/evidencias/evidencias-page.tsx](../../../src/features/compensaciones/evidencias/evidencias-page.tsx)
- [src/features/compensaciones/evidencias/evidencia-popup.tsx](../../../src/features/compensaciones/evidencias/evidencia-popup.tsx)
- [src/features/compensaciones/evidencias/evidencias.service.ts](../../../src/features/compensaciones/evidencias/evidencias.service.ts)
- [src/features/compensaciones/shared/compensacion-note-field.tsx](../../../src/features/compensaciones/shared/compensacion-note-field.tsx)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql)
- [backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql](../../../backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Propuesta de Innovación», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] En pantalla grande Usuario no absorbe todo el ancho disponible; nombres largos se truncan solo visualmente.
- [ ] Borrador no crea comisión y Guardar rechaza campos obligatorios vacíos en API.
- [ ] Aprobada sin implementar sigue sin abono; implementar dos veces no duplica S/50.
- [ ] La misma fila permite completar inputs y usar botones alineados; adapta a laptop pequeña sin etiquetas partidas.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Colaboradores](../05-colaboradores.md), [Administración](../17-administracion.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
