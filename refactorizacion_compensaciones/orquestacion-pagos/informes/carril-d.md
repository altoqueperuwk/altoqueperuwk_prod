# Informe Carril D (backend) · 19/11/2026

Estado: D2 hecho e instalado en desarrollo; D1 resuelto sin escribir en operaciones reales (ver §3). Nada commiteado.

## 1. RPC `f_get_compensacion_pagos_actividad` (SQL 140)

`public.f_get_compensacion_pagos_actividad(p_periodo date, p_id_usuario bigint DEFAULT NULL, p_detalle_limite integer DEFAULT 200) RETURNS jsonb`

- `p_periodo`: cualquier fecha; se usa el mes calendario (Lima). `p_id_usuario`: `tb_usuario.id` (no el id de colaborador). `p_detalle_limite`: 1 a 500.
- Acceso (authenticated): Administrador (super admin) y Jefe Superior de Pagos pueden pasar otro usuario o NULL (= todos los colaboradores de Pagos activos). Cualquier otro cargo de Pagos solo a sí mismo (NULL = él). Otro usuario => error `Consulta exclusiva de tu actividad`. Perfil que no es Pagos => error de `f_private_compensacion_pagos_perfil`. `p_id_usuario` que no es de Pagos => `Selecciona un colaborador de Pagos`.
- Requisito: el usuario debe tener la ruta `/compensaciones/resumen` en `tb_permiso_usuario` (compuerta de `f_private_compensacion_contexto`).

Respuesta:

```
{ periodo, zona:"America/Lima", plazo_horas:48, es_admin, es_jefe_superior,
  colaboradores:[{ id_usuario, id_colaborador, nombre, cargo,
     operaciones_pagadas, monto_pagado, derivadas, recibidas,
     dias_con_pagos, dias_cierre_a_tiempo, dias_cierre_tardio, dias_cierre_pendiente,
     carga_cartera:[{ banco, operaciones, monto }] }],
  total_detalle, detalle_truncado,
  detalle:[{ id_usuario, id_operacion_ref, tipo:"PAGADA"|"DERIVADA"|"RECIBIDA", fecha,
     servicio, banco, monto, cierre_estado:"A_TIEMPO"|"TARDIO"|"PENDIENTE"|null (solo PAGADA),
     fecha_cierre, limite_cierre }] }   // orden fecha desc
```

Reglas: pagador = `coalesce(id_usuario_gestor,id_usuario)`; pagada = estado PAGADO con `fecha_pagado`, operación final (sin hijas) y no eliminada; monto = `coalesce(monto_transferencia_cliente, monto_deposito_cliente)`; banco = `nombre_banco_empresa_cuenta_salida` ("Sin banco" si vacío). Derivada: `flag_derivado` e `id_usuario_deriva` = colaborador (por `fecha_derivacion`). Recibida: `flag_derivado` con gestor actual = colaborador y no derivada por él. Cierre: `tb_caja_operativa_cierre` por `coalesce(id_caja_cierre_salida,id_caja_cierre)` con cierre >= pago; a tiempo si cierre <= `fecha_pagado + 48 h`; sin cierre y plazo vencido = TARDIO; sin cierre dentro de plazo = PENDIENTE. Un día cuenta A_TIEMPO solo si todas sus pagadas lo son; TARDIO si alguna lo es; si no, PENDIENTE. Sin umbrales ni montos de bono. Periodo sin datos: colaboradores con ceros y `detalle: []`.

Archivos: `backend/backend_implementacion/140.compensaciones_pagos_actividad.sql`, `refactorizacion_compensaciones/scripts/verificar-pagos-actividad.cjs` (ejecutar con `--pg-module=tmp/financial-db-runtime/node_modules/pg [--apply]`). Validado con ROLLBACK (propio, Jefe Superior a otro y a todos, Administrador, Operador rechazado al pedir otro, ATC rechazado, periodo vacío, límite de detalle, anon sin EXECUTE, `tb_operacion_proceso` idéntica antes y después) e instalado con `--apply`.

## 2. Rutas del rol Pagos (SQL 141)

Hallazgo: `rutas_permitidas` del servidor NO incluía `/compensaciones/incidencias` ni `/compensaciones/otros-bonos/bono_puntualidad` para rol 2, porque la lista blanca `f_private_compensacion_pagos_ruta_permitida` (SQL 89) las excluía, aunque exista el menú. Corrección: `141.compensaciones_pagos_rutas_incidencias_puntualidad.sql` amplía la lista blanca (solo permiso de menú; no asigna menús). Instalado en desarrollo, verificado en el mismo script.

Dato de configuración en desarrollo (no es código): solo el usuario 11 (bcp_uno, Operador) tiene menús de Compensaciones en `tb_permiso_usuario`; los usuarios 8, 9, 10 (Encargados y Jefe Superior) tienen 0 y el 12 no tiene `auth_user_id`. Para QA con esos perfiles hay que asignarles menús desde Seguridad (incluyendo `/compensaciones/resumen`, `/compensaciones/incidencias` y `/compensaciones/otros-bonos/bono_puntualidad`). No lo hice: es configuración de usuarios, no de código.

También para Carril B: la lista blanca ahora deja pasar la ruta de Incidencias, pero la RPC de incidencias debe aceptar el rol Pagos en modo lectura; no lo verifiqué.

## 3. D1 datos de prueba

En desarrollo hay 28 operaciones, todas del usuario 1 (administrador); ninguna de Pagos, sin derivadas ni reasignadas. La regla "nunca escribas en tablas de operaciones reales" me impidió insertar filas marcadas en `tb_operacion_proceso`. Solución: el verificador crea el conjunto representativo (4 pagadas del Operador con cierre a tiempo, tardío y sin cierre vencido en 3 días y 3 bancos; 2 recibidas por derivación del Jefe Superior y de un Encargado; 1 pagada del Jefe) en un SAVEPOINT y lo descarta siempre. Resultado esperado del Operador (usuario 11): 4 pagadas, S/ 830.50, 2 recibidas, 3 días (1 a tiempo, 2 tardíos), carga BBVA 2 / BCP 1 / Interbank 1. Para datos persistentes visibles en la UI hace falta decisión del orquestador (permitir filas de prueba marcadas en `tb_operacion_proceso`, que además disparan los triggers de seguimiento); mientras tanto Carril A usa el servicio simulado con esta misma forma.

---

## 4. SQL 142 · Control de Pagos para el Jefe Superior (pedido A-1) · instalado en desarrollo

`backend/backend_implementacion/142.compensaciones_pagos_control_jefe_superior.sql` amplía `f_get_compensacion_pagos_control` (misma firma): el cargo activo `JEFE_SUPERIOR_PAGOS` puede pasar otro `p_colaborador` de Pagos; el resto de Pagos sigue con `Consulta exclusiva de tus controles`. Devuelve `es_jefe_superior` (boolean) y, para el Jefe Superior, `colaboradores` con todo el equipo activo de Pagos. `puede_descargo` es true solo sobre incidencias propias. Funciones de escritura sin cambios (hash de `f_post/f_put_compensacion_pagos*` idéntico antes y después). Verificador: `scripts/verificar-pagos-control-jefe-superior.cjs` (ROLLBACK y luego `--apply`, ya instalado). Casos: Jefe ve 5 colaboradores y consulta a otro; Jefe con id no de Pagos rechazado; Operador y Encargado rechazados al pedir a otro; Admin sin cambios (`es_jefe_superior` false); ATC rechazado; `anon` sin EXECUTE. El pedido `pedidos/a-1.md` queda atendido. Nota de QA: como en 140, el Jefe Superior (usuario 10) necesita `/compensaciones/resumen` en `tb_permiso_usuario` (hoy no lo tiene en desarrollo).

## 5. D1 real · datos de prueba persistentes (autorizado por el usuario)

Script: `refactorizacion_compensaciones/scripts/pagos-datos-prueba.cjs --pg-module=tmp/financial-db-runtime/node_modules/pg` con `--simular` (ROLLBACK), `--apply` o `--limpiar`. Marca: `tb_operacion_proceso.observacion_tiempo = 'PRUEBA-PAGOS-ACTIVIDAD'`. Solo desarrollo. No se crearon cierres de caja: se reutiliza el cierre id 9 (fecha_cierre 19/11/2026 17:03 UTC) y las fechas son relativas a él.

Insertado (ids 803 a 810, tipo `Efectivizacion`):

| id | Quién | Qué |
| --- | --- | --- |
| 803 | Operador (usuario 11) | Pagada, BBVA, S/ 100, cierre a tiempo (19/11) |
| 804 | Operador | Pagada, BCP, S/ 250.50, cierre a tiempo (19/11) |
| 805 | Operador | Pagada, BBVA, S/ 400, cierre tardío (17/11) |
| 806 | Operador | Pagada, Interbank, S/ 80, sin cierre y plazo vencido (15/11) |
| 807 | Jefe Superior (10) | Derivada al Operador (gestor 11), BBVA, S/ 70, estado Pendiente |
| 808 | Encargado (9) | Derivada al Operador, BCP, S/ 90, estado Pendiente |
| 809 | Jefe Superior | Pagada propia, BBVA, S/ 300, cierre a tiempo |
| 810 | Encargado (9) | Pagada propia, Scotiabank, S/ 150, sin cierre vencido |

La RPC con datos persistentes devuelve para el Operador: 4 pagadas, S/ 830.50, 2 recibidas, 3 días (1 a tiempo, 2 tardíos). Jefe: 1 pagada y 1 derivada; Encargado (9): 1 pagada y 1 derivada.

Limpieza: `node refactorizacion_compensaciones/scripts/pagos-datos-prueba.cjs --pg-module=tmp/financial-db-runtime/node_modules/pg --limpiar` (borra solo las filas marcadas).

Efectos de triggers: `trg_compensacion_seguimiento` insertó 16 filas en `tb_compensacion_seguimiento_invalidacion` (2 por operación; es una cola de invalidación del seguimiento, sin importes). `trg_compensacion_atencion_safetypay_insertar` no generó filas. Ninguna otra tabla de compensaciones, rutas o caja cambió. Al limpiar, el trigger de borrado vuelve a encolar invalidaciones. Los pagos de prueba no son de clientes, por lo que `f_get_compensacion_pagos_control` (que exige cliente/DNI y permisos de operación) no los lista; solo los ve Actividad.

`verificar-pagos-actividad.cjs` ahora descarta estas filas dentro de su savepoint para seguir aislado.

## 6. SQL 143 · Incidencias en solo lectura para Pagos (hallazgo Ola 2) · instalado en desarrollo

Error exacto como usuario 11 (bcp_uno) en las 4 RPC de lectura: `Pagos: captura y consulta propias, sin gestion administrativa`. Causa: `f_private_compensacion_contexto('INCIDENCIAS','CONSULTAR')` rechaza el recurso INCIDENCIAS al rol 2 (la lista de recursos de Pagos no lo incluye).

Corrección (`backend/backend_implementacion/143.compensaciones_incidencias_lectura_pagos.sql`): nueva función privada `f_private_compensacion_incidencias_contexto_lectura()` (solo para Pagos exige asignación vigente de Pagos y el menú `/compensaciones/incidencias`; devuelve alcance PROPIO, `solo_responsable=true` y capacidades de escritura en false; para cualquier otro perfil delega en el contexto original). RPC tocadas, todas de lectura:
- `f_get_tb_compensacion_incidencia` (lista y resumen)
- `f_get_tb_compensacion_incidencia_personal` (lista por concepto: indisciplina, uniforme)
- `f_get_tb_compensacion_incidencia_catalogo` (catálogo)

No cambian `f_private_compensacion_contexto`, `f_get_compensacion_equipo_incidencias`, `f_get_compensacion_incidencia_revision_admin` ni ninguna función `f_post_*` (huella md5 idéntica). Pagos solo ve incidencias donde es el colaborador responsable (no las que solo reportó ni las ajenas). Verificador: `scripts/verificar-incidencias-lectura-pagos.cjs` (clona incidencias dentro de un SAVEPOINT; Admin conserva alcance global; Pagos sin menú es rechazado; anon sin EXECUTE).

Requisito de configuración en desarrollo: solo el usuario 11 tiene el menú `/compensaciones/incidencias`; los demás Pagos deben recibirlo desde Seguridad.

Complemento Puntualidad: `f_get_compensacion_mis_bonos_descuentos_detalle` con `p_vista='SEGUIMIENTO'` y `p_concepto` PAG_INDISCIPLINA o PAG_UNIFORME **ya responde sin error para rol 2** (usuario 11, noviembre 2026: `items: []`, `total: 0`, con nombre del concepto). No fue necesario corregirla. Si la UI sigue mostrando "Registros del Mes —" con total 0, es de presentación (Carril C/A: mostrar 0 en lugar de guion). Un código distinto (p. ej. `PAG_INDISCIPLINA_RECURRENTE`) sí da `Concepto invalido`.
