> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 16. Alertas

Plan de implementación · 31/10/2026 · Fase F4. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Mostrar trabajo pendiente y riesgos con acceso al origen, sin confundir alertas con descuentos confirmados.

- Nombre transversal de menú: **Alertas**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/alertas`.
- Situación: Ruta propuesta; reunir alertas existentes sin nuevo menú por incentivo.
- Criterio de acceso: Admin/Jefe; resto: resumen propio en Dashboard.
- Alcance funcional: Acciones pendientes, vencimientos y duplicidad según ámbito. Una alerta no equivale a infracción confirmada o descuento.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Alertas**. Día 6, Expirados, Duplicados y accesos a pendientes. Se recorrieron los expirados; las otras categorías estaban vacías.

Elementos abiertos durante el levantamiento: Día 6; Expirados; Duplicados; Accesos visibles a registros, referidos y tarjetas pendientes. Scroll/pie: Expirados: 3902 px; pie comprobado en 3234 px.

Límite de evidencia: Consultas de vencimiento y duplicidad; no se generó ni resolvió una alerta. No se probaron reglas automáticas de creación, bloqueo o resolución. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe de Tienda | Sí | Atiende alertas del equipo comercial de su sede y escala conflictos. |
| Facturación | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe Superior de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Operador de Alta Demanda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Encargada de Cartera Media | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Asistente Virtual de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Diseño y Marketing | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Administrador | Sí | Gestiona cola global y deriva revisión al responsable competente. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R03 · Estados e importes | A+I | Separar elegibilidad y pago. En Seguimiento / En Revisión / Habilitado / No Cumple / No Aplica; luego Liquidado / Pagado. Pendiente no equivale a comisión S/0 definitiva. |
| R12 · Incidencias y hallazgos | P+I | Reporte + evidencia + revisión independiente. Sin descuento por denuncia pendiente; sin autoaprobación. Un caso puede tener responsable, jefe y detector distintos solo si cada regla del PDF lo permite. |
| R20 · Validación posterior | I | Estas son decisiones de diseño, no pruebas del legacy. Probar permisos, límites de siete días, cierre de Pago Deuda, reversas, empates y revisiones. Datos ausentes quedan En Revisión, no se inventan. |


Esta opción no es origen primario de una nueva tarifa del PDF. Consume o gestiona resultados de otras fuentes; no crear un bono adicional por el hecho de incorporar esta pantalla.

Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Por Revisar \| Vencen Pronto \| Datos Incompletos \| Resueltas. |
| Filtros | Buscar \| Tipo \| Prioridad \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar. |
| Datatable | Fecha \| Prioridad \| Tipo \| Ámbito \| Motivo \| Responsable \| Vencimiento \| Estado \| Acciones. |
| Registro / Editor | Sin registro manual de penalidad; atender/posponer con motivo cuando el caso lo permita. |
| Detalle / Acciones | Vista previa mínima y Abrir Origen con permisos revalidados; las alertas personales se resumen en Dashboard para roles sin este menú. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Derivar alerta de una condición real: documento duplicado, fuente ausente, revisión pendiente o vencimiento.
2. Asignar destinatario competente y ocultar datos ajenos.
3. Abrir el caso fuente y resolver allí, no aprobar un bono desde la notificación.
4. Actualizar o cerrar alerta por evento; conservar historial.
5. Agrupar repetidos y evitar notificaciones interminables por el mismo hecho.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Clave idempotente por condición/origen/destinatario y política de actualización; no cron creando copias cada minuto.
- Acceso supervisor restringido al equipo comercial vigente; badge no revela totales globales.
- Acuse de lectura separado de resolución del caso; ninguna alerta crea sanción por sí misma.
- Plazos SLA versionados y alertas de datos faltantes no equivalen a incumplimiento.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_tb_compensacion_periodo`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/resumen/compensaciones-resumen.service.ts](../../../src/features/compensaciones/resumen/compensaciones-resumen.service.ts)
- [src/features/compensaciones/evidencias/facturacion-auditoria.service.ts](../../../src/features/compensaciones/evidencias/facturacion-auditoria.service.ts)
- [src/features/compensaciones/incidencias/incidencias.service.ts](../../../src/features/compensaciones/incidencias/incidencias.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/63.compensaciones_jefatura.sql](../../../backend/backend_implementacion/63.compensaciones_jefatura.sql)
- [backend/backend_implementacion/66.compensaciones_facturacion.sql](../../../backend/backend_implementacion/66.compensaciones_facturacion.sql)
- [backend/backend_implementacion/34.compensaciones_validacion_integral_funciones.sql](../../../backend/backend_implementacion/34.compensaciones_validacion_integral_funciones.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes reutilizables y crear la ruta propuesta; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Alertas», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Leer una alerta no cambia la elegibilidad económica.
- [ ] Jefe no ve alertas de otra sede ni nóminas.
- [ ] Condición repetida actualiza una alerta, no genera cientos.
- [ ] El enlace de origen vuelve a comprobar autorización.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Reportes de Penalidad](../12-reportes-de-penalidad.md), [Auditoría de Pagos](../13-auditoria-de-pagos.md), [Administración](../17-administracion.md), [Historial de Cambios](../19-historial-de-cambios.md), [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
