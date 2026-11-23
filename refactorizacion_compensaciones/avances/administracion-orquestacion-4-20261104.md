# Administración — Bloque 4: Incidencias y Auditoría

04/11/2026, Lima. SQL97 instalado exclusivamente en desarrollo. Producción pendiente.

## Opciones Entregadas

| Opción | Comportamiento |
| --- | --- |
| Reportes de Penalidad | Captura inline compacta con tipo de reporte predeterminado, evidencia, responsable y clave de reintento. La tarifa de referencia no se presenta como descuento inevitable. |
| Falta de Uniforme Completo | Vista específica del expediente común; penalidad según cargo y fecha. Primer hecho pierde el bono sin multa adicional; los posteriores evalúan descuento. Uniforme no duplica multa en el mismo día. |
| Indisciplina Recurrente Activa | Misma cronología mensual, compartida con uniforme y antecedentes válidos de puntualidad. No se interpreta un reporte pendiente como hecho confirmado. |
| Auditoría de Pagos | Reúne las bandejas existentes de Facturación, Hallazgos de Pagos y Reportes del Equipo. Conserva sus fuentes y revisiones; Administración no recibe el formulario de captura reservado al gestor. Decisión con versión y motivo; autor, beneficiario y responsable requieren otro revisor. |
| Control de Pagos | Separa operación, cierre, voucher, incidencia y conciliación. Conserva 48 horas desde el pago; estar por revisar no aplica descuento. Cuadre Perfecto exige solicitud pendiente y conciliación bancaria especializada. |

Registrar, responder, revisar y pagar son pasos distintos. El responsable presenta su propio descargo; Administración no lo suplanta. Un caso propio de Administración requiere otro revisor autorizado; no se otorgaron permisos nuevos para evitar ese control.

## Revisión Administrativa

El detalle de la incidencia consulta capacidades, efecto económico, fuentes y descargo. Mientras carga o falla, no permite decidir. Reintentar recupera un contexto nuevo. El motivo exige diez caracteres. Las respuestas de otro expediente y los dobles clics no aplican una segunda decisión.

El servidor vuelve a comprobar versión, estado, fuentes, descargo e independencia. Un nuevo descargo invalida la revisión abierta. Periodos y liquidaciones aprobados/consolidados bloquean cambios; corresponde un ajuste autorizado posterior.

Las capturas con la misma clave devuelven el expediente existente si su contenido coincide. La misma clave con otro contenido se rechaza. El mismo concepto, responsable y operación no genera otro expediente aunque cambie la clave. Las revisiones idénticas de voucher no agregan historial duplicado.

## Consecuencias Económicas

- Se completa la cronología ATC de uniforme/indisciplina con el mismo criterio aprobado: pérdida previa del bono y hechos posteriores. Se conservan los cálculos existentes de Jefatura, Facturación, Pagos y Marketing.
- Los importes proceden de la penalidad registrada y sus snapshots; no hay tarifas nuevas fijadas en frontend.
- La simulación incorpora la cronología ATC para que aprobar hechos fuera de orden no haga depender el descuento del orden de clics. No calcula ni paga una liquidación real en esta entrega.
- Se conserva la evidencia de pérdida monetaria para errores críticos de Pagos y la revisión especializada del cuadro/conciliación. No se crean sanciones adicionales por inferencia.
- Cuadre Perfecto utiliza el permiso de Auditoría; disponer del permiso no sustituye su conciliación bancaria.

## SQL97

Archivo: `backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql`. Requiere SQL96.

| Función | Cambio |
| --- | --- |
| `f_private_compensacion_contexto` | Permiso exacto de Incidencias y destino de Cuadre Perfecto en Auditoría. |
| `f_private_compensacion_administracion_revision` | Cuadre Perfecto usa el mismo permiso de su opción de revisión. |
| `f_private_compensacion_incidencia_validar_alcance` | Orden de bloqueo, independencia y protección de periodos/liquidaciones también en RPC anteriores. |
| `f_private_compensacion_atc_descuento_incidente` | Cronología ATC privada; sin acceso directo de usuarios autenticados. |
| `f_post_tb_compensacion_incidencia_resolver` | Motivo, sustento HTTPS y efecto económico cronológico. |
| `f_private_compensacion_liquidacion_simular` | Incorpora cronología ATC sin modificar los cálculos anteriores de otros roles. |
| `f_post_tb_compensacion_incidencia_descargo` | Descargo propio desde el acceso personal y periodo editable, sin ampliar bandejas. |
| `f_post_tb_compensacion_incidencia_enviar` | Reintento del mismo autor no duplica envío ni historial. |
| `f_post_tb_compensacion_incidencia` | Clave/contenido idempotentes, protección financiera y duplicado operativo. |
| `f_private_compensacion_facturacion_auditoria_bloquear` | Periodos/liquidaciones consolidados protegidos. |
| `f_post_compensacion_facturacion_auditoria_resolver` | Revisor independiente del responsable y motivo suficiente. |
| `f_get_compensacion_pagos_control` | Consulta administrativa requiere Auditoría asignada. |
| `f_post_compensacion_pagos_cuadre` | Conciliación administrativa requiere el mismo permiso. |
| `f_post_compensacion_pagos_voucher_revisar` | Reintento idéntico sin historial duplicado. |
| `f_private_compensacion_incidencia_revision_admin` | Efecto, fuentes, descargo, capacidades y huella privada. |
| `f_get_compensacion_incidencia_revision_admin` | Consulta autenticada de Administración. |
| `f_post_compensacion_incidencia_revision_admin` | Decisión versionada delegada al flujo de incidencias. |
| `f_post_compensacion_auditoria_revision` | Revisión especializada con versión del reporte. |

No hay tablas nuevas, ALTER TABLE ni DROP ejecutado. Consulta DROP final informativa con las 18 funciones afectadas. No se cambiaron tarifas, permisos reales, asignaciones ni decisiones económicas reales.

## Validación

Proyecto de desarrollo: `ouehhtlrcvcixurgonrb`. SHA256 SQL97: `e8fcba6d830e0935521a7e2cae0fcc961e0f017bbb9ef375b8bd85820a5b0532`.

[Resultado SQL](../ejecuciones/administracion-bloque-4-sql97-2026-11-04T13-33-56-251Z/resultado.json): trece grupos transaccionales aprobados antes de instalar. Incluyen exclusión de otros roles, funciones privadas no ejecutables, autoaprobación, descargo propio, cambios concurrentes, cronología, permisos, evidencia, captura/envío idempotentes, auditoría versionada, conciliación especializada, duplicado operativo, vouchers y periodos aprobados. Se revirtieron todos los fixtures; hash de permisos y ausencia de los eventos de prueba comprobados.

Frontend: regresión completa de Compensaciones con 1175 aprobadas, 14 omitidas y cero fallidas. Tras los últimos ajustes de captura, 65 pruebas dirigidas aprobadas; Control de Pagos y revisión administrativa se verifican adicionalmente. Reportes JSON en la carpeta de ejecución. TypeScript y build Vite aprobados; se conserva el aviso de tamaño del bundle existente.

La revisión DOM usa la sesión administrativa en localhost y datos existentes. Control de Pagos se verificó en ambos temas y a 390×844 sin desbordar el documento; se restauraron tema y ancho originales. Se abrieron Uniforme, Indisciplina y las bandejas de Auditoría. En noviembre se observaron vacíos y no se rellenaron con datos supuestos. Capturas y observaciones están en la carpeta de ejecución. No se registraron ni decidieron expedientes reales para producir evidencia visual.

La navegación administrativa de Auditoría se verificó además con pruebas específicas de cambio de bandeja, conservación de parámetros y aislamiento del perfil Pagos. Esta comprobación es adicional a la regresión completa y a las pruebas dirigidas indicadas arriba.

## Pendiente

Bloque 5: Sueldos y Cierre. Producción, aceptación funcional por los responsables y fuente auténtica de Pancake siguen fuera de esta entrega. Registrar un reporte propio de Administración requiere un segundo revisor autorizado para resolverlo.
