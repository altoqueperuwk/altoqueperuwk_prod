# Facturación: Bloque 2 — Auditoría Operativa

Fecha local: 02/11/2026. SQL86 instalado en desarrollo. Sin despliegue de producción.

## Fuentes y Accesos

Auditoría de Pagos tiene acceso desde el Centro de Trabajo solamente si el servidor concede su ruta. La página utiliza AppLayout y mantiene los componentes y paneles de Compensaciones.

La consulta de fuentes se autoriza mediante **Auditoría de Pagos y cargo de Facturación vigente**, separada del acceso al menú bancario. Exige DNI exacto de ocho dígitos, limita la respuesta a cien operaciones y devuelve únicamente identificación, cliente, código, servicio, monto, fechas y estado. No devuelve cuentas ni balances y no concede registro, pago, reversa ni permisos bancarios.

Se conservan las hojas operativas finales del motor compartido: Efectivización, POS, Link Pago y Pago Deuda según contrato de la fuente. Solicitudes, retornos, cuotas/planes y operaciones eliminadas no acreditan una fuente real elegible. Pago Deuda no se considera pagado hasta verificar el cierre y la comisión con la fuente real; un rótulo PAGADO aislado no basta.

## Reportes y Trazabilidad

- **Detección de Error de Pago:** mantiene declaración propia de monto/cuenta, operación, evidencia inicial, tarifa capturada y clave idempotente. Reintentar la misma captura no duplica el reporte; otro reporte del mismo concepto sobre la misma operación se rechaza. Registrar no aprueba ni aplica una sanción.
- **Operación Extra:** debe reportarse antes de su ingreso real al sistema. La existencia previa de DNI/código se contrasta globalmente, incluso si el usuario no tiene acceso al menú del banco. La regularización vincula una operación posterior cuyo código coincide con el comprobante, conservando el ID del reporte. Administración vuelve a comprobar la precedencia al aprobar, para no remunerar una omisión que ya tenía registro.
- **Hallazgos operativos:** el catálogo de Facturación excluye uniforme, indisciplina y sanciones con/sin solución reservadas a superiores. Admite las familias operativas existentes de errores de datos/registro/flujo, supervisión/cuadro y controles de pagos. Requiere una operación real autorizada; no acepta IDs arbitrarios, referencias no autorizadas ni clientes que no correspondan a las operaciones del expediente.
- **Expediente:** se evita más de un expediente activo por concepto y operación, aun cambiando el responsable, la clave o la versión de configuración. No se fusionan hechos distintos solamente por compartir DNI. La revisión conserva responsables, referencia operativa, evidencia y consecuencias del expediente existente.
- **Revisión:** Facturación no aprueba sus reportes ni los de otros. Administración no suplanta al detector, no reescribe su declaración y usa el flujo especializado. Los RPC genéricos no permiten saltarse esa revisión. Periodos cerrados y reportes ya resueltos conservan sus restricciones.

Los controles diarios y descuadres se registran con sustento operativo; este bloque no inventa una conciliación automática de Excel/banco ni calcula diferencias sin sus fuentes. El efecto económico se revisa de forma independiente y la consolidación integral corresponde al bloque 3.

## Presentación

Tabla compacta con DNI y Cliente separados. Se añadieron operación/código, servicio, monto y estado actual. El código usa pill; el DNI conserva texto sin pill ni saltos. El monto ausente se muestra por confirmar.

`operacion_actual` se relee al consultar, sin reemplazar la declaración inicial. Permite visualizar pago/reversa posteriores y diferencia una fuente no disponible de una operación sin vincular. La relectura se realiza sobre la página obtenida, sin consultar fuentes para todas las filas usadas únicamente en los agregados.

Los hallazgos de Facturación seleccionan operaciones por DNI mediante un dropdown; no requieren escribir una PK. Cambiar DNI limpia la selección y las respuestas anteriores no alteran la búsqueda nueva. Guardar/revisar después de abandonar la pantalla no dispara confirmaciones sobre otra tarea o sesión. El servicio valida ID y estado de la confirmación antes de mostrar éxito.

## SQL y Validación

Archivo: `backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql`. Siete funciones afectadas, helper privado revocado a clientes y consulta DROP generadora al final. No ALTER TABLE, DROP COLUMN, tarifas nuevas ni pagos. Las firmas existentes se conservan.

Instalación final: `ejecuciones/facturacion-bloque-2-sql86-2026-11-03T01-09-49-252Z/resultado.json`. Marca UTC; fecha local 02/11/2026. Copia previa de definiciones y ACL junto al reporte.

Script reproducible: `scripts/facturacion-bloque-2-development.cjs`. Cinco escenarios agrupados con RPC reales: fuentes y revocación de permiso de auditoría; idempotencia y conflictos de interés; pago/reversa actual frente a snapshot; regularización y revisión independiente de Extra; catálogo, fuente y expediente único de incidencias. La cuenta no tenía menú bancario de Pago Deuda: se verificó la consulta funcional sin concederlo.

Los clientes, operaciones, reportes, revisiones y cambios de permisos de prueba se revierten antes de instalar exclusivamente las definiciones de SQL86. No se generaron liquidaciones ni se ejecutaron pagos.

## Verificación de Frontend

- Regresión de Compensaciones durante el bloque: **980 aprobadas, 14 omitidas, cero fallos**, reporte `tmp/facturacion-bloque-2-regression.json`.
- Comprobación final de Auditoría, Incidencias y Centro de Trabajo, posterior al ajuste de AppLayout/pills/montos ausentes: **47 aprobadas, cero fallos**, reporte `tmp/facturacion-bloque-2-targeted-final.json`.
- TypeScript y compilación Vite aprobados después del último ajuste de interfaz. Permanece el aviso existente de tamaño de chunks.
- La lectura actual de la fuente no sustituye el snapshot original ni certifica el pago del premio. Las pruebas de componentes no equivalen a inspección por DOM.

## Pendientes

Actualización posterior: el [bloque 3](facturacion-orquestacion-3-20261102.md) ya se instaló y verificó en desarrollo. El usuario confirmó para Facturación que el primer hecho pierde el bono y solo los posteriores descuentan. La lista siguiente conserva el estado al cierre original del bloque 2; no representa pendientes adicionales del estado actual.

1. Bloque 3: bonos/descuentos del rol, consolidación, fuentes y estados económicos integrales.
2. Precisiones económicas del plan, incluidas primera incidencia/recurrencia y criterios con/sin solución. No fueron cerradas por inferencia.
3. Revisión autenticada por DOM, móvil, teclado y ambos temas; el navegador integrado permanece sin acceso (`browser.user is unavailable`). Las pruebas de componentes no acreditan esa revisión.
4. Producción no fue modificada.
