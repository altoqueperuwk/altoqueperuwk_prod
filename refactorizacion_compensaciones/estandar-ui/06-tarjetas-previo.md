# 06 · Tarjetas Erróneas · Reporte Previo

17/11/2026. Tercera ruta después de Referidos y Llamadas. El usuario inició sesión con Atención al Cliente y se comprobó el acceso a `/compensaciones/tarjetas-erroneas`. Consulta mensual vacía, sin datos personales en las capturas.

- Reutilizar el centro de avisos, diccionario, tabla compacta con scroll interno y selector mensual ya existentes.
- Conservar DNI, Cliente, Detectado por, Fecha detectada, Comisión, Estado, Notas y Acciones. Normalizar nombres completamente en mayúsculas mediante `NombreCell`, conservando el original en tooltip.
- Mantener todos los campos y las condiciones actuales del registro; agrupar sus problemas en una oración, marcar DNI/Nombre después de intentar guardar y situar Fecha al final.
- Conservar Adjuntar como popup, ampliación de notas, carga privada al guardar, idempotencia y limpieza de archivos temporales.
- Mantener la paleta anterior. La identidad adicional marino/dorado sigue aprobada solo para Referidos.
- Preparar SQL130 desde SQL129 instalado: documento exacto en Tarjetas, conservando el ajuste de Llamadas y las búsquedas de otras categorías. Probar con ROLLBACK; no instalar sin confirmación.

![Antes, 1280 px oscuro](verificacion/06-tarjetas-antes-1280-oscuro.jpg)
