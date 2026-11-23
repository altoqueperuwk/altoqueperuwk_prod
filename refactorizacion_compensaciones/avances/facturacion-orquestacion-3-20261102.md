# Facturación: Bloque 3 — Bonos y Descuentos

Fecha local: 02/11/2026. SQL87 instalado y verificado exclusivamente en desarrollo. Los tres bloques del rol tienen implementación de desarrollo; producción e inspección visual permanecen pendientes.

## Criterio Confirmado

El usuario indicó: **«Primer hecho pierde el bono; solo los posteriores descuentan»** para uniforme e indisciplina de Facturación. Se mantienen hechos confirmados, cronología mensual y una penalidad de uniforme por día. Una tardanza anterior del mismo día también cuenta como pérdida previa. Un reporte pendiente no es antecedente confirmado. No se alteraron tarifas ni la fórmula existente de tardanzas; tampoco se trasladó esta decisión a SQL65 u otros roles. SQL87 continúa el contrato de Facturación introducido en SQL69.

## Fuentes y Resultados Propios

- Detección de Error de Pago y Operación Extra solo acreditan importes con fuente real válida, tarifa capturada, referencia inicial coherente y revisión administrativa independiente. Se vuelve a comprobar que no haya otro premio aprobado/liquidado del mismo tipo sobre esa operación. Extra conserva su prueba de registro posterior al reporte y código coincidente.
- Si una fuente aprobada deja de ser válida antes de consolidar, la auditoría y el Dashboard muestran **Fuente en Revisión**, sin acreditarla como ganancia. La lista la cuenta en pendientes, y el cálculo de liquidación requiere resolverla. El estado de la operación fuente es distinto del estado del premio: detectar un error antes del pago no exige inventar un pago para registrar el hallazgo.
- Administración independiente puede **Reabrir Revisión**, con motivo obligatorio y versión exacta del reporte. Se preservan evidencia, fuente original y decisión previa. No permite reabrir un importe consolidado, un periodo cerrado ni un caso propio. La aprobación vuelve a validar la fuente.
- Innovación utiliza registro atómico también para Facturación: beneficiario propio, reintento idempotente y asignación vigente tanto en la fecha declarada como hoy. Aprobar una idea no acredita el premio: sin implementación queda **Implementación Pendiente**, importe sin confirmar y bloqueo de consolidación correspondiente.
- Referidos conserva la fuente operativa elegible y la revisión independiente del motor existente. No se amplió por inferencia la regla de operaciones adicionales ni se cambiaron sus porcentajes.

## Consolidación y Corrección Técnica

El seguimiento propio de Facturación consulta el cálculo vigente sin depender de la cola/cache de ATC. Las liquidaciones APROBADA, PAGO_PARCIAL y PAGADA muestran los detalles guardados incluso al consultar Seguimiento, bajo **Importe Consolidado** y con el estado real de la liquidación. Un cambio posterior en la fuente no reescribe esos importes: corresponde un ajuste autorizado. El estado mostrado pertenece a la liquidación completa; no certifica el pago individual de cada bono.

Se corrigió un problema reproducido al guardar el cálculo real: los detalles especializados de auditoría enviaban una asignación sin fechas de tramo y provocaban «No se encontró el tramo ... EVENTO». Ahora siguen el contrato EVENTO del motor, sin asignación/tramo de cálculo, conservando la asignación original y el snapshot en `datos_origen` para trazabilidad.

Registrar, aprobar, calcular y pagar siguen siendo acciones distintas. El calculador no aprueba su propia liquidación; el beneficiario no decide sus premios ni accede a liquidaciones administrativas ajenas.

## Interfaz

Se reutilizan Untitled UI y los componentes compartidos. Los resultados pendientes de implementación o revisión tienen estado explícito y no se pintan como ingresos aprobados. La reapertura administrativa pide motivo y transmite la versión sin perder precisión; las respuestas tardías no producen confirmaciones sobre otra tarea. Se conserva el formulario propio de innovación y su beneficiario limitado por identidad.

## Instalación y Pruebas

- SQL: `backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql`, diez funciones. Sin ALTER TABLE, DROP COLUMN, cambios de tarifa ni ejecución de DROP. La consulta DROP generadora queda al final.
- Generador: `scripts/prepare-facturacion-bloque-3.cjs`.
- Verificación/instalación: `scripts/facturacion-bloque-3-development.cjs`; `--apply` instala exclusivamente las definiciones tras el preflight revertido. El helper de conexión exige el proyecto de desarrollo.
- Instalación final: `ejecuciones/facturacion-bloque-3-sql87-2026-11-03T01-37-26-457Z/resultado.json` (marca UTC). Incluye copia previa de definiciones y permisos. El SHA instalado se contrastó con el archivo fuente.
- Seis escenarios agrupados con PostgreSQL/RPC reales: innovación/implementación; auditoría y fuente invalidada; reapertura/versiones y conflictos; referido elegible; cronología de uniforme/indisciplina/tardanza; cálculo, aprobación independiente, pago parcial/total y reversa autorizada. Se comprobó que reabrir un evento tras un borrador impide aprobar ese cálculo obsoleto, y que una fuente modificada después de aprobar no altera el importe consolidado.
- Las identidades, colaboradores, marcaciones, fuentes, reportes, revisiones, liquidaciones y registros contables de pago usados en estas pruebas son temporales y se revirtieron. No quedaron datos de prueba ni se invocó banca externa.
- Regresión final de Compensaciones: **986 aprobadas, 14 omitidas y cero fallos**, reporte `tmp/facturacion-bloque-3-regression.json`. Las omitidas no se contabilizan como verificadas.
- TypeScript y compilación Vite aprobados después de los cambios de implementación. Persiste el aviso existente sobre tamaño de chunks.

## Pendientes Reales

1. Revisión autenticada por DOM, móvil, teclado y ambos temas. El navegador integrado no estuvo disponible; las pruebas de componentes no sustituyen esa inspección.
2. Decisiones de negocio todavía abiertas en el plan del rol: uniforme remoto, detalles de tolerancia/base de tardanza, alcance de referidos adicionales y criterios con/sin solución. Se conserva el comportamiento vigente sin presentarlo como nueva confirmación.
3. Pancake sigue sin fuente disponible; no se atribuye una integración real a los enlaces de evidencia.
4. Producción no fue modificada. Preparar su despliegue y validación independiente antes de declararlo operativo allí.
