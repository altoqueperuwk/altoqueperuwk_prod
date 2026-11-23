# Base Actual de la Web sin Compensaciones

Fecha de revisión: 02/11/2026.

## 1. Propósito y alcance

Este documento describe la base operativa de Al Toque Perú para depurar el Excel y diseñar Compensaciones sobre lo que ya existe. A efectos de este análisis, se considera que Compensaciones todavía no forma parte del producto: no se usan sus pantallas, motores de bonos, planillas ni reglas como capacidades de la base.

La web base registra clientes y procesa efectivizaciones bancarias, SafetyPay, POS, Link Pago y Pago Deuda. También administra usuarios, roles, permisos, sedes, comunidades, empresas, cuentas, cajas y reglas comerciales.

**Método:** revisión del código frontend, contratos y funciones SQL del repositorio, contrastada con las capturas de menú entregadas. No es una certificación del despliegue de producción, del catálogo vivo de roles ni una nueva inspección DOM. Las notas funcionales antiguas se usan como apoyo; cuando difieren, prevalece el código revisado.

## 2. Menú operativo que ya existe

| Grupo | Opción | Ruta | Función principal |
|---|---|---|---|
| Operaciones | BCP | `/operaciones/bcp` | Efectivización y atención bancaria, con caja y movimientos. |
| Operaciones | BBVA | `/operaciones/bbva` | Mismo módulo bancario, con sus propias empresas y cuentas. |
| Operaciones | Scotiabank | `/operaciones/scotiabank` | Operación bancaria, modalidades de depósito y retenciones aplicables. |
| Operaciones | BanBif | `/operaciones/banbif` | Operación bancaria y tratamiento de depósito/retención según su flujo. |
| Operaciones | Interbank | `/operaciones/interbank` | Operación bancaria; puede integrar visualmente empresas de SafetyPay. |
| Operaciones | SafetyPay | `/operaciones/safetypay` | Recaudación y operaciones del servicio SafetyPay, con contexto propio. |
| Operaciones | POS | `/operaciones/pos` | Solicitudes asistidas que pueden ser atendidas por un banco destino. |
| Operaciones | Link Pago | `/operaciones/linkpago` | Operaciones asistidas de enlace de pago, sin caja propia. |
| Operaciones | Pago Deuda | `/operaciones/pagodeuda` | Solicitud, transferencia, devolución y cobro de comisión. |
| Atención al Cliente | Clientes | `/atencion/cliente` | Consulta, alta y mantenimiento de clientes. |

Pago Deuda también tiene las rutas alternativas `/operaciones/pago-deuda` y `/operaciones/deuda`; son accesos al mismo módulo, no tres opciones funcionales distintas. SafetyPay e Interbank pueden compartir una presentación o contexto de empresas, pero no deben confundirse sus servicios ni contarse dos veces sus operaciones.

Las opciones visibles dependen del usuario y de los permisos asignados; que una ruta exista no implica acceso universal.

## 3. Usuarios, roles y estructura organizativa

| Elemento existente | Qué representa | Qué no debe suponerse |
|---|---|---|
| Usuario | Cuenta identificada, con nombre, correo, estado, rol y sede cuando corresponda. | Que sea por sí sola una ficha laboral con sueldo y beneficios. |
| Autenticación | Sesión de Supabase Auth vinculada con el perfil de negocio en `tb_usuario`. | Que iniciar sesión autorice todas las operaciones. |
| Rol | Clasificación funcional de acceso, gestionable desde el sistema. | Que todos los usuarios del mismo rol tengan idénticas asignaciones de menú. |
| Permiso de menú | Opción/ruta registrada y organizada jerárquicamente. | Que ocultar una opción sustituya las validaciones del backend. |
| Permiso por usuario | Asignación de opciones a una cuenta. | Que un permiso de consulta habilite cualquier modificación. |
| Sucursal o sede | Ubicación organizativa del usuario. | Que determine por sí sola quién es su jefe vigente en cada mes. |
| Comunidad | Agrupación comercial del cliente/operación, utilizada por reglas y tarifas; por ejemplo, ATK1. | Que sea un rol, una sede o un equipo laboral. |

El catálogo histórico base del repositorio identifica **Administrador, Área de Pagos, Jefe de Tienda, Atención al Cliente y Facturación**. Existe mantenimiento de roles, por lo que no es una lista cerrada ni una lectura del catálogo actualmente instalado.

Para la siguiente etapa se pueden reutilizar las identidades y los roles existentes. Sin embargo, no debe darse por comprobado que cada cargo del PDF —Jefe Superior, Operador, Encargada, Asistente Virtual, Diseño y Marketing— sea ya un rol de autenticación diferente. Se debe distinguir **rol de acceso**, **cargo laboral** y **relación jefe–colaborador con vigencia**.

La gestión de usuarios emplea un servicio administrativo que coordina el usuario de negocio y Auth. Las rutas de Usuarios y Permisos incorporan protección administrativa en el frontend; el SQL de seguridad de catálogos también valida la identidad. Esto no constituye una auditoría completa de permisos de todas las RPC ni de todas las cuentas reales.

## 4. Clientes: el registro compartido

La base tiene un maestro `tb_cliente` con tipo y número de documento, nombre, WhatsApp, comunidad, estado, usuario de registro y fecha. La identidad documental es única por **tipo de documento + número de documento**.

La pantalla de Atención al Cliente incluye alta inline, consulta, edición, filtros y carga masiva. En el código actual valida DNI de 8 dígitos y CE de 9; WhatsApp admite hasta 9 dígitos. Para ATC, la consulta exige introducir un documento antes de listar resultados. El maestro administrativo también dispone de consulta e historial.

Las operaciones pueden resolver o registrar clientes durante sus propios flujos. Por ello, la fecha de creación de un cliente, el usuario que lo creó y la operación que posteriormente lo atendió deben contrastarse antes de atribuir un beneficio.

**Dar de alta un cliente no equivale a ganar una comisión laboral.** La base registra al cliente; un futuro beneficio exige sus propias condiciones de atribución, novedad, plazo y operación válida. No se considera aquí el seguimiento de siete días ya desarrollado dentro de Compensaciones.

## 5. Efectivización bancaria

El recorrido general es **registro manual o carga bancaria → operación pendiente → atención/pago → movimientos y consulta histórica**.

Las seis rutas bancarias reutilizan componentes, pero operan en contextos de ruta, empresa, cuenta y caja. Incluyen selección de empresas/cuentas, indicadores, captura, carga de archivos, bandejas y descargas.

La bandeja **Efectivización TC** reúne efectivizaciones, POS y derivados, distinguiendo el flujo. **Pago Deuda TC** reúne la atención bancaria de ese servicio y **Movimientos** muestra la trazabilidad financiera. Existen vistas complementarias según la ruta, como eliminados o retenidos; no son nuevos negocios independientes.

La operación almacena cliente, documento, código, servicio, comunidad, importes, comisiones comerciales y bancarias, empresas/cuentas de ingreso y salida, estado, usuarios relacionados y fechas. La carga bancaria normaliza datos y controla duplicados. Las acciones incluyen pago, derivación y cambios operativos sujetos a sus validaciones; el pago normal comprueba saldo.

**Una derivación no debe contarse como otro cliente captado ni como una segunda operación premiable solo por aparecer en otra bandeja.** Asimismo, una fila eliminada, reiniciada o modificada puede afectar cualquier cálculo que después consuma sus datos.

## 6. POS, Link Pago y casos especiales

| Flujo | Funcionamiento de la base | Precaución para futuras compensaciones |
|---|---|---|
| POS normal | Registra una solicitud con banco destino; la atención bancaria realiza la salida correspondiente. | Identificar la solicitud y su atención sin premiar dos veces el mismo negocio. |
| POS sin envío | Puede crearse directamente como Pagado, sin solicitud bancaria, comisión/transferencia ni movimiento de caja de ese flujo. | El texto Pagado por sí solo no demuestra una operación remunerable. |
| Link Pago | Conserva su gestión asistida y estado; no tiene caja ni cierre propios ni genera movimientos de caja en ese flujo. | Definir qué validación acredita el beneficio; no exigirle movimientos propios de un banco. |
| Directo Caja | Tratamiento de ingreso directo, distinto de una efectivización con salida normal al cliente. | No equipararlo automáticamente con una efectivización comercial premiable. |

La web ya tiene estos tipos y sus datos. No se necesita volver a registrarlos dentro de una nueva pantalla de bonos.

## 7. Pago Deuda: un servicio con varias etapas

| Etapa | Qué ocurre | Por qué importa |
|---|---|---|
| 1. Solicitud | Se registra cliente, banco solicitado, monto y condiciones; existe una solicitud raíz y su atención bancaria relacionada. | Todavía no demuestra que el servicio haya terminado. |
| 2. Transferencia | El banco atiende la salida y queda trazabilidad de empresa, cuenta y gestor. | Transferido no equivale a comisión cobrada. |
| 3. Devolución | Se enlaza el retorno mediante match; el modelo también contempla distribución de retornos relacionados. | La devolución tampoco acredita por sí sola el cobro de comisión. |
| 4. Comisión | Se registra el cobro separado, identificado como `PAGO_DEUDA_COMISION`. | Es la condición final que debe comprobarse cuando la regla de beneficio exige el servicio completo. |

El frontend distingue **Solicitado, Transferido, Devuelto y Pagado**. En su resolución visual, `flag_comision_registrada` determina el estado final Pagado; una fila bancaria puede tener un estado técnico que no represente por sí solo la finalización comercial completa.

Por tanto, **no basta con buscar cualquier fila Pagado del mismo DNI**. Hay que comprobar la familia de la solicitud, su devolución y la comisión registrada. Solicitud, transferencia y retorno no deben convertirse en tres beneficios por un único servicio.

## 8. SafetyPay, caja y reportes que ya existen

**SafetyPay operativo** ya forma parte de Operaciones: tiene servicio, carga/recaudación, contexto de empresas/cuentas, indicadores y trazabilidad. Eso es diferente de una futura **meta de sede SafetyPay**, del reparto de una bolsa o del bono del jefe. Esas reglas laborales no se deducen únicamente de que exista la ruta operativa.

La base financiera separa:

| Registro | Responsabilidad |
|---|---|
| `tb_operacion_proceso` | Operación comercial, participantes, estado, importes y relaciones. |
| `tb_operacion_caja` | Movimientos financieros asociados. |
| `tb_caja_operativa` | Caja y saldo operativo. |
| `tb_ruta_operacion_kpi` | Indicadores del contexto operativo. |
| `tb_caja_operativa_cierre` | Información congelada de cierres. |

Existen retenciones, movimientos, conciliación y cierres bancarios. **Retenido y Pagado describen aspectos diferentes**: disponibilidad del ingreso frente a atención comercial. Las reglas dependen del flujo y la cuenta; no conviene inferir beneficios desde un único indicador de saldo.

También existen rutas de Seguimientos, reportes de cierre de caja y métricas bancarias/por servicio. Sirven para consultar y exportar operaciones; no equivalen a una liquidación de sueldo ni al cierre mensual de una planilla. La existencia del código de cierre o de su programación no certifica que el job esté instalado y ejecutándose en un ambiente concreto.

## 9. Datos reutilizables para depurar el Excel

| Necesidad del nuevo módulo | Base que se puede reutilizar | Lo que todavía debe definir la regla de negocio |
|---|---|---|
| Identificar al trabajador | Usuario, rol y sede. | Cargo laboral, jefe vigente y elegibilidad. |
| Identificar al cliente | ID y documento del maestro compartido. | Novedad y atribución de su captación. |
| Vincular una operación | ID, servicio, código, cliente y relaciones operativas. | Tipos elegibles y tratamiento de duplicados/derivaciones. |
| Comprobar pago o finalización | Estado, fechas y evidencia específica de cada servicio. | Condición final uniforme, con excepción explícita de Pago Deuda y flujos especiales. |
| Determinar monto y periodo | Depósito, transferencia, comisiones y fechas operativas. | Base de cálculo, tarifa por cargo y fecha que determina el periodo. |
| Determinar quién intervino | Registro, gestor, solicitante y otros participantes identificados en la operación. | A quién corresponde cada beneficio; el usuario que carga un Excel no es necesariamente quien captó al cliente. |
| Descuadre o error de pago | Operación, movimientos y conciliación existentes. | Evidencia, justificación, responsable y decisión antes de descontar. |

**No confundir:** comisión cobrada al cliente, comisión bancaria, ganancia de la empresa y comisión/bono del trabajador. Las tres primeras son datos operativos; la última requiere una regla laboral propia.

## 10. Criterio para construir el nuevo menú

1. **Reutilizar** Operaciones, Clientes, usuarios, roles y catálogos. No duplicar capturas bancarias ni identidades.
2. **Enlazar** cada beneficio o incidencia con su cliente, operación o evidencia, cuando corresponda; usar IDs internos además del documento.
3. **Crear captura propia** solo para información no contenida en la operación: por ejemplo, una llamada, propuesta o evidencia de campaña. No asumir que puede calcularse sin registrar su origen.
4. **Separar cálculo de aprobación:** disponer de operaciones no demuestra automáticamente una infracción, su responsable ni un descuento autorizado.
5. **Prever cambios:** eliminación, reinicio, modificación de documento, reversa y comisión anulada pueden afectar la elegibilidad. Una lectura del estado actual no sustituye una regla de reversión y auditoría.
6. **Reducir páginas repetidas**, conservando sus funciones donde se integren. La depuración del menú no debe borrar trazabilidad ni inventar que un dato ya existe.

Esta base permite calcular sobre operaciones reales. No aporta por sí sola asistencia laboral, planilla, metas de compensación, adjudicación mensual, integración Pancake, equipos laborales históricos ni todos los conceptos del PDF.

## 11. Fuentes revisadas y límites

Fuentes principales del repositorio, con prioridad del código sobre notas históricas:

- [Rutas registradas](../src/main.tsx), [autenticación y perfil](../src/providers/auth-provider.tsx) y [navegación/catálogos de sesión](../src/providers/session-cache-provider.tsx).
- [Clientes de Atención al Cliente](../src/features/atencion/cliente/atencion-cliente-page.tsx), [servicio de usuarios](../src/services/usuario.service.ts), [roles](../src/services/rol.service.ts) y [permisos por usuario](../src/services/permiso-usuario.service.ts).
- [Catálogos y permisos SQL](../backend/backend_implementacion/01.core_catalogos_permisos.sql), [seguridad de usuarios/permisos](../backend/backend_implementacion/51.seguridad_catalogos_usuario_admin.sql) y [catálogo histórico de roles](../backend/backed_tablas_test/02.tb_rol.sql).
- [Clientes, empresas y reglas](../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql), [operaciones y cargas](../backend/backend_implementacion/03.operacion_proceso_y_excel.sql), [Pago Deuda](../backend/backend_implementacion/04.pago_deuda.sql), [cajas](../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql) y [POS/Link Pago](../backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql).
- [Tipos de operación](../src/features/operaciones/efectivizacion/shared/types/operaciones.types.ts), [estado visual de Pago Deuda](../src/features/operaciones/pago-deuda/components/pago-deuda-board.tsx) y [mapa funcional de apoyo](../backend/documentacion_funcional/36_mapa_funcional_vigente_2026-09.md).

Para certificar datos instalados se necesitaría una verificación adicional del ambiente: catálogo vivo de roles/permisos, funciones efectivamente desplegadas y casos reales de pago/reversa. Este resumen no modifica la web, la base de datos ni el Excel y no incorpora capacidades de Compensaciones como si fueran parte del sistema base.
