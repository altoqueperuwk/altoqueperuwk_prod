# 06. Visión conceptual de conciliación bancaria y auditoría

> Corte: 19/11/2026. **Verificado** significa comprobado en el código local, no ejecutado en desarrollo o producción. **Inferido**, **Propuesto** y **Pendiente** señalan expresamente otros niveles de evidencia.


**Todo este documento es Propuesto**, salvo las referencias a limitaciones actuales descritas en 01–05. No hay un agente implementado, proveedor elegido, arquitectura final, tablas nuevas aprobadas ni autorización de cambios económicos automáticos.

## Objetivo y usuario

Dar al administrador una revisión explicable de recaudaciones, pagos y caja antes del cierre definitivo, para reducir omisiones y localizar diferencias. Complementa al sistema operativo; no reemplaza banco, cajero, aprobación ni contabilidad. La condición de acceso sólo administrador es el alcance conceptual solicitado; permisos concretos y datos visibles siguen pendientes de definición.

## Dos evidencias independientes

Se contemplan **archivo de recaudaciones** y **archivo de transferencias/salidas**, cargables en momentos diferentes. Cada uno tiene cobertura de cuentas, fechas, horarios, estados y filtros propios. Un archivo no recibido, parcial o fuera de período debe producir «evidencia insuficiente», no una acusación de ausencia de dinero.

Los formatos finales aún no se conocen. Antes de comparar hay que documentar columna de identificador, referencia, documento, importe, moneda, fecha/hora/zona, estado y eventuales anulaciones/agrupaciones. No se aprueba aquí reutilizar indiscriminadamente el importador que crea operaciones: analizar un extracto no debe registrar pagos o duplicar recaudaciones.

## Resultado de negocio esperado

| Recaudación | Resultado conceptual | Evidencia mínima para sostenerlo |
|---|---|---|
| Encontrada y atendida | Coincidencia de ingreso, atención y contexto | Identidad, cuenta/moneda, importe y tiempo compatibles; salida se evalúa por separado. |
| Encontrada pendiente | Pendiente de atención o revisión | Estado real, retención/disponibilidad y cobertura; no toda espera es incidencia. |
| Sin operación identificada | Observación investigable | Archivo válido y búsqueda trazada; no afirmar que se perdió dinero. |
| Importe diferente | Diferencia cuantificada | Valores de ambas fuentes y regla de comparación; no confirmar por parecido. |
| Posible duplicado | Alerta de ambigüedad | Repetición de identidad/contexto o vínculos incompatibles; mismo monto no basta. |

| Salida | Resultado conceptual | Precaución |
|---|---|---|
| Coincidente | Pago compatible con evidencia bancaria | Distinguir principal, comisión, gasto y transferencia interna. |
| Diferente | Importe y diferencia explicados | Revisar pago parcial, agrupado, cargo bancario o formato. |
| Pagado sin salida identificada | Falta de evidencia dentro de cobertura | No equivale a pago inexistente si extracto incompleto o fuera de corte. |
| Salida sin operación | Movimiento pendiente de atribución | Puede ser otro concepto, cuenta, proveedor, reversión o traslado. |
| Pendiente con salida bancaria | Desfase de estado o asignación por revisar | No cambiar automáticamente estado ni confirmar otro pago. |

Una recaudación puede estar conciliada como ingreso y seguir sin evidencia suficiente de su salida. También puede haber una salida real con estado interno desfasado. Esas dimensiones deben poder explicarse por separado.

## Casos que el dominio exige contemplar

- Un proceso en dos ciclos: ingreso ya cerrado y salida posterior.
- Depósito de ayer registrado hoy; corte 21:00, feriados/configuración y abono futuro.
- Derivado entre empresas/cuentas/bancos: reconocer recaudación y atención donde corresponde.
- POS solicitado en una pantalla y pendiente en otra; proveedor/comercio frente a cuenta bancaria.
- Pago Deuda: una solicitud/familia, principal transferido, retorno único o distribuido, comisión cobrada en otra cuenta.
- Un retorno contra varias deudas; pagos/transferencias agrupados o parciales. Las reglas de matching futuras no están definidas aún por esta propuesta.
- Operaciones eliminadas, rollback, reapertura e historial de cambios.
- Movimientos manuales, directos, internos y gastos que no corresponden a una transferencia de cliente.
- Códigos con ceros, campos vacíos, formatos de fecha y cambio de identificador SafetyPay a Referencia.
- Varias cajas/cierres de la misma cuenta/día, sin equiparar día bancario y ciclo interno.

## Responsabilidad determinista y papel de IA

La comparación de identidad, importes, moneda, períodos, reglas y vínculos debe ser trazable y reproducible. Una coincidencia exacta exige criterios aprobados; coincidencias múltiples requieren revisión y no una elección silenciosa por el modelo. No se define aquí el algoritmo, puntaje ni tolerancia.

La IA podría explicar resultados ya sustentados, resumir observaciones, relacionar contexto de retención/cierre, priorizar revisión y responder preguntas con referencias a evidencia. **No es fuente de verdad de que una transferencia ocurrió**, no decide pagos, no cambia estados, no elimina, no cierra cajas ni aprueba una incidencia por su cuenta.

## Explicación mínima de una observación

Un administrador debería poder ver qué archivo/fila y qué operación/movimiento/cierre se compararon, valores de ambas fuentes, cuenta/banco, período, criterio aplicado, diferencia, alternativas ambiguas y motivo del resultado. Si falta algo, debe verse explícito. La precisión monetaria no debería depender de una interpretación lingüística.

Se propone distinguir coincidencia sustentada, pendiente operativa justificada, diferencia, ambigüedad y evidencia insuficiente; son categorías conceptuales, **no nuevos estados de `tb_operacion_proceso` aprobados**. La severidad necesita criterios del negocio; el importe alto por sí solo no demuestra fraude.

## Preguntas futuras del administrador

- ¿Qué recaudaciones están pendientes y cuáles continúan retenidas de forma esperada?
- ¿Qué depósitos bancarios no tienen operación identificada dentro de esta cobertura?
- ¿Qué pagos internos carecen de salida identificada y qué evidencia falta?
- ¿Qué transferencias difieren y por cuánto, separando principal de gastos?
- ¿Qué operaciones pueden estar duplicadas y qué identificadores lo sugieren?
- ¿Por qué una operación de Scotiabank permanece retenida según su regla y ciclo?
- ¿Cómo se distribuyó este retorno entre varias deudas y dónde se cobró su comisión?
- ¿Qué diferencias deben revisarse antes del cierre y cuáles corresponden a otro período?

Las respuestas deben mostrar alcance temporal y fuentes; «no encontrado en este archivo» es diferente de «no existe».

## Confidencialidad y revisión humana

Los documentos, cuentas y movimientos son información sensible. La futura solución necesita definir minimización, enmascaramiento, acceso por rol, retención de archivos y trazas, así como qué información puede salir del entorno. No se decide proveedor ni política definitiva ahora. Una revisión por usuario autorizado conserva responsabilidad sobre decisiones financieras y tratamiento de incidencias.

## Condiciones para una siguiente etapa

Conseguir formatos bancarios representativos y cobertura documentada; acordar identificadores y reglas de ambigüedad; contrastar funciones instaladas y períodos; reproducir casos señalados en 07; definir roles, trazabilidad y confidencialidad. Sólo después evaluar alternativas técnicas y proveedor, mediante otra solicitud. Este documento no convierte esas decisiones pendientes en tareas de desarrollo ya autorizadas.
