# 14 · Incidencias del equipo

| Campo          | Valor                                                                                                             |
| -------------- | ----------------------------------------------------------------------------------------------------------------- |
| Ruta           | `/compensaciones/incidencias`                                                                                     |
| Perfiles       | Jefe, Admin; ATC recibe                                                                                           |
| Carril         | C7                                                                                                                |
| Archivos       | incidencias/incidencias-equipo-page.tsx (551 líneas), incidencia-equipo-form.tsx, operaciones-adjuntar-dialog.tsx |
| Servicio / SQL | SQL124/125/131 (131 instalado solo en desarrollo)                                                                 |

## Reglas cerradas y notas

Una tabla Recibidas/Enviadas; formulario siempre visible; 7 tipos; adjuntar operación por DNI/código. Uniforme/Indisciplina del Jefe bloqueado (D3): no tocar. D4: incidencia-popup.tsx y pruebas viejas.

## Backend probable

SQL131 quedó instalado solo en desarrollo después de la verificación reversible. B4 continúa bloqueado por D3.

## Brechas detectadas hoy (auditoría estática 18/11/2026)
Archivos revisados: 19. Corregir **todas** antes de cerrar; el informe debe decir cómo quedó cada una.

| Brecha | Dónde |
| --- | --- |
| Panel en capas (`CompensacionPanel`) en vez de cabecera con línea | caza-errores-option-page.tsx:15, caza-errores-option-page.tsx:163, caza-errores-option-page.tsx:169, caza-errores-shell.tsx:2, caza-errores-shell.tsx:6, hallazgo-expediente-dialog.tsx:14, hallazgo-expediente-dialog.tsx:122, hallazgo-expediente-dialog.tsx:187 … (+18) |
| Etiqueta `Buscar` o buscador único (`Nombre o DNI de cliente`) | caza-errores-option-page.tsx:193 |
| Archivo > 500 líneas | incidencia-detail-modal.tsx (707 líneas), incidencia-popup.tsx (766 líneas), incidencias-equipo-page.tsx (541 líneas) |

Prompts: [prompt-frontend.md](prompt-frontend.md) · [prompt-backend.md](prompt-backend.md)

## Alcance ampliado (18/11/2026): absorbe Mal Flujo, Conversación al Aire y Error en Registro

El formulario unificado ya cubre esos conceptos como tipos (`MAL_FLUJO`, `ERROR_REGISTRO`, `ERROR_DATOS`, flujo CAZA). Las rutas sueltas `/compensaciones/mal-flujo-safetypay`, `/conversacion-al-aire` y `/error-registro-codigo` ahora redirigen a la ruta unificada y dejaron de aparecer en menú, Centro y política de Jefatura. Esta opción debía:

1. Confirmar que cada concepto de las 3 rutas sueltas existe y funciona en el formulario unificado (códigos de penalidad, observaciones, selector del dato errado, máx. 2 checkbox por columna). Lo que falte se añade al formulario unificado.
2. Convertir las 3 rutas en redirecciones a `/compensaciones/incidencias`, quitarlas del menú, del Centro y de la política de Jefe. La verificación está cubierta por pruebas de navegación.
3. Dejar los formularios `caza-errores-*` congelados en el pedido D4 hasta confirmar que no quedan imports activos; no se eliminan durante esta entrega de riesgo alto.
