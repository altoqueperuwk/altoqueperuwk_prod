# 02 · TikTok Live

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/otros-bonos/tiktok_live` |
| Perfiles | ATC, Jefe, Admin |
| Carril | C1 |
| Archivos | evidencias/tiktok-clientes* y reutiliza ClientesNuevosPage (modo tiktok) |
| Servicio / SQL | tiktok-clientes.service.ts |

## Reglas cerradas y notas
Captura LIVE obligatoria; el Jefe cobra solo clientes que registra. Reutiliza el piloto: no duplicar estilos.

## Backend probable
Normalmente ninguno (B3 opcional).

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 6. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Botón `Limpiar` en primary (debe ser secondary) | clientes-nuevos-filtros.tsx |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
