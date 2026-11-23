# Informe backend · Colaboradores

Fecha: 18/11/2026 · sin cambios de backend.

## Contratos revisados

- `colaboradores.service.ts` mantiene la llamada a `f_get_tb_compensacion_colaborador_ficha` con `p_busqueda`, estado, sede, cargo, fecha de referencia, página y tamaño.
- `p_busqueda` se delega al lector base y filtra en servidor por `nombre_completo`, `numero_documento` y `codigo_huellero`; por eso B2 queda cubierto para nombre/DNI.
- El contrato conserva `resumen`, `total` y `total_paginas`; los KPI y la paginación no se calculan sumando la página visible.
- El alcance de Jefatura continúa limitado por el RPC/servicio a su equipo; Administración conserva los catálogos y acciones autorizadas.
- No se modificaron funciones SQL, tablas, permisos, cálculos ni archivos bajo `/operaciones/*`.

## Checklist B-a…B-e

| Punto | Resultado |
| --- | --- |
| B-a contrato y RPC | ✔ contrato existente verificado |
| B-b filtros nombre/DNI | ✔ `p_busqueda` server-side (B2) |
| B-c paginación | ✔ `total` y `total_paginas` del servidor |
| B-d alcance por perfil | ✔ Jefe por equipo; Admin global autorizado |
| B-e KPI/resumen | ✔ valores provenientes del servicio |

Conclusión: **Sin backend** para esta refactorización visual; no se generó ni instaló SQL.
