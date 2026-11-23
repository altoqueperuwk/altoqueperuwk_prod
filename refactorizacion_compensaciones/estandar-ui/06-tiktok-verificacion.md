# 06 · TikTok Live · Verificación

17/11/2026. Se reutiliza el piloto mediante `ClientesNuevosPage tiktok`, sin una nueva página ni nuevos componentes visuales. Paleta anterior y columnas conservadas. Sin SQL nuevo.

## Ajustes

- `ClienteNuevoForm` admite un mensaje opcional para requisitos adicionales. TikTok identifica la captura que falta, dentro de la misma oración de validación; las demás capturas mantienen su mensaje anterior y sus condiciones.
- Limpiar usa el estilo primario aprobado solo en la rama TikTok. Registro Nuevo conserva su presentación anterior.
- Se mantienen los componentes compartidos de avisos, estados, nombres, importes, vencimiento, tabla compacta con scroll interno, periodo mensual y diálogos con X/Escape.
- No se modificaron servicios, permisos, aprobaciones, imágenes requeridas, plazos, tarifas ni cálculos. Desarrollo conserva SQL127 para LIVE; SQL130 de Tarjetas no cambia este lector.

## Verificación técnica

- Siete pruebas dirigidas correctas, sin fallos ni omisiones. Se comprobaron el aviso de captura faltante, ausencia de registro anticipado, alta LIVE con imagen sin alta General, nombres normalizados y modo de consulta sin formulario/edición.
- Tipos de raíz y aplicación sin errores. Prettier en los archivos tocados y finales de línea conservados.
- Corrida conjunta de Atenciones, Evidencias y componentes: 605 correctas, un fallo de visibilidad en `safetypay-registro.test.tsx` y ocho integraciones optativas omitidas. La suite afectada pasó nueve pruebas en un control aislado sin modificar y nueve después de ajustar la aserción para esperar la visibilidad del aviso. No se cambió el código de SafetyPay ni quedaron fallos pendientes; no se repitieron las otras 605 pruebas tras ese cambio exclusivo del test. Conteos superpuestos, sin sumarlos. Evidencia: `verificacion/06-tiktok-pruebas.json`.
- Una conexión de solo lectura a desarrollo confirmó que `f_get_compensacion_tiktok_clientes` coincide con SQL127 y mantiene nombre parcial/documento exacto en el filtro del colaborador. No se ejecutó DDL ni se escribieron filas.

## Navegador: Atención al Cliente

- 1280 px oscuro y 1024 px claro sin desborde de página. DNI de captura de 144 px; Adjuntar/Guardar/Cancelar de 36 px. Las columnas adicionales usan el scroll interno de tabla.
- Guardar vacío: una oración con documento, nombre y captura; dos campos marcados. Cancelar retiró las marcas. El aviso se autocerró.
- Información conserva «Qué se paga», tres pasos y nota; solo X, sin botón grande de cierre. Adjuntar conserva su popup de archivos. Ambos cerraron con Escape.
- Se cambiaron filtros con textos ficticios y el periodo a octubre; Limpiar retiró los filtros y restauró noviembre de 2026. Selector con doce meses, sin opción de todo el historial.
- Cero errores/advertencias observados en consola; tema oscuro y viewport habitual restaurados. Capturas sin datos personales.
- Consulta real vacía: no se verificaron visualmente filas, decisiones ni registros reales. Éxito/error, alta y permisos se comprobaron con mocks, no mediante escrituras reales. Otros perfiles siguen pendientes de revisión visual.

![Después, 1280 px oscuro](verificacion/06-tiktok-despues-1280-oscuro.jpg)

![Después, 1024 px claro](verificacion/06-tiktok-despues-1024-claro.jpg)
