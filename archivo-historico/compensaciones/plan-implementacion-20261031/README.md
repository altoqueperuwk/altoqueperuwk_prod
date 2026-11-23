> **Corte vigente 12/11/2026:** [guía total de continuidad](../contexto-actual/README.md) y [cierres/pendientes por rol](../contexto-actual/08-cierre-y-pendientes.md). Los planes y estados que siguen son antecedentes fechados; no sustituyen las decisiones posteriores ni certifican producción.

# Plan Vigente de Compensaciones

Actualizado: 04/11/2026. **Plan de referencia; consultar los avances por rol para distinguir implementación en desarrollo, aceptación y producción.**

[Índice vigente](README.md) · [Contrato transversal](00-contrato-transversal.md) · [Planes por rol](roles/README.md)

## Fuente y Alcance

Este paquete reemplaza el plan de navegación del 31/10 con el [Excel de trabajo aceptado](../../archivo-historico/outputs/esquema-centro-trabajo-20261102/Esquema_Roles_Conceptos_menu_y_cards.xlsx). Conserva **40 conceptos, 135 filas económicas y 124 combinaciones distintas de rol/concepto**. Son ocho cargos beneficiarios del PDF y Administración como actor de gestión, sin asignarle sueldo ni beneficio por inferencia.

El menú tiene **47 entradas de referencia: 40 opciones/páginas propuestas, 1 agrupador y 6 opciones en rojo**. Incluye Centro de Trabajo y 20 accesos específicos nuevos. No significa 47 módulos independientes ni funciones ya implementadas. El [catálogo de navegación](28-menu-y-accesos.md) distingue cada estado.

## Lectura y Ejecución

Administración: [cinco bloques](roles/administracion-cinco-bloques.md), instalados en desarrollo. [Bloque 5: Sueldos y Cierre](../avances/administracion-orquestacion-5-20261104.md), 04/11/2026: revisión/cierre versionados, pagos y reversas trazables, ajustes e integridad. Permanecen aceptación funcional, revisor suplente autorizado cuando corresponda y producción; las fuentes externas auténticas no se sustituyen por inferencias.

Ejecución ATC: [plan en tres bloques](roles/atc-tres-bloques.md), [evidencia del bloque 1](../avances/atc-orquestacion-1-20261102.md), [bloque 2](../avances/atc-orquestacion-2-20261102.md) y [bloque 3](../avances/atc-orquestacion-3-20261102.md). Los tres bloques tienen implementación local; SQL80/81 están instalados en desarrollo. Permanecen pendientes la aceptación visual con sesión ATC, las fuentes/acuerdos declarados y el despliegue de producción.

1. Leer el [contrato común](00-contrato-transversal.md) y la [base operativa sin Compensaciones](../../docs/contexto-base-web-sin-compensaciones.md).
2. Elegir el [plan del rol](roles/README.md), diferenciando beneficiario, registrador y revisor.
3. Consultar [menú y cards](28-menu-y-accesos.md), [Centro de Trabajo](25-centro-de-trabajo.md), [páginas específicas y caso compartido](26-opciones-especificas-e-incidencias.md) y [matriz de conceptos](27-matriz-conceptos-y-responsables.md).
4. Ejecutar por dependencias la [secuencia de implementación](24-secuencia-y-validacion.md). No cerrar un rol solo porque tenga cards o menú visibles.

## Planes por Rol

| Rol | Plan | Conceptos distintos / filas PDF |
| --- | --- | --- |
| Atención al Cliente | [Abrir plan](roles/01-atencion-al-cliente.md) | 19 / 20 |
| Jefe de Tienda (Norte / Sur / Lince) | [Abrir plan](roles/02-jefe-de-tienda.md) | 18 / 20 |
| Facturación | [Abrir plan](roles/03-facturacion.md) | 10 / 10 |
| Jefe Superior de Pagos | [Abrir plan](roles/04-jefe-superior-de-pagos.md) | 17 / 19 |
| Operador de Alta Demanda (Pagos) | [Abrir plan](roles/05-operador-alta-demanda.md) | 17 / 19 |
| Encargada de Cartera Media (Pagos) | [Abrir plan](roles/06-encargada-cartera-media.md) | 17 / 19 |
| Asistente Virtual de Pagos | [Abrir plan](roles/07-asistente-virtual-de-pagos.md) | 17 / 19 |
| Diseño y Marketing | [Abrir plan](roles/08-diseno-y-marketing.md) | 9 / 9 |
| Administrador / Gerencia (gestión) | [Abrir plan](roles/09-administrador.md) | Gestión; sin filas económicas PDF |

## Decisiones Vigentes

- Las opciones específicas permanecen en el menú lateral. Centro de Trabajo es un acceso rápido adicional; ambas entradas abren la misma página y exigen el mismo permiso/ámbito.
- Cada incidencia abre un formulario con concepto predefinido y su tabla. No obligar al usuario a escoger entre todos los tipos en un formulario general.
- Incidencias es un agrupador, no otra captura. Auditoría de Pagos revisa casos existentes; no vuelve a registrarlos.
- Asistencia, uniforme e indisciplina: jefe del equipo o administrador. Casos del propio jefe, personal sin jefe y conflictos escalan a Administración. Sede compartida no basta para autorizar.
- Registrar no equivale a aprobar ni descontar. Un hecho puede afectar asesor, jefe y detector; conservar un caso y consecuencias justificadas sin duplicación.
- Uniforme e indisciplina: separar pérdida del bono y descuento condicionado al bono ya perdido. Primer hecho, recurrencia y modalidad remota siguen pendientes donde lo indica la matriz.
- Se mantienen en rojo Estadísticas, Todos los Registros, Archivo Mensual, Alertas, Grupos por DNI e Historial de Cambios como accesos independientes. Integrar sus funciones indicadas sin borrar datos.
- Grupos por DNI se integra en Colaboradores: rol/cargo, sede, jefe responsable y vigencia. La auditoría cruzada no concede jefatura general.
- Pendientes de negocio no se resuelven inventando datos o habilitando pagos. La fuente real de Pancake aún no está disponible.

## Inventario Técnico por Opción

| Plan | Destino vigente |
| --- | --- |
| [01-dashboard](01-dashboard.md) | Adaptar al contrato vigente y al menú aceptado. |
| [02-estadisticas](02-estadisticas.md) | Integrado en Dashboard; sin ruta nueva propia. |
| [03-asistencia](03-asistencia.md) | Adaptar al contrato vigente y al menú aceptado. |
| [04-sueldos](04-sueldos.md) | Adaptar al contrato vigente y al menú aceptado. |
| [05-colaboradores](05-colaboradores.md) | Adaptar al contrato vigente y al menú aceptado. |
| [06-calificaciones](06-calificaciones.md) | Adaptar al contrato vigente y al menú aceptado. |
| [07-safetypay](07-safetypay.md) | Adaptar al contrato vigente y al menú aceptado. |
| [08-referidos](08-referidos.md) | Adaptar al contrato vigente y al menú aceptado. |
| [09-llamadas](09-llamadas.md) | Adaptar al contrato vigente y al menú aceptado. |
| [10-tarjetas-erroneas](10-tarjetas-erroneas.md) | Adaptar al contrato vigente y al menú aceptado. |
| [11-todos-los-registros](11-todos-los-registros.md) | Registro de Clientes y Reportes; TikTok conserva opción específica. |
| [12-reportes-de-penalidad](12-reportes-de-penalidad.md) | Agrupador Incidencias y páginas específicas. |
| [13-auditoria-de-pagos](13-auditoria-de-pagos.md) | Revisión de casos existentes, sin captura duplicada. |
| [14-cierre-mensual](14-cierre-mensual.md) | Adaptar al contrato vigente y al menú aceptado. |
| [15-archivo-mensual](15-archivo-mensual.md) | Fuera de esta etapa; conservar datos históricos. |
| [16-alertas](16-alertas.md) | Avisos y cards pendientes, sin página propia. |
| [17-administracion](17-administracion.md) | Adaptar al contrato vigente y al menú aceptado. |
| [18-grupos-por-dni](18-grupos-por-dni.md) | Equipo y vigencias dentro de Colaboradores. |
| [19-historial-de-cambios](19-historial-de-cambios.md) | Historial contextual; auditar también a Administración. |
| [20-reportes](20-reportes.md) | Adaptar al contrato vigente y al menú aceptado. |
| [21-propuesta-de-innovacion](21-propuesta-de-innovacion.md) | Adaptar al contrato vigente y al menú aceptado. |
| [22-cierre-diario-de-pagos](22-cierre-diario-de-pagos.md) | Cierre Diario Incompleto y controles existentes; no crear otra opción no incluida en Excel. |
| [23-marketing](23-marketing.md) | Campañas de Marketing y Alerta Temprana. |

Planes adicionales: [Registro de Clientes](29-registro-de-clientes.md), [TikTok Live](30-tiktok-live.md) y [Operación Extra](31-operacion-extra.md).

## Estado y Evidencia

Esta entrega modifica documentación. No cambia aplicación, SQL, permisos, cron, datos, pagos ni producción. Los [avances anteriores](../avances/atc-cierre-desarrollo-20261101.md) conservan su fecha y ámbito; no certifican los accesos nuevos. El DOM del 31/10 fue administrativo y de lectura, con límites documentados. Las versiones anteriores del plan se conservan como [antecedentes](antecedentes-20261031/README.md), sin autoridad sobre el nuevo acuerdo.
