# 05 · Tarjetas Erróneas

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/tarjetas-erroneas` |
| Perfiles | ATC, Admin (RETIRADA para Jefe) |
| Carril | C2 |
| Archivos | evidencias/tarjeta-tercero-form, tarjeta-adjuntar-popup, tarjeta-info-dialog, tarjetas-* |
| Servicio / SQL | tarjetas-evidence.service.ts, SQL130 |

## Reglas cerradas y notas
Evidencia privada adjunta + URL histórica. Probar que el Jefe NO la ve ni en menú ni en Centro y que redirige.

## Backend probable
Ninguno esperado.

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 4. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

Sin brechas en el barrido estático (aun así compara en pantalla con atenciones).

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
