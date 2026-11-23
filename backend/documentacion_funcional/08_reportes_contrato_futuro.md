# Reportes y Métricas — Contratos Actuales

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

El nombre de archivo se conserva para enlaces existentes. Reportes y métricas ya tienen rutas/componentes implementados; no deben tratarse como un contrato futuro sin desarrollar.

## Rutas y fuentes

| Pantalla | Entrada real | Contrato |
| --- | --- | --- |
| Cierre de caja | /reportes/cierre-caja → ReporteCierreCajaOperationalPage | Selección de caja/cierre y exportación operativa. |
| Métricas bancarias | /reportes/metricas-bancarias | Consultas analíticas del dominio bancario, filtros y series. |
| Pago Deuda / POS / Link Pago | Subrutas de metricas-bancarias | Métricas por servicio; no el mismo cálculo para todos los flujos. |
| Compensaciones | /compensaciones/reportes | Reportes laborales por alcance; no equivale al cierre comercial de cajas. |

## Descarga viva e histórica

El servicio de reporte histórico ensambla en paralelo las fuentes de las bandejas: f_get_tb_operacion_bandeja_unificada, f_get_tb_pago_deuda_bandeja y f_get_tb_operacion_caja. Usa lectores KPI/gastos V2 y ganancia especial cuando corresponde.
La clasificación y agrupación son compartidas con la bandeja: efectivización, derivados, POS, Pago Deuda y movimientos. Excel/PDF deben consumir las mismas colecciones normalizadas.
f_get_reporte_cierre conserva compatibilidad y usos vivos existentes; no es la única fuente universal de descargas históricas. Tampoco concluir que toda consulta compatible esté obsoleta por existir un ensamblado nuevo.
El cierre de ingreso y salida puede diferir. Conservar filtros por caja, cuenta, empresa, ruta y fechas; comparar por ese contexto. Retenciones no se agregan indiscriminadamente a Excel/PDF.

## Métricas actuales

SQL13.dashboard_metricas_bancarias.sql y SQL15.dashboard_metricas_servicios_operativos.sql contienen funciones analíticas. Las pantallas y servicios actuales usan contratos concretos para resumen, series, distribución, sedes y desglose.
Las cifras analíticas no son un pago, un movimiento nuevo ni una liquidación laboral. Mantener la atribución por servicio, cuenta y usuario del contrato; un filtro de usuario no demuestra por sí solo aislamiento de autorización de todas las RPC.
Las páginas demo y prototipos no son prueba de una fuente productiva. Las rutas implementadas se verifican en main.tsx y los servicios reales, no desde capturas antiguas.

## Fuentes actuales

- [Rutas](../../src/main.tsx).
- [Servicio de cierre histórico](../../src/features/reportes/services/reporte-cierre-caja.service.ts).
- [Descarga compartida](../../src/features/reportes/services/reporte-cierre-caja-download.tsx).
- [Métricas bancarias](../../src/features/reportes/metricas-bancarias/metricas-bancarias.service.ts).
- [Métricas por servicio](../../src/features/reportes/metricas-bancarias/servicios/metricas-servicio.service.ts).
- [SQL de reportes de caja](../backend_implementacion/14.reportes_cierre_caja.sql).
- [SQL de métricas bancarias](../backend_implementacion/13.dashboard_metricas_bancarias.sql).
- [SQL de métricas por servicio](../backend_implementacion/15.dashboard_metricas_servicios_operativos.sql).

## Comprobación y límites

Validar paridad de conjuntos, columnas, totales, filtros, clasificación y snapshots. No deducir que un timeout histórico sigue ocurriendo hoy ni que una descarga se probó en producción por haber actualizado este documento. Los HTML/Excel antiguos fueron reubicados como antecedentes.
