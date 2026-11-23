# Verificación de Llamadas — 19/10/2026

- 39 pruebas frontend aprobadas, 0 fallos: `pruebas.json` (registro, reintentos, permisos/contexto, contacto y rangos/calendario).
- `npm run build`: correcto; advertencia de tamaño de chunks, sin errores.
- Pruebas SQL en desarrollo: cliente nuevo + llamada + celular en una transacción; idempotencia; celular opcional conservado; búsqueda por registrador; aislamiento Ivonne/Nicolle; denegación anónima. Fixtures revertidos.
- Funciones instaladas únicamente en desarrollo. Producción no modificada. Respaldo y reporte en `refactorizacion_compensaciones/ejecuciones/llamadas-contacto-2026-10-19T05-43-41-428Z`.
- DOM: consulta automática a los 8 dígitos completó nombre y celular (`autocompletado-dom.txt`). Cancelar dejó los tres campos vacíos. No se guardaron llamadas ni clientes durante las pruebas de navegador.
- DOM: calendario con 12 meses y navegación 2026→2025, selección de setiembre de 2025 y tabla vacía comprobada (`filtro-mes-dom.txt`). El período Hoy limpia el mes; se restauró octubre de 2026 y Todo tiempo.
- Capturas: `pantalla.png` y `calendario.png`. Formulario y filtros horizontales en el ancho disponible; orden título, KPIs, registro, tabla.

Esta validación cubre este cambio de Llamadas, no constituye una certificación global de seguridad de la aplicación.
