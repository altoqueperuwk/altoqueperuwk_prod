# Revisión independiente — Administración bloque 5

Estado: primera revisión concreta de SQL98 completada el 2026-11-04. Archivo en edición por su propietario; las anclas son nombres de función y expresiones, no números de línea permanentes.

Alcance: Sueldos, revisión de liquidaciones, pagos/reversas, ajustes y cierre mensual. Solo lectura de fuentes. No se instaló base de datos, no se ejecutó SQL ni se modificaron archivos de otros agentes. Las reproducciones siguientes son casos para un entorno aislado, no acciones ejecutadas.

## Riesgos confirmados en snapshots, todavía no atribuidos a SQL98

1. **Permiso exacto omitido para Administración en Sueldos/Cierre.** `tmp/administracion-bloque-5/f_private_compensacion_contexto.sql`: el rol 1 entra como `v_es_super_admin`, pero el bloque que exige menú al administrador sin flag no incluye `LIQUIDACIONES` ni `CIERRES`. Reproducción: usuario activo rol 1, flag false, sin rutas asignadas; invocar lectura de liquidaciones o prevalidación de cierre. El retorno GLOBAL evita la comprobación de menú. SQL98 debe exigir la ruta concreta y conservar únicamente la excepción explícita de flag_super_admin.

2. **No se impide revisión/pago de la propia ficha.** `f_private_compensacion_liquidacion_validar_alcance.sql` solo compara titular para alcance PROPIO; Administración recibe GLOBAL. La decisión solo excluye al calculador. Reproducción: Admin A tiene ficha C; B calcula C; A aprueba C y registra su pago. La independencia respecto al calculador no impide el conflicto del beneficiario. Comprobar también ficha propia inactiva: el contexto solo devuelve colaborador ACTIVO y no debe ser la única fuente de la comprobación del titular.

3. **Reintento de pago/reversa no idempotente.** `f_post_tb_compensacion_pago.sql` y `f_post_tb_compensacion_pago_reversar.sql` rechazan referencia ya registrada. Reproducción: registrar pago válido, simular pérdida de respuesta y repetir exactamente. Debe recuperarse el movimiento original; cambiar monto, liquidación, componente, fecha o cuenta con la misma referencia debe rechazarse. SQL98 debe buscar replay antes de rechazar por estado PAGADA/saldo agotado y serializar una misma referencia aun entre periodos diferentes. El índice UNIQUE(tipo_movimiento,referencia) actual evita duplicados, pero por sí solo no confirma el primer resultado al cliente.

4. **Acciones sin versión del expediente leído.** Las RPC actuales de revisión y cierre no reciben versión. La aprobación sí vuelve a simular y compara detalles, lo que protege contra cambios económicos existentes; no sustituye un token del expediente que el revisor vio. Casos para SQL98: cambiar cálculo/decisión/pagos entre GET y POST; reintentar cierre con distinta política; asegurar que una vía legacy no permite eludir los controles nuevos.

## Comprobaciones de partida que sí existen

- Pago/reversa bloquean periodo → liquidación → movimiento y verifican saldo actual; no reportar doble pago sin demostrar una vía que eluda esos controles.
- Revisión excluye al calculador y re-simula antes de aprobar, con precisión de persistencia para las firmas económicas.
- Reapertura de revisión impide liquidaciones con cualquier movimiento de pago.
- Cierre bloquea periodo y liquidaciones, conserva snapshots y controla cuentas por pagar según política.
- El índice único de referencias y el índice único de reversa de pago ya existen en el DDL19.

## Defectos concretos en SQL98

### [P1] Se puede eludir el cierre versionado por la RPC legacy

**Anclas:** `f_post_compensacion_cierre_versionado` compara versión y delega a `f_post_tb_compensacion_cierre`; el bloque ACL de SQL98 no revoca esta última. `backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql`, líneas 1469–1472, la concede a `authenticated`.

**Reproducción aislada:** con Admin autorizado a Cierres y un periodo que pueda cerrar, obtener una prevalidación V1; registrar un pago parcial que cambie los totales; invocar el cierre versionado con V1 y política cuentas por pagar: debe rechazar por versión. Invocar después `f_post_tb_compensacion_cierre(periodo,false)` por RPC directamente: no recibe versión, repite la prevalidación actual y cierra. El control de confirmación de los totales vistos queda eludido. No es acceso de otro rol: es un Admin autorizado actuando sobre un resumen distinto del que confirmó.

**Corrección localizada:** revocar EXECUTE de la RPC legacy a PUBLIC/anon/authenticated, manteniendo su llamada interna desde SECURITY DEFINER. Revisar la misma exposición en aprobar/observar/rechazar/reabrir: SQL31 mantiene sus GRANT y SQL98 vuelve a conceder la reapertura sin token. La aprobación antigua sí re-simula; por ello el caso de cierre es el bypass financiero más directo y no se afirma que el legacy apruebe una fuente económica desactualizada.

### [P1] La misma reversa enviada por la UI no es idempotente al omitir fecha

**Anclas:** SQL98 `f_post_tb_compensacion_pago_reversar` conserva `p_fecha_reversa DEFAULT now()`; construye `v_payload` con `extract(epoch FROM p_fecha_reversa)` y exige igualdad completa con `SOLICITUD_REVERSA_V98`. `src/features/compensaciones/liquidaciones/liquidaciones.service.ts`, método `reversePayment`, envía id, motivo y referencia sin fecha.

**Reproducción aislada:** ejecutar `f_post_tb_compensacion_pago_reversar(pago,'REV-B5-001','Reversa documentada')` en una petición T1; perder su respuesta; repetir exactamente esos tres argumentos en otra petición T2. `now()` vale T1 y T2 respectivamente, de modo que el payload es diferente aunque el cliente no cambió nada. Se obtiene `Referencia de reversa reutilizada con payload diferente` en vez del mismo `id_reversa`. No genera una segunda reversa, pero deja al cliente sin confirmación de la operación financiera ya registrada.

**Corrección localizada:** usar ausencia de fecha como un valor estable de la solicitud (p. ej. DEFAULT NULL), asignar fecha efectiva solo al crear el movimiento y comparar en replay la fecha únicamente si el cliente la especificó; alternativamente, congelar y reenviar una fecha explícita desde el primer intento. La solución debe cubrir también llamadas directas que omiten el parámetro.

### [P2] Un Admin con Cierres pero sin Sueldos pierde el catálogo de periodos

**Anclas:** SQL98 ahora exige permiso exacto `LIQUIDACIONES` al administrador sin flag. No reemplaza `f_get_tb_compensacion_periodo`, cuyo snapshot invoca `f_private_compensacion_contexto('LIQUIDACIONES','CONSULTAR')` de forma incondicional. `src/features/compensaciones/cierres/cierres-page.tsx` carga los periodos con `liquidacionesService.getPeriods()`.

**Reproducción aislada:** Admin activo rol 1, flag false, únicamente `/compensaciones/cierres` asignado. La prevalidación directa de un periodo conocido está autorizada por CIERRES. Abrir Cierres provoca `f_get_tb_compensacion_periodo`, que falla por no tener `/compensaciones/liquidaciones`; la UI no puede seleccionar periodo. No dar permiso de Sueldos como arreglo: ampliaría el acceso de la persona.

**Corrección localizada:** catálogo de periodos autorizado expresamente desde CIERRES y con DTO apropiado, o resolver el catálogo compartido mediante uno de los permisos reales sin conceder acceso a las RPC de liquidaciones. Confirmar la integración cuando termine el agente UI.

## Riesgos iniciales resueltos en SQL98 revisado

- La ruta exacta de LIQUIDACIONES/CIERRES se valida para Admin sin flag.
- La exclusión de ficha propia consulta `c.id_usuario` directamente, sin depender del estado ACTIVO: cubre la ficha propia inactiva.
- Pagos/reversas conservan el orden de bloqueo y agregan advisory lock por referencia.
- El pago busca replay antes de rechazar el estado PAGADA y persiste el payload en una etapa de auditoría; no se reporta la ausencia de esa etapa, porque el propietario la agregó mientras se revisaba.
- La versión de cierre incluye la política, snapshots, eventos, ajustes, asistencia y solicitudes; el wrapper compara después de bloquear.

## Límites de verificación

Revisión estática de SQL98, generador, DDL/GRANT anteriores, snapshots y llamadas actuales del servicio. Reproducciones deducidas del flujo de código; no se ejecutaron contra PostgreSQL. UI de otros agentes todavía en trabajo: no se modificó ni se emite dictamen final de sus pantallas. Solo se creó/actualizó este reporte.
