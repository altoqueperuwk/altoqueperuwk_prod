> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 17. Administración

Plan de implementación · 31/10/2026 · Fase F0. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Centralizar parámetros y permisos sin dispersarlos en pantallas operativas.

- Nombre transversal de menú: **Administración**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/configuracion`.
- Situación: Existente; mantener nombre legacy y configuración versionada.
- Criterio de acceso: Solo Administración.
- Alcance funcional: Tarifas por rol, vigencia, calendario y configuración. No convertir discrepancias de migración en reducciones retroactivas; cambios auditados.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Administracion**. Pagos/Parámetros y Calendario Laboral; reglas, metas, tarifas y excepciones. Se leyeron ambos paneles sin cambiar configuración ni credenciales.

Elementos abiertos durante el levantamiento: Pagos y parámetros; Metas SafetyPay, valores por cargo y seis penalidades ATC; Calendario laboral y excepciones registradas. Scroll/pie: Parámetros: 2679 px, pie 2011 px. Calendario: 1161 px, pie 493 px.

Límite de evidencia: La ficha individual puede sobreescribir sueldo del cargo. Calendario declara prioridad individual > sede > empresa, tratamientos de descanso/jornada y reapertura de meses cerrados. No se cambiaron feriados, montos, permisos ni contraseñas. Diferencias PDF/legacy no se resolvieron por inferencia. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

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
| Diseño y Marketing | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Administrador | Sí | Gestiona parámetros, versiones y permisos con motivo; no se autoaprueba un beneficio propio. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R01 · Fuentes y vigencia | P+A+I | Acuerdos explícitos prevalecen; PDF define importes por rol. La ficha individual validada conserva su vigencia. Migrar prospectivamente sin recalcular meses cerrados. |
| R02 · Menú y seguridad | A+I | 20 opciones legacy + 3 ampliaciones en el catálogo global; cada rol ve su lista. Dashboard reúne seguimiento. Sueldos/cierres mensuales son administrativos; validar permisos también en servidor. |
| R04 · Equipo e identidad | I | Vincular usuario-colaborador por ID, no por nombre. Resolver equipo comercial por sede, cargo y vigencia; guardar historia y excepciones. Un dato faltante genera revisión, no incumplimiento. |
| R17 · Cierre Diario de Pagos | P+I | Presentar por cartera/responsable/día. Propuesta de plazo: fin de turno +30 min; voucher &lt;=30 min tras pago. Incumplimientos se revisan, no se cargan por cronómetro. Cuadre Perfecto es bono mensual único. |


Esta opción no es origen primario de una nueva tarifa del PDF. Consume o gestiona resultados de otras fuentes; no crear un bono adicional por el hecho de incorporar esta pantalla.

Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Reglas Vigentes \| Próximas Vigencias \| Configuraciones Incompletas \| Cambios Pendientes. |
| Filtros | Sección \| Rol Funcional \| Concepto \| Vigencia \| Estado \| Buscar \| Limpiar \| Actualizar. |
| Datatable | Concepto \| Rol \| Tipo \| Tarifa/Base \| Vigencia \| Estado \| Versión \| Acciones. |
| Registro / Editor | Editor de regla/tarifa con tipo de cálculo, base, ámbito, vigencia y motivo. Catálogos de jornadas, asignaciones y permisos en secciones, no una página inmanejable. |
| Detalle / Acciones | Comparación antes/después y simulación de impacto sin aplicar cambios al periodo cerrado; validación del catálogo económico completo del PDF. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Consultar configuración y versiones sin ejecutar preparación o escrituras al abrir la página.
2. Crear versión futura y validar coherencia de importe, porcentaje, topes y bases.
3. Previsualizar afectados y avisos de datos incompletos.
4. Guardar con motivo y auditoría; publicar con vigencia explícita.
5. Usar permisos del catálogo global y perfil funcional, manteniendo nombres iguales para todos los roles.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Separar lectura, preparación de cambios y publicación; revisar RPC actuales que puedan escribir como efecto de consulta.
- Mapear perfiles funcionales por cargo vigente, especialmente cuatro funciones de Pagos; nunca por username o nombre del banco.
- Permisos frontend y backend se derivan de un catálogo común, con denegación por defecto y campos privados protegidos.
- No inferir CTS ni fórmulas legales ausentes del esquema. El bono Virtual Por Evaluar permanece sin importe hasta configuración válida.
- SLA propuesto de cierre: fin de turno +30 min y voucher <=30 min; publicar prospectivamente y mostrar que es inferencia de diseño.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_tb_compensacion_acceso`
- `f_get_tb_compensacion_cargo`
- `f_get_tb_compensacion_concepto`
- `f_get_tb_compensacion_evento_tipo`
- `f_get_tb_compensacion_jornada`
- `f_get_tb_compensacion_meta_sede`
- `f_get_tb_compensacion_penalidad_tipo`
- `f_get_tb_compensacion_plan`
- `f_get_tb_compensacion_plan_version`
- `f_get_tb_compensacion_regla`
- `f_get_tb_compensacion_usuario_acceso`
- `f_get_tb_estado`
- `f_get_tb_sucursal`
- `f_patch_tb_compensacion_cargo`
- `f_patch_tb_compensacion_concepto`
- `f_patch_tb_compensacion_evento_tipo`
- `f_patch_tb_compensacion_jornada`
- `f_patch_tb_compensacion_meta_sede`
- `f_patch_tb_compensacion_penalidad_tipo`
- `f_patch_tb_compensacion_plan`
- `f_patch_tb_compensacion_plan_version`
- `f_patch_tb_compensacion_regla`
- `f_post_compensacion_configuracion_guardar`
- `f_post_compensacion_configuracion_preparar`
- `f_post_tb_compensacion_cargo`
- `f_post_tb_compensacion_concepto`
- `f_post_tb_compensacion_evento_tipo`
- `f_post_tb_compensacion_jornada`
- `f_post_tb_compensacion_meta_sede`
- `f_post_tb_compensacion_penalidad_tipo`
- `f_post_tb_compensacion_plan`
- `f_post_tb_compensacion_plan_version`
- `f_post_tb_compensacion_plan_version_publicar`
- `f_post_tb_compensacion_regla`
- `f_put_tb_compensacion_acceso`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/configuracion/configuracion-page.tsx](../../../src/features/compensaciones/configuracion/configuracion-page.tsx)
- [src/features/compensaciones/configuracion/configuracion.service.ts](../../../src/features/compensaciones/configuracion/configuracion.service.ts)
- [src/features/compensaciones/configuracion/configuracion-operativa.tsx](../../../src/features/compensaciones/configuracion/configuracion-operativa.tsx)
- [src/features/sistema/permiso-menu/permiso-menu-page.tsx](../../../src/features/sistema/permiso-menu/permiso-menu-page.tsx)
- [src/features/sistema/permiso-usuario/permiso-usuario-page.tsx](../../../src/features/sistema/permiso-usuario/permiso-usuario-page.tsx)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/17.compensaciones_personal_configuracion.sql](../../../backend/backend_implementacion/17.compensaciones_personal_configuracion.sql)
- [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql)
- [backend/backend_implementacion/22.compensaciones_matriz_funciones.sql](../../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql)
- [backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql](../../../backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql)
- [backend/backend_implementacion/41.compensaciones_menu_permisos_alineacion.sql](../../../backend/backend_implementacion/41.compensaciones_menu_permisos_alineacion.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Administración», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Cambiar tarifa crea versión y no modifica un mes cerrado.
- [ ] Rol desconocido no obtiene menú ni RPC administrativa por fallback.
- [ ] Solo cambiar menú no basta para habilitar una mutación en servidor.
- [ ] Datos de configuración incompletos bloquean liquidación de la línea correspondiente con explicación.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
