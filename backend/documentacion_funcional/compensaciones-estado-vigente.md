# Compensaciones — Estado Funcional Vigente

Corte:12/11/2026. Entrada resumida para agentes; leer el [dossier de continuidad](../../refactorizacion_compensaciones/contexto-actual/README.md) y su [cierre/pendientes](../../refactorizacion_compensaciones/contexto-actual/08-cierre-y-pendientes.md) para el detalle. Contraste de código e informes existentes, sin nuevas pruebas ni consultas de base en esta actualización Markdown.

## Fuentes y jerarquía

Decisiones actuales del usuario, PDF12 por cargo, configuración/vigencia del servidor y snapshots gobiernan el comportamiento. PDF9, Legacy y los planes iniciales son antecedentes. No copiar importes de una captura ni conceder permisos por ser beneficiario de un concepto.

Usuario de acceso, colaborador, cargo y asignación de sede/horario son registros distintos. Un colaborador puede cambiar de condiciones con vigencia; no recalcular meses cerrados desde su ficha actual. Administración registra/revisa dentro de su alcance y resuelve consecuencias económicas por separado.

## Módulos actuales

| Área | Comportamiento actual y límite |
| --- | --- |
| Dashboard / Centro | Resumen propio de bonos/comisiones/descuentos y opciones autorizadas. Seguimiento, liquidado y pago no son estados intercambiables. |
| Colaboradores | Alta inline, edición por popup, usuario vinculado inmutable al editar, importes por vigencia, ficha de cuatro columnas y cuentas en popup/mini tabla. CCI no se muestra en la ficha. |
| Asistencia | Importación/marcaciones/correcciones con alcance por rol; tardanza del Dashboard tiene desglose diario. No inferir asistencia de ausencia de datos. |
| Registro Nuevo y TikTok | Cliente/atribución/primera operación final elegible dentro del plazo vigente; mantienen conceptos y decisiones independientes. Derivaciones no crean captaciones duplicadas. |
| Atención Calificada | QR/enlace público, calificación y operación elegible. El QR tiene popup y utilidades; calificar no equivale a aprobar ni pagar. |
| Referidos | Fuente final, tasa elegible, atribución y ambigüedad protegidas por el servidor; no premiar cualquier operación del mismo DNI. |
| Llamadas | Registro/revisión autorizada; no exige la evidencia retirada por SQL102. No hay fuente auténtica Pancake certificada. |
| Innovación | Propuesta, decisión e implementación comprobada. Aprobar la idea no acredita por sí solo el bono. |
| SafetyPay | Operación/meta de sede y revisión independiente; control diario de calidad/cuota manual auditado. No equivale a integración Pancake ni a candado económico mensual completo. |
| Sueldos y cierre | Administración, cálculo por fuentes/snapshots, revisión, pagos registrados y cierre protegido. Registrar un pago en la aplicación no acredita una transferencia bancaria ejecutada. |

## Jefatura: decisiones posteriores que sustituyen planes anteriores

Las tres capturas son rutas directas independientes: /compensaciones/mal-flujo-safetypay, /compensaciones/conversacion-al-aire y /compensaciones/error-registro-codigo. Auditoría Activa del Equipo se retiró de menú/Centro de Jefatura; los aliases antiguos redirigen y exigen permiso de destino. No retirar la auditoría que sí corresponda a otros perfiles.

Reportante se obtiene de la sesión; el campo se llama Colaborador; Fecha va al final. Checkboxes y observaciones están a la vista, máximo dos apilados por columna. Las tres capturas no solicitan Evidencia URL. Manual y Código conservan distinción visual/motivo aunque compartan concepto económico.

SQL115 agrega corrección estructurada por autor, quién/fecha/nota y confirmación anterior a escalamiento. Aprobar la comisión vinculada exige esa corrección; no aprueba automáticamente la penalidad ATC ni la del Jefe. El expediente devuelve únicamente consecuencias económicas autorizadas para quien consulta. Administración decide por consecuencia; no hay equivalencia universal entre cualquier error ATC y una penalidad Jefe.

Dashboard → Mis Observaciones y Consecuencias permite consultar casos propios incluso rechazados y presentar el descargo autorizado de una penalidad pendiente. Una comisión no admite descargo de penalidad. Tardanza conserva su origen en asistencia.

Liderazgo distingue seguimiento diario por última asignación operativa de sede, base confirmada del mes anterior y Liquidado con snapshots. El seguimiento no sustituye el equipo económico confirmado ni crea premios por no tener marcaciones.

Calidad/cuota diaria: Lince300/150 y Norte/Sur350/175 como captura manual auditada; otras sedes quedan por definir si no existe cuota. No se interpreta automáticamente el margen10–15 ni se concede/anula el bono mensual desde el formulario.

## Evolución SQL y evidencia

Tablas/evoluciones base17–19; contratos20–34; parches por rol/tema35–115. La definición más reciente por nombre es una candidata local, no prueba instalación. Alta/envío de hallazgos vigentes en114; revisión/descargo/corrección/expediente/seguimiento en115. No reinstalar archivos base completos sobre estas evoluciones.

El [avance SQL115](../../refactorizacion_compensaciones/avances/jefatura-seguimiento-expedientes-20261112.md) reporta instalación en desarrollo, siete grupos RPC y diez de regresión con rollback,102 pruebas frontend y DOM de Jefatura. Es evidencia fechada, no una ejecución realizada para este documento ni aceptación productiva integral.

Período actual automático en Lima: no reabre períodos anteriores ni calcula/aprueba/paga/cierra. Reinicio global solo en desarrollo: datos operativos, conservar colaboradores/configuración/clientes y desvincular registro según la decisión vigente. No ejecutar reset para actualizar documentación.

Pendientes reales: fuentes auténticas Pancake/redes, margen/candado económico mensual completo, aceptación de casos históricos y cadena hasta liquidación/cierre, producción. Los fixtures persistentes solicitados para Ivonne se conservan; no aprobarlos ni borrarlos por iniciativa del agente.

## Mapa de implementación

- [Rutas](../../src/main.tsx) y [política de Jefatura](../../src/features/compensaciones/shared/jefatura-route-policy.ts).
- [Frontend por área](../../src/features/compensaciones).
- [SQL115](../backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql).
- [Índice completo de SQL](../backend_implementacion/00.indice_backend_implementacion.md).
- UI: skill compensaciones-ui y reglas de AGENTS; no ampliar capacidades al homologar diseño.
