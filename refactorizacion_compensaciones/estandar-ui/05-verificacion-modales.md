# 05 · Verificación de Modales e Información

17/11/2026. Piezas comunes implementadas; la aceptación de todos los popups por ruta y perfil continúa en el paso 06.

## Cambios

- `CompensacionInfoDialog` recibe resumen, pasos y nota, sin consultar servicios. Registro Nuevo y TikTok Live reutilizan este componente desde `CaptacionInfoDialog`. Son las dos ayudas con botón «Información de…» identificadas; no se añadieron accesos nuevos a otras pantallas.
- Se conserva S/ 0.70 y el plazo de siete días del piloto existente, documentados en `contexto-actual/01-reglas-y-flujos.md`, sección Captación y comisiones, y en el contexto maestro del estándar. No se modifican tarifas del servidor ni se certifica que esa referencia ATC sustituya las reglas económicas de otros roles.
- «Qué se paga» muestra Concepto, Tipo, Monto y Observación; «Cómo funciona» muestra pasos breves. Monto se omite cuando no se proporciona. Sin Fuente/Esquema ni pie de cierre.
- Cabeceras manuales de los popups se sustituyeron por `CompensacionDialogHeader`; fechas, estados y otros datos de cabecera se conservaron. Se agregó la X en confirmaciones y formularios que solo ofrecían Cancelar. El botón se bloquea mientras se guarda cuando la superficie ya estaba ocupada.
- Los pies usan `CompensacionDialogFooter`; un pie sin contenido visible no crea borde ni espacio. Se retiraron los botones grandes de cierre de las consultas, incluido Historial del Referido. Las acciones de Actualizar, Descargar, Guardar, Cancelar, revisión y confirmación se conservan donde corresponden. Las capturas inline mantienen su disposición propia.
- Revisado `CompensacionSurface`: conserva foco inicial, Escape y bloqueo de descarte durante una operación; no necesitó cambios.

## Pruebas y navegador

- Ejecución amplia: 1761 correctas, dos fallos y 14 integraciones omitidas. Se actualizó una expectativa del texto de ayuda y se esperó el final de la animación en una comprobación de Puntualidad; no se atribuyen esos fallos a los timeouts históricos conocidos.
- Repetición de Atenciones, componentes compartidos, componentes generales, Puntualidad y detalle de Sueldos: 675 correctas, cero fallos y dos integraciones omitidas.
- Después de completar los pies de formulario: Evidencias y componentes, 542 correctas, cero fallos y siete integraciones omitidas. Comprobación final del cierre de Referidos: 55 correctas, cero fallos y sin omisiones. Los conteos son ejecuciones superpuestas, no pruebas únicas sumables.
- Las pruebas nuevas abren desde el botón de información, verifican el resumen, una sola X, foco y Escape. Abrir/cerrar la ayuda no produce peticiones `fetch` en esa prueba.
- Navegador real, sesión de Jefe de Sede: ayuda de Registro Nuevo a 1280 px en oscuro y 1024 px en claro, sin desborde de página ni del diálogo. Valores de Concepto, Tipo, Monto y Observación: 14 px y peso 400, comprobados por DOM. X y Escape cierran; cero errores/advertencias de consola capturados. Se restauraron tema oscuro y tamaño de viewport habitual.
- No se registraron hechos ni se hicieron aprobaciones o pagos. Otros popups y roles se verificaron mediante pruebas; su revisión visual completa sigue pendiente.
- Tipos de raíz y aplicación sin errores, Prettier en los archivos tocados y contratos de llamadas a servicios conservados. Los archivos protegidos de Operaciones/SQL se comprueban por hash; no se hizo commit ni se ejecutó SQL en esta fase.

![Ayuda en oscuro a 1280 px](verificacion/05-informacion-1280-oscuro.jpg)

![Ayuda en claro a 1024 px](verificacion/05-informacion-1024-claro.jpg)
