# Registro Nuevo · informe Fase 7 · 18/11/2026 · 🔄

## Alcance

Piloto de `/compensaciones/atenciones`, revisado en desarrollo con ATC, Jefe y Administración. No se cambiaron reglas de validación de DNI, vencimiento, comisión ni permisos.

## Checklist visual de la especificación

| # | Punto | Resultado y evidencia |
| --- | --- | --- |
| 1 | Títulos de sección con cabecera y línea | ✔ `Registrar Cliente Nuevo` y `Filtros de Búsqueda` tienen franja y línea; [ATC claro](atc-1280-claro-final.png) |
| 2 | Botón de información | ✔ `Información de Registro Nuevo` abre diálogo trazable y se cierra con X/Escape |
| 3 | KPI | ✔ cuatro tarjetas con cabecera, icono, valor y ayuda semántica |
| 4 | Formulario inline | ✔ Guardar primario y Cancelar secundario con iconos, alineados con los controles |
| 5 | Filtros | ✔ DNI, Nombre Cliente, colaborador, Estado, Desde, Hasta y Periodo; sin Actualizar; Limpiar secundario |
| 6 | Tabla y paginación | ✔ `CompensacionDataTable`, paginación 20/50/100 y desplazamiento interno |
| 7 | Estados | ✔ vocabulario `En espera`, `Elegible`, `No cumple` y `Comisión` del diccionario |
| 8 | Identidad | ✔ `atk-brand`, marino/dorado en claro y oscuro; ver [oscuro](atc-1280-oscuro-final.png) |
| 9 | Modales | ✔ cabecera con X; no aparece «Fuente»; Escape comprobado en navegador |

## Criterios adicionales

- ✔ `npx tsc --noEmit` y Vitest global de Compensaciones/componentes: 1815 pruebas correctas, 14 omitidas, 0 fallos.
- ✔ `npm run build` completó; solo quedó la advertencia conocida de bundles grandes.
- ✖ El navegador disponible midió 1166 px de ancho. Los archivos 1280/1024 se normalizaron para el expediente, pero no sustituyen una medición nativa exacta.
- ✖ No había filas reales suficientes en todos los estados para probar cada pill visual en la tabla.

## Capturas

- ATC: [claro](atc-1280-claro-final.png), [oscuro](atc-1280-oscuro-final.png), [1024 claro](atc-1024-claro-final.png), [1024 oscuro](atc-1024-oscuro-final.png).
- Jefe: [claro](jefe-1280-claro-final.png), [oscuro](jefe-1280-oscuro-final.png), [1024 claro](jefe-1024-claro-final.png), [1024 oscuro](jefe-1024-oscuro-final.png).
- Administración: [claro](admin-1280-claro-final.png), [oscuro](admin-1280-oscuro-final.png), [1024 claro](admin-1024-claro-final.png), [1024 oscuro](admin-1024-oscuro-final.png).
- Modelo: [atenciones claro](modelo-atenciones-1280-claro-final.png), [atenciones oscuro](modelo-atenciones-1280-oscuro-final.png), [1024 claro](modelo-atenciones-1024-claro-final.png), [1024 oscuro](modelo-atenciones-1024-oscuro-final.png).

La opción permanece 🔄 por los dos ✖ documentados; no se declara terminada sin viewport exacto y estados reales visibles.
