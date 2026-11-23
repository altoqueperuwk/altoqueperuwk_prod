# 11 · Centro de Trabajo

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/resumen?vista=centro` |
| Perfiles | ATC, Jefe |
| Carril | C5/C8 |
| Archivos | centro-trabajo/centro-trabajo-page.tsx, shared/compensaciones-navigation.ts |
| Servicio / SQL | ninguno (accesos) |

## Reglas cerradas y notas
Accesos rápidos a las mismas rutas autorizadas; Dashboard primero, Asistencia después; 13 opciones para Jefe. Menú ≠ autorización.

## Backend probable
Ninguno.

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 1. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Panel en capas (`CompensacionPanel`) en vez de cabecera con línea | centro-trabajo-page.tsx:11, centro-trabajo-page.tsx:85, centro-trabajo-page.tsx:128 |
| Etiqueta `Buscar` o buscador único (`Nombre o DNI de cliente`) | centro-trabajo-page.tsx:91 |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
