# 03 · Referidos

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/referidos` |
| Perfiles | ATC, Jefe, Admin |
| Carril | C2 |
| Archivos | evidencias/referidos-page.tsx, referido-*.tsx |
| Servicio / SQL | referidos.service.ts (11 RPC), SQL128 |

## Reglas cerradas y notas
Modelo de referencia ya con identidad activa. Solo pulir lo pendiente y confirmar paridad con el piloto.

## Backend probable
Ninguno esperado (búsqueda nombre/DNI ya hecha en SQL128).

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 12. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Panel en capas (`CompensacionPanel`) en vez de cabecera con línea | referidos-page.tsx:21, referidos-page.tsx:276, referidos-page.tsx:284, referidos-page.tsx:285, referidos-page.tsx:290, referidos-page.tsx:291, referidos-page.tsx:296, referidos-page.tsx:297 … (+3) |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
