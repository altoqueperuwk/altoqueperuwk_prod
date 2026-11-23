# 04 · Llamadas

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/llamadas` |
| Perfiles | ATC, Jefe, Admin |
| Carril | C2 |
| Archivos | evidencias/llamada-form, llamada-actions, llamadas-filtros, llamada-info-dialog |
| Servicio / SQL | SQL129 |

## Reglas cerradas y notas
ATC no recibe RPC administrativas de edición/anulación: no mostrar acciones que el servidor niega.

## Backend probable
Ninguno esperado (búsqueda ya en SQL129).

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 5. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

Sin brechas en el barrido estático (aun así compara en pantalla con atenciones).

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
