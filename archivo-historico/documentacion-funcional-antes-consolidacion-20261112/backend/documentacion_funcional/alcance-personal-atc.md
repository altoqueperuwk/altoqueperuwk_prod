> Plan de trabajo actualizado el 02/11/2026: [01-atencion-al-cliente.md](../../refactorizacion_compensaciones/plan-implementacion-20261031/roles/01-atencion-al-cliente.md). El cuerpo siguiente conserva su contexto y evidencia histórica; las inferencias o menús anteriores no sustituyen el nuevo contrato, las páginas específicas ni las responsabilidades acordadas. Esta nota no declara nuevos cambios desplegados.

# Alcance personal ATC — 28/10/2026

La navegación ATC conserva Operaciones, Personal, Registros y Bonos. Se retiran de ATC las pantallas Colaborador del Mes y Todos los Registros, tanto en el menú como en la URL directa y en la autorización RPC. No se eliminan rutas administrativas, eventos, bonos, liquidaciones ni datos históricos.

## Pantallas de consulta y captura

- Personal: Asistencia propia (solicitar correcciones, sin aprobar); Sueldos propios (consulta); Colaboradores (solo ficha propia); Calificaciones propias (consulta y enlace/QR existente).
- Registros: SafetyPay de la sede según el alcance operativo existente y edición/eliminación de pendientes propios; Referidos, Llamadas, Tarjetas Erróneas y Registro de Clientes con sus validaciones vigentes.
- Bonos: Puntualidad y Disciplina de consulta; Propuesta de Innovación y TikTok Live de captura propia; Mis Bonos y Descuentos de consulta propia.
- Colaborador del Mes: evaluación administrativa; ATC conserva la consulta del importe adjudicado en Mis Bonos y Descuentos. Tener el concepto económico no concede acceso al panel de evaluación.
- Todos los Registros: no se muestra a ATC; consulta los registros desde cada módulo y el resumen económico.
- No se conceden facultades ATC para revisar, aprobar, pagar, cerrar o configurar Compensaciones. Incidencias y descuentos conservan su flujo administrativo.
- Operaciones bancarias conserva sus autorizaciones existentes por servicio. Esta entrega no redefine capacidades bancarias, transferencias ni caja, ni modifica las reglas económicas del PDF.

## Seguridad y dependencias

La política de 01 y el contexto de 20 aplican el mismo retiro en servidor. `CATALOGO_EVIDENCIAS` se autoriza para ATC desde una opción específica activa y asignada de captura; no concede acceso a la bandeja general y conserva alcance PROPIO. Así siguen funcionando el selector propio y los formularios de Innovación/TikTok.

SQL60 desactiva, con historial, exclusivamente las asignaciones activas de usuarios ATC no superadministradores para las dos pantallas retiradas. Los identificadores y permisos de otros perfiles se conservan. Instalar solo las funciones afectadas de 01/20 antes de SQL60; no ejecutar archivos grandes completos sobre una base existente.

`atc-alcance-personal-development.cjs` exige destino development, guarda respaldo de funciones/permisos, verifica idempotencia, límites por rol y catálogos propios, y revierte las modificaciones de prueba antes de confirmar. Aplicado únicamente en desarrollo: 4 asignaciones desactivadas, 7 verificaciones correctas, 40 pruebas de frontend correctas. Producción sin cambios.
