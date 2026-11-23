# Informe · Asistencia

Fecha: 18/11/2026 · perfiles objetivo: ATC, Jefe y Admin · ruta `/compensaciones/asistencia`.

## Barrido antes → después

- KPI: se reemplazaron las capas `pt-3/pb-5` por `CompensacionPanel` estándar, con franja, línea, valor y ayuda.
- Registro administrativo de archivo: la `<table>` propia se movió a `AsistenciaArchivoPanel` y `CompensacionDataTable`, conservando Archivo, Estado y Confirmado (fecha y hora).
- Filtros: orden Persona/Sede/Estado/Desde/Hasta/Periodo/Limpiar; etiquetas visuales ocultas, aplicación automática, sin Actualizar y Limpiar secondary.
- Estados de entrada, salida y día continúan con `CompensacionEstado`/diccionario; no se cambiaron montos, reglas ni permisos.
- El formulario largo de carga/corrección y la justificación del Jefe se conservaron; el Jefe sigue enviando solicitudes al Administrador.
- `asistencia-page.tsx` quedó en 485 líneas. La tabla de solicitudes ya usa DataTable, pero su cabecera propia está en el archivo congelado `asistencia-solicitudes-table.tsx`; se dejó pedido documentado.

## Checklist visual (especificación §9)

| Punto | Resultado |
| --- | --- |
| Cabeceras con franja y línea | ✔ KPI, filtros, archivo y tabla principal; ✖ solicitudes por dependencia congelada |
| Registro/formulario alineado al piloto | ✔ se conservan los formularios existentes y su chrome |
| KPI con icono, valor, ayuda y tono semántico | ✔ |
| Filtros sin etiquetas visibles y sin Actualizar | ✔ |
| Limpiar secondary al final | ✔ |
| DataTable, celdas y paginación | ✔ tabla de jornadas y archivo; solicitudes ya era DataTable |
| Estados con StatusBadge | ✔ entrada, salida y día |
| Avisos y modales | ✔ useAlert y modales con X existentes |
| Identidad y responsive | ✔ tokens semánticos comprobados en ambos temas; ✔ capturas claro/oscuro persistidas; ✖ el viewport nativo disponible fue 1166 px y los anchos 1280/1024 se normalizaron |

## Criterio de terminado

| Punto | Resultado |
| --- | --- |
| 1. Identidad marino/dorado | ✔ `html.atk-brand` observado en ambos temas y capturas guardadas |
| 2. Estados con StatusBadge | ✔ |
| 3. Vocabulario global | N/A: la ruta muestra estados de asistencia, no estados económicos |
| 4. Servicio normalizado | N/A: no muestra `tipo_servicio` |
| 5. Avisos por centro único | ✔ `useAlert`/`AlertMessage` existentes |
| 6. DataTable sin tabla propia | ✔ jornadas y archivo; ✖ cabecera de solicitudes requiere el pedido congelado |
| 7. Filtros estándar | ✔ periodo mensual, aplicación automática y Limpiar secondary |
| 8. Modales | ✔ corrección, carga y resolución conservan X y sin Fuente |
| 9. KPI | ✔ paneles estándar y métricas del servidor |
| 10. Responsive claro/oscuro | ✖ capturas ATC/Jefe/Admin guardadas y normalizadas a 1280/1024; el viewport CUA real fue 1166 px |
| 11. Acciones por perfil | ✔ no se ampliaron acciones; la justificación del Jefe conserva el envío al Administrador |

## Verificación

- `npx tsc -p tsconfig.app.json --noEmit --pretty false`: ✔ sin errores.
- `npx vitest run src/features/compensaciones/asistencia`: ✔ 77 pruebas, 3 omitidas; 0 fallos.
- Navegador: ✔ ATC, Jefe y Admin observados; filtros sin botón Actualizar, `html.atk-brand` activo y panel de solicitudes/importación visibles.
- No se ejecutó SQL ni se tocó `/operaciones/*`.

Capturas: [ATC claro](atc-1280-claro-final.png), [ATC oscuro](atc-1280-oscuro-final.png), [Jefe claro](jefe-1280-claro-final.png), [Jefe oscuro](jefe-1280-oscuro-final.png), [Admin claro](admin-1280-claro-final.png), [Admin oscuro](admin-1280-oscuro-final.png). La opción queda **🔄** por el viewport nativo y la cabecera de solicitudes fuera del alcance congelado.
