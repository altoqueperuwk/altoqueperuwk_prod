# Checklist de aceptación — Compensaciones

Usar desarrollo y cuentas de prueba. Las pruebas de guardar, aprobar, pagar y cerrar deben usar datos ficticios identificados o una muestra anonimizada autorizada. No usar producción. No se considera aceptado un caso por mostrar una pantalla sin errores.

| Opción | Prueba del encargado | Resultado esperado | Estado de aceptación |
|---|---|---|---|
| Resumen | Elegir mes y sede; comparar con los detalles | Totales coinciden y respetan acceso | Pendiente con muestra |
| Colaboradores | Revisar cargo, sede, sueldo personal y cuenta | Usuario existente vinculado; sueldo personal conservado; cuenta enmascarada | Pendiente con muestra |
| Asistencia | Cargar marcaciones ficticias; revisar tardanza y corregir un faltante | Horarios/tolerancia vigentes; cálculo bloqueado hasta resolver faltantes | Pendiente del recorrido DOM |
| Evidencias | Registrar y enviar; aprobar desde otra cuenta | No autoaprobación; tarifa capturada conservada | RPC probada; recorrido DOM pendiente |
| Evidencias: jefatura | Intentar sin condiciones, luego con sustento y meta cumplida | Exige comentario y tres confirmaciones; un bono por mes | RPC paralela y duplicados probados; aceptación humana pendiente |
| Incidencias | Seleccionar tipo y responsable; registrar sustento; aprobar/rechazar | Descuento registrado correcto, motivo visible y ámbito de sede respetado | Pendiente del recorrido DOM |
| Liquidaciones | Calcular, revisar y aprobar con otra cuenta; registrar pago ficticio | Bonos/descuentos conciliados; no autoaprobación ni doble pago | Recorrido RPC ficticio probado; muestra real pendiente |
| Cierres | Revisar pendientes; cerrar el mes ficticio pagado | Bloqueos claros, cierre íntegro y cálculo congelado | Recorrido RPC ficticio probado; aceptación humana pendiente |
| Configuración | Cambiar un importe y guardar en datos autorizados | Una Administración; efecto desde mañana en tarifas/horarios; pasado conservado | Guardado SQL probado; meta cero rechazada en DOM |
| Reportes | Comparar mes abierto/cerrado; descargar y comprobar el archivo | Totales coinciden con detalle; cerrado usa snapshot; exportación legible | Reporte financiero RPC probado; descarga DOM pendiente |

## Requisitos de cierre

Actualización para la beta: el usuario autorizó datos inferidos. [Bloque 19](34_conciliacion_inferida_beta.md) completa la conciliación sintética; una muestra real ya no es requisito de entrada para esta beta. La tabla anterior conserva pendientes de aceptación manual, no debe interpretarse como estado actualizado de toda la automatización.

- [x] Muestra sintética elegible SafetyPay y referencia independiente definidas y probadas en desarrollo (rollback).
- [x] Conciliación sintética sin diferencias en el caso integral; exclusiones y casos frontera comprobados. No certifica importes reales.
- [ ] Recorrido completo por navegador con dos cuentas autorizadas.
- [ ] Carrera aprobación/cierre y cambios de meta probada; carga sostenida según volumen esperado.
- [ ] Descargas revisadas y permisos por sede/usuario comprobados desde la interfaz.
- [ ] Condiciones complejas editables mediante controles simples, sin editor técnico.
- [ ] Encargado confirma que los nombres, distribución y tareas son entendibles.
- [ ] Checklist productivo y respaldo revisados antes de migrar.

La conformidad final del encargado y los importes reales no pueden inferirse a partir de capturas ni del éxito de pruebas ficticias.
