# Aprobación de Captaciones

Aplica a Registro de Clientes y TikTok Live. Implementado el 5 de noviembre de 2026 en desarrollo.

## Flujo

1. ATC registra al cliente; TikTok Live exige evidencia al alta.
2. El sistema identifica la primera operación final pagada dentro de las 168 horas y consulta la tarifa vigente.
3. El registro aparece **Elegible / Por Aprobar**. La comisión todavía no integra Sueldos.
4. Administración usa los iconos independientes **Aprobar Comisión**, **Rechazar Comisión** o **Agregar Nota**, con tooltips Untitled UI. Aprobar y Rechazar abren una confirmación pequeña con la identificación del cliente y los botones Cancelar / Aprobar o Rechazar; el servidor verifica las condiciones sin mostrar otro formulario.
5. Confirma la acción sin escribir una nota. El servidor conserva usuario, fecha y una descripción automática de la decisión.
6. ATC consulta el resultado y su motivo. El KPI Comisión suma solamente aprobaciones válidas; el desembolso pertenece a Sueldos.

## Responsabilidades y seguridad

- Administración consulta los registradores y sus captaciones; no dispone del formulario de registro o edición.
- ATC conserva captura/seguimiento; no puede decidir, tampoco mediante llamada directa al servidor.
- Se impide decidir sobre una captación propia, un periodo aprobado/cerrado o una liquidación aprobada/pagada.
- La aprobación identifica cliente, beneficiario, canal, operación, fecha de pago, regla, importe y evidencia. Cambiar esas fuentes exige nueva revisión; una reversa retira la elegibilidad del cálculo automático.
- Registro de Clientes puede mostrar una captación TikTok. Ambas pantallas comparten la misma decisión: no crean dos comisiones.
- Historial append-only con usuario, fecha, motivo y fuente de cada decisión. No se modifican los datos del cliente ni el estado de la operación al decidir.
- **Agregar Nota** abre únicamente un campo de hasta 2000 caracteres y Cancelar / Guardar. Guarda autor y fecha en `tb_compensacion_captacion_nota`, sin modificar la decisión, su versión ni la comisión. Permanece disponible después de resolver; aprobar/rechazar se deshabilitan cuando el servidor no permite decidir. No se incluyen detalles de operación ni historiales dentro de estos diálogos rápidos.

## Estados separados

La cabecera muestra un icono «!» al extremo derecho. Abre una ficha breve con Concepto, Tipo, Monto y Observación del PDF para ATC, más una línea sobre el funcionamiento. No muestra metadatos técnicos de la consulta ni realiza solicitudes adicionales.

| Operación / Elegibilidad | Aprobación | Comisión |
| --- | --- | --- |
| Esperando operación o pago | En Seguimiento | Pendiente |
| Pago final válido y tarifa encontrada | Por Aprobar | Pendiente |
| Elegible y decisión favorable vigente | Aprobado | Importe configurado |
| Elegible y decisión desfavorable | Rechazado | No Aplica |
| Cambió la fuente aprobada | Requiere Revisión | Pendiente |

## Instalación y validación

- Script autónomo: `backend/backend_implementacion/99.compensaciones_captacion_revision.sql`, después de SQL98. Ejecutar dentro de una transacción.
- Crea `tb_compensacion_captacion_revision` con RLS, funciones de decisión y controles en consultas y simulador de Sueldos.
- Prueba de desarrollo: `node scripts/captacion-revision-development.cjs`; ejecuta SQL y pruebas dentro de una transacción revertida. `--apply` instala el parche después de pasar las pruebas. Requiere la conexión de desarrollo configurada en el proyecto.
- Casos verificados: aprobación, rechazo, permisos ATC, autoaprobación, auditoría automática, versión obsoleta, coincidencia entre pantallas, cambio de monto, reversa, protección de periodos y una sola comisión en el motor.
- Las pruebas no dejan aprobaciones o rechazos de clientes reales. Capturas DOM en `archivo-historico/output/verificaciones/captacion-revision/`.
- Notas: `node scripts/captacion-notas-development.cjs --apply` prueba y aplica exclusivamente la nueva tabla de notas y las dos funciones afectadas. Sus notas de prueba se revierten.
- Confirmación simple: `node scripts/captacion-confirmacion-development.cjs --apply` comprueba aprobar/rechazar sin nota, mantiene auditoría y aplica exclusivamente la función de decisión. Las decisiones de prueba se revierten.
