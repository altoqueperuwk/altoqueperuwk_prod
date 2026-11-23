# Avance global estimado — simplificación de Compensaciones

Fecha de corte: 2026-10-04. Referencia actual: levantamiento_web_legacy/12_plan_simplificacion_compensaciones.md y entregas CONFIG-SIMPLE-01–09.

## Alcance de la cifra

CONFIG-SIMPLE-09 agrega exclusión transaccional de jefatura, orden de bloqueo compatible con Cierres, recorrido ficticio hasta cierre/reporte y smoke móvil de nueve pantallas. Véase [contrato actual](23_configuracion_simple_09.md). Cuotas/calidad continúan como revisión humana con evidencia; no métricas automáticas.

Estimación de la refactorización actual para una beta reconocible y simple, frontend + backend + validación. No mide la construcción histórica del módulo, horas restantes ni certifica preparación productiva. Excluye ejecutar una migración productiva sin autorización.

Avance global aproximado: **85%**. Pendiente aproximado: **15%**. Se redondea hacia abajo a múltiplos de cinco. Los porcentajes por fase son estimaciones de entregables, no proporciones calculadas a partir de líneas de código o cantidad de pruebas.

| Fase del plan actual | Peso | Avance estimado | Evidencia / brecha |
|---|---:|---:|---|
| Contrato y migración | 20% | 90% | Inferencias y despliegue selectivo documentados; falta manual y checklist final |
| Backend de configuración simple | 35% | 90% | Exclusión de jefatura y orden de locks implementados; pendientes carreras completas y conciliación real |
| Frontend de Configuración | 15% | 85% | Administración sin gestión avanzada; nueva meta y permisos separados; faltan controles simples para condiciones complejas |
| Simplificación del resto del módulo | 15% | 85% | Nueve pantallas revisadas en móvil y formularios sin escribir; falta aceptación funcional completa |
| Validación y salida a pruebas | 15% | 70% | 205 comprobaciones SQL, 111 pruebas frontend, cierre/reporte y smoke móvil; faltan carreras completas, stress y conciliación |

Ponderación orientativa: 0.20×90 + 0.35×90 + 0.15×85 + 0.15×85 + 0.15×70 = 85.50, comunicado conservadoramente como ~85%. Cortes anteriores CONFIG-SIMPLE-04: ~65%; CONFIG-SIMPLE-06/07: ~70%; CONFIG-SIMPLE-08: ~80%. No es una certificación productiva.

La ficha 08_avance_y_pendientes.md conserva el corte anterior del 2026-10-03 y la metodología B0–B7/F0–F8. No comparar directamente ese 10% antiguo con esta cifra: cambió el alcance de referencia y se incorporaron las entregas posteriores. No se reescribe una medición antigua como si hubiera sido la aceptación actual.

## Lo que falta para cerrar

1. Stress sostenido, distintos aislamientos y carreras aprobación/cierre/cambio de meta. CONFIG-SIMPLE-10 ya prueba carreras completas de 2/6 RPC, con una sola aprobación persistida.
2. Completar controles operativos para condiciones complejas hoy preservadas internamente, sin reintroducir editor técnico.
3. Conciliación de fuentes reales, operaciones sincronizadas tarde y familias multinivel. Desarrollo no contiene muestra SafetyPay pagada elegible en los meses revisados; un resultado vacío no certifica conciliación. El recorrido ficticio pago → cierre → reporte ya pasó.
4. DOM funcional con envíos y permisos, otros anchos y formularios restantes. Smoke visual móvil de las nueve pantallas ya realizado.
5. Manual breve y checklist final de migración.

Siguiente bloque recomendado: muestra anonimizada autorizada y aceptación funcional con cuentas de prueba, junto con carreras aprobación/cierre/meta. Véase [CONFIG-SIMPLE-10](24_configuracion_simple_10.md). Se mantiene ~85% conservador: no reemplazar aceptación financiera pendiente con pruebas ficticias. Las versiones permanecen como referencias internas y compatibilidad histórica.

Los documentos 14–21 conservan sus cortes históricos. CONFIG-SIMPLE-07 conecta metas con bono compartido; CONFIG-SIMPLE-08 agrega jefatura y retira la gestión avanzada visible. Las afirmaciones antiguas sobre pendientes de esos bloques no describen el estado actual. Pruebas integrales completas siguen abiertas; no declarar 100% por superar pruebas focalizadas.
