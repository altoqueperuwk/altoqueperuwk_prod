# 07 · Chats por DNI

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/chats-dni` |
| Perfiles | ATC, Admin (no Jefe) |
| Carril | C3 |
| Archivos | chats-dni/chats-dni-page.tsx |
| Servicio / SQL | chats-dni.service.ts (5 RPC), SQL122 |

## Reglas cerradas y notas
DNI único por mes; no crea clientes; solo si el mes no tiene Pancake.

## Backend probable
B2 (búsqueda nombre/DNI si falta).

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 3. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Panel en capas (`CompensacionPanel`) en vez de cabecera con línea | chats-dni-page.tsx:21, chats-dni-page.tsx:177, chats-dni-page.tsx:183, chats-dni-page.tsx:184, chats-dni-page.tsx:189, chats-dni-page.tsx:190, chats-dni-page.tsx:193, chats-dni-page.tsx:194 … (+3) |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
