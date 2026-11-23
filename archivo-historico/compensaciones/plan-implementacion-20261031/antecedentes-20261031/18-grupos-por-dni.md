> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 18. Grupos por DNI

Plan de implementación · 31/10/2026 · Fase F1. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Conservar la agrupación legacy sin exigir reconstruir manualmente un equipo que el sistema conoce por sede, cargo y vigencia.

- Nombre transversal de menú: **Grupos por DNI**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/grupos`.
- Situación: Ruta propuesta; unificar resolución automática y excepciones de equipos.
- Criterio de acceso: Solo Administración.
- Alcance funcional: Resolver equipo automáticamente por sede/cargo/vigencia; conservar excepciones y plantilla mensual. Misma sede sola no convierte Pagos o Facturación en subordinados comerciales.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Grupos por DNI**. Grupo, DNI del jefe e integrantes; el texto dice que no cambia roles, sueldo ni historial. Su relación exacta con bonos requiere validación.

Elementos abiertos durante el levantamiento: Campos y ayudas de grupos existentes; Pie con acciones disponibles, sin Agregar/Quitar/Guardar. Scroll/pie: 1115 px; pie comprobado en 447 px.

Límite de evidencia: Un DNI solo puede pertenecer a un grupo y las calificaciones continúan por nombre según la ayuda. No se modificaron miembros. La pantalla sola no prueba el cálculo completo del liderazgo. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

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
| Administrador | Sí | Revisa resolución automática y autoriza excepciones trazables. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R04 · Equipo e identidad | I | Vincular usuario-colaborador por ID, no por nombre. Resolver equipo comercial por sede, cargo y vigencia; guardar historia y excepciones. Un dato faltante genera revisión, no incumplimiento. |
| R06 · Liderazgo | P+I | S/30 por subordinado que conserva puntualidad y disciplina. Seguimiento diario provisional; cada incumplimiento confirmado excluye a esa persona, no elimina el importe de los demás. Cierre mensual automático. |


Esta opción no es origen primario de una nueva tarifa del PDF. Consume o gestiona resultados de otras fuentes; no crear un bono adicional por el hecho de incorporar esta pantalla.

Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Equipos Resueltos \| Personas sin Asignación \| Excepciones \| Conflictos. |
| Filtros | Buscar \| Sede \| Responsable \| Periodo \| Origen \| Estado \| Limpiar \| Actualizar. |
| Datatable | DNI \| Colaborador \| Cargo \| Sede \| Responsable \| Desde \| Hasta \| Origen \| Estado \| Acciones. |
| Registro / Editor | Excepción de equipo con persona, jefe, fechas y motivo; sugerencia automática antes de permitir carga manual. |
| Detalle / Acciones | Equipo comercial del periodo, altas/bajas y conflictos; documento sin pill. No compartir salarios, cuentas o credenciales. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Resolver colaborador autenticado y cargo/asignaciones vigentes.
2. Construir equipo comercial del jefe; excluir Pagos/Facturación de liderazgo comercial aunque compartan local.
3. Aplicar excepciones explícitas con vigencia y precedencia documentada.
4. Detectar superposiciones o falta de identidad y solicitar revisión.
5. Congelar composición relevante al cerrar sin que una reasignación futura reescriba el mes.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Relacionar por IDs estables; DNI es atributo validado, no clave de autorización ni join por nombre.
- Resolver equipo dinámico e histórico desde tablas existentes antes de añadir otra tabla redundante.
- Excepción no puede crear subordinación duplicada simultánea salvo distribución explícita autorizada.
- Persistir procedencia y snapshot de participantes al liquidar.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_compensacion_colaborador_importes`
- `f_get_compensacion_liderazgo`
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
- `f_put_compensacion_equipo_liderazgo`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../../src/features/compensaciones/colaboradores/colaboradores.service.ts)
- [src/features/compensaciones/colaboradores/asignacion-popup.tsx](../../../src/features/compensaciones/colaboradores/asignacion-popup.tsx)
- [src/features/compensaciones/evidencias/liderazgo.service.ts](../../../src/features/compensaciones/evidencias/liderazgo.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/17.compensaciones_personal_configuracion.sql](../../../backend/backend_implementacion/17.compensaciones_personal_configuracion.sql)
- [backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql](../../../backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql)
- [backend/backend_implementacion/29.compensaciones_liderazgo_automatico.sql](../../../backend/backend_implementacion/29.compensaciones_liderazgo_automatico.sql)
- [backend/backend_implementacion/72.compensaciones_liderazgo_seguimiento.sql](../../../backend/backend_implementacion/72.compensaciones_liderazgo_seguimiento.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes reutilizables y crear la ruta propuesta; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Grupos por DNI», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] ATC de Lince con asignación válida aparece automáticamente en equipo comercial de su jefa.
- [ ] Empleado de Pagos en Lince no genera liderazgo comercial por compartir sede.
- [ ] Un cambio a mitad de mes respeta fechas y no modifica periodos cerrados.
- [ ] Una cuenta genérica sin ficha válida queda en revisión, sin DNI inventado.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Colaboradores](../05-colaboradores.md), [Administración](../17-administracion.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
