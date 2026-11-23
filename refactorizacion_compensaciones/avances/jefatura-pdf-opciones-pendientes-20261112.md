# Jefe de Sede: Opciones Pendientes Frente al PDF

12/11/2026. Análisis funcional y estático inicial: se revisó visualmente la página 3 del [PDF ESQUEMA 12](../contexto-actual/fuentes/ESQUEMA%2012.pdf#page=3), además de su transcripción y el código de ese corte. Posteriormente el usuario aprobó los cinco puntos y se implementaron con SQL115 y frontend. Este archivo conserva el diagnóstico previo; el [avance de implementación](jefatura-seguimiento-expedientes-20261112.md) fija los cierres y límites actuales.

## Resultado

Los accesos de registro principales ya están cubiertos por las 13 opciones vigentes de Jefatura. La mayor brecha es completar el control de calidad/cuota diaria y el detalle funcional de resultados. Un concepto económico del PDF no implica una nueva opción del menú.

Mantener las decisiones cerradas: las penalidades propias del Jefe se consultan desde Dashboard y las gestiona Administración. No reincorporar Auditoría Activa del Equipo: las tres capturas directas la reemplazaron. La sesión actual del navegador es Ivonne; este análisis no exige volver a Jefatura ni cambiar el login.

## Cobertura de los 18 conceptos

Importes como referencia del PDF; el sistema debe resolver siempre configuración y vigencia del servidor.

| Concepto del PDF | Referencia | Opción actual / tratamiento |
| --- | --- | --- |
| Puntualidad y disciplina | S/70 | Asistencia y Dashboard. Automático; falta mejorar explicación de pérdida/conservación, no otra captura. |
| Meta de Sede SafetyPay | S/200 | SafetyPay ya registra actividad y muestra meta/revisión. Calidad/cuota diaria PDF no está completa. |
| Aporte e Innovación Operativa | S/50 por propuesta válida | Propuesta de Innovación. Ya existe aprobación e implementación comprobada; revisar acumulado y beneficio económico en aceptación. |
| Atención/Registro Presencial | S/0.30 | Derivado de Atención Calificada aprobada en SQL63; concepto separado. Verificar visualización y compatibilidad con S/2, no duplicar formulario. |
| Liderazgo | S/30 por subordinado elegible | Cálculo y concepto existentes. Falta detalle específico y accesible de cada integrante desde Dashboard. |
| Registro Nuevo y efectivización | S/0.30 | Registro Nuevo; operación final dentro de 168 horas y atribución válida. |
| Atención Presencial Calificada | S/2 | Atención Calificada/QR y operación elegible. |
| Auditoría Activa Caza-Errores | S/1 | Mal Flujo SafetyPay, Conversación al Aire, Error en Registro o Código. Registro/envío probados; falta seguimiento explícito de corrección antes de escalar. |
| Llamada/Contacto | S/0.20 | Llamadas. Fuente auténtica Pancake no confirmada; evidencia manual no equivale a integración. |
| Referido | 0.40% | Referidos; efectivización al 1% y requisitos vigentes. |
| TikTok Live | S/0.30 | TikTok Live. Falta cobertura completa de cuota de efectivización de sede vinculada al PDF. |
| Tardanza | S/0.70 por minuto | Asistencia y detalle personal de tardanza en Dashboard. |
| Error Supervisión | S/2 | Incidencia administrativa propia en Dashboard; no captura de auto-sanción. |
| Abandono Chat Solidario | S/2 | Consecuencia propia de Jefatura, decidida por Administración y consultada en Dashboard. |
| Queja Tardía/Omisión de Reporte | S/50 | Administración registra/resuelve; Jefe consulta y debe poder responder en su expediente. |
| Uniforme de Jefatura | S/20 | Administración registra/confirma con cronología del bono; Jefe consulta. |
| Error en cuadro de comisiones | 30% / 60% / 90% | Hecho administrativo y cálculo mensual existentes; falta claridad del detalle de base, escalón y errores considerados. |
| Indisciplina Recurrente | S/15 | Administración registra/resuelve; Jefe consulta y presenta descargo autorizado. |

## Pendientes concretos de registro y visualización

| Prioridad / propuesta | Tipo | Dónde incorporarlo | Qué falta frente al PDF/código |
| --- | --- | --- | --- |
| 1. Control diario de calidad y cuota | Registro/ingestión y consulta | Dentro de SafetyPay como control de sede | Norte/Sur: 350 mensajes y 175 respuestas; Lince: 300/150; margen 10–15 y candado de calidad. El backend actual de meta cubre 100% y abandono confirmado, y excluye explícitamente cuotas/margen/filtrado. Requiere definir fuente auténtica o captura provisional auditada; no declarar integración Pancake inexistente. |
| 2. Seguimiento de corrección del hallazgo | Registro complementario y consulta | En los tres hallazgos existentes | Hacer explícito quién corrigió, qué se corrigió, cuándo y si sucedió antes de escalar a Pagos/Facturación. Notas puede describirlo, pero el contrato actual no incorpora un estado/fecha estructurados de corrección/escalamiento. No implica reponer Evidencia URL retirada. |
| 3. Detalle de Liderazgo | Visualización | Dashboard → Bono Liderazgo | Por subordinado: elegible/no elegible/pendiente, causa, fecha e importe de su unidad S/30 según regla. Hay motor y página especializada histórica; el acceso directo fue retirado, y el detalle genérico del Dashboard no entrega la lista de integrantes. Validar la integración entre equipo económico y asignaciones vigentes, distinta del helper operativo SQL109. |
| 4. Mis observaciones y descargos | Visualización y registro de respuesta | Dashboard → detalle de penalidad propia | Caso/motivo, reportante, trabajador relacionado, historial/decisión y descargo permitido. Hoy el detalle personal es genérico; la UX de descargos quedó expresamente diferida. Incluir las siete penalidades propias sin añadir siete entradas del menú. |
| 5. Expediente y consecuencias de Caza de Errores | Visualización | Dashboard → Mis Consecuencias / detalle del hallazgo | La tabla básica ya existe y separa comisión/penalidad. Falta abrir el expediente original y entender sus consecuencias, fundamento y decisiones independientes. Respetar ámbito; no exponer toda la ficha económica del ATC al Jefe. |

## Reglas que requieren aceptación, no otra opción

- Atención/Registro Presencial S/0.30 y Atención Calificada S/2 son conceptos distintos. El código ya deriva el primero de una calificación aprobada: comprobar que ambos se expliquen y no se dupliquen al revisar.
- Innovación exige aprobación e implementación; el PDF habla de ganancias directas/reducción real de costos y acumulación hasta S/400 junto con meta. Hay control de acumulado configurado: validar con negocio frecuencia, alcance del tope y comprobación del beneficio, sin inventar una regla nueva al modificar la UI.
- Error Supervisión tiene la condición de doble filtro; Abandono Solidario depende del hecho del personal; Queja Tardía/Omisión exige contexto de queja antigua. No mapear automáticamente todos los hallazgos a la misma penalidad Jefe. La decisión expresa de Administración por consecuencia permanece vigente.
- Las fuentes Pancake y la cuota de efectivización de TikTok aún requieren aceptación/integración. Tener formulario y enlace no acredita medición automática ni cumplimiento económico.

## Evidencia técnica dirigida

- Navegación: `shared/jefatura-route-policy.ts`, `shared/compensacion-destinos.ts` y `shared/compensaciones-navigation.ts`: 13 destinos actuales, tres rutas directas y sin la entrada anterior.
- Responsabilidades: `resumen/jefatura-page.tsx` enumera los 18 conceptos y enlaza los automáticos/penalidades a Resumen.
- Consecuencias: `resumen/dashboard-personal.tsx` contiene tabla básica con concepto/hallazgo/fecha/importe/estado, sin acción de abrir el origen.
- Detalle personal: `bonos-descuentos/bonos-descuentos-page.tsx` distingue tardanza; el resto usa detalle genérico. SQL108 proyecta líneas de Liderazgo pero no devuelve integrantes completos al navegador.
- Liderazgo: `evidencias/liderazgo-page.tsx`, SQL72/85 y contratos económicos correspondientes. SQL109 cambia visibilidad operativa, no certifica por sí solo el cálculo económico de Liderazgo.
- Meta/calidad: SQL70 declara que cuotas de mensajes/respuestas, margen y filtrado no participan en esa política; conserva control de abandono confirmado. Pantalla existente: `evidencias/safetypay-meta-page.tsx`.
- Presencial: SQL63 `f_private_compensacion_jefatura_registro_presencial` deriva una línea por calificación aprobada con tarifa vigente y evita duplicar registros manuales históricos.
- Hallazgos: `incidencias/caza-errores-form.tsx` captura persona, documento, observaciones/tipo, notas y fecha; SQL114 acredita alta/envío/idempotencia, no aceptación integral de corrección/aprobación/liquidación.

Recomendación: conservar los 13 accesos y completar estas funciones dentro de SafetyPay, los tres hallazgos y Dashboard. Si el usuario prefiere un acceso nuevo, el único candidato funcional adicional es Control de Calidad y Cuota Diaria; su ubicación como módulo separado requiere decisión posterior.
