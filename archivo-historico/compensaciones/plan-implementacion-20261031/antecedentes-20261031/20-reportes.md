> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 20. Reportes

Plan de implementación · 31/10/2026 · Fase F4. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Mantener análisis y exportaciones legacy con alcance verificable, sin convertir un reporte en vía de acceso a sueldos ajenos.

- Nombre transversal de menú: **Reportes**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/reportes`.
- Situación: Existente; separar reporte operativo y financiero por permiso.
- Criterio de acceso: Admin: completo; Fact/Pagos Sup.: operativo.
- Alcance funcional: Finanzas y detalle por rol. Facturación y Superior de Pagos solo operaciones autorizadas; sin sueldos o cuentas personales de otros empleados.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Reportes**. Finanzas, productividad y detalle por colaborador; PDF. Se recorrieron ambas vistas y un filtro individual; no sustituye Sueldos.

Elementos abiertos durante el levantamiento: General financiero; Productividad por sede y colaborador, puntaje y avance; Por colaborador; Filtro individual y retorno a General financiero. Scroll/pie: General: 4669 px, pie 4001 px. Individual sin filtro: 45794 px, pie 45126 px; también filtro individual.

Límite de evidencia: La ayuda define Registro como cliente nuevo sin efectivizar en siete días y Operación si efectivizó. El individual lista registros y comisiones. Puntaje no prueba adjudicación automática del Colaborador del Mes ni integración Pancake. No se exportó ni modificó información. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe de Tienda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Facturación | Sí | Reportes operativos de auditoría asignada. |
| Jefe Superior de Pagos | Sí | Reportes de equipo/carteras autorizadas, sin nómina. |
| Operador de Alta Demanda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Encargada de Cartera Media | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Asistente Virtual de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Diseño y Marketing | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Administrador | Sí | Reportes completos y exportación auditada según permiso. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R02 · Menú y seguridad | A+I | 20 opciones legacy + 3 ampliaciones en el catálogo global; cada rol ve su lista. Dashboard reúne seguimiento. Sueldos/cierres mensuales son administrativos; validar permisos también en servidor. |
| R03 · Estados e importes | A+I | Separar elegibilidad y pago. En Seguimiento / En Revisión / Habilitado / No Cumple / No Aplica; luego Liquidado / Pagado. Pendiente no equivale a comisión S/0 definitiva. |
| R18 · Liquidación y archivo | A+I | Solo Administración liquida/paga/cierra. Guardar snapshot inmutable y archivo consultable al cerrar; corregir después mediante ajuste trazable. Historial incluye a Admin; sin borrar registros fuente. |


Esta opción no es origen primario de una nueva tarifa del PDF. Consume o gestiona resultados de otras fuentes; no crear un bono adicional por el hecho de incorporar esta pantalla.

Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Registros del Ámbito \| Periodo \| Total Operado; indicadores económicos de personal solo con permiso administrativo. |
| Filtros | Tipo de Reporte \| Buscar \| Sede/Cartera Autorizada \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar \| Descargar Excel. |
| Datatable | Columnas según plantilla: operaciones DNI \| Cliente \| Operación \| Monto \| Estado; financiero administrativo Concepto \| Rol \| Cantidad \| Importe \| Estado. |
| Registro / Editor | Sin captura de movimientos. Exportar el resultado filtrado con alcance e identificación del corte. |
| Detalle / Acciones | Plantillas de asistencia, productividad, conceptos y pagos; estados provisionales y cerrados claramente diferenciados. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Seleccionar plantilla permitida por función.
2. Consultar filtros en servidor y presentar fecha de corte y ámbito.
3. Abrir detalle autorizado sin consultas globales ocultas.
4. Exportar todas las filas filtradas autorizadas, no solo la página visible.
5. Registrar exportación y asegurar que el archivo coincide con el filtro y la versión mostrados.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- DTO específico operativo para Facturación/Superior de Pagos, sin campos de nómina o cuentas del personal.
- Mismo predicado de autorización para tabla, resumen y exportación; proteger de inyección de fórmulas en CSV/XLSX.
- Paginar/streaming o proceso de exportación controlado para volúmenes altos, sin 1000 consultas por fila.
- Errores y fuentes incompletas se identifican; no generar un total aparentemente oficial a partir de datos faltantes.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_tb_compensacion_exportacion`
- `f_get_tb_compensacion_reporte_asistencia`
- `f_get_tb_compensacion_reporte_conceptos`
- `f_get_tb_compensacion_reporte_financiero`
- `f_get_tb_compensacion_reporte_pagos`
- `f_get_tb_compensacion_reporte_productividad`
- `f_get_tb_compensacion_reporte_sedes`
- `f_post_tb_compensacion_exportacion`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/reportes/reportes-page.tsx](../../../src/features/compensaciones/reportes/reportes-page.tsx)
- [src/features/compensaciones/reportes/reportes.service.ts](../../../src/features/compensaciones/reportes/reportes.service.ts)
- [src/features/compensaciones/reportes/reportes-export.ts](../../../src/features/compensaciones/reportes/reportes-export.ts)
- [src/features/compensaciones/reportes/reportes-portada.tsx](../../../src/features/compensaciones/reportes/reportes-portada.tsx)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/33.compensaciones_reportes_exportaciones_funciones.sql](../../../backend/backend_implementacion/33.compensaciones_reportes_exportaciones_funciones.sql)
- [backend/backend_implementacion/34.compensaciones_validacion_integral_funciones.sql](../../../backend/backend_implementacion/34.compensaciones_validacion_integral_funciones.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Reportes», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Facturación exporta su ámbito operativo y no obtiene columnas salariales ocultas.
- [ ] Cambiar ID de sede/cartera no amplía permisos.
- [ ] Exportación respeta búsqueda y rango igual que la consulta.
- [ ] Un texto de cliente que comienza con = no se ejecuta como fórmula al abrir el archivo.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Reportes de Penalidad](../12-reportes-de-penalidad.md), [Auditoría de Pagos](../13-auditoria-de-pagos.md), [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
