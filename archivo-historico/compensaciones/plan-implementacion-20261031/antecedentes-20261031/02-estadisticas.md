> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 02. Estadísticas

Plan de implementación · 31/10/2026 · Fase F3. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Conservar comparaciones del legacy y resolver los dos premios ATC sin exponerlos como menú de captura al empleado.

- Nombre transversal de menú: **Estadísticas**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/estadisticas`.
- Situación: Ruta nueva propuesta; absorber la selección administrativa de Colaborador del Mes.
- Criterio de acceso: Admin; Jefe: equipo comercial.
- Alcance funcional: Rankings verificables y dos premios ATC mensuales. Administración confirma el resultado; el usuario normal ve su seguimiento en Dashboard.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Estadisticas**. General, Por Sede y Por Colaborador; tendencias, comparación y ranking. «Parámetros» son distribuciones; no se comprobó adjudicación automática del premio.

Elementos abiertos durante el levantamiento: General; Por sede; Por colaborador; Más análisis y parámetros; Los cinco desplegables Parámetros. Scroll/pie: Panel expandido: 7137 px; pie comprobado en 6469 px.

Límite de evidencia: Parámetros no son formularios de configuración. No se confirmó integración Pancake ni adjudicación/pago del Colaborador del Mes. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe de Tienda | Sí | Consulta comparaciones del equipo comercial de su sede, sin adjudicar. |
| Facturación | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe Superior de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Operador de Alta Demanda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Encargada de Cartera Media | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Asistente Virtual de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Diseño y Marketing | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Administrador | Sí | Consulta global, incorpora fuente y adjudica criterios con revisión independiente. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R08 · Colaborador del Mes | P+I | Dos premios independientes S/100: atenciones Pancake y calificaciones 4/5 con presencialidad. Solo conserva-bono mensual; empate exacto divide la bolsa de su criterio. Falta de fuente mantiene revisión. |


Estas son las **2 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C034 | Atención al Cliente | Bono Colaborador del mes | Bono (+) | S/ 100.00 | PDF: mayor número de atenciones efectivas en Pancake, sin pérdida de puntualidad/disciplina. (p. 2). | S/100: mayor cantidad de atenciones efectivas únicas y verificadas en Pancake; no sustituir por registros ERP. Elegible si conserva bono mensual; falta de fuente: En Revisión. [P+I; R08] |
| C035 | Atención al Cliente | Bono Colaborador del mes | Bono (+) | S/ 100.00 | PDF: más calificaciones de 4/5 estrellas y atención presencial, sin pérdida del bono mensual. (p. 2). | S/100: más respuestas válidas 4/5; desempatar por atenciones presenciales efectivas, luego repartir bolsa si persiste. Puede acumular el premio Pancake si gana ambos. [P+I; R08] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Atenciones Efectivas \| Calificaciones Válidas \| Participantes Elegibles \| Premios del Mes; diferenciar dato no cargado de cantidad cero. |
| Filtros | Buscar \| Sede autorizada \| Criterio \| Periodo \| Limpiar \| Actualizar; pestañas General \| Por Sede \| Por Colaborador. |
| Datatable | Colaborador \| Sede \| Atenciones Pancake \| Calificaciones 4/5 \| Atenciones Presenciales \| Puntualidad/Disciplina \| Posición \| Premio \| Estado. |
| Registro / Editor | Solo Admin: carga controlada de fuente Pancake si no hay integración y adjudicación mensual; no formulario de premio para ATC. |
| Detalle / Acciones | Dos tablas/rankings por criterio; abrir evidencia y detalle del cómputo. Los desplegables Parámetros del legacy son desgloses, no editores de configuración. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Obtener eventos únicos de Pancake y calificaciones elegibles con identidad estable del asesor.
2. Aplicar elegibilidad mensual de puntualidad/disciplina; casos pendientes retienen revisión.
3. Ranking provisional por criterio y ámbito de empresa; jefatura solo consulta equipo autorizado sin inferir un ganador global con datos parciales.
4. Admin confirma dos bolsas S/100; empate exacto divide la bolsa, un mismo asesor puede ganar ambos.
5. Publicar resultado en Dashboard y generar una línea por criterio/beneficiario sin doble adjudicación.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Integración o importación verificable con IDs originales, responsable y periodo; no sustituir Pancake por conteo de nuevos registros ERP.
- Dos adjudicaciones independientes, presupuesto S/100 por criterio; distribuir céntimos por orden estable documentado sin exceder la bolsa.
- Idempotencia por criterio/periodo/beneficiario y cierre de fuentes; bloquear cambios de periodo cerrado.
- Cambiar el alcance de consulta no altera la regla de premio global.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_compensacion_atc_bono_seguimiento`
- `f_get_compensacion_colaborador_mes_admin`
- `f_post_compensacion_colaborador_mes_validar`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/evidencias/bono-mes-admin-page.tsx](../../../src/features/compensaciones/evidencias/bono-mes-admin-page.tsx)
- [src/features/compensaciones/evidencias/bono-automatico.service.ts](../../../src/features/compensaciones/evidencias/bono-automatico.service.ts)
- [src/features/compensaciones/evidencias/calificaciones-chart.tsx](../../../src/features/compensaciones/evidencias/calificaciones-chart.tsx)
- [src/features/compensaciones/reportes/reportes.service.ts](../../../src/features/compensaciones/reportes/reportes.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql](../../../backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql)
- [backend/backend_implementacion/33.compensaciones_reportes_exportaciones_funciones.sql](../../../backend/backend_implementacion/33.compensaciones_reportes_exportaciones_funciones.sql)
- [backend/backend_implementacion/40.compensaciones_puntualidad_automatica.sql](../../../backend/backend_implementacion/40.compensaciones_puntualidad_automatica.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Estadísticas», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Dos ganadores empatados reciben S/50 cada uno por su criterio.
- [ ] El mismo asesor gana dos criterios: total S/200 sin duplicar una adjudicación al reintentar.
- [ ] Fuente Pancake ausente = En Revisión, no ranking de ceros con ganador arbitrario.
- [ ] Jefe no ve estadísticas económicas de otras sedes ni adjudica un premio propio.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Asistencia](../03-asistencia.md), [Calificaciones](../06-calificaciones.md), [Todos los Registros](../11-todos-los-registros.md), [Reportes de Penalidad](../12-reportes-de-penalidad.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
