# 05 · Backend · permisos, validadores y datos de prueba

## 1. Principio

Marketing ya tiene sus 9 conceptos en el servidor: no hay función nueva de negocio. El backend de este paquete es **revisión de lo que el rol 6 puede leer** y, si el usuario lo decide, ajuste de quién valida. Todo en **desarrollo**, validado con ROLLBACK y luego `--apply` (`scripts/db-development.cjs`).

## 2. Qué se revisa (D1)

Lección de Pagos: el menú era correcto pero el servidor rechazaba al rol en la lista blanca de rutas (SQL 141) y en el contexto de Incidencias (SQL 143). Para el rol 6 se comprueba, llamando cada RPC con el usuario de Marketing (usuario de desarrollo del correo `hidasor258@…`, obtener su `id` en `tb_usuario`) dentro de una transacción:

| Recurso | Qué probar | Si falla |
| --- | --- | --- |
| Lista blanca de rutas del rol 6 | `rutas_permitidas` incluye `incidencias` y `otros-bonos/bono_puntualidad` (política del servidor equivalente a `f_private_compensacion_pagos_ruta_permitida`, SQL 89/141) | SQL 144: ampliar solo la lista blanca |
| Incidencias (lista, personal, catálogo) | Lectura propia sin error (patrón SQL 143: contexto de lectura que exige asignación vigente y menú, alcance propio, sin crear/revisar/aprobar) | SQL 145 con función de contexto de lectura para rol 6; escritura sin cambios (huella md5 idéntica) |
| `f_get_compensacion_mis_bonos_descuentos_detalle` (`SEGUIMIENTO`) | Acepta `MKT_UNIFORME` y `MKT_INDISCIPLINA` | Ampliar la lista de códigos del rol |
| Alerta Temprana | El Jefe de Tienda puede aprobar; de la aprobación nacen el bono de Marketing y la penalidad del asesor; el payload incluye el vínculo entre ambos | Informar a B; cambios solo con decisión del usuario |
| Recuperación | El servidor verifica 60 días de inactividad con las operaciones; revisa el Jefe de Tienda | Informar a A |

## 3. Datos de prueba (D3, sujeto a confirmación D-3)

Persistentes, marcados `PRUEBA-MARKETING`, con script `scripts/marketing-datos-prueba.cjs` (`--simular`, `--apply`, `--limpiar`; limpiar borra solo lo marcado). Conjunto mínimo para la QA: una campaña con video (pendiente, aprobada, rechazada), un cliente de Recuperación pendiente, una Alerta Temprana pendiente y otra aprobada con la penalidad del asesor ligada, una incidencia de Uniforme propia aprobada. No alterar registros reales; documentar ids y efectos de triggers en `informes/carril-d.md`.

## 4. Configuración del usuario de desarrollo (D4)

`tb_permiso_usuario` del usuario de Marketing: debe tener `/compensaciones/resumen`, `incidencias`, `otros-bonos/bono_puntualidad`, `otros-bonos/video_viral`, `otros-bonos/recuperacion_cliente`, `otros-bonos/alerta_temprana`. Es configuración de desarrollo, no código; el carril D la ajusta o la reporta.

## 5. Entrega

SQL con número desde el **144**, verificador por SQL en `refactorizacion_compensaciones/scripts/verificar-*.cjs` (ROLLBACK primero, luego `--apply`), adenda en `backend/backend_implementacion/00.indice_backend_implementacion.md` e `informes/carril-d.md` con las funciones tocadas y la huella antes/después de las funciones de escritura.
