# Flujos de Compensaciones — Jefe de Sede

Abrir **Flujos_Jefe_de_Sede_Compensaciones_v2.drawio** con draw.io / diagrams.net: **Archivo → Abrir desde → Dispositivo**. Son veinte páginas con figuras, actores UML, textos y flechas editables; no son imágenes pegadas. Se conserva el archivo original para comparación.

La versión 2 conecta físicamente cada actor con su primer paso del proceso mediante una línea punteada de su color y punta abierta. Las demás intervenciones conservan el mismo título / color. Esa asociación identifica responsabilidad; no agrega aprobaciones, permisos ni nuevas transiciones económicas.

El archivo contiene las diecisiete rutas asignadas a las cuentas de Jefatura consultadas en desarrollo y tres vistas derivadas de permisos existentes: Centro de Trabajo, Uniforme e Indisciplina. Las cuentas individuales pueden tener menos accesos. La consulta de permisos fue de solo lectura, sin cambiar sesión, accesos, equipo o datos.

## Páginas

1. Centro de Trabajo
2. Dashboard
3. Colaboradores
4. Asistencia
5. Puntualidad y Disciplina
6. Registro de Clientes
7. TikTok Live
8. Calificaciones
9. SafetyPay
10. Referidos
11. Llamadas
12. Tarjetas Erróneas
13. Bono Liderazgo
14. Propuesta de Innovación
15. Reportes de Penalidad
16. Falta de Uniforme Completo
17. Indisciplina Recurrente Activa
18. Auditoría de Pagos · Equipo
19. Evidencias
20. Mis Bonos y Descuentos

## Lectura

El nombre y color de cada caja identifican quién actúa. Flecha continua: recorrido. Discontinua: contexto, fuente o escalamiento indicado. Rombo: decisión. El sistema es un actor automático, distinto de un usuario humano.

Jefe de Sede y Jefe de Tienda se refieren al mismo perfil del proyecto. Su ámbito es su información propia y el **equipo explícito y vigente**, no todos los usuarios de su local. Las revisiones excluyen autor, beneficiario y responsable cuando corresponde. Los casos propios del jefe escalan a Administración; quien registra en Administración tampoco se autoaprueba.

Los resultados económicos del equipo no se suman al ingreso del supervisor. Registrar, confirmar un hecho, habilitar un bono, liquidar y pagar son pasos diferentes. No se otorga al jefe acceso a Sueldos / Cierre global por consultar su resultado.

PDF: sección Jefatura, página 3; cuando se explica la interacción con ATC también se refiere su página 2. Importes PDF son referencias; la configuración y las condiciones vigentes determinan el efecto real. Los pendientes económicos no se consideran cerrados por dibujar un flujo.

## Distinciones importantes

- **SafetyPay:** Jefatura exige 100% de meta y ausencia de descuido confirmado. Un reporte pendiente se revisa antes de anular. No se aplican cuotas de mensajes / respuestas, márgenes ni filtrado. Solicitar Revisión / Resultado son parte de este flujo.
- **Liderazgo:** usa equipo explícito, aporte por miembro y mes fuente informado. Seguimiento diario no es cálculo confirmado ni pago. No se inventa pérdida global de todos los aportes por un solo miembro.
- **Tarjetas:** la configuración consultada no contiene tarifa propia de captura para Jefatura; el flujo documenta su supervisión del equipo, sin crear un bono inexistente.
- **Referidos:** validación inicial de ATC asignado puede corresponder al jefe sin conflicto; casos propios, adicionales y reversas corresponden a Administración.
- **Auditoría:** el nombre transversal del menú es Auditoría de Pagos; Jefatura trabaja con el equipo y el concepto Caza-Errores, no con la bandeja global de Facturación.
- **Uniforme / disciplina:** solo hechos confirmados y cronología mensual; distinguir pérdida del bono y descuento posterior. No duplicar uniforme de una misma persona / día.
- **Alerta Temprana:** el perfil contempla esa ruta, pero no estaba asignada a las cuentas consultadas. No se añade como una opción actualmente disponible; sus interacciones no conceden acceso por sí solas.
- **Pancake:** no existe una fuente auténtica integrada. Un enlace de evidencia no prueba sincronización ni validación automática.

`mapa-y-fuentes.json` conserva el detalle de fuentes y alcance. `permisos-desarrollo.json` contiene únicamente rutas y conteos de cuentas, sin nombres personales ni documentos. La vista previa HTML y los SVG acompañan la lectura; el `.drawio` es autónomo y no los necesita.

Esta documentación se obtuvo mediante lectura de código, planes, avances y permisos. No afirma una nueva revisión DOM con sesión autenticada de Jefatura. No se subió contenido a servicios externos.


## Guía Visual por Actor

Abre `vista-previa.html` y selecciona un actor en el dibujo o en los botones superiores. Sus actividades y flechas de entrada y salida se iluminan; las cajas vecinas mantienen el contexto. **Ver todo** o **Escape** restaura el flujo. Cambiar de página reinicia la selección. También admite teclado (Enter/Espacio).

La guía funciona sin conexión. Mantén el archivo draw.io junto al HTML para utilizar su enlace de descarga. El draw.io conserva la edición de los diagramas; el resaltado interactivo pertenece a la vista HTML.
