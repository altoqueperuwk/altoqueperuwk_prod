# Referidos: revisión desde cada fila, estilo legacy

Fecha: 10/10/2026. Desarrollo.

## Pantalla

- Retirado el botón y el componente de consulta independiente por DNI.
- Formulario más compacto, nombre del referido autocompletado y de solo lectura, DNI y notas. Se mantiene el registro pendiente sin depender de una operación bonificable.
- Aviso de condiciones antes de registrar y dos KPI, como la referencia.
- Historial resumido bajo el DNI, eliminando la columna extra de efectivizaciones. Encabezados Subido por, Comisión referido y Subido; estado Pendiente de aprobación.
- Administrador: botones de fila Validar, Rechazar y Agregar efectivización según estado/permisos; Historial separado.
- Atención al cliente/jefatura: registro e historial, sin consulta operativa ni acciones administrativas.
- Agregar efectivización abre automáticamente las operaciones del cliente vinculado a la fila, sin pedir escribir/buscar un DNI.
- Historial no realiza consultas operativas; Rechazar abre directamente el motivo sin cargar operaciones. El diálogo operativo ya no incluye toda la tabla de historial.

## Seguridad y límites

- La RPC de consulta operativa también exige administrador: ocultar el botón no es la única protección.
- Se conservan las reglas monetarias existentes y el cálculo desde operaciones verificadas. No se copian del legacy los importes manuales ni se añade eliminación de registros; requerirían cambios distintos de negocio/auditoría.
- No se crean registros ficticios para simular los 14 referidos de la imagen. La tabla real puede seguir vacía hasta que atención al cliente/jefatura registren un referido.
- Sin ALTER TABLE, DROP COLUMN o DROP FUNCTION ejecutados. Se actualiza únicamente la consulta de SQL 38 en desarrollo y se recarga PostgREST.

## Pruebas

Pruebas de componentes verifican apertura desde una fila, id automático, ausencia de consulta independiente, historial separado, motivo de rechazo directo y acciones por perfil. El runner de consulta realiza 9 comprobaciones: consulta administrativa, denegación ATC/jefatura/anónimo, parámetros inválidos, servicios y POS real intacto; fixtures bajo ROLLBACK.
