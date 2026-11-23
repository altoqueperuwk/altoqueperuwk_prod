# 06 · Atención Calificada

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/calificaciones` |
| Perfiles | ATC, Jefe, Admin |
| Carril | C3 |
| Archivos | evidencias/calificaciones-page.tsx, calificacion-* |
| Servicio / SQL | calificacion-publica.service.ts, calificacion-operaciones.service.ts |

## Reglas cerradas y notas
QR/enlace integrado; ATC vincula operaciones del mismo DNI; sin input Pancake.

## Backend probable
B2 (búsqueda nombre/DNI si falta), B6 (KPI desde servidor).

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 12. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Panel en capas (`CompensacionPanel`) en vez de cabecera con línea | calificaciones-chart.tsx:2, calificaciones-chart.tsx:34, calificaciones-chart.tsx:83, calificaciones-page.tsx:15, calificaciones-page.tsx:308, calificaciones-page.tsx:310 |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
