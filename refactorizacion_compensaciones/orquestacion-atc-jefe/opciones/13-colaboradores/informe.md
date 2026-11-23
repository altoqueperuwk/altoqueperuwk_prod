# Informe · Colaboradores

Fecha: 18/11/2026 · perfiles objetivo: Jefe y Administración · ruta `/compensaciones/colaboradores`.

## Resultado

- La página usa el patrón compartido de Compensaciones: KPI y filtros con franja, línea separadora y fondo frontal.
- El filtro se aplica automáticamente por nombre o DNI; no hay etiqueta visible «Buscar» ni botón «Actualizar».
- «Limpiar» queda como acción secundaria al final. Jefatura conserva solo `Nombre o DNI Colaborador`, `Vigente al` y `Estado`, según su alcance de equipo.
- La tabla usa `DataTable`, muestra `Nombre Completo` sin truncarlo, mantiene DNI separado y conserva estados semánticos.
- Administración conserva formulario de alta, filtros de sede/cargo y acciones de ficha/edición. Jefatura no monta ficha ni acciones de fila.
- El registro inline de «Nuevo Colaborador» usa ahora la cabecera compartida con línea separadora; el contenido ya no invade la franja del título ni conserva esquinas superiores duplicadas.
- No quedan imports ni referencias a `colaborador-detail-drawer`/`detail-drawer`.

## Checklist visual y funcional

| Punto | Resultado |
| --- | --- |
| Cabeceras de sección con franja y línea | ✔ KPI, Nuevo Colaborador y Filtros |
| Registro alineado al piloto | ✔ Administración conserva el formulario; Jefatura no lo ve |
| KPI con valor y tono semántico | ✔ |
| Filtros sin etiquetas redundantes y sin Actualizar | ✔ |
| Limpiar secondary al final | ✔ |
| DataTable, celdas y paginación | ✔; nombres completos y DNI en columnas separadas |
| Estados con componente semántico | ✔ `CompensacionEstado` |
| Avisos y modales | ✔ flujo existente; el detalle de ficha queda solo para Administración |
| Responsive/identidad | ✖ tema marino/dorado observado y capturas ATC/Jefe/Admin guardadas; el viewport CUA real fue 1166 px |

## Alcance congelado pendiente

`colaborador-popup.tsx` aún supera 500 líneas; `cuentas-deposito-dialog.tsx` conserva un aviso nativo. La cabecera inline ya fue corregida, pero la división del popup y la homologación del aviso quedan registradas en el [pedido de formularios](../../pedidos/13-colaboradores-formularios.md) sin alterar reglas ni permisos.

## Verificación

- `npx tsc -p tsconfig.app.json --noEmit --pretty false`: ✔ sin errores.
- `npx vitest run src/features/compensaciones/colaboradores`: ✔ 75 pruebas, 1 omitida; 0 fallos.
- Navegador: ✔ Jefe y Administración revisados; Jefe muestra únicamente KPIs, filtros de equipo y tabla sin acciones; Administración muestra alta, ficha y edición. ATC recibe 403 esperado. Capturas: [Jefe claro](jefe-1280-claro-final.png), [Jefe oscuro](jefe-1280-oscuro-final.png), [Admin claro](admin-1280-claro-final.png), [Admin oscuro](admin-1280-oscuro-final.png).
- B2: ✔ búsqueda remota por nombre/DNI; no se modificó SQL.
- No se tocó `/operaciones/*`.

La opción queda **🔄** por viewport nativo pendiente y los archivos hijos congelados; no se marca ✅ mientras exista un ✖.
