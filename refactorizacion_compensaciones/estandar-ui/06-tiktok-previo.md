# 06 · TikTok Live · Reporte Previo

17/11/2026. Cuarta ruta, después de Referidos, Llamadas y Tarjetas Erróneas. Se comprobó `/compensaciones/otros-bonos/tiktok_live` con Atención al Cliente antes de los cambios específicos; consulta mensual vacía.

La ruta usa `EvidenciasPage` → `TiktokClientesPage` → `ClientesNuevosPage tiktok`; no existe un archivo separado `tiktok-clientes-page.tsx`. Reutiliza el formulario, tabla, estados, avisos e información de Registro Nuevo. Se revisaron el servicio LIVE, sus pruebas y los diálogos compartidos de información/adjuntos.

- Conservar los KPI, las diez columnas con Acciones, filtros separados, permisos y paleta anterior. No activar `atk-brand`.
- Reutilizar la captura y diálogos existentes; precisar que falta adjuntar la captura al validar y aplicar a Limpiar el estilo aprobado, solo en TikTok.
- Conservar validación automática del documento, imágenes obligatorias, envío al servicio LIVE y bloqueo de consulta/edición según el perfil. Sin cambiar plazos ni cálculos.
- El filtro de colaborador ya utiliza nombre parcial o documento exacto en SQL127. Comprobar la versión instalada mediante metadatos de solo lectura, sin preparar otra evolución SQL.

![Antes, 1280 px oscuro](verificacion/06-tiktok-antes-1280-oscuro.jpg)
