# 04 · Ola 1 · Carriles

Cada tarea cierra con `tsc` limpio, pruebas de su carpeta en verde (`--testTimeout=30000 --maxWorkers=3`) y un informe. La vista en navegador la hace el orquestador en la Ola 2.

## Carril A · Video Viral y Recuperación (`marketing/`)

| Id | Tarea |
| --- | --- |
| A1 | Dividir `marketing-capturas-page.tsx` (742 líneas) en piezas por sección (formulario de campaña, formulario de video, clientes recuperados, columnas, filtros) **sin cambiar comportamiento**; pruebas existentes en verde. Marcar A1 en [08](08-seguimiento.md) para desbloquear a B |
| A2 | Página **Video Viral** (`otros-bonos/video_viral`): registrar campaña y video con métricas manuales y evidencia (10,000 vistas, 500 likes, 5 comentarios); métricas como datos de la fila; título y textos propios |
| A3 | Página **Recuperación** (`otros-bonos/recuperacion_cliente`): registrar cliente con evidencia de la campaña; mostrar la verificación de los 60 días de inactividad que devuelve el servidor y "Valida: Jefe de Tienda"; sin Video Viral en esa pantalla |
| A4 | Estado único Pendiente / Aprobado / Rechazado con `opcionesEstado`; quitar columna y filtro "Estado de validación" y "Liquidado"; "Monto" sin "Importe"; `minWidth` donde haga falta a 1366 px |
| A5 | Pruebas de ambas páginas (con Marketing y Administrador en lectura) y de las rutas |

## Carril B · Alerta Temprana e Incidencias

| Id | Tarea |
| --- | --- |
| B1 | Incidencias en solo lectura para Marketing: extender `soloLectura = isFacturacion || isPagos || isMarketing` en `incidencias-page.tsx` y la rama de lectura de `incidencia-detail-content.tsx` (sin formulario, solo propias, "Penalidades aprobadas", cabecera "Colaborador"); Admin, Jefe, ATC, Facturación y Pagos sin cambios |
| B2 | Pruebas de B1 con Marketing y regresión con los demás perfiles |
| B3 | Alerta Temprana (tras A1): estado único de tres valores, sin "Estado de validación"; formulario con asesor, motivo (Error de Datos, Chat sin Respuesta, Conversación), título, evidencia y descripción; mostrar "Valida: Jefe de Tienda" |
| B4 | Contrapartida visible: en la fila aprobada mostrar el bono de Marketing (S/ 0.50) y el vínculo con la penalidad del asesor (referencia a la misma alerta); lo que el servidor no devuelva se pide a D, no se inventa en el cliente |
| B5 | Pruebas de B3–B4 |

## Carril C · Dashboard, Centro de Trabajo y verificación

| Id | Tarea |
| --- | --- |
| C1 | Dashboard con Marketing: Origen y flecha correctos para los 9 conceptos (ya mapeados en la Ola 0); ayuda del concepto; filtro por grupo |
| C2 | Centro de Trabajo: tarjetas de Marketing acordes al menú (Video Viral, Recuperación, Alerta Temprana, Puntualidad, Incidencias); solo salen si el servidor concede la ruta; sin la tarjeta única "Campañas" |
| C3 | Verificar con Marketing (lectura de código; sin editar): Asistencia sin Tardanza, Referidos, TikTok Live, Innovación, Puntualidad (vista personal; tablas de Uniforme e Indisciplina con `MKT_UNIFORME` / `MKT_INDISCIPLINA`: si `descuento-personal-table.tsx` o `puntualidad-page.tsx` no aceptan Marketing, pedido para el orquestador, como ocurrió con `PAG_*`) |
| C4 | Pruebas del Dashboard y del Centro de Trabajo con Marketing |

## Carril D · Backend (ver [05](05-backend.md))

| Id | Tarea |
| --- | --- |
| D1 | Revisar con el rol 6, en la transacción de verificación, las RPC que usarán las pantallas: Incidencias (lista, resumen, catálogo), `f_get_compensacion_mis_bonos_descuentos_detalle` con `MKT_*`, Alerta Temprana, Recuperación, y la lista blanca de rutas del rol; corregir con SQL 144+ solo permisos de lectura |
| D2 | Revisar quién valida Recuperación y Alerta Temprana (Jefe de Tienda) frente a SQL 91–93; informar; cambiar solo si lo decide el usuario (D-1) |
| D3 | Datos de prueba persistentes marcados `PRUEBA-MARKETING` (campaña con video, cliente recuperado, alerta pendiente y aprobada con su penalidad, incidencia propia) con script `--apply` / `--limpiar`; solo si el usuario lo confirma (D-3) |
| D4 | Qué menús faltan al usuario de Marketing de desarrollo (`tb_permiso_usuario`: Puntualidad, Incidencias, Video Viral, Recuperación); asignarlos si es solo configuración de desarrollo |

## Dependencias

B3–B5 ← A1. A2/A3 ← A1. C1 usa el mapa de la Ola 0. D1 desbloquea la QA de B1. B1–B2 y C son independientes.
