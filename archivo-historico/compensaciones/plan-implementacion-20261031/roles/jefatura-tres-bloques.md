# Jefatura: Tres Bloques de Implementación

Actualizado: 02/11/2026. El estado de desarrollo no acredita despliegue en producción.

| Bloque | Opciones | Estado |
| --- | --- | --- |
| 1. Mi Equipo y Asistencia | Centro de Trabajo, Colaboradores, Asistencia, Falta de Uniforme Completo, Indisciplina Recurrente Activa | Implementado e instalado en desarrollo; ver evidencias y límites abajo |
| 2. Supervisión Comercial | Registro de Clientes, Calificaciones, Referidos, Llamadas, Tarjetas Erróneas, SafetyPay | Implementado e instalado en desarrollo; revisión visual pendiente |
| 3. Bonos y Resultados Propios | Dashboard, Liderazgo, Meta SafetyPay, Propuesta de Innovación, TikTok Live | Implementado e instalado en desarrollo; revisión visual y precisiones económicas pendientes |

## Bloque 1

- Centro y sidebar presentan accesos específicos a Uniforme e Indisciplina, derivados del permiso real de Incidencias. Son vistas del expediente común, sin nuevas tablas ni permisos bancarios. Facturación/ATC no reciben esas tareas de supervisión.
- Colaboradores consulta por fecha de referencia, conserva DNI separado, muestra vigencia laboral y no concede creación/edición administrativa a Jefatura. Consulta la ficha propia y los miembros explícitamente asignados.
- El servidor verifica `tb_compensacion_equipo_liderazgo` por fecha del hecho, vigencia laboral y cargo; pertenecer a la misma sede no basta. Una asignación posterior evita recuperar indebidamente una relación anterior. No se pobló el equipo por inferencia ni se cambiaron datos reales de colaboradores.
- Asistencia aplica el mismo equipo a filas, agregados, solicitudes y validación de la resolución. Una solicitud del colaborador puede revisarla su jefe; una solicitud creada por el propio jefe requiere otro revisor autorizado. Los casos propios del jefe corresponden a Administración.
- Uniforme/Indisciplina fijan el concepto, seleccionan responsable/tarifa vigente y conservan motivo y evidencia. Guardar envía a revisión; Borrador no aprueba. El estado económico sigue separado.
- Registro/envío de esas dos opciones es atómico e idempotente por usuario y clave. Una repetición conserva ID y revisión; reutilizar la clave con contenido diferente se rechaza. El registrador no puede autoaprobar ni modificar un borrador ajeno.

## Bloque 2

Ver [evidencia de Supervisión Comercial](../../avances/jefatura-orquestacion-2-20261102.md).

SQL84 aplica el equipo vigente a consultas, indicadores, selectores y revisión comercial. Registro de Clientes comparte motor con ATC y distingue al registrador; sus importes no son ingresos del supervisor. Se corrigió el enlace automático de SafetyPay para Jefatura y se mantuvo la meta conjunta de sede.

Referidos permite la validación inicial de un miembro ATC sin conflicto, con operación elegible y sustento de conversación. Evidencia y decisión son atómicas. Adicionales y reversas conservan control administrativo; la integración Pancake y las precisiones económicas pendientes no se inventaron.

Los propios y los registros creados por el jefe requieren otro revisor. No se asignaron equipos por sede, tarifas nuevas, permisos bancarios ni pagos.

## Bloque 3

Ver [evidencia de Bonos y Resultados Propios](../../avances/jefatura-orquestacion-3-20261102.md).

El Dashboard presenta resultados propios y conserva responsabilidades en una vista separada. SQL85 unifica Liderazgo con el equipo explícito, conserva el mes fuente del motor confirmado y mantiene el seguimiento diario provisional con persona/causa. Innovación propia usa registro atómico con la misma clave ante reintentos. TikTok protege filas, agregados y capturas por membresía; conserva la conversión de siete días y la evidencia al alta, sin cuota manual.

Se verificó el flujo de solicitud/resultado de Meta SafetyPay y el bloqueo de autoaprobación. Se conservaron condiciones y tarifas vigentes, sin nuevas asignaciones reales, liquidaciones ni pagos. Los tres bloques tienen implementación de desarrollo; eso no declara cerradas las decisiones económicas ni la revisión visual.

## Validación por Ambiente

Ver [evidencia del bloque](../../avances/jefatura-orquestacion-1-20261102.md).

Se instalaron SQL82/83 (bloque 1), SQL84 (bloque 2) y SQL85 (bloque 3) en desarrollo. No hay despliegue en producción. Las pruebas de datos se revierten antes de instalar las funciones.

Administración debe confirmar las asignaciones reales y sus fechas mediante el flujo administrativo autorizado. La ausencia de relación no se sustituye por todos los usuarios de la sede.

Continúan pendientes las precisiones económicas del plan del rol: primer hecho, recurrencia, orden temporal y uniforme remoto. Esta entrega registra hechos pendientes sin crear una nueva política de descuento. No declara revisadas ni sustituye las políticas históricas de liquidación de SQL65. Revisarlas y contrastarlas antes de cerrar la aprobación económica/producción.

La revisión visual autenticada, teclado, móvil y ambos temas queda pendiente: la herramienta del navegador devuelve `browser.user is unavailable`. Las pruebas de componentes/RPC no se presentan como revisión por DOM.
