# Flujos de Compensaciones — Atención al Cliente

Archivo actualizado: **Flujos_ATC_Compensaciones_v2.drawio**. Contiene once páginas independientes y editables. Abrir con draw.io / diagrams.net mediante **Archivo → Abrir desde → Dispositivo**. Cada figura, actor, texto y conector puede editarse; no son capturas pegadas. El archivo original se conserva para comparación.

En la versión 2 cada actor tiene una conexión real hacia su primer paso del flujo. La línea punteada de su color y punta abierta expresa participación, no una nueva secuencia ni aprobación. Las flechas grises mantienen el proceso original. Las otras tareas de ese actor conservan el mismo nombre y color; no se añaden líneas largas a cada caja que dificulten leer el recorrido.

1. Centro de Trabajo
2. Dashboard
3. Asistencia
4. Registro de Clientes
5. TikTok Live
6. Calificaciones
7. SafetyPay
8. Referidos
9. Llamadas
10. Tarjetas Erróneas
11. Propuesta de Innovación

Centro de Trabajo y Dashboard comparten el mismo permiso, pero son dos vistas distintas. Los diez destinos canónicos se contrastaron con `atc-route-policy.ts`. Los accesos de cada cuenta dependen además de sus permisos asignados.

Cada caja indica el actor responsable y conserva su color. Los actores UML de la cabecera permiten reconocer a ATC, Sistema, Jefatura, Administración, Cliente y las áreas operativas que intervienen. Flecha continua: recorrido; discontinua: fuente, consulta, contexto o escalamiento indicado. Los rombos representan decisiones.

El PDF de ATC (página 2) se referencia en cada página. Los importes se mencionan como referencia conceptual; no sustituyen la configuración vigente. Las confirmaciones posteriores y la implementación actual prevalecen frente a planes históricos. Las fuentes concretas están en `mapa-y-fuentes.json`.

No se crean páginas de registro para que ATC sancione a terceros. Uniforme, indisciplina, errores y otros efectos personales se explican en Dashboard / Asistencia junto con la interacción de sus responsables. Mis Bonos y Descuentos y antiguos enlaces de Puntualidad remiten al Dashboard, no a opciones ATC adicionales.

No se afirma integración real de Pancake. Un enlace aportado como evidencia no es importación automática. Registrar, aprobar, habilitar una comisión, liquidar y pagar son pasos distintos. Jefatura solo actúa en su equipo y con permiso; los conflictos o la autoaprobación requieren otro revisor autorizado.

`vista-previa.html` y los SVG son acompañantes de lectura local. El `.drawio` es autónomo y no necesita esos archivos para abrirse. No se subió el contenido a servicios externos ni se cambió la aplicación o sus datos para elaborar esta documentación.


## Guía Visual por Actor

Abre `vista-previa.html` y selecciona un actor en el dibujo o en los botones superiores. Sus actividades y flechas de entrada y salida se iluminan; las cajas vecinas mantienen el contexto. **Ver todo** o **Escape** restaura el flujo. Cambiar de página reinicia la selección. También admite teclado (Enter/Espacio).

La guía funciona sin conexión. Mantén el archivo draw.io junto al HTML para utilizar su enlace de descarga. El draw.io conserva la edición de los diagramas; el resaltado interactivo pertenece a la vista HTML.
