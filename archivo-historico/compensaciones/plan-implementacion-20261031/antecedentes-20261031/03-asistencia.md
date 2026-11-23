> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 03. Asistencia

Plan de implementación · 31/10/2026 · Fase F1. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Marcajes, solicitudes e historial en una ruta; alimentar puntualidad sin menú independiente de tardanzas.

- Nombre transversal de menú: **Asistencia**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/asistencia`.
- Situación: Existente; homologar y separar consulta propia de gestión.
- Criterio de acceso: Todos: propio; Jefe: ATC de su sede.
- Alcance funcional: Marcajes/correcciones y consulta propia. Jefe revisa equipo asignado; Admin decide casos propios o superiores. Sin cálculo por minuto para Virtual.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Asistencia**. Resumen, historial, señales para revisión, filtros y correcciones. La pantalla declara Zlink y refresco cada 15 s; las señales no equivalen a infracción.

Elementos abiertos durante el levantamiento: Resumen; Historial; Revisión de cambios y sus seis detalles por persona; Más filtros; Información del periodo; Editar asistencia, cancelado. Scroll/pie: Resumen: 39095 px, pie 38427 px. Historial: 10035 px, pie 9367 px.

Límite de evidencia: El editor muestra entrada, salida, justificaciones y falta sin pago. No se guardaron marcajes ni se decidieron solicitudes. La sincronización no se probó. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | Sí | Consulta marcajes propios y solicita corrección. |
| Jefe de Tienda | Sí | Consulta propia; revisa solicitudes del ATC asignado, nunca las propias. |
| Facturación | Sí | Consulta propia y solicita corrección. |
| Jefe Superior de Pagos | Sí | Consulta propia y ámbito operativo autorizado, sin autoaprobar. |
| Operador de Alta Demanda | Sí | Consulta propia. |
| Encargada de Cartera Media | Sí | Consulta propia. |
| Asistente Virtual de Pagos | Sí | Consulta propia según jornada remota y descanso jueves. |
| Diseño y Marketing | Sí | Consulta propia. |
| Administrador | Sí | Importa/integra, revisa y conserva historial global. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R04 · Equipo e identidad | I | Vincular usuario-colaborador por ID, no por nombre. Resolver equipo comercial por sede, cargo y vigencia; guardar historia y excepciones. Un dato faltante genera revisión, no incumplimiento. |
| R07 · Puntualidad e incidencias | P+I | Horario vigente y tolerancia 5 minutos donde aplica; fuera de tolerancia, cobrar minutos desde inicio. Primer hecho pierde bono; uniforme/indisciplina posteriores requieren confirmación. Virtual sin tarifa por minuto. |


Estas son las **7 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C011 | Atención al Cliente | Tardanza | Penalidad (-) | S/ 0.50 | PDF: descuento por minuto de retraso; aplicar la tolerancia del rol. (p. 2). | Aplicar tarifa del rol; con tolerancia, 09:05 no cobra y 09:06 cuenta 6 minutos. Usar turno vigente y justificaciones; Virtual no aplica. [P+I; R07] |
| C012 | Jefe de Tienda | Tardanza | Penalidad (-) | S/ 0.70 | PDF: descuento por minuto de retraso; aplicar la tolerancia del rol. (p. 3). | Aplicar tarifa del rol; con tolerancia, 09:05 no cobra y 09:06 cuenta 6 minutos. Usar turno vigente y justificaciones; Virtual no aplica. [P+I; R07] |
| C013 | Facturación | Tardanza | Penalidad (-) | S/ 0.70 | PDF: descuento por minuto de retraso; aplicar la tolerancia del rol. (p. 4). | Aplicar tarifa del rol; con tolerancia, 09:05 no cobra y 09:06 cuenta 6 minutos. Usar turno vigente y justificaciones; Virtual no aplica. [P+I; R07] |
| C014 | Jefe Superior de Pagos | Tardanza | Penalidad (-) | S/ 1.50 | PDF: descuento por minuto de retraso; aplicar la tolerancia del rol. (p. 5). | Aplicar tarifa del rol; con tolerancia, 09:05 no cobra y 09:06 cuenta 6 minutos. Usar turno vigente y justificaciones; Virtual no aplica. [P+I; R07] |
| C015 | Operador de Alta Demanda | Tardanza | Penalidad (-) | S/ 1.00 | PDF: descuento por minuto de retraso; aplicar la tolerancia del rol. (p. 6). | Aplicar tarifa del rol; con tolerancia, 09:05 no cobra y 09:06 cuenta 6 minutos. Usar turno vigente y justificaciones; Virtual no aplica. [P+I; R07] |
| C016 | Encargada de Cartera Media | Tardanza | Penalidad (-) | S/ 1.00 | PDF: descuento por minuto de retraso; aplicar la tolerancia del rol. (p. 6). | Aplicar tarifa del rol; con tolerancia, 09:05 no cobra y 09:06 cuenta 6 minutos. Usar turno vigente y justificaciones; Virtual no aplica. [P+I; R07] |
| C017 | Asistente Virtual de Pagos | Tardanza | Penalidad (-) | No aplica | PDF: el perfil virtual está exento del descuento por minuto. (p. 6). | Aplicar tarifa del rol; con tolerancia, 09:05 no cobra y 09:06 cuenta 6 minutos. Usar turno vigente y justificaciones; Virtual no aplica. [P+I; R07] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Días Completos \| Tardanzas \| Faltas de Entrada \| Faltas de Salida \| Minutos Extra; propia para empleado y equipo autorizado para supervisor. |
| Filtros | Buscar \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar; Sede/Colaborador solo en vistas de revisión. |
| Datatable | Fecha \| Colaborador \| Entrada \| Estado Entrada \| Salida \| Estado Salida \| Tardanza \| Minutos Extra \| Estado del Día \| Acciones. DNI del colaborador como dato secundario sin pill. |
| Registro / Editor | Orden: KPI → Solicitudes de Asistencia → importación/último archivo solo Admin → filtros/tabla. Importar Asistencia sin texto técnico redundante; título mismo text-xs que las cabeceras. |
| Detalle / Acciones | Resumen \| Historial; señales de cambios requieren revisión y no equivalen a fraude. Popup Editar/Solicitar Corrección con horas y motivo; fuente original inmutable. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Recibir marcajes Zlink o carga validada, preservar origen y deduplicar importaciones.
2. Construir jornada con horario/calendario vigente, no una hora 09:00 fija para todo turno.
3. Empleado solicita corrección; jefe revisa ATC asignado; propios o superiores escalan a Admin.
4. Aplicar corrección aprobada como capa trazable; rechazada conserva original.
5. Recalcular elegibilidad abierta y mostrar importe del rol; periodo cerrado genera ajuste autorizado.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Distinguir solicitud, marcaje original y jornada efectiva. Sin una jornada completa no inferir hora de salida.
- 09:05 está dentro de tolerancia; 09:06 equivale a 6 minutos si el turno empieza 09:00. Virtual sin tarifa por minuto; Marketing sin tarifa inventada.
- Integración programada desacoplada de la vista; refresco no debe generar escrituras duplicadas ni repetir carga completa por fila.
- Cadena de revisión y fechas Lima; acceso a archivos importados restringido, no entregar toda la nómina a ATC.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_tb_asistencia_carga`
- `f_get_tb_asistencia_panel`
- `f_get_tb_asistencia_solicitud`
- `f_post_tb_asistencia_carga`
- `f_post_tb_asistencia_carga_confirmar`
- `f_post_tb_asistencia_carga_validar`
- `f_post_tb_asistencia_solicitud`
- `f_post_tb_asistencia_solicitud_resolver`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/asistencia/asistencia-page.tsx](../../../src/features/compensaciones/asistencia/asistencia-page.tsx)
- [src/features/compensaciones/asistencia/asistencia-solicitudes-table.tsx](../../../src/features/compensaciones/asistencia/asistencia-solicitudes-table.tsx)
- [src/features/compensaciones/asistencia/asistencia-upload-modal.tsx](../../../src/features/compensaciones/asistencia/asistencia-upload-modal.tsx)
- [src/features/compensaciones/asistencia/asistencia.service.ts](../../../src/features/compensaciones/asistencia/asistencia.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql](../../../backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql)
- [backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql](../../../backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql)
- [backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql](../../../backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql)
- [backend/backend_implementacion/40.compensaciones_puntualidad_automatica.sql](../../../backend/backend_implementacion/40.compensaciones_puntualidad_automatica.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Asistencia», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] 250 ms de debounce no aplica a este formulario por analogía con DNI; validar aquí contrato de horas/motivo.
- [ ] Solicitante no aprueba su cambio; jefe no revisa trabajadores fuera de su asignación.
- [ ] Reimportar el mismo archivo no duplica jornada; error de integración no se muestra como ausencias masivas.
- [ ] Importación y datos de terceros no aparecen en el rol ATC; el historial es accesible según ámbito.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Colaboradores](../05-colaboradores.md), [Administración](../17-administracion.md), [Grupos por DNI](../18-grupos-por-dni.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
