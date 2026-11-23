# 12 · Asistencia

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/asistencia` |
| Perfiles | ATC, Jefe, Admin |
| Carril | C6 |
| Archivos | asistencia/asistencia-page.tsx (552 líneas, <table> propia), asistencia-status-badge.tsx |
| Servicio / SQL | servicios de asistencia |

## Reglas cerradas y notas
El Jefe envía justificación al Administrador. Riesgo ALTO: formularios largos; migrar la tabla a DataTable solo si conserva toda la información (D7).

## Backend probable
B2 (búsqueda nombre/DNI si falta).

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 12. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Panel en capas (`CompensacionPanel`) en vez de cabecera con línea | asistencia-page.tsx:16, asistencia-page.tsx:311, asistencia-page.tsx:314, asistencia-status-badge.tsx:5, asistencia-status-badge.tsx:70, asistencia-status-badge.tsx:84 |
| Cabecera propia en capas (`pt-3 pb-5`) en vez de línea | asistencia-solicitudes-table.tsx:146 |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
