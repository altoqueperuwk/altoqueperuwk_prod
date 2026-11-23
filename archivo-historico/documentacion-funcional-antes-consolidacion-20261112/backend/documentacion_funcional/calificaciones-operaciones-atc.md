# Operaciones de Mis Calificaciones

ATC dispone de la columna **Operaciones** en `/compensaciones/calificaciones`.

- **Agregar** abre una tabla con las operaciones pagadas del DNI registrado en la calificación. No acepta un DNI editable.
- Admite Efectivización y Pago Deuda con el paso 4 completado: operación final y raíz pagadas, comisión registrada en caja. Excluye POS, Link, retornos y pasos intermedios.
- Permite selección individual o seleccionar todas las páginas. Guardar usa una sola transacción y revalida cada operación; si una falla, ninguna se vincula.
- Después del guardado, **Visualizar** consulta las referencias y sus snapshots. La selección guardada no se sustituye desde ATC; los datos históricos permanecen consultables aunque cambie la operación.
- El popup no solicita la conversación de Pancake. Si ya existe una conversación vinculada, conserva su enlace de consulta. Esta simplificación visual no modifica los requisitos de aprobación del backend.
- No aprueba la calificación, no paga ni multiplica la comisión por la cantidad de operaciones seleccionadas. Las reglas económicas existentes siguen vigentes.
- La revisión y las respuestas del cliente se consultan con la acción de detalle, separada de la selección operativa.

Backend: `62.compensaciones_calificaciones_operaciones.sql`, dependencias 20,35,44,52,57. Reutiliza `tb_compensacion_evento_referencia`, sin cambios estructurales. El ejecutor `refactorizacion_compensaciones/scripts/calificaciones-operaciones-development.cjs` exige destino de desarrollo, revierte fixtures y solo instala funciones con `--apply-development`.
