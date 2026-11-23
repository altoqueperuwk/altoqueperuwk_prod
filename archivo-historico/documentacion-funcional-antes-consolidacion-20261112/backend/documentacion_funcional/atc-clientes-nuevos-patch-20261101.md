# Patch backend ATC: Clientes Nuevos / TikTok

Fecha: 01/11/2026. Implementación local acotada al primer bloque ATC. No constituye el cierre del plan 11 ni despliegue. No se conectó ninguna BD remota ni se usaron credenciales. El script 73 queda reservado al agente de permisos. No se modificó frontend, permisos de navegación ni otros archivos SQL del proyecto.

## Instalación futura en un entorno autorizado

1. Conservar una copia de las definiciones instaladas y comparar con las dependencias locales. Los SQL del repositorio no prueban una instalación real.
2. Reutilizar las tablas existentes de 02/03/17/18/19 y auxiliares de 20/22/27/44/45. **No ejecutar 02 completo**: su recreación preexistente de `tb_cliente_his` destruye historia. Este patch no cambia estructuras ni requiere ese procedimiento.
3. Instalar las definiciones cambiadas de 57, 55, 56 y 58, con sus REVOKE/GRANT, dentro de una transacción. La consulta de 55 depende de 58: no abrir consultas entre pasos. Las funciones de alta y contexto que no cambiaron deben estar disponibles en una instalación nueva; sus dependencias no se sustituyen con mocks en una instalación real. Los DROP de firmas antiguas que ya estaban en 55 no son nuevos requisitos del patch.
4. Con el motor 30 ya disponible, aplicar **74.compensaciones_clientes_nuevos_motor.sql**. Es necesario para excluir General del mismo cliente/beneficiario LIVE en el cálculo económico. Adapta exclusivamente el JOIN de captación, su ventana y su clave; conserva el resto de la definición. Comprueba que cada fragmento esperado exista exactamente una vez y aborta ante otra versión. Reaplicarlo sobre la misma adaptación no cambia nada. Reinstalar 30 después exige reaplicar 74.
5. Revisar el texto del generador DROP al final de cada archivo: no ejecuta los DROP. No usar CASCADE ni borrar fuentes. No hubo ALTER TABLE, DROP COLUMN ni tablas nuevas en este patch.
6. Comparar resultados de periodos abiertos con un corte de datos antes de activar. No recalcular ni modificar liquidaciones/archivos cerrados. Las claves de captación pasan a `CAPTACION:<cliente>:<beneficiario>` y no dependen de operación/regla; conciliar las claves antiguas de borradores antes de cualquier recálculo. No se realizó migración de datos ni reescritura histórica.

## Contrato que entrega este patch

- Validación y alta contrastan tipo/documento con maestro, snapshots `tb_cliente_his` y operaciones incluso eliminadas lógicamente. La fuente legacy de operaciones solo guarda `dni_cliente`; la validación DNI8/CE9 distingue los tipos soportados por longitud. No hay empresa en `tb_cliente`: se conserva unicidad global; no se inventó un tenant.
- Alta y edición toman locks en orden operaciones → clientes → advisory documental. Se revalida después de tomar locks. El índice único existente sigue protegiendo el maestro. La edición conserva creador y fecha, exige propiedad, ausencia de vínculo por ID/documento y plazo real inclusivo. Los locks de tabla serializan escritores legacy que no usan advisory; pueden producir contención. Timeout de 3 segundos; la edición devuelve el error recuperable preexistente y el alta puede propagar lock_timeout. Medir antes de activar.
- Fecha de pago: solo `fecha_pagado`. Sin fallback a depósito/alta. Para Pago Deuda: fila BANCO final, raíz y fila pagadas con timestamps, comisión positiva esperada y cobro INGRESO/PAGO_DEUDA_COMISION que la cubra. La fecha elegible es la más tardía entre pago final, pago raíz y cobros de comisión. Retornos, solicitudes, intermedios y eliminadas no devengan. La ventana es [alta, alta +168 horas].
- General muestra una fila por cliente; para LIVE usa su comisión y regla, sin sumar General. LIVE sin evidencia/regla queda En Revisión en la lista común y no vuelve a General. El motor excluye el aporte general reservado a LIVE del mismo beneficiario; otras personas no quedan excluidas por este predicado.
- LIVE conserva evidencia al alta y datos históricos de cuota, pero `requiere_cuota=false`. La RPC antigua de resolución valida alcance y rechaza la escritura con un mensaje de retiro; su GET sigue disponible para consulta histórica. No se borra evidencia ni auditoría.
- Se añaden `canal`, `id_operacion`, `asOf`, `dataState`, `en_revision` y estado `EN_REVISION` a las respuestas pertinentes. Pago marcado sin fecha real o sin regla válida queda en revisión. El frontend debe reconocer ese estado; este patch no modifica sus normalizadores. Las firmas existentes se conservan. El resumen sigue siendo mensual y los filtros de fechas siguen intersectando ese mes, por compatibilidad.

## Validación ejecutada y límites

- `node --test backend/backend_pruebas/clientes-nuevos-atc.test.mjs`: ocho casos de dominio con PostgreSQL embebido PGlite, datos ficticios, sin conexión externa. Carga los SQL 55–58, contexto real 44 y tablas extraídas del esquema; sustituye identidad, reglas/configuración, storage y contexto de eventos por fixtures. Verifica historia, propiedad, plazo, permisos ATC/jefe, grants, doble alta/reintento, paidAt, límites, dos operaciones/una captación, Pago Deuda, evidencia, cuota retirada, datos parciales y exclusividad General/LIVE.
- 74 se instala sobre la definición real del motor 30 con `check_function_bodies=off` para no crear todos los módulos ajenos al bloque. Se ejecuta su CTE de captación adaptado con datos, se comprueban idempotencia, clave y rechazo de una versión incompatible. **No prueba la ejecución integral de nómina.**
- `npx vitest run src/features/compensaciones/atenciones/cliente-nuevo-eligibility.test.ts src/features/compensaciones/atenciones/clientes-nuevos.service.test.ts src/features/compensaciones/evidencias/tiktok-cuota.service.test.ts`: once pruebas existentes aprobadas. Las RPC están mockeadas: los tests de cuota solo prueban el contrato del cliente, no autorizan ni vuelven a habilitar esa escritura en servidor.
- Runtime de pruebas: `@electric-sql/pglite` ya instalado fuera del repositorio en `%TEMP%/codex-facturacion-auditoria-test`. Puede indicarse otro `dist/index.js` mediante `PGLITE_MODULE`; no se modificaron package.json ni lockfile.
- Pendientes fuera de esta evidencia: carrera real entre conexiones independientes, deadlocks/carga y EXPLAIN, instalación con todas las dependencias, auditoría completa de nueve perfiles y empresas, aportes separados de procesamiento/auditoría/Marketing, worker de eventos y recuperación, periodos cerrados/reversas y conciliación de claves antiguas. La evaluación existente sigue siendo calculada al consultar/simular; no se presenta como nueva automatización por eventos.
- La función compartida de 57 también es consumida por otros módulos (30/32/33/34/67). Esos consumidores heredarán el rechazo de pagos sin timestamp o comisión acreditada; no se modificaron sus archivos ni se validaron sus flujos completos.

## SQL y funciones modificadas

[55.compensaciones_clientes_nuevos_atc.sql](../backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql)
- f_get_compensacion_cliente_nuevo_validar
- f_post_compensacion_cliente_nuevo
- f_get_compensacion_clientes_nuevos
Historia documental, alta serializada y revalidada; lista común con canal/importe LIVE y datos parciales. Sin cambios estructurales. Los DROP de firmas antiguas del archivo ya existían.

[56.compensaciones_cliente_nuevo_edicion.sql](../backend_implementacion/56.compensaciones_cliente_nuevo_edicion.sql)
- f_patch_compensacion_cliente_nuevo
Serializa cambios de maestro y revalida documento/plazo tras locks; mantiene propiedad y veto por vínculo. Sin cambios estructurales.

[57.compensaciones_cliente_nuevo_operacion_final.sql](../backend_implementacion/57.compensaciones_cliente_nuevo_operacion_final.sql)
- f_private_compensacion_cliente_nuevo_operacion_estado
Pago real sin fechas inferidas y Pago Deuda final con comisión cobrada suficiente. Sin cambios estructurales.

[58.compensaciones_tiktok_clientes_seguimiento.sql](../backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql)
- f_private_compensacion_tiktok_clientes
- f_post_compensacion_tiktok_cuota_resolver
- f_get_compensacion_tiktok_clientes
- f_private_compensacion_tiktok_detalles
Retira cuota manual, conserva revisión histórica, deduplica cliente/beneficiario, informa datos parciales y usa clave estable de captación. Sin cambios estructurales.

[74.compensaciones_clientes_nuevos_motor.sql](../backend_implementacion/74.compensaciones_clientes_nuevos_motor.sql)
- f_private_compensacion_liquidacion_simular
Adaptador condicionado al contrato del motor: General/LIVE excluyentes por captador, ventana 168h y clave estable del aporte. Sin cambios estructurales, sin cálculo/escritura de nómina ni DROP ejecutado.
