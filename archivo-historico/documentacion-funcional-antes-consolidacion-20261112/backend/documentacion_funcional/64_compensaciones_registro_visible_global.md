# Formularios de registro visibles en Compensaciones

Fecha: 19/10/2026, America/Lima. Decisión del usuario: el formulario principal de registro debe permanecer en la página, sin un botón que abra un pop-up. Extiende el cambio de Llamadas al conjunto del módulo.

## Pantallas adaptadas

| Pantalla | Registro permanente |
|---|---|
| Atenciones | Búsqueda por DNI/código y selección de operación pagada. Solo cuando el contexto habilita registrar. |
| Llamadas | DNI y nombre, ya adaptada en la intervención anterior. |
| Referidos | Identidad, monto, banco y notas. Mismos permisos y validaciones. |
| Tarjetas erróneas | Formulario especializado, sin botón Nueva tarjeta. |
| Meta SafetyPay de ATC | Formulario operativo con comunidades, documento, monto y depósito; sin alterar Operaciones/Interbank. |
| Ideas de mejora, TikTok y evidencias manuales | Formulario inline del tipo autorizado. TikTok conserva búsqueda de operación y adjunto. |
| Todos los registros | Alta general permanente solo para quien ya tenía permiso; ATC conserva consulta propia sin alta genérica. |
| Colaboradores | Alta inline para perfiles con capacidad de crear. Mi ficha de ATC continúa solo lectura. La edición mantiene su diálogo. |
| Incidencias | Formulario inline para los perfiles autorizados. ATC continúa bloqueado según decisión 63. |
| Configuración | Nueva meta inline cuando existe configuración editable; no habilita edición automáticamente. |
| Cierres | Nuevo ajuste inline cuando existe período abierto y acceso a ajustes. No confirma cierre ni aprueba ajustes automáticamente. |
| Asistencia | Importador inline para los perfiles que ya podían cargar archivos. ATC no recibe importación. Conserva validación y confirmación explícita. |

No se añaden formularios a reconocimientos automáticos, puntualidad o sueldos de consulta. Detalles, visor de imágenes, edición de filas, correcciones asociadas a una jornada, revisión, liberación, reversión y confirmaciones conservan sus superficies independientes. Las altas contextuales de cuentas/asignaciones dentro de la ficha no son un formulario principal de página y no se cambian.

## Comportamiento

- Registro visible desde la entrada a la ruta; permisos/contexto siguen controlando su disponibilidad.
- Al guardar, reinicio del formulario y actualización de la tabla. No se cierra la sección. Atenciones descarta candidatos y respuestas de búsqueda antiguas después de guardar.
- Ante error, los formularios conservan los datos para reintentar; las protecciones de guardado de cada flujo permanecen.
- Ningún cambio SQL, RPC, tarifa, permiso, dato existente o despliegue de producción en esta tarea.

## Verificación

- `archivo-historico/outputs/compensaciones-registro-visible-2026-10-19/pruebas.json`: 66 pruebas correctas, 8 archivos.
- `archivo-historico/outputs/compensaciones-registro-visible-2026-10-19/regresion.json`: 56 pruebas correctas, 6 archivos adicionales (Llamadas, Tarjetas, formulario de evidencias ATC, ficha, asistencia y etiquetas de carga).
- `npm run build`: correcto; aviso existente sobre tamaño de chunks.
- DOM real con la sesión de Ivonne en Atenciones, Referidos, Tarjetas, SafetyPay, Ideas y TikTok: formularios presentes sin abrir diálogos; no se guardaron registros ni se subieron archivos. Capturas y DOM en la misma carpeta de outputs.
- Las pantallas administrativas se verificaron con pruebas de componentes; no se registraron colaboradores, metas, incidencias, ajustes ni cargas reales para probar el cambio.

Las vulnerabilidades de autorización de usuarios/permisos documentadas en la auditoría anterior siguen siendo un pendiente independiente; esta mejora visual no las corrige ni declara segura la plataforma completa.
