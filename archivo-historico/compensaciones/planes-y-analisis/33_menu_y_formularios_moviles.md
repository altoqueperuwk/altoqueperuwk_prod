# Bloque 18 — Menú y formularios móviles

## Alcance y resultado

Revisión de desarrollo en el marco de `preview/movil.html`: aplicación real, sesión existente y viewport interno de 390 × 844 px. No es una simulación de componentes ni una certificación de dispositivo físico, pantalla táctil o teclado virtual.

Se comprobó abrir el menú, desplazar su contenido hasta Compensaciones y navegar a Incidencias. El menú se cerró al navegar. Las nueve opciones están presentes en el árbol de accesibilidad. El fallo anterior al pulsar la cabecera correspondía a la posición del documento exterior, no a un botón ausente en la aplicación.

Evidencias: [menú abierto](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/menu-abierto.png), [Compensaciones tras desplazar el menú](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/menu-compensaciones.png).

## Formularios revisados

| Formulario | Resultado | Evidencia |
|---|---|---|
| Nuevo colaborador | Modal de 366 × 796 px; cuerpo con scroll independiente y acciones visibles | [Captura](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/colaborador-nuevo.png) |
| Editar colaborador | Ficha ficticia poblada; modal de 366 × 796 px, cuerpo desplazable | [Captura](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/colaborador-editar.png) |
| Cambiar cargo y horario | Valores actuales poblados; 366 × 684 px | [Captura](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/colaborador-asignacion.png) |
| Nueva cuenta de pago | 366 × 750 px; selector de banco en español, acciones visibles | [Captura](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/colaborador-cuenta.png) |
| Importar asistencia | Aproximadamente 366 × 330 px; no se seleccionó archivo; confirmar permanece deshabilitado | [Captura](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/asistencia-importacion-corregida.png) |
| Solicitar corrección | Fila ficticia poblada; aproximadamente 366 × 654 px | [Captura](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/asistencia-correccion-corregida.png) |
| Nueva meta mensual | Aproximadamente 366 × 448 px; no se guardó una meta | [Captura](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/configuracion-meta.png) |
| Nuevo reporte de incidencia | Formulario en la página, no modal. Recorrido por teclado hasta campos y acciones finales; no se envió ni guardó | [Inicio](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/incidencia-formulario-inicio.png), [Final](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/incidencia-formulario-final.png) |

Las medidas se conservan en [formularios-dom.json](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-18/formularios-dom.json). Las pequeñas diferencias subpíxel durante animaciones no representan un desbordamiento horizontal. Los elementos ocultos de accesibilidad de 1 px no se consideran áreas de scroll visibles.

Evidencias y detalle de Sueldos ya se habían revisado en el bloque 17. Preparar un nuevo mes se abrió sin ejecutar la creación; su captura inicial no certifica por sí sola todo el formulario. No se declara cobertura completa de todos los estados de todos los formularios.

## Cambios de esta pasada

- Asistencia: importación muestra «Elegir archivo» en vez de texto inglés. Las etiquetas de estado usan mayúscula inicial; los valores enviados al backend no cambian. El botón de cierre tiene nombre accesible «Cerrar».
- Colaboradores: el selector vacío de banco muestra «Selecciona un banco».
- El componente compartido de carga acepta etiquetas opcionales. Sus valores predeterminados se mantienen para otros módulos; solo Compensaciones proporciona los textos españoles.
- No se modificaron SQL, fórmulas, permisos, configuración guardada ni datos del backend en esta pasada.

## Verificación ligera

- `npx vitest run src/features/compensaciones`: 25 archivos, 144 pruebas aprobadas, incluidas dos nuevas pruebas de las etiquetas de carga y sus valores predeterminados.
- `npx tsc -b --pretty false`: termina sin errores después de los ajustes.
- No se ejecutó `npm run build`.
- Ningún formulario fue guardado. No se importaron archivos ni se aprobaron, pagaron o cerraron liquidaciones. Abrir una ventana no certifica su escritura RPC.

## Conciliación y condiciones de cierre

Actualización posterior: por autorización del usuario, [bloque 19](34_conciliacion_inferida_beta.md) completa este punto con datos inferidos. El requisito de un mes real descrito abajo se conserva como antecedente y para una futura conciliación productiva, no como bloqueo de la beta.

Se volvió a ejecutar la conciliación de solo lectura en desarrollo: 19 comprobaciones aprobadas; un único periodo ficticio, tres liquidaciones, total S/ 5,250.00, pagado S/ 0.00 y pendiente S/ 5,250.00. No hay periodos reales disponibles. [Resultado](ejecuciones/FINANZAS-CONCILIACION-2026-10-06T04-19-27-591Z/resultado.json).

Para certificar una nómina real falta un mes coherente de operaciones atribuidas a usuarios, asistencia, cargos/horarios, metas, incidencias y pagos, junto con la nómina o reporte legacy del mismo mes como referencia independiente. Puede ser una copia controlada y anonimizada en desarrollo; no requiere dar acceso de escritura a producción. No se sustituye esta información por inferencias ni por datos ficticios.

También quedan fuera de esta revisión: decisiones sobre incidencias/solicitudes pendientes sin filas disponibles, ajustes y pagos de un cierre real, pruebas de escritura y prueba en teléfono físico con teclado virtual. Estos límites impiden declarar aceptación funcional integral, aunque los formularios anteriores sean utilizables a 390 px.
