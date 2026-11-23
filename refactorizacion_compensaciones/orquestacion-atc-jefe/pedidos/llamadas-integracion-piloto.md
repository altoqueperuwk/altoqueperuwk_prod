# Llamadas · integración del orquestador

La página y el servicio de Llamadas están en `evidencias-page.tsx` y `evidencias.service.ts`, compartidos con otras categorías. El orquestador integra solo la rama LLAMADA: filtros separados, cuatro KPI con panel propio, comisión como badge y el nuevo lector exclusivo. Los componentes llamados por otras categorías conservan lector/controles. Se activa la identidad aprobada en la página compartida. Sin cambios a Operaciones ni facultades de ATC; su fila usa LlamadaActions según contexto del servidor.
