# Diseño y Marketing — Tres Bloques de Trabajo

Fecha: 03/11/2026. **Tres bloques instalados y verificados en desarrollo con SQL91/92/93.** Ver [bloque 1](../../avances/marketing-orquestacion-1-20261103.md), [bloque 2](../../avances/marketing-orquestacion-2-20261103.md) y [bloque 3](../../avances/marketing-orquestacion-3-20261103.md). Fuente: ESQUEMA 12, página 7, y [plan del rol](08-diseno-y-marketing.md). Producción e integraciones externas reales conservan su validación independiente.

## 1. Accesos y Resultados Propios

- Validar usuario, rol real, cargo `DISENO_MARKETING`, sede, horario, asignación y permisos vigentes. No deducir el rol desde el username ni conceder permisos bancarios.
- Adaptar menú, Centro de Trabajo, Dashboard y Asistencia al ámbito personal, con nombres transversales.
- Mostrar seguimiento/liquidado, comisiones, bonos, descuentos y detalle propio. Puntualidad y Disciplina corresponde a S/50 según PDF y matriz vigente; no habilitar captura manual de ese bono.
- Permitir consulta de marcaciones y solicitud de corrección; gestión laboral a cargo de Jefatura/Administración. No ofrecer Sueldos globales, configuración ni importación de asistencia.

**Cierre:** menú/card/URL y RPC consistentes; sin resultados de terceros; diseño Untitled UI homologado, móvil y ambos temas.

## 2. Campañas y Capturas de Marketing

| Opción | Trabajo |
| --- | --- |
| Campañas de Marketing | Registro de campaña, responsable, publicación y evidencia. Dos tablas o vistas claras: Videos y Clientes Recuperados; sin añadir dos opciones redundantes al menú. |
| Videos | Enlace/identificador único, fecha y métricas del mes. Tres mínimos simultáneos: 10 000 vistas, 500 likes y 5 comentarios reales. Evidencia auditable y revisión administrativa. |
| Clientes Recuperados | Cliente, historial, campaña atribuida antes del retorno y operación final pagada. Comprobar más de 60 días sin operar; no basta una declaración manual de inactividad. |
| Alerta Temprana | Reportar error de datos o chat sin respuesta por más de 20 minutos; sede, asesor, evidencia y fecha de aviso al jefe. Reutilizar un caso único y sus consecuencias, sin crear una segunda multa por duplicar el reporte. |
| TikTok Live | Reutilizar cliente/evidencia al alta y seguimiento de siete días, documentando supervisión/conversión de Marketing. No exigir que Marketing ejecute el pago bancario. |
| Referidos | Reutilizar cliente, atribución y operación elegible; condición del 1% de efectivización. |
| Propuesta de Innovación | Captura propia, revisión y ejecución comprobada de la propuesta/campaña/copy; aprobación sin implementación no genera pago. |

**Cierre:** captura, consulta y edición autorizadas por estado; evidencia protegida, idempotencia y trazabilidad. No autoaprobación, descuentos directos ni validación bancaria desde Marketing. Sin fuente Pancake real, sustento y revisión explícitos; no inventar métricas de chats.

Implementado en desarrollo: siete accesos; Campañas con vistas Videos/Clientes Recuperados, Alerta Temprana y capturas compartidas de LIVE/Referidos/Innovación. Solo se editan borradores. SQL93 completa el aviso interno y revisión de Alertas por Jefatura independiente de la sede, junto con la contrapartida del asesor. Videos/Recuperaciones siguen con revisión administrativa. No se migraron casos genéricos históricos a `MARKETING_CAPTURA_V1`.

## 3. Cálculo, Consecuencias y Validación Integral

| Concepto PDF | Regla a integrar |
| --- | --- |
| Video Viral | S/50 por video elegible, con los tres mínimos del mes y revisión; deduplicar publicación. No pagar nuevamente cada mes por conservar métricas acumuladas. Este último criterio es inferencia de implementación. |
| Recuperación | S/5 por reactivación atribuida y pagada tras más de 60 días de inactividad; una recompensa por reactivación, no por cada operación posterior. |
| Alerta Temprana | S/0.50 al detector y contrapartida del asesor solo tras confirmación independiente del caso. Mantener ambas consecuencias vinculadas, sin duplicar una penalidad completa ya existente. |
| Referido | 0.40% con la condición del 1% y la base operativa válida del flujo compartido. |
| TikTok Live | S/1 por conversión elegible dentro de siete días, con atribución documentada. |
| Innovación | S/50 por propuesta aprobada e implementada. |
| Puntualidad y Disciplina | S/50 desde asistencia y hechos confirmados, con horario vigente y tolerancia aplicable. |
| Uniforme | S/10 por día conforme a condición de pérdida previa del bono mensual. |
| Indisciplina | S/15 por incidencia conforme a condición de pérdida previa del bono mensual. |

- Importes del PDF son referencia; calcular desde regla histórica por cargo/fecha, sin fijarlos en frontend ni cambiar tarifas reales en una prueba.
- **Confirmado para Marketing el 03/11/2026:** primer hecho pierde el bono y hechos posteriores descuentan, según cronología y pérdida previa del bono.
- **Confirmado el 03/11/2026:** Recuperación, Referido y TikTok se acumulan si cumplen sus condiciones particulares; no se duplica el mismo concepto/hecho.
- Probar umbrales parciales/completos, métricas fuera del mes, video repetido, inactividad de exactamente 60 días frente a más de 60, retorno sin campaña previa, pagos pendientes/revertidos y Pago Deuda final con comisión cobrada.
- Probar alerta pendiente/rechazada/confirmada, reportes duplicados y revisión por jefe no implicado o Administrador cuando exista conflicto.
- Verificar cálculo, aprobación independiente, pago parcial/total, reversa, periodo consolidado y ajuste autorizado con datos sintéticos revertidos.

**Cierre:** nueve conceptos mapeados, fuente y responsable trazables, Dashboard consistente con Sueldos, permisos negativos comprobados y separación entre instalación de desarrollo y producción.

SQL93 instalado; trece grupos de servidor aprobados con rollback. Incluyen acumulación Recuperación/Referido y LIVE/Referido, fuente revertida, cronología, revisión de sede y pagos parcial/total/reversa con snapshot congelado. Ver el avance del bloque 3 para evidencias y condiciones externas.

## Diseño Común

Aplicar `compensaciones-ui`: título → KPI → registro inline → Filtros de Búsqueda → tabla compacta; cabeceras separadas, DNI antes de Cliente, fecha/hora en líneas, anchos según datos, iconos Untitled UI y tooltips. Mantener capturas frecuentes inline y diálogos para revisión/detalle; no crear formularios propios para descuentos del usuario.

## Aclaraciones al Ejecutar

Fuente verificable de métricas sociales; ventana/atribución de recuperación; acumulación entre captaciones; cronología laboral de Marketing. Son condiciones concretas de los bloques 2/3, no impedimentos para iniciar el bloque 1. Registrar evidencia no equivale a confirmar un premio o descuento.
