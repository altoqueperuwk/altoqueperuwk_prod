> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 04. Sueldos

Plan de implementación · 31/10/2026 · Fase F4. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Conservar el módulo administrativo de remuneración del legacy y retirar el uso personal de esta ruta.

- Nombre transversal de menú: **Sueldos**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/liquidaciones`.
- Situación: Ruta existente; etiqueta transversal Sueldos, sin acceso de usuarios ordinarios.
- Criterio de acceso: Solo Administración.
- Alcance funcional: Remuneración y liquidación con importes/condiciones por rol y vigencia. Los usuarios ven sus incentivos en Dashboard, sin entrar a nóminas. CTS no se infiere del esquema de bonos.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Sueldos**. Pagos separados, desgloses, asistencia, ajustes manuales y gratificación estimada. CTS solo figura en el título; su cálculo específico no se comprobó.

Elementos abiertos durante el levantamiento: Más filtros y acciones; Ajustes de bonos; Gratificación, CTS y herramientas de pago; Desglose y Asistencia; Detalle completo: descuentos y comisiones; Editar bonos para ATC, Jefatura y Facturación, sin guardar; Paginación salarial. Scroll/pie: Gratificación abierta: 4167 px; pie comprobado en 3499 px.

Límite de evidencia: ATC: innovación S/50 por unidad, máximo 8. Jefatura: innovación S/50 (máximo 8) y liderazgo manual S/30 (máximo 50). Facturación: aviso sin bonos manuales configurables. Se identificaron pagos masivos, quitar/restaurar bono y borrar mes, sin ejecutarlos. Se observó gratificación estimada MYPE50%, no un cálculo específico de CTS; no se verificó su corrección legal ni contable. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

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
| Administrador | Sí | Simula, calcula, revisa, liquida y registra pagos/ajustes con segregación de decisión. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R01 · Fuentes y vigencia | P+A+I | Acuerdos explícitos prevalecen; PDF define importes por rol. La ficha individual validada conserva su vigencia. Migrar prospectivamente sin recalcular meses cerrados. |
| R03 · Estados e importes | A+I | Separar elegibilidad y pago. En Seguimiento / En Revisión / Habilitado / No Cumple / No Aplica; luego Liquidado / Pagado. Pendiente no equivale a comisión S/0 definitiva. |
| R06 · Liderazgo | P+I | S/30 por subordinado que conserva puntualidad y disciplina. Seguimiento diario provisional; cada incumplimiento confirmado excluye a esa persona, no elimina el importe de los demás. Cierre mensual automático. |
| R13 · Porcentajes y errores críticos | P+I | Cuadro: 30/60/90% por 1/2/3+ errores confirmados, como ajuste mensual único. Error crítico: propuesta 100% de comisión individual de operación afectada, mínimo S/40; nunca capital del cliente o sueldo base. |
| R18 · Liquidación y archivo | A+I | Solo Administración liquida/paga/cierra. Guardar snapshot inmutable y archivo consultable al cerrar; corregir después mediante ajuste trazable. Historial incluye a Admin; sin borrar registros fuente. |
| R19 · Antifraude | P+I | Fraude confirmado por Gerencia aplica regla del PDF sobre comisiones del mes; no por alerta automática. Un 100% reemplaza otros porcentajes sobre la misma base para evitar doble descuento. |


Estas son las **9 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C003 | Atención al Cliente | Bono Puntualidad y disciplina | Bono (+) | S/ 50.00 | PDF: entrada 9:00, tolerancia de cinco minutos; pérdida por incumplimiento. (p. 2). | Seguimiento automático por horario y hechos confirmados; liquidar una vez al mes. Solicitud pendiente no presume incumplimiento; justificar antes del cierre. [P+I; R07] |
| C004 | Jefe de Tienda | Bono Puntualidad y disciplina | Bono (+) | S/ 70.00 | PDF: entrada 9:00, tolerancia de cinco minutos; pérdida por incumplimiento. (p. 3). | Seguimiento automático por horario y hechos confirmados; liquidar una vez al mes. Solicitud pendiente no presume incumplimiento; justificar antes del cierre. [P+I; R07] |
| C005 | Facturación | Bono Puntualidad y disciplina | Bono (+) | S/ 50.00 | PDF: entrada 9:00, tolerancia de cinco minutos; pérdida por incumplimiento. (p. 4). | Seguimiento automático por horario y hechos confirmados; liquidar una vez al mes. Solicitud pendiente no presume incumplimiento; justificar antes del cierre. [P+I; R07] |
| C006 | Jefe Superior de Pagos | Bono Puntualidad y disciplina | Bono (+) | S/ 150.00 | PDF: importe específico del nivel de Pagos. (p. 5). | Seguimiento automático por horario y hechos confirmados; liquidar una vez al mes. Solicitud pendiente no presume incumplimiento; justificar antes del cierre. [P+I; R07] |
| C007 | Operador de Alta Demanda | Bono Puntualidad y disciplina | Bono (+) | S/ 100.00 | PDF: importe específico del nivel de Pagos. (p. 6). | Seguimiento automático por horario y hechos confirmados; liquidar una vez al mes. Solicitud pendiente no presume incumplimiento; justificar antes del cierre. [P+I; R07] |
| C008 | Encargada de Cartera Media | Bono Puntualidad y disciplina | Bono (+) | S/ 75.00 | PDF: importe específico del nivel de Pagos. (p. 6). | Seguimiento automático por horario y hechos confirmados; liquidar una vez al mes. Solicitud pendiente no presume incumplimiento; justificar antes del cierre. [P+I; R07] |
| C009 | Asistente Virtual de Pagos | Bono por Cumplimiento General y Disciplina | Bono (+) | Por evaluar | PDF: sujeto a evaluación, sin importe publicado. (p. 6). | Evaluación por tareas, disciplina y cierre remoto. Sin importe inventado: no abono automático hasta fijar una tarifa vigente; descanso jueves y sin tardanza por minuto. [P+I; R07] |
| C010 | Diseño y Marketing | Bono Puntualidad y disciplina | Bono (+) | S/ 50.00 | PDF: entrada 9:00, tolerancia de cinco minutos; pérdida por incumplimiento. (p. 7). | Seguimiento automático por horario y hechos confirmados; liquidar una vez al mes. Solicitud pendiente no presume incumplimiento; justificar antes del cierre. [P+I; R07] |
| C075 | Jefe de Tienda | Bono Liderazgo | Bono (+) | S/ 30.00 | PDF: por cada subordinado que gana puntualidad y disciplina en el mes pactado. (p. 3). | S/30 por subordinado elegible del equipo comercial vigente; cálculo diario provisional y cierre mensual. Una persona incumplidora excluye solo su aporte, sin anular todo. [P+I; R04, R06] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Sueldo \| Bonos \| Comisiones \| Descuentos Confirmados \| Total a Pagar; importes del periodo no deben confundirse con transferencias realizadas. |
| Filtros | Buscar Colaborador \| Sede \| Cargo \| Estado de Liquidación \| Periodo \| Limpiar \| Actualizar. |
| Datatable | Colaborador \| Sede \| Sueldo \| Bonos \| Comisiones \| Descuentos \| Total \| Estado de Pago \| Acciones. |
| Registro / Editor | No hay alta libre de liderazgo o puntualidad. Cálculo/simulación, aprobación, pago y ajuste con motivo en acciones administrativas explícitas. |
| Detalle / Acciones | Mantener Desglose \| Asistencia; Detalle de Comisiones y Descuentos, pago de sueldo/comisiones separados donde el modelo lo soporte. Gratificación solo como herramienta existente; CTS fuera de inferencia del esquema. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Simular con reglas por cargo y vigencia y detallar bloqueos de fuentes.
2. Calcular líneas desde eventos habilitados, sin duplicar ajustes manuales legacy con cálculos automáticos.
3. Revisión independiente de incidencias y ajustes; no pagar por una mera denuncia.
4. Registrar aprobación/pago autorizado conservando medio, referencia y actor; no disparar transferencia bancaria por cargar la pantalla.
5. Consumir cierre y snapshots; retroactividad mediante ajuste trazable, no sobrescribir nómina cerrada.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Reglas económicas viven en backend versionado. La tarifa individual validada no se reemplaza por un default de migración.
- Escalones 30/60/90 como un único ajuste sobre comisiones; fraude confirmado ATC no duplica porcentajes de la misma base.
- Caso crítico: base inferida de comisión individual de operación, mínimo S/40, requiere Gerencia y no toca capital del cliente o sueldo base automáticamente.
- RPC de simulación/consulta sin mutación; distinguir generar liquidación, aprobar y registrar pago con transacción e idempotencia.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_tb_compensacion_liquidacion`
- `f_get_tb_compensacion_liquidacion_aprobacion`
- `f_get_tb_compensacion_liquidacion_simular`
- `f_get_tb_compensacion_pago`
- `f_get_tb_compensacion_periodo`
- `f_patch_tb_compensacion_liquidacion_aprobar`
- `f_patch_tb_compensacion_liquidacion_observar`
- `f_patch_tb_compensacion_liquidacion_reabrir_revision`
- `f_patch_tb_compensacion_liquidacion_rechazar`
- `f_post_tb_compensacion_liquidacion_calcular`
- `f_post_tb_compensacion_liquidacion_calcular_lote`
- `f_post_tb_compensacion_pago`
- `f_post_tb_compensacion_pago_reversar`
- `f_post_tb_compensacion_periodo_abrir`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/liquidaciones/liquidaciones-page.tsx](../../../src/features/compensaciones/liquidaciones/liquidaciones-page.tsx)
- [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)
- [src/features/compensaciones/liquidaciones/liquidacion-detail-modal.tsx](../../../src/features/compensaciones/liquidaciones/liquidacion-detail-modal.tsx)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql](../../../backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql)
- [backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql](../../../backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql)
- [backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql](../../../backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql)
- [backend/backend_implementacion/61.compensaciones_liquidaciones_admin.sql](../../../backend/backend_implementacion/61.compensaciones_liquidaciones_admin.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Sueldos», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] ATC/Fact/Jefe/Pagos/Marketing reciben denegación desde RPC aunque invoquen la ruta directa.
- [ ] Recalcular dos veces no duplica comisiones ni liderazgo.
- [ ] Importes y reglas históricas cerradas permanecen intactos tras publicar nueva tarifa.
- [ ] Un ajuste rechazado o reporte pendiente no reduce el total pagable definitivo.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Estadísticas](../02-estadisticas.md), [Asistencia](../03-asistencia.md), [Colaboradores](../05-colaboradores.md), [Calificaciones](../06-calificaciones.md), [SafetyPay](../07-safetypay.md), [Referidos](../08-referidos.md), [Llamadas](../09-llamadas.md), [Tarjetas Erróneas](../10-tarjetas-erroneas.md), [Todos los Registros](../11-todos-los-registros.md), [Reportes de Penalidad](../12-reportes-de-penalidad.md), [Auditoría de Pagos](../13-auditoria-de-pagos.md), [Propuesta de Innovación](../21-propuesta-de-innovacion.md), [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md), [Marketing](../23-marketing.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
