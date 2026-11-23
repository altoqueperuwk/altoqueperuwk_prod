> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 01. Dashboard

Plan de implementación · 31/10/2026 · Fase F4. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Una entrada por rol y una tabla de incentivos, sin replicar una pantalla por bono o descuento.

- Nombre transversal de menú: **Dashboard**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/resumen`.
- Situación: Existente; consolidar aquí el resumen personal y funcional.
- Criterio de acceso: Todos: propio; Admin: global.
- Alcance funcional: Una fila por periodo, concepto y beneficiario; Tipo, Estado, Cantidad, Importe y Detalle. Integra puntualidad, liderazgo, premios, incidencias y alertas propias; no reemplaza Sueldos.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Dashboard**. Día/Semana, sedes, pendientes y comisiones; el detalle del colaborador abre sus registros, asistencia, calificaciones, reportes y llamadas. No reemplaza Sueldos.

Elementos abiertos durante el levantamiento: Día y Semana; Comisiones por colaborador, alertas y reportes; Ver: detalle del colaborador y sus consultas anidadas. Scroll/pie: Panel expandido: 2886 px; pie comprobado en 2218 px.

Límite de evidencia: Se abrió una muestra de detalle; no se verificaron permisos de cuentas no administrativas. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | Sí | Consulta incentivos propios y pide revisión. |
| Jefe de Tienda | Sí | Consulta propia y seguimiento operativo de ATC asignado; no salarios ajenos. |
| Facturación | Sí | Consulta propia y pendientes de auditoría asignados. |
| Jefe Superior de Pagos | Sí | Consulta propia y seguimiento operativo de Pagos asignado. |
| Operador de Alta Demanda | Sí | Consulta propia. |
| Encargada de Cartera Media | Sí | Consulta propia. |
| Asistente Virtual de Pagos | Sí | Consulta propia sin cargos por minuto. |
| Diseño y Marketing | Sí | Consulta propia y conversiones autorizadas de campaña. |
| Administrador | Sí | Consulta global y deriva a gestiones autorizadas; no aprueba sus propios beneficios. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R02 · Menú y seguridad | A+I | 20 opciones legacy + 3 ampliaciones en el catálogo global; cada rol ve su lista. Dashboard reúne seguimiento. Sueldos/cierres mensuales son administrativos; validar permisos también en servidor. |
| R03 · Estados e importes | A+I | Separar elegibilidad y pago. En Seguimiento / En Revisión / Habilitado / No Cumple / No Aplica; luego Liquidado / Pagado. Pendiente no equivale a comisión S/0 definitiva. |
| R04 · Equipo e identidad | I | Vincular usuario-colaborador por ID, no por nombre. Resolver equipo comercial por sede, cargo y vigencia; guardar historia y excepciones. Un dato faltante genera revisión, no incumplimiento. |
| R06 · Liderazgo | P+I | S/30 por subordinado que conserva puntualidad y disciplina. Seguimiento diario provisional; cada incumplimiento confirmado excluye a esa persona, no elimina el importe de los demás. Cierre mensual automático. |
| R18 · Liquidación y archivo | A+I | Solo Administración liquida/paga/cierra. Guardar snapshot inmutable y archivo consultable al cerrar; corregir después mediante ajuste trazable. Historial incluye a Admin; sin borrar registros fuente. |


Esta opción no es origen primario de una nueva tarifa del PDF. Consume o gestiona resultados de otras fuentes; no crear un bono adicional por el hecho de incorporar esta pantalla.

Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | En Seguimiento \| Habilitado \| En Revisión \| Comisiones \| Descuentos Confirmados. Mostrar unidades/importe sin inventar tendencia ni salario neto. |
| Filtros | Tipo \| Concepto \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar; sede/equipo solo para alcance supervisor autorizado. |
| Datatable | Periodo \| Tipo \| Concepto \| Estado \| Cantidad \| Importe Habilitado \| Detalle. Una fila por periodo + concepto + beneficiario; mixto = Parcial con desglose. |
| Registro / Editor | No hay registro manual de bonos. Solo popup de Solicitar Revisión con motivo y evidencia cuando aplica. |
| Detalle / Acciones | Detalle paginado por fuente: DNI \| Cliente antes de operación, importe y estados; para liderazgo listar subordinado, cumplimiento, motivo y aporte. No cargar todos los detalles al entrar. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Resolver identidad y permisos antes de consultar; ATC ve solo su información, jefatura su ámbito operativo y Admin vista global.
2. Agregar incentivos y movimientos desde fuentes validadas; separar elegibilidad de Liquidado/Pagado.
3. Calcular liderazgo provisional S/30 por subordinado elegible; resolver equipo desde sede/cargo/vigencia, no exigir grupo manual redundante.
4. Abrir detalle bajo demanda y revisión contextual; una denuncia pendiente no descuenta como hecho confirmado.
5. Consolidar Mis Bonos y Descuentos y seguimientos de puntualidad/liderazgo; conservar rutas antiguas como alias seguros sin mantener menús duplicados.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- DTO agregado por concepto/periodo con cantidad, habilitado, pendiente, descuento confirmado, estado_dato y fecha de cálculo; no usar un error de fuente como cero.
- Consulta de detalle separada, acotada y paginada; evitar N+1 y consultas de liquidaciones globales desde un perfil personal.
- Lecturas no recalculan ni escriben nóminas; invalidación por evento confirmado y caché por usuario/ámbito/periodo.
- Alias liquidaciones?vista=bonos-descuentos debe ir a resumen personal sin cargar datos ni autorizar RPC administrativos de Sueldos.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_compensacion_mis_bonos_descuentos`
- `f_get_compensacion_mis_bonos_descuentos_detalle`
- `f_get_tb_compensacion_periodo`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/resumen/compensaciones-resumen-page.tsx](../../../src/features/compensaciones/resumen/compensaciones-resumen-page.tsx)
- [src/features/compensaciones/resumen/compensaciones-resumen.service.ts](../../../src/features/compensaciones/resumen/compensaciones-resumen.service.ts)
- [src/features/compensaciones/bonos-descuentos/bonos-descuentos-page.tsx](../../../src/features/compensaciones/bonos-descuentos/bonos-descuentos-page.tsx)
- [src/features/compensaciones/bonos-descuentos/bonos-descuentos.service.ts](../../../src/features/compensaciones/bonos-descuentos/bonos-descuentos.service.ts)
- [src/features/compensaciones/evidencias/liderazgo-page.tsx](../../../src/features/compensaciones/evidencias/liderazgo-page.tsx)
- [src/features/compensaciones/evidencias/puntualidad-page.tsx](../../../src/features/compensaciones/evidencias/puntualidad-page.tsx)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql](../../../backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql)
- [backend/backend_implementacion/63.compensaciones_jefatura.sql](../../../backend/backend_implementacion/63.compensaciones_jefatura.sql)
- [backend/backend_implementacion/66.compensaciones_facturacion.sql](../../../backend/backend_implementacion/66.compensaciones_facturacion.sql)
- [backend/backend_implementacion/72.compensaciones_liderazgo_seguimiento.sql](../../../backend/backend_implementacion/72.compensaciones_liderazgo_seguimiento.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Dashboard», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] ATC no recibe datos de otro empleado aunque altere IDs o filtros.
- [ ] Cuatro subordinados, tres cumplen: liderazgo S/90, detalle identifica al excluido y su causa; no S/0 global.
- [ ] Fallo al consultar TikTok se muestra como error recuperable del detalle, no spinner indefinido ni total cero ficticio.
- [ ] Cambiar mes invalida respuestas anteriores; importes pendientes no figuran como desembolsados.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Asistencia](../03-asistencia.md), [Colaboradores](../05-colaboradores.md), [Calificaciones](../06-calificaciones.md), [SafetyPay](../07-safetypay.md), [Referidos](../08-referidos.md), [Llamadas](../09-llamadas.md), [Tarjetas Erróneas](../10-tarjetas-erroneas.md), [Todos los Registros](../11-todos-los-registros.md), [Reportes de Penalidad](../12-reportes-de-penalidad.md), [Auditoría de Pagos](../13-auditoria-de-pagos.md), [Propuesta de Innovación](../21-propuesta-de-innovacion.md), [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md), [Marketing](../23-marketing.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
