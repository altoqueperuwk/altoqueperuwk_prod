# General y dashboard

## Dashboard

Pantalla de entrada después del inicio de sesión. La composición observada es:

- Cabecera de bienvenida con iniciales del usuario, sede, cargo y fecha.
- Avisos prioritarios para registros próximos al vencimiento y registros listos para validar. Incluyen acciones de navegación para revisar el detalle.
- Tarjetas de resumen: ganancia del equipo, pendientes en plazo, pendientes de aprobación, duplicados y registros expirados sin operación.
- Bloque de comisiones por usuario con selección de mes, tarjetas de ranking y tabla con colaborador, sede, comisión, validadas, pendientes y avance.

El dashboard es operativo: combina indicadores con accesos rápidos a colas de trabajo; no es solo una pantalla de analítica.

## Estadisticas

Pantalla de análisis con filtros de mes y sede. Incluye:

- Totales de registros y desglose por modalidad virtual/presencial, validados y registros sin operación.
- Comparación entre dos sedes y participación de cada una.
- Comparación con meses anteriores mediante periodos de 3 o 6 meses.
- Promedios diarios del periodo, distribución por modalidad y detalle día por día.

La jerarquía visual separa filtros, KPI, comparativos y tablas históricas. Los parámetros de cada KPI se pueden consultar desde la pantalla.

## Comportamiento funcional visible

### Dashboard

- Los avisos superiores priorizan registros por vencer y pendientes de validación; funcionan como accesos a las colas de trabajo relacionadas.
- Las tarjetas resumen muestran rendimiento y volumen pendiente. Deben entenderse como indicadores del periodo/usuario activo, no como formularios editables.
- El bloque de comisiones permite cambiar el mes y comparar al equipo mediante ranking y tabla. La tabla expone colaborador, sede, comisión, cantidad validada, pendientes y avance relativo.
- El encabezado contextualiza la sesión con el usuario/rol/sede y la fecha. El menú lateral permanece disponible mientras se recorren los paneles.

### Estadísticas

- Los filtros de mes y sede cambian el ámbito de los indicadores y comparaciones. La vista separa conteo por modalidad (virtual/presencial), validados y registros aún sin operación.
- Se pueden comparar dos sedes y revisar periodos históricos (en la interfaz observada había periodos de 3 y 6 meses), además del desglose por día.
- Las tablas cubren: comparación entre sedes, tendencia mensual, actividad diaria, resumen por sede y rendimiento individual. Es una herramienta analítica; no se observaron acciones de mantenimiento de registros.

Los nombres y cantidades que aparezcan en las capturas son datos de producción cambiantes. Para interpretar la lógica, conservar etiquetas, unidades, filtros y relaciones entre indicadores, no sus valores del día.

Capturas: [Dashboard superior](../archivo-historico/levantamiento_web_legacy/capturas/01_dashboard_top.png), [Dashboard inferior](../archivo-historico/levantamiento_web_legacy/capturas/01_dashboard_bottom.png), [franja horizontal derecha](../archivo-historico/levantamiento_web_legacy/capturas/01_dashboard_strip_derecha.png), [Estadísticas superior](../archivo-historico/levantamiento_web_legacy/capturas/02_estadisticas_top.png), [Estadísticas inferior](../archivo-historico/levantamiento_web_legacy/capturas/02_estadisticas_bottom.png).

## Brechas frente a ESQUEMA 9

- Los rankings existentes aportan datos para “colaborador del mes”, pero no muestran selección de ganador, regla de desempate, aprobación ni emisión del bono.
- No hay KPI visible para cuota diaria/candado de calidad de jefaturas (mensajes, respuestas, tolerancia y anulaciones), aunque SafetyPay sí muestra avance monetario por sede.
- Productividad agrega registros, operaciones y calificaciones, pero no separa explícitamente TikTok Live, recuperación de clientes, innovación o fiscalización temprana.
- Los tableros muestran resultados; no permiten abrir desde cada importe la evidencia y la versión de regla que originó el pago.

Detalle: [Comparación funcional con ESQUEMA 9](08_comparacion_con_esquema_9.md).
