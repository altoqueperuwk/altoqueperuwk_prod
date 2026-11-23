# Llamadas: corrección de bloqueos y pruebas — 09/10/2026

## Decisiones aplicadas

- Acceso exclusivo de Llamadas por rol activo y sede, separado del permiso genérico EVIDENCIAS.
- Atención al Cliente registra para su propia ficha. No puede aprobar ni rechazar, tampoco desde el detalle ni invocando directamente la RPC.
- Jefe de Tienda consulta, registra y revisa otras solicitudes dentro de su sede.
- Administrador tiene alcance global. Si no tiene ficha laboral, selecciona explícitamente al colaborador beneficiario; no se crea una asociación artificial.
- Jefatura y administrador pueden seleccionar un beneficiario activo dentro de su alcance. Esta es una inferencia operativa para registrar llamadas sin atribuir comisiones al administrador.
- Ningún usuario puede resolver llamadas que él mismo registró. Se conserva la tarifa publicada capturada al registro y el historial existente.
- No se habilitan Calificaciones, Referidos, Tarjetas u otras categorías por conceder acceso a Llamadas. No se modifican credenciales, roles, tablas ni filas de acceso.

## Despliegue

Aplicado únicamente a ATK_DESARROLLO (`ouehhtlrcvcixurgonrb`). En una transacción se aplicaron las tres funciones del archivo 37 y estas definiciones del 27:

- `f_private_compensacion_evento_validar_alcance`
- `f_get_tb_compensacion_evento`
- `f_post_tb_compensacion_evento`

Se notificó a PostgREST para recargar el esquema. Ambos SQL conservan la consulta generadora de DROP al final; no se ejecutaron esos DROP.

## Verificación automatizada

- 33 pruebas específicas aprobadas: formulario, selección del administrador, no autoaprobación, permisos del detalle, bandejas y prueba PostgreSQL con ROLLBACK.
- Prueba PostgreSQL ejecutada con roles `authenticated` y `anon`, identidades operativas reales y tarifa publicada existente: registro pendiente, idempotencia, intento de suplantar beneficiario por RPC genérica, datos distintos con la misma clave, rechazo de acceso a otra categoría, aislamiento de sedes, aprobación cruzada, rol no habilitado y acceso anónimo. La prueba revierte todas sus escrituras, incluido el cambio temporal de rol usado como fixture negativo.
- `npx tsc -p tsconfig.app.json --noEmit`: correcto.
- `npm run build`: correcto; Vite conserva el aviso de tamaño de bundles, sin errores de compilación.
- Resto de evidencias excluyendo el historial de Referidos: 125 aprobadas, 4 omitidas (integraciones que requieren variables específicas).
- La ejecución amplia detectó un fallo separado en `referido-historial.test.tsx`: la fila anterior permanece durante la transición de paginación cuando el test espera su desaparición inmediata. Se reprodujo fuera de las pruebas de Llamadas; no se modificó ese módulo.

Para repetir PostgreSQL, establecer `LLAMADAS_TEST_PG` con la ruta del módulo `pg` instalado y ejecutar `npx vitest run src/features/compensaciones/evidencias/llamadas-roles-backend.test.ts`. El helper exige `DATABASE_ENVIRONMENT=development` y usa la configuración local sin imprimir secretos. La fixture depende de los usuarios de desarrollo 20, 15 y 30, sus fichas y matriz vigente.

## Pruebas DOM realizadas

1. Administrador registra para Danna sin tener ficha laboral propia; queda pendiente y sin botón de autoaprobación.
2. Jefatura Lince aprueba el registro anterior: comisión calculada con snapshot, S/ 0.20.
3. Jefatura registra otra llamada para sí misma: no puede aprobarla, tampoco desde el detalle.
4. Nicolle registra desde Atención al Cliente Sur: formulario de dos campos, sin selector de otro beneficiario ni acciones de revisión; tampoco aparecen en el detalle. No ve llamadas de Lince.
5. Jefatura Lince busca la llamada de Sur: no obtiene filas.
6. Administrador aprueba el registro de jefatura y rechaza el de Nicolle con motivo. Comisión aprobada total temporal de QA: S/ 0.40.

## Limpieza de datos ficticios

Solo los eventos **274, 275 y 279**, identificados también por nombre QA, categoría y clave MANUAL/LLAMADA, quedaron ANULADOS mediante limpieza administrativa de desarrollo. Se comprobó que no tenían detalle de liquidación. Cada anulación conserva una revisión `ANULACION_QA` con snapshot anterior completo y motivo `QA_DOM_LLAMADAS_20261009`; se retiraron importe, base, cantidad y tarifa aplicada. No se borraron eventos ni historial ni se alteraron registros reales. Se dejó abierta la sesión del administrador en Llamadas.
