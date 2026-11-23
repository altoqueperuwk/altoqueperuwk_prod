# 05 · Backend · SQL 140 Actividad

## 1. Principio

Solo lectura. Compensaciones **no** modifica `tb_operacion_proceso` ni su flujo. El volumen no crea bonos ni penalidades.

## 2. Contrato propuesto

Función `f_get_compensacion_pagos_actividad(p_periodo, p_id_usuario DEFAULT NULL)`, seguridad como las demás de Pagos (usuario autenticado; Jefe Superior y Administrador pueden consultar otros; el resto solo a sí mismo).

Fuente: `tb_operacion_proceso` (`id_usuario`, `id_usuario_gestor`, `id_usuario_reasignado`, `flag_derivado`, `id_usuario_deriva`, `tipo_servicio`, banco de salida, `estado`). Confirmar nombres reales de columnas leyendo el esquema antes de escribir.

Devuelve por colaborador:

| Campo | Significado |
| --- | --- |
| `operaciones_pagadas` | Operaciones pagadas en el periodo |
| `monto_pagado` | Suma de montos pagados |
| `derivadas`, `recibidas` | Derivadas a otros / recibidas de otros |
| `dias_cierre_a_tiempo` | Días con cierre dentro de 48 h |
| `carga_cartera` | Operaciones por cartera/banco de salida |
| `id_operacion_ref` por fila de detalle | Para la flecha "Ver en Operaciones" |

Cada indicador es un dato; no hay umbrales ni montos de bono.

## 3. Datos de prueba (D1)

Antes de diseñar la UI, cargar en **desarrollo** datos representativos para los 4 cargos de Pagos: operaciones pagadas en distintos bancos, derivadas y recibidas, cierres a tiempo y tardíos, reasignaciones. Marcar los datos como de prueba (se pueden borrar). No alterar operaciones reales: crear registros propios o usar los existentes solo para lectura.

## 4. Pruebas y despliegue

1. Escribir `backend/backend_implementacion/140.compensaciones_pagos_actividad.sql`.
2. `scripts/verificar-pagos-actividad.cjs` (mismo formato que `verificar-dashboard-estado-grupos.cjs`): primero con ROLLBACK, luego `--apply`. Usar `scripts/db-development.cjs`.
3. Casos: usuario propio, Jefe Superior consultando a otro, cargo sin permiso (error), periodo sin datos (vacío), sin escritura en `tb_operacion_proceso`.
4. Actualizar `00.indice_backend_implementacion.md`.
