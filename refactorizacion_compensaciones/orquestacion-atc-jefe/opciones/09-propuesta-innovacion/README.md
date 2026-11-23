# 09 · Propuesta de Innovación

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/otros-bonos/propuesta_innovacion` |
| Perfiles | ATC, Jefe, Admin |
| Carril | C4 |
| Archivos | evidencias/otros-bonos-page.tsx (parte innovación), innovacion-propuesta-dialog.tsx, innovacion-info-dialog.tsx |
| Servicio / SQL | SQL120 |

## Reglas cerradas y notas
Título y descripción obligatorios; borrador/enviar/editar/eliminar con confirmación; Jefe: el importe lo fija Administración. Pedido C4-1: botón de información en evidencias-page.tsx (archivo compartido: tramitar por pedido).

## Backend probable
Ninguno esperado.

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 5. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Panel en capas (`CompensacionPanel`) en vez de cabecera con línea | evidencias-page.tsx:23, evidencias-page.tsx:619 |
| Etiqueta `Buscar` o buscador único (`Nombre o DNI de cliente`) | evidencias-page.tsx:772 |
| Botón `Limpiar` en primary (debe ser secondary) | evidencias-page.tsx |
| Archivo > 500 líneas | evidencias-page.tsx (1035 líneas) |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
