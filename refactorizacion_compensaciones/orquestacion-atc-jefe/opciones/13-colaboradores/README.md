# 13 · Colaboradores

| Campo | Valor |
| --- | --- |
| Ruta | `/compensaciones/colaboradores` |
| Perfiles | Jefe, Admin (no ATC) |
| Carril | C6 |
| Archivos | colaboradores/colaboradores-page.tsx (489 líneas) |
| Servicio / SQL | servicios de colaboradores |

## Reglas cerradas y notas
Jefe: solo KPIs y DataTable de su equipo, SIN ficha. Nombre completo para todos.

## Backend probable
B2 (búsqueda nombre/DNI si falta).

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 13. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Panel en capas (`CompensacionPanel`) en vez de cabecera con línea | colaborador-ficha-layout.tsx:2, colaborador-ficha-layout.tsx:17, colaborador-ficha-layout.tsx:26, colaborador-ficha-layout.tsx:28, colaborador-ficha-layout.tsx:35, colaborador-ficha-layout.tsx:36, colaborador-ficha-layout.tsx:40, colaborador-ficha-layout.tsx:45 … (+6) |
| Avisos viejos (`addToast`/`useToast`/`InlineAlert`/`role="alert"`) | cuentas-deposito-dialog.tsx:46 |
| Archivo > 500 líneas | colaborador-popup.tsx (594 líneas) |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)
