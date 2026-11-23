> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 05. Colaboradores

Plan de implementación · 31/10/2026 · Fase F1. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Identidad laboral única y vigencias; evitar formularios complejos para quien solo necesita consultar el equipo.

- Nombre transversal de menú: **Colaboradores**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/colaboradores`.
- Situación: Existente; ficha completa Admin y ficha operativa limitada para supervisores.
- Criterio de acceso: Admin: editar; Jefe/Pagos Sup.: equipo limitado.
- Alcance funcional: Ficha completa solo Admin. Jefe consulta su equipo comercial; Superior de Pagos su equipo operativo, sin salarios, cuentas, contraseñas ni edición de roles.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Colaboradores**. Ficha, usuario vinculado, historial salarial y cuentas; usuarios sin ficha. El alta abre «Crear usuario»; no se avanzó ni se modificaron accesos.

Elementos abiertos durante el levantamiento: Ver más detalles; Cuenta bancaria; Usuarios pendientes de conectar con una ficha; Nuevo trabajador: primer paso Crear usuario, cancelado; Ver / Editar; Configuración de acceso; Historial de sueldos; Historial y bonos adicionales. Scroll/pie: Panel ampliado: 1762 px; pie comprobado en 1094 px.

Límite de evidencia: Solo se leyó la configuración de acceso. El alta no se recorrió más allá del primer paso porque requería introducir datos. Cargos visibles: Jefe de Pagos, Subjefe de Pagos, Encargado de Pagos, Jefe de Sede, Personal Registro, Facturación, Marketing y Sin definir; sin cargo específico Asistente Virtual. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe de Tienda | Sí | Consulta ficha operativa de su equipo ATC; no modifica rol, salario ni cuenta. |
| Facturación | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe Superior de Pagos | Sí | Consulta equipo operativo de Pagos y asignaciones autorizadas; no salarios/credenciales. |
| Operador de Alta Demanda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Encargada de Cartera Media | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Asistente Virtual de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Diseño y Marketing | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Administrador | Sí | Mantiene identidad, ficha, importes, cuentas, vigencias y vinculación. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R01 · Fuentes y vigencia | P+A+I | Acuerdos explícitos prevalecen; PDF define importes por rol. La ficha individual validada conserva su vigencia. Migrar prospectivamente sin recalcular meses cerrados. |
| R04 · Equipo e identidad | I | Vincular usuario-colaborador por ID, no por nombre. Resolver equipo comercial por sede, cargo y vigencia; guardar historia y excepciones. Un dato faltante genera revisión, no incumplimiento. |


Esta opción no es origen primario de una nueva tarifa del PDF. Consume o gestiona resultados de otras fuentes; no crear un bono adicional por el hecho de incorporar esta pantalla.

Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Activos \| Vinculados \| Sin Vincular \| Datos Incompletos; supervisor solo equipo autorizado. |
| Filtros | Buscar \| Cargo \| Sede \| Estado \| Limpiar \| Actualizar; Nuevo solo Admin. |
| Datatable | Colaborador \| Documento \| Cargo \| Sede \| Jornada \| Vinculación \| Estado \| Acciones. Agrupar persona/documento en dos líneas es válido por tratarse de personal. |
| Registro / Editor | Ficha por secciones: Identidad/Vínculo → Laboral → Asignación → Importes vigentes y cuentas solo Admin. Campos técnicos e historial en desplegables, no todo expandido. |
| Detalle / Acciones | Ver / Editar, historial salarial y cuentas bancarias solo Admin; supervisores no reciben esos campos en el DTO. Usuarios sin ficha es una bandeja de vinculación, no un alta automática de personas. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Relacionar auth/usuario/colaborador por ID estable; detectar duplicados y cuentas genéricas antes del alta.
2. Capturar documento y fecha de ingreso auténticos; no usar fecha de creación del usuario ni datos dummy como hechos laborales.
3. Asignar cargo funcional y vigencia; los cuatro perfiles Pagos se diferencian por cargo/función, no por username bancario.
4. Registrar cambios de sede/jefe/turno con fecha, preservando historia.
5. Entregar a jefatura ficha operativa de ATC y a Superior de Pagos su equipo, sin datos de nómina.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- DTO específico para supervisor sin importes, cuentas, credenciales o edición de permisos.
- Validar solapamientos de asignación, documento, estado y vínculo de identidad en una transacción.
- Cambiar tarifa individual crea vigencia y registra motivo; no altera meses cerrados.
- Separar creación/vinculación de cuenta de autenticación de la ficha laboral y no exponer contraseñas.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_compensacion_colaborador_importes`
- `f_get_tb_compensacion_asignacion`
- `f_get_tb_compensacion_cargo`
- `f_get_tb_compensacion_colaborador_ficha`
- `f_get_tb_compensacion_cuenta_pago`
- `f_get_tb_compensacion_jornada`
- `f_get_tb_compensacion_plan`
- `f_get_tb_compensacion_usuario_elegible`
- `f_patch_tb_compensacion_colaborador`
- `f_patch_tb_compensacion_cuenta_pago`
- `f_post_compensacion_colaborador_ficha`
- `f_post_tb_compensacion_asignacion_cambio`
- `f_post_tb_compensacion_colaborador`
- `f_post_tb_compensacion_cuenta_pago`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/colaboradores/colaboradores-page.tsx](../../../src/features/compensaciones/colaboradores/colaboradores-page.tsx)
- [src/features/compensaciones/colaboradores/colaborador-popup.tsx](../../../src/features/compensaciones/colaboradores/colaborador-popup.tsx)
- [src/features/compensaciones/colaboradores/colaborador-detail-drawer.tsx](../../../src/features/compensaciones/colaboradores/colaborador-detail-drawer.tsx)
- [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/17.compensaciones_personal_configuracion.sql](../../../backend/backend_implementacion/17.compensaciones_personal_configuracion.sql)
- [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql)
- [backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql](../../../backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Colaboradores», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Usuario genérico o documento faltante no genera ficha financiera automática.
- [ ] Misma sede no otorga acceso del jefe a Pagos/Facturación como si fueran ATC a cargo.
- [ ] Actualizar salario con vigencia conserva valores anteriores y el historial.
- [ ] Supervisor no obtiene cuentas/importe por manipular consulta de detalle.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Administración](../17-administracion.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
