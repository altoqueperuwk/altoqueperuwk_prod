# Alerta Temprana · Lote 2

17/11/2026. `/compensaciones/otros-bonos/alerta_temprana` reutiliza `MarketingCapturasPage alert`, ya homologado en el Lote 1. Se confirmó cobertura del título, KPI, filtros mensuales, estados, celdas de nombres/fechas/importes y chrome de revisión, sin modificar código de producción por duplicado.

La variante de Jefatura conserva consulta/revisión autorizada y oculta captura/edición, incluso si una fila conserva flags antiguos. La prueba específica confirma consulta `ALERTA_TEMPRANA`, nombre normalizado y «Fuente inválida» con el diccionario aprobado. No cambian campos, columnas, permisos, revisión, cálculos, servicios, SQL ni marca.

Marketing: 28 pruebas correctas; el selector ambiguo se ajustó y pasó en el único control aislado. Tipos limpios. El cierre del lote aplicó formato y revisó Alerta Temprana en navegador con Jefatura y Administración, sin crear ni resolver registros.
