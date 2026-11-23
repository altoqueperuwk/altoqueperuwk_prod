# Seguimientos y Recordatorios — Estado Vigente

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Dos capacidades distintas

Las rutas /seguimientos/operaciones y /seguimientos/pago-deuda montan SeguimientoOperacionesPaginadoPage. Consultan el seguimiento operativo; no ejecutan pagos ni liquidaciones.
La ruta /bandeja corresponde a recordatorios de operaciones pendientes. Registrar un aviso y resolver la operación son hechos distintos; no tratar el nivel/etiqueta del aviso como estado financiero.
El plan original de bandeja53 es un antecedente: existe implementación en SQL36 y frontend de recordatorios. No volver a construir una bandeja paralela por leer ese plan.

## Alcance que debe comprobarse

SQL13.seguimientos.sql describe consultas globales sin aislamiento por usuario, empresa, caja o ruta activa en sus contratos correspondientes. No afirmar que el hecho de que el frontend filtre demuestra aislamiento del servidor. Revisar la RPC exacta, sus permisos y filtros antes de conceder otro acceso.
El módulo de recordatorios tiene destinatario/emisor y sus validaciones. No enviar avisos reales durante una auditoría documental ni inferir una autorización general desde una función de lectura.

## Fuentes

- [Servicio de seguimientos](../../src/features/seguimientos/seguimientos.service.ts).
- [SQL de seguimiento](../backend_implementacion/13.seguimientos.sql).
- [Bandeja](../../src/features/recordatorios-operativos/bandeja-page.tsx).
- [Servicio de recordatorios](../../src/features/recordatorios-operativos/recordatorios-operativos.service.ts).
- [SQL de recordatorios](../backend_implementacion/36.recordatorios_operaciones_pendientes.sql).
- [Rutas](../../src/main.tsx).

Esta guía identifica implementación local y límites de autorización; no certifica usuarios/alcances remotos ni reenvía recordatorios.
