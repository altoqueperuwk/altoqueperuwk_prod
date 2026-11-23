# 04 · Verificación de Filtros y Formularios

17/11/2026. El usuario aprobó consultar por mes en la interfaz y retirar las opciones de historial completo.

## Implementación

- `CompensacionFiltros` reutiliza el panel de dos capas y ofrece slots de texto, estado, fechas, periodo y acciones. Se adoptó en 22 paneles; los filtros y permisos específicos permanecen en cada pantalla.
- Los 30 selectores mensuales de Compensaciones deshabilitan «Todos los meses»; los filtros muestran «Periodo». Se retiraron los controles explícitos de historial completo en Hallazgos, Referidos y Calificaciones. El rango completo de Llamadas conserva el mes seleccionado y se presenta como «Mes completo».
- Placeholders concretos y opción inicial «Todos los estados». La búsqueda existente se conserva y se añadió aplicación diferida de 350 ms en Asistencia, Incidencias, Incidencias del Equipo, Sueldos, Marketing y Auditoría de Facturación. Limpiar cancela el envío pendiente; Actualizar conserva su función inmediata. Las búsquedas para adjuntar operaciones mantienen su flujo de registro.
- `oracionValidacion` reúne los problemas en una oración; `soloDigitos` recibe del formulario la longitud ya autorizada. Se agruparon 16 bloques de validación sin cambiar sus condiciones. Llamadas, Referidos, Hallazgos y Colaboradores marcan campos después del primer intento y restablecen ese estado al cancelar o guardar.
- No se modificaron servicios, reglas económicas, permisos ni SQL. Se contrastó el patrón de nombre parcial/documento exacto con SQL 127; esta lectura no constituye una búsqueda comprobada contra datos reales de desarrollo. Las capacidades históricas del servidor permanecen disponibles para sus consumidores existentes.

## Verificación

- Tipos de raíz y aplicación sin errores; Prettier aplicado conservando finales de línea originales.
- La ejecución amplia inicial obtuvo 1752 pruebas correctas, siete expectativas antiguas fallidas y 14 integraciones omitidas. Tras actualizar esas expectativas: 647 correctas, cero fallos y una integración omitida; otras 78 pruebas de flujos correctas.
- Las nuevas pruebas comprueban que solo se consulta el último texto escrito y que Limpiar cancela una consulta pendiente. La primera ejecución de esa ampliación afectó dos pruebas posteriores mediante temporizadores simulados; se retiró esa simulación para usar el temporizador real del formulario. Repetición definitiva de las seis áreas afectadas y componentes: 283 correctas, cero fallos y cuatro integraciones omitidas. Conteos registrados en `verificacion/04-pruebas.json`.
- Navegador, sesión de Jefe de Sede: Llamadas sin opción «Todos los meses»; antes de guardar, cero campos inválidos. Guardar vacío muestra una oración y marca DNI/Nombre; Cancelar vuelve a cero campos inválidos. No se creó ningún registro ni se hicieron aprobaciones o pagos.
- Composición revisada a 1280 y 1024 px, sin desborde horizontal de página. La consola de esta pantalla no se inspeccionó en esta comprobación. La revisión de todos los formularios, temas y perfiles queda para el paso 06.
- Los 225 archivos protegidos de Operaciones y SQL coinciden con sus hashes al iniciar la tarea. Sin commits.
- Brecha identificada al preparar el paso 06: Referidos (SQL 100) admite DNI parcial además de nombres. SQL128 prepara documento exacto de cliente/colaborador y conserva nombres parciales; pasó nueve casos sintéticos, análisis de consulta y reversa con ROLLBACK en desarrollo. Tras la confirmación explícita del usuario, SQL128 se instaló solo en desarrollo y una conexión independiente confirmó su cuerpo; ver [verificación de Referidos](06-referidos-verificacion.md).

![Validación real de Llamadas a 1024 px](verificacion/04-validacion-llamadas-1024.jpg)
