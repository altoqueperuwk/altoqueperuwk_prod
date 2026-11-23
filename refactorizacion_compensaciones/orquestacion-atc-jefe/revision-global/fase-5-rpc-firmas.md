# Fase 5 · barrido de firmas RPC · 18/11/2026

Se ejecutó un barrido estático sobre `src/` de las llamadas directas `.rpc(` y del wrapper compartido `rpc(`. No se encontró ningún consumidor que envíe la firma anterior por posición a los seis lectores.

| Función | Consumidor | Firma enviada por el frontend |
| --- | --- | --- |
| `f_get_compensacion_referidos_filtrados` | `src/features/compensaciones/evidencias/referidos.service.ts` | Objeto con `p_documento_cliente`, `p_nombre_cliente`, `p_colaborador`, fechas, estado y paginación. |
| `f_get_compensacion_llamadas_filtradas` | `src/features/compensaciones/evidencias/evidencias.service.ts` | Selección dinámica para categoría `LLAMADA`; objeto con los tres filtros separados y parámetros de consulta/paginación. |
| `f_get_compensacion_tarjetas_filtradas` | `src/features/compensaciones/evidencias/evidencias.service.ts` | Selección dinámica para `TARJETA_TERCERO`; mismo objeto separado, sin depender de la firma general. |
| `f_get_compensacion_calificaciones_filtradas` | `src/features/compensaciones/evidencias/calificacion-list.service.ts` | `.rpc()` directo con `p_documento_cliente`, `p_nombre_cliente`, `p_colaborador`, `p_comentario`, estrellas, estado, fechas y paginación. |
| `f_get_compensacion_atc_safetypay_panel_filtros` | `src/features/compensaciones/evidencias/safetypay-panel.service.ts` | `.rpc()` directo con DNI, nombre, colaborador, banco/código, duplicados, fechas y paginación. |
| `f_get_compensacion_equipo_incidencias` | `src/features/compensaciones/incidencias/incidencias.service.ts` | Wrapper `rpc` con `p_dni` y `p_codigo`, además de dirección, estado, fechas, búsqueda y paginación. |

## Resultado

✔ Los seis lectores consumen parámetros nombrados, no una lista posicional antigua. ✔ Las pruebas de servicio existentes cubren las claves nuevas donde aplica. ✔ El fallback de `evidencias.service.ts` a `f_get_tb_compensacion_evento` solo ocurre cuando no se activan filtros separados y no altera la firma de los seis lectores. ✔ No se eliminó ninguna función activa ni se cambió una firma instalada fuera de los scripts documentados.
