# 08 · SafetyPay (Meta de Sede)

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/otros-bonos/meta_sede_safetypay` |
| Perfiles | ATC, Jefe, Admin |
| Carril | C4 |
| Archivos | evidencias/safetypay-* (page 587 líneas, columns, filtros, info-dialog), meta-sede-revision-*, calidad-diaria-panel.tsx |
| Servicio / SQL | SQL116 (cuota diaria por sede), servicios de meta de sede |

## Reglas cerradas y notas
Captura registra en Interbank/SafetyPay; ATC ve su sede; edición/eliminación solo pendiente. Riesgo ALTO: cuota y revisión. No cambiar cálculos.

## Backend probable
B2, B5/B6 si hay listas o KPI en cliente.

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 13. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Panel en capas (`CompensacionPanel`) en vez de cabecera con línea | calidad-diaria-panel.tsx:12, calidad-diaria-panel.tsx:118, calidad-diaria-panel.tsx:197, safetypay-meta-summary.tsx:5, safetypay-meta-summary.tsx:32, safetypay-meta-summary.tsx:76, safetypay-meta-summary.tsx:79, safetypay-meta-summary.tsx:82 … (+9) |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
