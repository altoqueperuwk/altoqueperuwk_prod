# 01 · Registro Nuevo

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/atenciones` |
| Perfiles | ATC, Jefe, Admin (solo lectura) |
| Carril | C1 |
| Archivos | src/features/compensaciones/atenciones/* (clientes-nuevos-page/columns/filtros/kpis, cliente-nuevo-form, captacion-*-dialog) |
| Servicio / SQL | clientes-nuevos.service.ts (6 RPC), SQL127 |

## Reglas cerradas y notas
Piloto del estándar. Tarjetas y filtro de estado aún con vocabulario viejo (En Seguimiento / Elegibles / No Cumple): renombrar SOLO la etiqueta visible según el diccionario (D2), manteniendo claves del backend. Decidir D4: LegacyAtencionesPage y pruebas viejas.

## Backend probable
B1 (solo si el RPC devuelve etiquetas en texto en vez de claves), B6 (KPI desde servidor), B5 (paginación servidor si filtra en memoria).

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 12. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Botón `Limpiar` en primary (debe ser secondary) | clientes-nuevos-filtros.tsx |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
