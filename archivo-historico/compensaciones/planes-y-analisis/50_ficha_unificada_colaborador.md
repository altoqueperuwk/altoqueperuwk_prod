# Ficha compacta y unificada del colaborador

7/10/2026, solo desarrollo. Referencia: seis capturas aportadas por el usuario. No se accedió ni escribió en legacy/producción.

## Interacción

- Una entrada «Ver / Editar» por tarjeta para quien puede editar. El lector conserva «Ver ficha», sin controles de escritura nuevos.
- Modal único de dos columnas en escritorio y una en móvil: identidad, datos laborales, compensación y cuentas. Cese opcional plegado; acciones en pie fijo, contenido con scroll interno.
- Cargo, sede, horario y modalidad se editan también en fichas existentes. La asignación se precarga mediante su consulta autorizada; el listado no garantiza incluir modalidad.
- Cuentas precargadas y editables en filas: banco, tipo, número y principal. Agregar/quitar filas nuevas no persiste nada hasta Guardar; Cancelar no guarda. No se eliminan cuentas existentes.
- Los números existentes continúan enmascarados. Sin reemplazo se envía NULL para conservarlos. Cambiar de banco requiere número nuevo completo. Metadatos no expuestos (CCI, titular, moneda, fechas y estado existentes) se conservan.
- Las cuentas nuevas usan titular de ficha, soles, tipo seleccionado y fecha de vigencia: ingreso al crear, hoy al editar. No se inventa CCI.
- Se conservan historial/asignaciones y guardas backend. No se incluyeron gestión de contraseñas/roles, interruptor de comisiones ni edición del catálogo global de horarios. Seleccionar horario de la persona no cambia el horario compartido por otros empleados. No se declara paridad completa con todos los controles legacy.

## Guardado atómico

SQL 20 extiende `f_post_compensacion_colaborador_ficha(jsonb,jsonb,bigint)` sin cambiar firma ni permisos. `p_datos` admite campos de asignación y `cuentas` como arreglo de cambios. Para editar se bloquea el colaborador; solo se registra una asignación si cambió. Se delega en RPC existentes, manteniendo sus autorizaciones, validaciones y vigencias. Antes de editar una cuenta se verifica su pertenencia al colaborador.

Ficha, asignación, cuentas e importes se confirman en una sola transacción. Cualquier excepción revierte todo. Omitir las claves nuevas mantiene compatibilidad con clientes anteriores. `p_importes = NULL` no impide guardar el resto. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; el generador DROP final incluye únicamente la fachada modificada.

Aplicado únicamente en desarrollo después de las dependencias existentes de SQL 20/21/22. Para migrar: respaldo de definición/ACL → fachada SQL 20 → COMMIT/recarga PostgREST → frontend. No ejecutar el archivo completo a ciegas para este cambio. Revertir restaurando la definición/ACL respaldada y frontend anterior; no borrar colaboradores, cuentas ni historial.

## Verificación

- 39 pruebas frontend dirigidas: formulario, tarjeta, servicio y página. Incluyen entrada única, precarga, cuenta nueva pendiente, cancelación, fallo de carga y RPC única con números enmascarados. TypeScript sin errores; no se ejecutó build.
- 8 comprobaciones PostgreSQL con contexto autenticado: no duplicar asignación sin cambios, cambio de horario, cuenta nueva, conservación de número oculto, rechazo de cuenta inválida/ajena y reversión del nombre. Fixtures revertidos; solo se desplegó la definición.
- Script: `scripts/ficha-unificada.cjs`; respaldo de definición/ACL y resultado en `ejecuciones/FICHA-UNIFICADA-2026-10-08T04-43-34-136Z/resultado.json` (UTC, día 7 en Lima).
- DOM autenticado: Junior precarga Presencial, sueldo 2500, penalidad 1, puntualidad 100 y dos cuentas. Guardado sin cambios y posterior tarjeta conserva esos valores. No se crearon cuentas adicionales por DOM en este bloque.
- DOM móvil aplicado realmente a 390 px. Se corrigió desbordamiento intrínseco del grid; ancho del cuerpo 351 px y scrollWidth 351 px. Pie con Guardar disponible y dos cuentas precargadas. Viewport restaurado. No equivale a prueba en teléfono físico.
- Evidencias: `capturas/ficha-unificada-2026-10-07/escritorio.jpg` y `movil.jpg`.

Pendiente de la carga anterior: DNI completo de Ivonne. Los ocho colaboradores y siete cuentas permanecen en desarrollo.
