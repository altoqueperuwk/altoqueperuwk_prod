# 10 · Dashboard (Resumen)

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/resumen` |
| Perfiles | ATC, Jefe, Admin |
| Carril | C5 |
| Archivos | resumen/compensaciones-resumen-page.tsx, dashboard-personal.tsx, jefatura-page.tsx, facturacion-page.tsx |
| Servicio / SQL | servicios de resumen/jefatura |

## Reglas cerradas y notas
Muestra dinero: riesgo ALTO, no cambiar cifras. Jefe: Liderazgo, Mis Observaciones y Consecuencias, pestañas Resumen/Bonos/Comisiones/Penalidades. Tolerancia Cero Digital como aviso.

## Backend probable
B6 (KPI/totales desde servidor).

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 9. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Panel en capas (`CompensacionPanel`) en vez de cabecera con línea | compensaciones-resumen-page.tsx:15, compensaciones-resumen-page.tsx:52, compensaciones-resumen-page.tsx:71, compensaciones-resumen-page.tsx:105, compensaciones-resumen-page.tsx:140, compensaciones-resumen-page.tsx:329, compensaciones-resumen-page.tsx:378, compensaciones-resumen-page.tsx:381 … (+15) |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
