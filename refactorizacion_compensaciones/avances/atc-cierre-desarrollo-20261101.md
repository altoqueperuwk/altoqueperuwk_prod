# Cierre Técnico ATC en Desarrollo — 01/11/2026

## Estado

Se instalaron en la base declarada `development`, compartida por la web localhost, las funciones acotadas de 27/53/55–58 y los parches 73–79. No se conectó ni desplegó a producción. Las definiciones y ACL previas quedaron respaldadas en las ejecuciones ATC-INSTALL.

- El periodo noviembre de 2026 se abrió mediante `f_post_tb_compensacion_periodo_abrir`, sin copiar ni inventar asistencia, reglas o importes.
- Job `compensaciones-atc-seguimiento`, ID 7: activo, cada minuto, lote 25. Últimas tres ejecuciones consultadas: satisfactorias; cola con cuatro tareas y cero errores, cuatro snapshots. El proceso calcula seguimiento: no aprueba ni paga nóminas.
- Llamadas requiere evidencia HTTPS del contacto, no una operación pagada. Tarjetas admite intento bloqueado documentado sin operación; si se informa código, el servidor exige coincidencia única con el DNI. Claves idempotentes, autor, estado y periodo se revalidan; no se sobrescribe un sustento diferente.
- Calificaciones conserva el requisito de operación pagada; no exige el input de conversación Pancake que se retiró.
- La importación y adjudicación mensual se integró en la opción administrativa existente de Colaborador del Mes. ATC sigue consultando su Dashboard y no obtiene acceso al ranking global ni a adjudicar. Se distinguen dos bolsas independientes; empates se distribuyen en céntimos sin exceder la bolsa. No se ejecutó ninguna adjudicación real.

## Pancake: Decisión Confirmada por el Usuario

La empresa **todavía no tiene fuente disponible**. Por ello, Atenciones muestra **Sin Fuente Pancake** y el premio queda pendiente, sin presentarlo como cero ni perdido. Existe importación de archivos originales UTF-8 JSON/CSV con mapeo explícito, identidades estables, página, periodo Lima, deduplicación y certificación administrativa. No se inventó una API ni una conexión activa. Calificaciones utiliza su propia fuente y no requiere configurar Pancake para evaluar ese criterio.

Cuando exista el primer archivo auténtico, falta validar su estructura con la empresa, configurar los vínculos reales de asesores/páginas y certificar cobertura. Esa comprobación externa no se puede sustituir por fixtures sintéticos.

## Verificación Ejecutada

| Comprobación | Resultado y límite |
| --- | --- |
| PostgreSQL de desarrollo, helper + lista autenticada + motor instalado | 10/10: POS, Link Web, Efectivización, primera operación única, límite inclusivo 168h, +1 segundo, vencimiento, pago sin fecha, Pago Deuda final/comisión/reversas y ACL. Fixtures directos dentro de transacción con rollback verificado; no prueba botones de pago bancario ni registra pagos reales. |
| RPC reales de trazabilidad y consulta mensual | 5/5: Llamadas y Tarjetas autenticadas, sustento sin operación, reintento único, estado de fuente propio y ambos rankings administrativos. Rollback verificado. Sin adjudicar. |
| PostgreSQL 17 local, conexiones independientes | 4/4: productor sin espera por cola, consumo único, evento con commit tardío y exclusión con cierre. SQL75/helper57 reales; motor acotado de prueba. Cluster temporal detenido. |
| Seguimiento embebido | 14/14, incluida referencia a evento cuya tabla tiene columna `datos`, que detecta una ambigüedad corregida durante el ensayo real. |
| Trazabilidad embebida | 17/17: permisos, evidencia, correspondencia documental, periodo, atomicidad, idempotencia y Calificaciones sin Pancake obligatorio. |
| Pancake/adjudicación embebida | 13/13: fuente ausente, importación original, CSV, duplicados, cobertura, periodo cerrado, dos bolsas, empates y ausencia de conexión obligatoria entre los dos criterios. Fuentes y autorizador acotados de prueba. |
| Regresiones adicionales | 55/55, incluyendo contratos estáticos y contexto LIVE, clientes, privacidad SafetyPay y Dashboard. Los contratos estáticos anteriores sobre SQL55 ya pasan. |
| Frontend | 141/141 en 11 archivos de las rutas y permisos; revisión final Dashboard/estado de fuente: 20/20 en dos archivos. Los conjuntos se solapan, no se suman. Otra corrida de formularios/acciones/trazabilidad aprobó 113/113. |
| Compilación | TypeScript y build Vite aprobados; advertencia existente de paquetes grandes. |
| Navegador ATC real | Nueve rutas revisadas a 390 px en claro y 1280 px en oscuro: headings presentes y sin desbordamiento horizontal del documento en los 18 registros. Capturas inspeccionadas de composición; cabecera larga corregida. Sueldos redirige a 403; se restauró la ruta original y el viewport normal. No se registró negocio desde navegador. |

Los avisos por ausencia de jornadas consolidadas permanecen: completar asistencia es un dato operativo, no se inventó para eliminar un aviso. No se declara prueba de carga productiva ni de cada combinación de contenido/tema; las tablas vacías de noviembre no sustituyen la revisión con volumen real.

## Evidencias Reproducibles

- [Estado del servidor y huellas instaladas](../ejecuciones/ATC-CIERRE-2026-11-01T22-16-41-637Z/estado-servidor.json).
- [Diez casos reales con rollback](../../archivo-historico/compensaciones/ejecuciones/atc-postgres-integration-2026-11-01T22-06-26-161Z/resultado.json).
- [Cinco casos de RPC reales](../../archivo-historico/compensaciones/ejecuciones/ATC-TRAZABILIDAD-INTEGRATION-2026-11-01T22-10-40-630Z/resultado.json).
- [Cuatro casos concurrentes](../../archivo-historico/compensaciones/ejecuciones/atc-postgres-concurrency-2026-11-01T22-05-36-530Z/resultado.json).
- [18 registros responsive](../../archivo-historico/outputs/atc-cierre-20261101/revision-responsive.json), [Dashboard Sin Fuente](../../archivo-historico/outputs/atc-cierre-20261101/dashboard-sin-fuente.png), [denegación de Sueldos](../../archivo-historico/outputs/atc-cierre-20261101/acceso-sueldos-denegado.txt).

Ejecutores: `atc-preflight.cjs` es de lectura; `atc-install.cjs` revierte por defecto, `--commit` aplica en desarrollo y `--trace-prizes` instala solo 75/78/79. `atc-worker-enable.cjs` abre el mes actual por RPC y activa el job sin duplicarlo; `atc-status.cjs` consulta y guarda el estado. Se ubican en `refactorizacion_compensaciones/scripts/`. No usar para producción ni reinstalar las tablas base completas. Las secuencias de auditoría pueden avanzar aun cuando se revierta un fixture.

## Resumen de Cambios SQL de Este Cierre

[73.compensaciones_atc_navegacion_consolidada.sql](../../backend/backend_implementacion/73.compensaciones_atc_navegacion_consolidada.sql)

No cambia funciones: corrige el bloque DO de instalación para comparar `pm.ruta` con `requerida.ruta`, evitando que una columna de la subconsulta oculte el alias externo. Conserva el inventario DROP de las funciones del parche. Sin ALTER ni DROP de tablas.

[75.compensaciones_seguimiento_automatico.sql](../../backend/backend_implementacion/75.compensaciones_seguimiento_automatico.sql)
- f_private_compensacion_seguimiento_evento
Renombra la variable JSON del trigger para no colisionar con `tb_compensacion_evento.datos` al insertar referencias. Se reinstaló y validó con RPC reales. Conserva sus cuatro tablas privadas, índices, RLS, DROP TRIGGER idempotente y generador de funciones del bloque; sin ALTER de tablas fuente ni DROP COLUMN.

[78.compensaciones_trazabilidad_atc.sql](../../backend/backend_implementacion/78.compensaciones_trazabilidad_atc.sql)
- f_post_compensacion_atc_sustento
- f_post_compensacion_llamada_trazable
- f_post_compensacion_tarjeta_trazable
- f_private_compensacion_atc_trazabilidad_validar
Guarda evidencia de autor con bloqueo de evento/periodo; compone alta y sustento atómicamente; valida operación opcional por DNI y código. No exige pago a contacto o intento bloqueado; Calificaciones mantiene pago sin exigir Pancake. Sin cambios de tablas ni tarifas.

[79.compensaciones_pancake_adjudicacion.sql](../../backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql)
- f_private_compensacion_pancake_actor
- f_private_compensacion_pancake_abierto
- f_post_compensacion_pancake_configurar
- f_private_compensacion_pancake_csv
- f_post_compensacion_pancake_importar
- f_private_compensacion_mes_ranking
- f_post_compensacion_pancake_certificar
- f_get_compensacion_mes_ranking
- f_private_compensacion_mes_premio_guard
- f_post_compensacion_mes_adjudicar
- f_get_compensacion_pancake_estado
Autoriza administración, congela fuentes cerradas, configura identidades, valida originales JSON/CSV, deduplica conversaciones, calcula ranking, certifica cobertura y adjudica una sola bolsa por criterio. El trigger protege premios sellados y la consulta ATC solo expone estado de fuente. CREATE de seis tablas privadas, índices y trigger, RLS y ACL; DROP TRIGGER de reinstalación. Sin DROP COLUMN ni ALTER estructural de tablas fuente. Generador DROP final limitado a estas funciones; no ejecuta DROP FUNCTION.

## Lo Único Externo que Sigue Abierto

Fuente auténtica Pancake y su primera validación con la empresa. El cierre descrito corresponde a desarrollo; una futura publicación productiva y una prueba de carga con volumen real requieren su propio control y no se realizaron aquí.
