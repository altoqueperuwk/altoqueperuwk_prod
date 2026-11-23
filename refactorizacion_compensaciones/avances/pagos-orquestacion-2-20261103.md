# Área de Pagos — Bloque 2

03/11/2026, America/Lima. SQL89 instalado exclusivamente en desarrollo. No se asignaron permisos nuevos, no se modificaron tarifas ni se registraron pagos reales. Los fixtures de cliente, operaciones, evidencia, propuestas, calificaciones, cargos y revisiones se revirtieron.

## Opciones Habilitadas

| Opción | Comportamiento Propio de Pagos |
| --- | --- |
| Registro de Clientes | Captura inline, validación automática, ATK1 editable y seguimiento propio de siete días. Solo altas reales; no recrea clientes existentes. Fuente sin tarifa/atribución aplicable queda En Revisión. |
| TikTok Live | Cliente nuevo con captura privada obligatoria. Operación final pagada dentro de siete días y gestor real coincidente. Usa la tarifa vigente de Pagos. Reversa del pago retira la elegibilidad provisional. |
| Calificaciones | QR propio y respuestas del cliente. Usa el tipo existente `REGISTRO_PRESENCIAL` y su tarifa, S/ 0.30 en la configuración verificada. Permite vincular Efectivización pagada o Pago Deuda final; sin autoaprobar. |
| Referidos | Declaración propia y revisión del administrador; conserva la condición de operación al 1% y los controles existentes de fuentes/reversas. No permite validar su propio referido. |
| Propuesta de Innovación | Usuario preseleccionado, título y descripción obligatorios, registro idempotente. No cobra por la aprobación sola; requiere implementación comprobada. |
| Abandono Comercial | DNI, operación autorizada, conversación, inicio sin respuesta y atención asumida. Exige más de veinte minutos y evidencia HTTPS. Un expediente por conversación activa. |
| Auditoría de Pagos → Error Manual | Operación pendiente de su cartera, dato original y corregido distintos, detalle y evidencia. Rechaza captura después del pago o ante una salida de caja de la operación/raíz/hijas, aunque conserve estado pendiente. Un expediente activo por operación. |

Centro de Trabajo: nueve cards, sumando Dashboard y Asistencia del bloque anterior. Sidebar, cards, URL y RPC usan permisos exactos. Se preservan los bancos ya asignados; no se infiere acceso bancario por cargo. Los helpers privados no son ejecutables desde authenticated/anon.

## Un Hecho, Un Expediente

Las detecciones crean un evento pendiente con referencias al cliente y a la operación, instantánea operativa, usuario registrador, gestor de origen y evidencia. Registrar no confirma al infractor ni aplica penalidades. El administrador revisa el expediente desde Evidencias; el autor no puede resolverlo. Se exige comentario y una sola unidad; no se permite multiplicar S/ 1 por la misma detección.

El reintento con la misma UUID y contenido devuelve el expediente existente. Cambiar contenido con la misma clave o usar otra clave para el mismo hecho activo produce rechazo. La captura especializada no se puede omitir mediante las RPC genéricas. El dato original/corregido y los tiempos aparecen también en el detalle de revisión.

## Verificación

- `scripts/pagos-bloque-2-development.cjs`: siete grupos de pruebas con el actor real `bcp_uno` y fixtures revertidos. Comprueba los cuatro cargos, cartera autorizada, captura de clientes, innovación idempotente, referido, QR vía endpoint servidor, tarifa presencial propia, TikTok con gestor real, reversa de pago, deduplicación, límites de abandono, bloqueo de error después del pago, lectura ajena y revisión independiente.
- SQL89 conserva el generador de DROP al final. No incluye DDL ni ALTER TABLE ni modifica filas de configuración económica.
- Instalación final y respaldos/ACL: [resultado de SQL89](../ejecuciones/pagos-bloque-2-sql89-2026-11-03T15-18-32-252Z/resultado.json). Siete grupos aprobados, `applied=true`, fixtures revertidos y permisos sin modificar.
- DOM de las siete rutas y Centro: `archivo-historico/refactorizacion_compensaciones/capturas/pagos-bloque-2-20261103/`.
- Regresión frontend: **1.016 aprobadas, 14 omitidas, cero fallos**, `tmp/pagos-bloque-2-regression-final.json`. Pruebas nuevas de captura: cuatro aprobadas (`tmp/pagos-bloque-2-capturas-final.json`). Las omitidas no se consideran verificadas.
- TypeScript `tsc -b` y Vite build aprobados por separado. Permanece el aviso existente sobre tamaño de chunks.
- DOM de las siete opciones con `bcp_uno`: formulario propio, QR preparado, usuario correcto en innovación y ninguna acción de sanción/autoaprobación. Prueba móvil a 390 px: ancho del documento 390 px e inputs dentro de pantalla; se restauró el viewport original.

## Pendiente del Bloque 3

1. Cierre diario, vouchers, Cuadre Perfecto/Descuadre y consecuencias confirmadas por cargo.
2. **Atribución de Registro Nuevo y Efectivización:** la configuración actual de Pagos usa `OPERACION_PAGADA_GESTOR`; no se transformó esa fuente ni se copió la comisión ATC. Debe acordarse el vínculo entre captador y procesador antes de reconocer ese importe en la nueva captura. Mientras tanto, queda En Revisión cuando no exista regla compatible.
3. Liquidación integral y reversas de eventos ya aprobados, preservando periodos consolidados. La validación de reversa realizada aquí corresponde al seguimiento provisional de TikTok, no acredita el cierre financiero completo.
4. Pancake sigue sin fuente disponible. El enlace de evidencia es sustento para revisión humana, no integración ni certificación automática del contenido del chat.
5. Modalidad virtual, recurrencia laboral y cuotas no definidas conservan las decisiones pendientes; no se heredan reglas económicas de Facturación.
