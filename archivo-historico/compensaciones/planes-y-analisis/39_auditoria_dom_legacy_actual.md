# Auditoría DOM del legacy frente a Compensaciones

Fecha: 7 de octubre de 2026. Inspección directa de `https://registros-atk.vercel.app/` y `http://localhost:5173`.

## Alcance y seguridad

- Producción: sesión ya iniciada de administrador general. Solo navegación por menús, lectura del DOM, capturas y desplazamiento por teclado.
- No se rellenaron formularios, guardaron parámetros, crearon registros, aprobaron/rechazaron solicitudes, marcaron pagos ni ejecutaron cierres. Tampoco se importaron o exportaron archivos.
- Desarrollo: sesión existente, consultas de pantallas y mes ficticio ya preparado. No se crearon datos ni se cambiaron permisos.
- Esta auditoría no modifica código ni SQL y no constituye aceptación funcional o conciliación financiera.
- El DOM permite verificar textos, campos, columnas, filtros y acciones ofrecidas. No demuestra fórmulas internas, permisos de otros perfiles, atomicidad ni comportamiento tras guardar.
- Las cantidades productivas son variables: hubo actividad de otros usuarios durante la revisión. No deben convertirse en resultados esperados de tests.

## Conclusión

La separación de menús y el registro simple de Llamadas mejoraron la familiaridad, pero no todas las pantallas son equivalentes al legacy. Hay brechas de tarea y contenido, no solo de estilo. No corresponde afirmar que se terminó el clonado ni asignar un porcentaje funcional a partir de esta lectura.

Configuración, fichas de colaboradores, asistencia, sueldos, cierre y reportes tienen estructuras reconocibles. Las prioridades pendientes son Tarjetas erróneas, Calificaciones, Referidos y el alcance real de Todos los registros.

## Matriz de contraste

| Pantalla legacy | Observación directa en producción | Desarrollo / situación comprobada | Brecha y prioridad |
| --- | --- | --- | --- |
| Llamadas | Tres indicadores; DNI y nombre; Guardar llamada; tabla cliente/DNI/registrador/fecha/comisión/estado; aprobar y rechazar por fila | Mismo formulario de dos campos y tres indicadores; columnas principales equivalentes | Falta filtro rápido Hoy/Semana/Mes y fecha de aprobación visible. P2 |
| Tarjetas erróneas | DNI, nombre, fecha detectada, tipo fijo Tarjeta de terceros, notas y Guardar tarjeta | Fecha/hora, beneficiario, cliente relacionado, sustento desplegable, Guardar borrador y Guardar y enviar; indicador Borradores | Sigue usando captura genérica, más compleja. Simplificar con identidad automática y una acción pendiente. P1 |
| Calificaciones | Respuestas del formulario conectadas por asesor/sede; requisitos de validez; ranking; distribución de estrellas; filtros por equipo/estrellas/estado/período/mes | Vista por categoría con Borradores/Pendientes/Aprobadas/Rechazadas; búsqueda, estado y rango de fechas; tabla de estrellas | No aparecen ranking, distribución ni configuración de validez equivalentes. Verificar origen de respuestas antes de proponer captura manual. P1 |
| Referidos | Alta con nombre, DNI, monto efectivizado, banco, notas y comisión prevista; múltiples efectivizaciones; validación/rechazo | Explica expresamente que solo consulta evidencias vinculadas a operaciones, sin comisión manual | Flujo distinto, no simple diferencia visual. Diseñar alta y seguimiento vinculados al módulo de operaciones sin duplicar comisiones. P1 |
| Todos los Registros | Vista global de clientes: registros y operaciones, modalidad, antigüedad/estado, aprobación, plataforma, atención y notas | `/compensaciones/evidencias` se titula Todos los registros, pero presenta actividades de bonos/comisiones | Mismo nombre, distinto universo. Resolver acceso a registros/operaciones existentes; no disfrazar evidencias como registro global. P1 |
| Reportes de penalidad | Menú propio; recibidos/enviados/nuevo/historial; filtro por sede, trabajador, estado, período y mes | En `/compensaciones/incidencias`, opción interior Reportes de penalidad, junto a Todas y Auditoría | La tarea existe agrupada, pero todavía exige pasos y filtros distintos. P2 |
| Auditoría de pagos | Menú propio; asesor, error, reportante, jefa responsable, estado, fecha; importe de bono y descuento explicados | Comparte pantalla y navegación interior con incidencias | Mantener bandeja específica reconocible y responsabilidad visible. No inferir ausencia de backend por estar agrupada. P2 |
| Asistencia | Archivo/importación, horario/tolerancia, Resumen/Historial, solicitudes pendientes y tabla diaria | Cabecera de archivo/horarios, indicadores, tabla diaria, importación y correcciones | Base reconocible. Comparar visibilidad y ubicación de solicitudes/Historial y filtros; no se ejecutaron correcciones. P2 |
| Colaboradores | Tarjetas con información laboral, compensación, jornada, cuentas y acciones laborales | Tarjetas pobladas de colaboradores ficticios con grupos equivalentes | Patrón cercano. Filtro local por sede/cargo frente a área/personal del legacy; formularios de edición no auditados aquí. P2 |
| Sueldos | Mes abierto/cerrado; separación sueldo/comisiones; días pagables, tardanzas, penalidades, horas extra, cargo/jornada, detalle | Mes ficticio poblado, sueldo/bonos/comisiones/descuentos/total/pagado/saldo/estado y detalle | La tabla principal prioriza contabilidad y no muestra todos los indicadores laborales del legacy. Los valores de ambos entornos no son comparables. P2 |
| Cierre mensual | Pendientes, pagos separados, resumen de dinero y detalle congelable | Pendientes, resumen aprobado, detalle actual, historial y ajustes | Estructura cercana con reglas y estados propios. Verificar terminología, separación de pagos y ubicación del histórico; no se cerró ningún mes. P2 |
| Archivo mensual | Carga de JSON archivado para consulta fuera del flujo diario | Cierres ofrece Historial de cierres; no se inspeccionó un cargador equivalente de JSON | Historial en base de datos no equivale automáticamente a importar archivos legacy. Definir compatibilidad de consulta/migración. P2 |
| Administración | Pagos, bonos de jefatura/SafetyPay, tarjetas comerciales, metas, cargos, penalidades, contraseña y Guardar parámetros | Pagos, bonos, metas, cargos, horarios, penalidades por cargo y guardado; sin selector visible de versiones | Organización familiar, pero los bonos visibles no coinciden uno a uno y no hay bloque equivalente de tarjetas comerciales en esta pantalla. P1 para mapeo, P2 para presentación |
| Reportes | General/por colaborador, mes, sede, PDF, indicadores operativos, distribución y productividad por sede/colaborador | Mes ficticio, tipo/sede/formato, resumen financiero y operativo, tablas y exportación disponible | Patrón reconocible; conciliar definiciones y presentación, no copiar importes productivos. No se descargó PDF en esta auditoría. P2 |
| Alertas | Menú propio; pendientes por actividad, clientes en día 6, expirados y duplicados | No se inspeccionó una pantalla local equivalente independiente | Resolver equivalencia y accesos a tareas; no confundir alertas con incidencias disciplinarias. P2 |
| Grupos por DNI | Nombre, jefe y miembros; declara que no cambia roles/sueldos/historial | No se inspeccionó una pantalla local equivalente | Comprobar cobertura con estructuras existentes antes de crear otra administración. P2 |
| Historial de cambios | Auditoría transversal: fecha, usuario, módulo, acción, detalle, sede | No se inspeccionó una vista transversal equivalente | Historial por entidad no prueba equivalencia con esta consulta global. P2 |
| Tarjetas comerciales | Registro comercial contable con empresa/POS/cliente/monto/banco/comisión/depósito y exportación | No se auditó Operaciones POS/Link en esta sesión | Mapear a operaciones existentes, no duplicar el formulario dentro de bonos. P3 |
| SafetyPay | Metas por sede, auditoría de Excel, códigos CMR/IBK/IO, registro y ranking | Integración propuesta con operaciones; no implementada o validada en esta auditoría | Se mantiene para el final por instrucción del usuario. P3 |

P1: desajuste principal de tarea o contenido. P2: familiaridad, navegación o cobertura por comprobar. P3: integración posterior / fuera del ajuste inmediato.

## Hallazgos que cambian el trabajo pendiente

### 1. Llamadas: formulario resuelto, contexto de cuenta pendiente

El DOM local ya muestra únicamente DNI, nombre y Guardar llamada. En la sesión local utilizada, el guardado está deshabilitado porque el usuario no tiene colaborador activo asociado. No es un campo adicional que deba pedir el formulario: es una condición de vinculación de la cuenta que debe resolverse administrativamente para probar ese perfil.

No se modificó esa vinculación. Tampoco se validaron aprobación/rechazo con filas locales en esta auditoría porque la lista del período estaba vacía.

### 2. Tarjetas erróneas: aún requiere adaptación específica

El formulario cargado en desarrollo conserva beneficiario, fecha/hora y borrador/envío. En el legacy basta capturar cliente, fecha de detección y notas; el tipo es fijo. La propuesta de implementación debe conservar permisos y revisión, pero resolver registrador/beneficiario en servidor para el registro ordinario, sin delegación implícita a cualquier colaborador.

### 3. Calificaciones: no es solo otra evidencia manual

La pantalla productiva se describe como conectada al formulario y muestra referencias a hojas por asesor en las filas. Esto es evidencia visual de un origen externo, no una prueba del mecanismo de sincronización. Hay que documentar fuente, atribución y deduplicación antes de añadir otro formulario de creación.

La validez permite exigir DNI, comentario y asesor. El texto productivo indica pago para 4 o 5 estrellas. El DOM no prueba por sí solo todos los casos del cálculo.

### 4. Referidos: conservar sencillez sin duplicar operaciones

El legacy informa comisión del 0.4% del monto efectivizado y excluye pago de tarjeta, tarjetas comerciales y clientes con comisión distinta del 1%. También ofrece agregar efectivizaciones al referido. Son reglas e interacciones visibles; sus restricciones efectivas no se probaron.

En desarrollo la consulta de evidencias vinculadas no sustituye el alta/seguimiento que el usuario reconoce. La solución debe enlazar al referido y sus operaciones reales, mantener trazabilidad y evitar pagar dos veces la misma efectivización.

### 5. Configuración: mapear conceptos, no trasladar valores a ciegas

Las tarifas principales coinciden en denominación general. Sin embargo, producción muestra bonos por aprobar calificación, validar operación y aprobar penalidad, mínimo compartido, bolsa compartida y bono jefe al 100%. Desarrollo muestra entre sus bonos innovación, meta de sede, atención/registro presencial y liderazgo. Esta observación no demuestra que falten reglas backend, pero sí que la configuración visible no explica las mismas tareas.

Las metas actuales de producción han cambiado respecto a las capturas históricas. No se copiaron importes a desarrollo. Una futura migración debe distinguir catálogo de parámetros, valores vigentes y datos de prueba.

### 6. Finanzas: no certificar equivalencia por parecido

El DOM productivo de Sueldos, Cierre y Reportes presenta totales con etiquetas parecidas, pero distintos importes y bases visibles. No se determinó aquí si se debe al alcance de colaboradores, componentes, filtros, actualización o una inconsistencia legacy. No se debe replicar una fórmula suponiendo que esas etiquetas garantizan la misma base.

## Menú reconocido y menú actual

El legacy separa Personal, Operaciones, Control y Sistema. La aplicación actual sí ofrece accesos de Calificaciones, Llamadas, Tarjetas erróneas y Referidos, pero mantiene Penalidades/Auditoría dentro de Incidencias y el histórico dentro de Cierres. “Otros bonos” es una extensión local, no un equivalente directo del menú productivo observado.

Recomendación: mantener permisos existentes y presentar accesos por tarea. El menú debe conducir al flujo correcto; agregar nombres legacy sobre una consulta distinta no cierra la brecha.

## Evidencia visual y scroll

Capturas del mismo navegador y tamaño observado, 710 × 668 px:

- [Legacy: Llamadas](../archivo-historico/refactorizacion_compensaciones/capturas/auditoria-legacy-2026-10-07/legacy-llamadas.jpg)
- [Local: Llamadas](../archivo-historico/refactorizacion_compensaciones/capturas/auditoria-legacy-2026-10-07/local-llamadas.jpg)
- [Legacy: Tarjetas erróneas](../archivo-historico/refactorizacion_compensaciones/capturas/auditoria-legacy-2026-10-07/legacy-tarjetas.jpg)
- [Local: Tarjetas erróneas](../archivo-historico/refactorizacion_compensaciones/capturas/auditoria-legacy-2026-10-07/local-tarjetas.jpg)

Se comprobó desplazamiento vertical real en el contenedor `main` de Llamadas, hasta su final: posición aproximada 1090 px, con paginación visible. El documento exterior no era el contenedor desplazable. En Administración se identificó `main` con contenido vertical y horizontal mayor que su área visible.

No se da por validado el scroll horizontal completo, el diseño de escritorio ancho, el móvil de 390 px ni los modales de edición. La lectura del DOM sí incluyó encabezados y campos fuera del primer pliegue. No se abrieron modales de modificación para no introducir riesgo en producción.

Las capturas productivas pueden contener información interna: mantenerlas en el expediente autorizado y no publicarlas como muestras comerciales.

## Siguiente implementación propuesta

1. Adaptar Tarjetas erróneas como formulario específico y registro pendiente en una sola acción, con contexto seguro en backend.
2. Mapear Calificaciones: fuente, requisitos de validez, filtros, ranking y distribución.
3. Recuperar el alta/seguimiento de Referidos conectado a operaciones, sin duplicar comisiones.
4. Resolver Todos los registros como vista de registros/operaciones o renombrar la vista de evidencias hasta disponer del equivalente.
5. Exponer Penalidades y Auditoría como accesos directos, conservar bandejas y simplificar filtros.
6. Afinar tablas financieras, parámetros visibles y consultas históricas; documentar diferencias intencionales.
7. Verificar formularios, filas pobladas y scroll en desarrollo, a escritorio y móvil, con datos ficticios autorizados.
8. Integrar SafetyPay al final, reutilizando el registro operativo existente.

No se ejecuta esta implementación en la presente auditoría: la solicitud actual autoriza visualizar y comparar, no modificar el sistema productivo ni ampliar los cambios locales de aplicación.
