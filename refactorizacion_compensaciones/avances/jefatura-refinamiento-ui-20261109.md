# Refinamiento UI de Jefe de Sede — 09/11/2026

## Alcance y permisos

Se recorrieron por DOM los 14 accesos que muestra el Centro de Trabajo del usuario Jefe de Sede (rol 3), sin añadir destinos ni capacidades por el solo rol. Se homologó con ATC usando compensaciones-ui y se mantuvieron las diferencias existentes de sede/equipo, registro por colaborador, consultas y revisión. Sin SQL, cambios de RPC, tarifas, asignaciones o reglas económicas. No se registraron ni aprobaron datos durante la revisión visual.

## Recorridos revisados

| Opción | Resultado |
| --- | --- |
| Dashboard | Conserva resumen propio, minutos de tardanza y detalle; acceso existente a Responsabilidades. Se detecta aviso de datos de liderazgo, señalado abajo. |
| Asistencia | Título sin instrucción de subir archivos para perfiles que no muestran esa acción; conserva KPI y solicitudes del alcance. Popups de edición/corrección y resolución con cabecera/pie compartidos y motivo ampliable. |
| Colaboradores | Reutiliza tabla y ficha compactas ya aprobadas; Jefe conserva consulta sin formulario Nuevo ni edición de ficha. |
| Falta de Uniforme Completo | Captura responsiva, fecha 160 px, reportante/responsable/penalidad con placeholders claros; motivo y acciones se agrupan para evitar una fila de botones aislada. Ayuda de revisión en tooltip. |
| Indisciplina Recurrente Activa | Mismo patrón de captura, conservando concepto fijo, bandejas y evaluación independiente. |
| Registro Nuevo | Reutiliza captura y filtros de ATC; conserva columna Registrado por y alcance autorizado. |
| TikTok Live | Reutiliza captura de cliente y Adjuntar; conserva evidencia y reglas del concepto. |
| Atención Calificada | Conserva Mi Atención / Atención de Mi Sede, enlace/QR y componentes compartidos; detalle de evidencias con título y espacios compactos. |
| SafetyPay | Título único SafetyPay; mantiene bono Jefe 100%, sede y botones de revisión. Popups de solicitud/resultado con marco compartido; solicitud se limita al ancho del formulario y motivo ampliable. |
| Referidos | Captura compartida; detalle/revisión/historial con cabecera/pie compartidos, cuerpo desplazable e historial antes de las acciones. Sin alterar coincidencia ni revisión propia/ajena. |
| Llamadas | Selector Colaborador integrado en la fila de captura, con Para mí y elección autorizada por el contexto. Elimina explicación repetida; mantiene advertencia real cuando falta ficha y todas las validaciones. |
| Tarjetas Erróneas | Reutiliza captura compacta, evidencia y estados; detalle e imagen con títulos pequeños y acciones existentes. |
| Propuesta de Innovación | Captura compartida; diálogos de detalle/edición/envío/eliminación con cabecera/pie comunes y descripción ampliable. Conserva implementación y revisión independiente. |
| Auditoría de Pagos | Título coincide con el acceso del menú; conserva AUDITORIA_ACTIVA y bandeja Enviados, sin cambiar tipos ni autorizaciones. Captura y detalle homologados como Incidencias. |

Centro de Trabajo conserva la búsqueda y las descripciones útiles de cada tarea; elimina únicamente el subtítulo general redundante. Responsabilidades de Sede conserva conceptos y enlaces autorizados y muestra la sede como pill, sin subtítulo ni texto de orientación dentro de los filtros.

## Evidencia y comprobaciones

- tmp/jefatura-dom-antes-20261109.json: captura inicial de los 14 accesos (puede incluir estados de carga).
- tmp/jefatura-dom-despues-20261109.json: DOM posterior tras esperar la carga de tabla; 14 rutas a 768 px.
- tmp/jefatura-responsive-20261109.json: comprobación por ruta a 768 y 390 px, sin controles fuera del área de contenido. Se excluyen tablas (desplazamiento interno) y entradas ocultas de React Aria.
- Se abrió Editar Asistencia con un registro real y se canceló sin modificar campos. Se abrió Solicitar Revisión del Bono con motivo vacío: Solicitar permanece deshabilitado. Los demás diálogos con datos vacíos se verifican con las pruebas existentes; no se crean expedientes de prueba en la aplicación.
- 231 pruebas existentes aprobadas en 16 archivos: guard/política de Jefatura, responsabilidades, colaboradores, Centro de Trabajo, asistencia/correcciones, incidencias/revisión administrativa, SafetyPay/revisión, llamadas, calificaciones, innovación y referidos. Las pruebas se ejecutaron en grupos; el resultado final reemplaza las ejecuciones anteriores de los mismos archivos. Reportes en tmp/jefatura-ui-verificacion-final-20261109.json y tmp/jefatura-ui-asistencia-tests-20261109.json.
- npm run build correcto; aviso habitual de tamaño del bundle. No se añadieron pruebas que solo repitan clases CSS.
- Capturas de revisión: tmp/jefatura-reporte-refinado-20261109.png y tmp/jefatura-revision-safetypay-20261109.png.

## Hallazgo de datos fuera del cambio visual

El Dashboard devuelve: «No hay ATC asignados a la sede del jefe al cierre del mes evaluado». Se mantiene visible; no se ajustaron asignaciones, meses de evaluación ni cálculo de liderazgo para ocultarlo. Requiere revisar los datos y la regla temporal del concepto en una tarea específica, no modificar el frontend para inventar resultados.
