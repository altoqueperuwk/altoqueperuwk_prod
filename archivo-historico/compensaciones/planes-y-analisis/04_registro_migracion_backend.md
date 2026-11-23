# Registro backend y migración a producción

Actualizado: 2026-10-03. Este documento distingue **propuesto**, **aplicado en desarrollo** y **pendiente de producción**. No constituye autorización para desplegar en producción.

## Alcance y seguridad

- Únicamente SQL de Compensaciones, archivos 17–35. Cambios externos requieren intervención del usuario.
- `tb_usuario` continúa como identidad de las operaciones; los colaboradores lo referencian. No se modifica su estructura.
- Aplicaciones nuevas se realizan en la conexión que el usuario identifica como desarrollo, leyendo `.env.example` sin reproducir credenciales.
- Cada bloque debe registrar funciones/tablas, orden, prerrequisitos, respaldo, validaciones, efecto histórico y reversión.
- No volver a ejecutar indiscriminadamente el archivo 17: sus semillas y actualizaciones de datos son independientes de un reemplazo selectivo de funciones.
- Los scripts al final de los SQL **generan** instrucciones DROP; no eliminan funciones. No ejecutar esas instrucciones como parte ordinaria del despliegue con `CREATE OR REPLACE`.
- La conexión del frontend no reemplaza la migración de esquema, funciones, permisos y datos de configuración del backend destino.

## Fuente funcional vigente

Orden: confirmaciones explícitas posteriores del cliente → ESQUEMA 12 → ESQUEMA 9 para lo no sustituido → DOM/capturas para experiencia → inferencias documentadas.

Se revisó el documento suministrado `C:\Users\Lenovo\Downloads\ESQUEMA_12.md`. Es una fuente externa local, no un archivo versionado de este repositorio; su incorporación documental definitiva queda pendiente.

- Virtual: sueldo S/1,500, no marca asistencia y no tiene bono, según las confirmaciones posteriores. La clasificación exacta de otros incentivos del esquema se revisa en su bloque, sin eliminar reglas en este despliegue.
- Calidad jefatura: Norte/Sur 350 mensajes y 175 respuestas; Lince 300/150, margen indicado 10–15. No sustituir por cifras antiguas del ESQUEMA 9.
- General 09:00–18:00 y part-time 08:00–12:00 / 14:00–18:00, lunes a sábado. Refrigerio confirmado por el usuario: una hora siempre. No aplicar la inferencia anterior de cero minutos part-time automáticamente.
- Tolerancia: cinco minutos. Superada, conteo desde la hora de entrada programada, como la referencia legacy. Minutos enteros mediante `FLOOR`; 09:05:01 supera el umbral y registra cinco minutos. Esta granularidad de segundos es una decisión técnica de beta, no una confirmación adicional del cliente.
- Pérdida: descuento del 100% distribuible en varios meses, confirmado por el cliente. Su validación pertenece al bloque de incidencias/liquidación.

## Lista completa de bloques propuestos

| Bloque | SQL previstos | Resultado y validación requerida | Estado |
|---|---|---|---|
| B0 — Base | 17–35, consultas de diagnóstico | Inventario RPC, permisos, pruebas 17/18/19, resultados de periodos y cierres | Base estructural y preflight verificados; recorrido real de pagos/cierres pendiente porque la base está vacía |
| B1 — Reglas | 17, 22, 24, 25, 26, 30 | Contrastar esquema vigente; tolerancia, prorrateo, refrigerio, extras, virtual y vigencias | B01/B02/B03/B04 aplicados; marcaciones incompletas protegidas. Excepciones monetarias y compensación de feriados pendientes |
| B2 — Personas y asistencia | 20, 21, 24, 25, 26, 34 | Ficha agregada, acciones laborales, encabezado de carga, estados por marcación e historial/lotes | B2-01/B2-02 aplicados: fichas, cabecera y estados. Resumen, historial/lotes, acciones laborales y consumidor frontend pendientes |
| B3 — Evidencias e incidencias | 27, 28, 29 | Bandejas por tarea, aprobación, validadores y vínculo bono/descuento | Propuesto |
| B4 — Liquidación/pago/cierre | 30, 31, 32, 34 | Lecturas familiares, pagos por componente, pendientes y snapshots; conciliación mensual | Propuesto |
| B5 — Configuración | 22, 23 | Grupos operativos simples, guardado transaccional y publicación segura | Propuesto |
| B6 — Reportes/seguridad | 33, 34, 35 | Reportes desde cálculo vigente o snapshot, permisos y rendimiento | Propuesto |
| B7 — Validación integral | Pruebas de Compensaciones | Recorrido completo, concurrencia, idempotencia y protección de cierres | Pendiente |

Los archivos son destinos previstos, no una lista de archivos ya modificados. Cada entrega añadirá su propia ficha de migración antes de considerarse lista para producción.

## B01 — Tolerancia y tardanza coherentes

Estado: **aplicado y confirmado en desarrollo**, 2026-10-03; **no desplegado en producción**.

### Problema y cambio

Antes, ingreso 09:09 / horario 09:00 / tolerancia 5 producía cuatro minutos: se restaba la tolerancia. Ahora produce nueve. La tolerancia solamente decide si hay tardanza.

Orden de creación/reemplazo:

1. Archivo 25: crear `f_private_asistencia_minutos_tardanza(timestamptz, timestamptz, integer)` y revocar acceso de `PUBLIC`, `anon`, `authenticated`.
2. Archivo 25: reemplazar `f_private_asistencia_consolidar_carga(bigint, bigint)` para consumir el helper.
3. Archivo 26: reemplazar `f_post_tb_asistencia_solicitud_resolver(bigint, varchar, text)` para consumir el mismo helper.

No hay `ALTER TABLE`, eliminación de columnas ni cambio de firmas RPC existentes. No se modifica el resto del cuerpo de las dos funciones consumidoras. Se conservan `SECURITY DEFINER`, `search_path` y permisos previos.

### Aplicación reproducible en desarrollo

Script: [aplicar-b01.cjs](scripts/aplicar-b01.cjs).

Requiere Node y el módulo `pg`, que se puede ubicar fuera del repositorio. No agrega dependencias al frontend. La conexión se toma de `.env.example`; exige `DATABASE_ENVIRONMENT=development`.

```powershell
# Diagnóstico sin escrituras (ruta_pg corresponde al módulo instalado).
node refactorizacion_compensaciones/scripts/aplicar-b01.cjs <ruta_pg>

# Aplicación selectiva y transaccional, solo desarrollo.
node refactorizacion_compensaciones/scripts/aplicar-b01.cjs <ruta_pg> --apply-development
```

El script compara los cuerpos existentes con los propuestos, ignorando únicamente el bloque de tardanza. Ante cualquier otra diferencia detiene el despliegue para evitar sobrescrituras ajenas. Genera respaldo antes de ejecutar DDL y revierte la transacción si falla alguna validación.

### Evidencia de ejecución

Primera aplicación: `2026-10-03T13:21:40.117Z`.

- [Resultado y hashes](ejecuciones/2026-10-03T13-21-40-117Z/resultado.json).
- [Definiciones y contratos anteriores](ejecuciones/2026-10-03T13-21-40-117Z/baseline.json).
- [Reversión del primer despliegue](ejecuciones/2026-10-03T13-21-40-117Z/rollback.sql).

Resultado: 12 casos de cálculo, dos comprobaciones de acceso privado y dos comprobaciones de conservación de contratos aprobados (16 comprobaciones). Incluye límites, segundos, ausencia de horario/marcación y tolerancia nula/negativa. **No equivale a prueba integral** de importar un archivo, resolver una solicitud, pagar y cerrar un periodo.

Se repitió el despliegue a las `2026-10-03T13:23:50.643Z` para comprobar que el reemplazo es idempotente: nuevamente 16 comprobaciones aprobadas. [Resultado de repetición](ejecuciones/2026-10-03T13-23-50-643Z/resultado.json). El rollback de esta segunda ejecución restaura B01, no el estado original; para deshacer B01 en desarrollo corresponde el respaldo de la primera ejecución.

### Efecto sobre los datos

- Cambia el cálculo de nuevas consolidaciones y nuevas correcciones aprobadas.
- No actualiza jornadas existentes, reglas, liquidaciones, pagos ni snapshots.
- No recalcula automáticamente periodos abiertos: deberá decidirse y registrarse por periodo cuando esté validado el bloque monetario.
- No cambia refrigerio, horas extra, prorrateo, sueldo ni cuotas de calidad en esta entrega.
- Las protecciones existentes de periodos cerrados permanecen; no se ha probado aún su recorrido completo en B7.

### Procedimiento de futura migración a producción

1. Con autorización explícita del usuario, identificar destino y obtener respaldo **de producción** de las tres funciones y sus ACL. No usar el respaldo de desarrollo para restaurar producción.
2. Confirmar los SQL 17–24 y las tablas requeridas existentes, además de los roles y permisos del módulo. Si hay diferencias de funciones, detener y comparar; no sobrescribirlas ciegamente.
3. Aplicar solamente las tres definiciones y el REVOKE del helper en el orden indicado, dentro de una transacción. No reejecutar semillas ni generar datos de prueba productivos.
4. Ejecutar las comprobaciones puras del helper y revisar firmas/permisos. Verificar dependencias y realizar un recorrido autorizado con datos de prueba en un entorno de ensayo.
5. Confirmar COMMIT, guardar hashes/fecha/resultado del destino y actualizar este documento.
6. Si falla antes de COMMIT, ROLLBACK. Después de COMMIT, restaurar las definiciones/ACL del respaldo del destino y retirar el helper nuevo solo si no tiene otros consumidores. No usar `CASCADE`.

El script incluido deliberadamente no acepta un modo producción. La preparación de producción permanece pendiente de autorización, revisión integral y respaldo de ese destino.

## B0 y B02 — Continuación del 2026-10-03

- Se ejecutaron completos los tres scripts existentes de pruebas 17/18/19 en transacciones `READ ONLY`: 47 consultas.
- Inventario final: 134 funciones de Compensaciones/Asistencia, con firmas y permisos guardados, sin credenciales ni datos personales.
- [Diagnóstico previo](ejecuciones/B0-2026-10-03T13-26-57-424Z/resultado.json): cero errores y advertencias; 133 funciones antes del helper de calendario.
- [Diagnóstico final](ejecuciones/B0-2026-10-03T13-40-25-411Z/resultado.json): cero errores y advertencias; 134 funciones.
- Estado operativo: cero colaboradores, asignaciones, jornadas, periodos, liquidaciones y cierres. Matriz en borrador. No hay matriz publicada ni periodo disponible: **no se declara lista una prueba real de pago/cierre**.
- B02: prorrateo por días laborables configurable, exclusión del huellero virtual y siete reglas de sueldo del borrador beta actualizadas. Sueldo virtual S/1,500 y prorrateo calendario conservados.
- [Ficha detallada B02: despliegue, pruebas, efecto y reversión](05_b02_prorrateo_y_virtual.md).

## B03 — Continuación del 2026-10-03

- Aplicado exclusivamente en desarrollo: seis helpers privados nuevos y cinco funciones reemplazadas conservando contratos públicos y ACL.
- Semilla aislada sobre el borrador inicial: calendario nacional 2026 en siete reglas de sueldo y siete reglas nuevas de horas extra. No se reejecutó íntegramente el archivo 17.
- Huellero y correcciones aprobadas comparten cálculo de minutos extra; el motor los valoriza por tramos configurables. Refrigerio de 60 minutos respetado en jornada general y part-time.
- Días feriados sin marcación no generan ausencia. Trabajo en feriado/descanso se bloquea para revisión; no se paga como sobretiempo ordinario. Año distinto al calendario sembrado exige actualizar versión.
- Probados cambios de cargo, jornada y versión dentro del mes; corrección de asistencia protegida ante periodo cerrado.
- [Aplicación](ejecuciones/B03-2026-10-03T14-13-35-190Z/resultado.json): 79 comprobaciones aprobadas, COMMIT. [Respaldo](ejecuciones/B03-2026-10-03T14-13-35-190Z/baseline.json) y [rollback B03 a B02](ejecuciones/B03-2026-10-03T14-13-35-190Z/rollback.sql).
- [Diagnóstico final](ejecuciones/B0-2026-10-03T14-15-52-700Z/resultado.json): 47 consultas, cero errores/advertencias, 140 funciones inventariadas.
- Consulta independiente posterior: cero filas operativas y de prueba; una matriz en borrador. Sin publicación, pagos, periodos ni cierres creados.
- [Ficha B03 con inferencias, contratos, orden de despliegue y reversión](06_b03_calendario_extras_y_vigencias.md).

## B04 — Marcaciones incompletas

- Reemplazo selectivo de `f_private_compensacion_liquidacion_simular` en el archivo 30; sin tablas nuevas ni cambios de firmas o permisos.
- Nuevo bloqueo para `FALTA_ENTRADA`, `FALTA_SALIDA` y `PENDIENTE` en jornadas laborables presenciales con sueldo por día o prorrateado por asistencia.
- El cálculo persistido no permite generar liquidación hasta resolver. Probada la regularización mediante corrección aprobada; justificado/vacaciones/licencia conservan el tratamiento pagable y virtual/feriado no reciben este bloqueo.
- [Aplicación](ejecuciones/B04-2026-10-03T14-28-26-291Z/resultado.json): 92 comprobaciones aprobadas, COMMIT. [Respaldo](ejecuciones/B04-2026-10-03T14-28-26-291Z/baseline.json) y [rollback a B03](ejecuciones/B04-2026-10-03T14-28-26-291Z/rollback.sql).
- [Diagnóstico posterior](ejecuciones/B0-2026-10-03T14-32-05-597Z/resultado.json): 47 consultas, cero errores/advertencias, 140 funciones. Sin filas de prueba; matriz en borrador.
- [Ficha B04](07_b04_marcaciones_incompletas.md) y [estimación del avance](08_avance_y_pendientes.md).

## Siguiente entrega

Continuar B2 con historial de Asistencia, revisión del resolver por lote existente y Resumen operativo, manteniendo explícitos los bloqueos por excepciones monetarias y trabajo en feriado/descanso hasta completar su tratamiento. No declarar B1 completamente cerrado mientras esos casos sigan pendientes. El recorrido integral de aprobación, pago y cierre pertenece a B4/B7 y sigue pendiente. No seguir correcciones económicas antiguas del diagnóstico sin contrastar con ESQUEMA 12. Frontend, producción y `tb_usuario` permanecen sin cambios; no se ejecutó `npm run build`.

## B2-01 — Ficha agregada de colaboradores

- Archivo 21: RPC aditiva `f_get_tb_compensacion_colaborador_ficha`, sin reemplazar la consulta anterior ni cambiar firmas existentes.
- Una lectura devuelve identidad/FK a `tb_usuario`, asignación, jornada, matriz publicada y tarifas de referencia, cuentas vigentes enmascaradas y capacidades por acción.
- Alcance de Colaboradores preservado; acceso financiero separado mediante Liquidaciones. Un permiso por sede de un recurso no amplía el del otro.
- Sueldo seleccionado con la prioridad/especificidad del motor; tarifa diaria no se etiqueta como sueldo mensual. Excepciones aprobadas se advierten, no se aplican silenciosamente.
- Aplicación final: [63 comprobaciones](ejecuciones/B2-01-2026-10-03T14-47-12-354Z/resultado.json), COMMIT. [Diagnóstico](ejecuciones/B0-2026-10-03T14-50-13-053Z/resultado.json): 47 consultas sin errores/advertencias, 141 funciones.
- Sin filas de prueba. No hay ALTER TABLE, cambios de columnas, migraciones de usuarios ni cambios frontend.
- [Ficha, contrato, respaldo y orden de migración](09_b2_01_ficha_colaboradores.md). El consumidor frontend pertenece a la siguiente adaptación visual; B2 completo aún no está cerrado.

## B2-02 — Cabecera y estados de Asistencia

- Archivo 25: helper privado `f_private_asistencia_estados_visualizacion` y RPC aditiva `f_get_tb_asistencia_panel`; sin cambios de tablas ni de firmas existentes.
- Cabecera calculada sobre todo el conjunto autorizado y filtrado: carga confirmada vinculada, horarios únicos/mixtos, tolerancia, refrigerio y fechas de actualización. No se expone archivo global a otro conjunto ni datos de cargas a alcance propio.
- Estados separados de entrada/salida: tardanza consolidada, salida anticipada, faltantes, estados especiales, virtual y datos inconsistentes. No se modifican marcaciones ni reglas de pago.
- Los parámetros de catálogo se identifican como actuales; no se afirma que tolerancia/refrigerio tengan snapshots históricos inexistentes.
- [Aplicación](ejecuciones/B2-02-2026-10-03T15-09-40-184Z/resultado.json): 75 comprobaciones aprobadas, COMMIT. [Diagnóstico](ejecuciones/B0-2026-10-03T15-10-58-925Z/resultado.json): 47 consultas sin errores/advertencias, 143 funciones.
- [Contrato, respaldo y migración](10_b2_02_cabecera_estados_asistencia.md). Sin datos de prueba ni cambios frontend. La privacidad del listado de cargas antiguo sigue como revisión B6; la cabecera nueva no lo reutiliza.

## Configuración simple 01 — 2026-10-04

- SQL 22: RPC nueva `f_post_compensacion_parametros_guardar(bigint,jsonb)`; guardado por lote transaccional de campos operativos, comparación de valores anteriores bajo bloqueo y permisos CONFIGURACION/CONFIGURAR. Sin cambios estructurales ni funciones existentes reemplazadas.
- Aplicada selectivamente en desarrollo, con 12 comprobaciones PostgreSQL y reversión de los cambios de datos de prueba. [Resultado](ejecuciones/CONFIG-SIMPLE-01-2026-10-04T11-38-21-359Z/resultado.json).
- Frontend conectado mediante una sola RPC; selección inicial limitada al plan de negocio, sin escoger el plan ficticio por orden de llegada. 18 pruebas frontend aprobadas y TypeScript sin errores.
- [Contrato, limitaciones y procedimiento de producción](14_configuracion_simple_01.md). Sigue pendiente sustituir la dependencia del motor respecto a versiones publicadas: el guardado del borrador no activa tarifas. No se declara cerrada la simplificación ni se retira aún el acceso avanzado.

## Configuración simple 02 — 2026-10-04

- SQL 27: helper privado de tarifa al registro y reemplazos selectivos del alta/resolver de evidencias. Sin cambios de firmas existentes, tablas o usuarios. Captura en snapshot existente; aprobación usa la captura y conserva compatibilidad histórica.
- Desarrollo: [aplicación con 12 comprobaciones](ejecuciones/CONFIG-SIMPLE-02-2026-10-04T11-53-26-896Z/resultado.json), datos ficticios revertidos antes del COMMIT de definiciones. Respaldo y rollback en la misma carpeta.
- Frontend: tarifa capturada visible y campos de aprobación según tipo; 18 pruebas aprobadas y TypeScript sin errores, sin build.
- [Contrato, limitaciones y migración](15_configuracion_simple_02.md). No activa borradores. La captura al registrar todavía requiere tarifa publicada; motor salarial/asistencia/operaciones pendiente. No retirar aún versiones ni configuración avanzada.

## Configuración simple 03 — 2026-10-04

- SQL 17/22/27/30: tabla privada de capturas económicas efectivas, guardado con fecha de aplicación automática y selección de reglas para motor/calendario/evidencias. Las fechas anteriores conservan fallback publicado.
- El guardado frontend activa tarifas desde mañana en Lima, sin publicación manual. No modifica pagos ni liquidaciones ya persistidas; prueba de compatibilidad histórica incluida.
- Desarrollo: [116 comprobaciones PostgreSQL](ejecuciones/CONFIG-SIMPLE-03-2026-10-04T12-06-40-157Z/resultado.json), COMMIT del DDL tras revertir fixtures. 31 pruebas frontend y TypeScript sin errores. Sin build, producción intacta.
- [Contrato, alcance real, pruebas y orden de migración](16_configuracion_simple_03.md). Horarios del catálogo, metas/penalidades, referidos adicionales y eliminación de gestión avanzada siguen pendientes; no afirmar que toda Configuración ya quedó independiente de matrices.

## Configuración simple 04 — 2026-10-04

- SQL 17: columna penalidades_snapshot nullable con CHECK array, sin backfill, debajo del CREATE de configuracion_efectiva. SQL 22 captura penalidades en el guardado efectivo y agrega helper por fecha.
- SQL 29: catálogo/alta sin publicación manual cuando hay captura; descargo/resolver conservan tipo de penalidad registrado; listado prioriza importes aprobados/registrados. Snapshot completo para reportes nuevos y compatibilidad explícita para snapshots parciales anteriores.
- Desarrollo: [134 comprobaciones PostgreSQL](ejecuciones/CONFIG-SIMPLE-04-2026-10-04T12-22-18-883Z/resultado.json), COMMIT del DDL tras revertir datos de prueba; 25 pruebas frontend aprobadas. Producción intacta.
- [Contrato, pruebas y procedimiento de migración](17_configuracion_simple_04.md). [Estimación global actual](18_avance_simplificacion_global.md): aproximadamente 65% de la simplificación, no certificación productiva. Horarios y metas todavía pendientes.

## Configuración simple 05 — 2026-10-04

- SQL 17/18: vigencias privadas de horarios y captura JSON en asistencia/historial, sin backfill. SQL 20/22: guardado efectivo desde mañana y helpers privados por fecha/asignación.
- SQL 25/26/30: consolidación, cabecera, correcciones y cálculo usan horarios efectivos/registrados. La compatibilidad histórica conserva horas conocidas, sin inventar tolerancia/refrigerio no capturados.
- Desarrollo: [aplicación con 155 comprobaciones](ejecuciones/CONFIG-SIMPLE-05-2026-10-04T12-41-32-281Z/resultado.json), COMMIT de DDL con fixtures revertidas. 25 pruebas frontend y TypeScript sin errores; sin build ni cambios productivos.
- [Contrato, orden selectivo y recuperación](19_configuracion_simple_05.md). Metas, consumidores restantes, eliminación del flujo avanzado y validación integral continúan pendientes.

## Configuración simple 07 — 2026-10-04

- SQL 23: nuevo helper privado f_private_compensacion_meta_evaluar (meta mensual y SafetyPay pagado por asignación histórica).
- SQL 30: nuevo helper privado f_private_compensacion_meta_area_calcular e integración en f_private_compensacion_liquidacion_simular. Sin ALTER/DROP de tablas, sin modificación de tb_usuario.
- [Aplicación en desarrollo](ejecuciones/CONFIG-SIMPLE-07-2026-10-04T13-18-15-745Z/resultado.json): 162 comprobaciones y COMMIT solo de funciones, fixtures revertidos. Baseline/rollback en la misma carpeta.
- [Inferencias, límites, orden de migración y pendientes](21_configuracion_simple_07.md). Producción intacta. No se declara cerrado jefatura, retiro avanzado ni pruebas integrales.

## Configuración simple 06 — 2026-10-04

- SQL 21: ficha consulta tarifas/horarios efectivos. SQL 23: protege metas contra cambios en meses aprobados/cerrados. SQL 28: referido conserva tipo de tarifa capturado.
- [Aplicación en desarrollo](ejecuciones/CONFIG-SIMPLE-06-2026-10-04T12-57-14-768Z/resultado.json): 116 comprobaciones, COMMIT con datos de prueba revertidos; firmas/ACL preservadas. 26 pruebas frontend aprobadas.
- [Contrato, DOM parcial y migración](20_configuracion_simple_06.md). Metas aún no alimentan el cálculo automático: no se declara cerrado ese bloque ni se retira configuración avanzada. Sin cambios productivos ni build.

## Configuración simple 08 — 2026-10-04

- SQL 22: nueva RPC `f_post_compensacion_configuracion_preparar`; prepara catálogo interno idempotente sin publicación ni activación de tarifas.
- SQL 27: `f_post_tb_compensacion_evento_resolver` comprueba meta, revisión humana, sustento y duplicado mensual secuencial de jefatura. Nueva RPC `f_post_compensacion_meta_jefatura_resolver` guarda declaración del revisor y resuelve atómicamente. Firmas existentes preservadas; nuevas RPC restringidas por permisos y alcance.
- [Aplicación](ejecuciones/CONFIG-SIMPLE-08-2026-10-04T19-26-32-943Z/resultado.json): 189 comprobaciones y COMMIT de definiciones. Baseline/rollback iniciales en esa carpeta. [Validación ampliada](ejecuciones/CONFIG-SIMPLE-08-2026-10-04T20-44-27-933Z/resultado.json): 194 comprobaciones, ROLLBACK de fixtures; recorrido persistido hasta pago ficticio.
- Frontend exclusivo de Compensaciones: Administración sin gestión técnica de planes/versiones, formulario mensual simple y revisión de jefatura. 111 pruebas y TypeScript aprobados; DOM focalizado sin guardar datos.
- [Inferencias, dependencias, orden selectivo, reversión y pendientes](22_configuracion_simple_08.md). Sin ALTER/DROP ejecutados, cambios de tb_usuario o producción. No declarar certificadas concurrencia, cierre/reporte ni DOM móvil.

## Configuración simple 09 — 2026-10-04

- SQL 27: `f_private_compensacion_evento_validar_alcance` bloquea periodo antes de evento. `f_post_tb_compensacion_evento_resolver` serializa jefatura por beneficiario/mes/concepto antes de comprobar duplicados. Sin cambios de firmas, ACL, tablas ni usuarios.
- [Aplicación en desarrollo](ejecuciones/CONFIG-SIMPLE-09-2026-10-05T02-56-16-356Z/resultado.json): 205 comprobaciones aprobadas y COMMIT de dos definiciones; fixtures de pago/cierre revertidos. Respaldo y rollback en la misma carpeta.
- Dos conexiones verifican exclusión del lock. Recorrido mediante RPC hasta cierre íntegro y reporte congelado; no modifica funciones SQL 32/33 ni evade prevalidaciones.
- Frontend: barra de guardado móvil compacta, textos de selectores en español. 111 pruebas y TypeScript aprobados, sin build. Smoke DOM móvil de las nueve pantallas; sin escrituras de negocio desde navegador.
- [Contrato, límites de cobertura y migración](23_configuracion_simple_09.md). Pendientes carrera de RPC completas, stress, conciliación real y aceptación final. Producción intacta.

## Configuración simple 10 — 2026-10-04

- No modifica SQL, firmas, ACL ni tablas. Implementa runners de carreras completas y conciliación de fuentes de desarrollo sobre el bloque 09.
- [RPC concurrentes](ejecuciones/CONFIG-SIMPLE-10-RPC-2026-10-05T03-14-02-224Z/resultado.json): 10 casos en grupos de 2/6 solicitudes, una aprobación mensual; limpieza de fixtures confirmados verificada. Sin cambios a usuarios/permisos ni pagos.
- [Conciliación de solo lectura](ejecuciones/CONFIG-SIMPLE-10-CONCILIACION-2026-10-05T03-12-04-666Z/resultado.json): insufficient_data, cero muestra SafetyPay pagada elegible. No certifica conciliación real ni producción.
- [Evidencia, scripts, límites y recuperación](24_configuracion_simple_10.md), [aceptación funcional](25_checklist_aceptacion_funcional.md). No requiere despliegue SQL adicional. Muestra financiera y aceptación del cliente pendientes.

## Registro simple de Llamadas — 2026-10-07

- SQL 27: actualizar `f_get_tb_compensacion_evento` y `f_post_tb_compensacion_evento_enviar`; crear `f_get_compensacion_llamada_contexto` y `f_post_compensacion_llamada`. No hay cambios de tablas ni cambios de firma en las RPC anteriores.
- Orden: funciones de consulta/envío existentes, nuevas funciones de Llamadas, permisos authenticated/denegación anon, recarga PostgREST, frontend. No ejecutar los DROP sugeridos por defecto.
- Aplicado únicamente a desarrollo: [58 comprobaciones, fixtures revertidos](ejecuciones/llamadas-simple-2026-10-07T14-34-06-115Z/resultado.json). El runner despliega exclusivamente esas cuatro definiciones; producción no se tocó.
- [Inferencias, contrato, requisitos de asociación, seguridad, despliegue y límites](38_llamadas_registro_simple.md). Admite referencia externa de cliente solo en LLAMADA_CONTACTO; captura el registro estructurado sin inventar clientes ni adjuntos. Beneficiario y fecha del servidor, guardado/envío atómico e idempotente.
# Continuación: Tarjetas de terceros — 7 de octubre de 2026

Aplicado exclusivamente en desarrollo: SQL 27 actualiza `f_post_tb_compensacion_evento_enviar` y agrega `f_post_compensacion_tarjeta_tercero(varchar,varchar,date,varchar,uuid)`. Permite referencia externa DNI/nombre solo para Seguridad de tarjeta y Llamadas; guardado/envío atómico, beneficiario desde sesión, idempotencia y revisión obligatoria. Sin cambios estructurales ni DROP ejecutados. Migrar backend/ACL antes del frontend. Detalle y evidencias: [bloque 40](40_tarjetas_terceros_registro_simple.md). Todos los registros y SafetyPay permanecen aplazados.

## Calificaciones — 7 de octubre de 2026

SQL 27: nuevas `f_private_compensacion_calificacion_valida`, `f_put_compensacion_calificacion_validez` y `f_get_compensacion_calificaciones`; actualizadas `f_private_compensacion_evento_tarifa_registro` y `f_post_tb_compensacion_evento_resolver`. Aplicadas selectivamente en desarrollo. Política JSON de requisitos, captura por evento, bloqueo de aprobación inválida y bandeja autorizada con agregados previos a paginación. Sin ALTER/DROP ejecutados. Respaldar ACL/definiciones, publicar helper privado antes de resolución y frontend después de RPC. Revisar pendientes históricos que no tengan 4/5 estrellas. Importación externa pendiente. [Detalle de migración, reversión y límites](41_calificaciones_bandeja_legacy.md).

## Referidos — 7 de octubre de 2026

SQL 28: nuevas `f_post_compensacion_referido(varchar,varchar,uuid)` y `f_get_compensacion_referido_operacion(bigint)`; actualizadas `f_get_tb_compensacion_referido` y `f_post_tb_compensacion_referido_resolver`. Registro/envío atómico e idempotente, cliente existente, beneficiario por sesión, consulta de primera operación autorizada, registrador visible, filtros de fecha Lima y compatibilidad de clave de porcentaje con SQL 18. Aplicadas exclusivamente en desarrollo después de pruebas con rollback. Sin ALTER/DROP ejecutados. Respaldar definiciones/ACL, backend y recarga PostgREST antes de frontend. Se conserva primera operación; no se certifican múltiples efectivizaciones ni exclusiones por modalidad. [Contrato, pruebas, DOM y migración](42_referidos_registro_y_validacion.md).

## Referidos: múltiples efectivizaciones — continuación del 7 de octubre de 2026

SQL 18 agrega `id_evento` con FK/índice único en `tb_compensacion_referido_operacion` y backfill de asociaciones históricas inequívocas. SQL 28 agrega helpers privados de elegibilidad/validación/confirmación y RPC de alta, revisión e historial de adicionales; actualiza candidato, acumulados y primera resolución. SQL 27 integra la validación/snapshot de Referidos en el resolver común para no permitir bypass. SQL 34 revisa cada snapshot por evento sin exigir una única operación total. Aplicado selectivamente en desarrollo en una transacción, después de 88 comprobaciones con fixtures revertidos. **Sí existe ALTER TABLE en este bloque**, sin DROP ejecutado. Migrar estructura → helpers/RPC → resolver común → hallazgos/ACL → COMMIT/recarga → frontend. No reimputar históricos aprobados ni borrar adicionales para revertir. [Contratos, inferencias, límites, evidencia y reversión](43_referidos_efectivizaciones_multiples.md).

## Referidos: conciliación y precisión decimal — 7 de octubre de 2026

SQL 31 actualiza únicamente `f_private_compensacion_liquidacion_decidir`: convierte los numéricos de la firma simulada a la misma precisión de las columnas persistidas antes de comparar. Corrige la falsa desactualización de tarifas periódicas, conservando el rechazo de cambios reales. Aplicación selectiva en desarrollo después de 101 comprobaciones con rollback de fixtures. Sin cambios de tablas ni DROP ejecutados. Migrar después del bloque 43, manteniendo la función privada y sus ACL; COMMIT/recarga antes de frontend. Respaldar definición/ACL; revertir restaurando la función, sin eliminar cálculos, eventos ni snapshots. [Evidencias y pendientes](44_referidos_conciliacion_y_qa.md).

## Referidos: verificación de concurrencia y cierre — 7 de octubre de 2026

Sin nuevas modificaciones SQL ni despliegue en este bloque. [56 comprobaciones de desarrollo](45_referidos_concurrencia_cierre_dom.md): cinco carreras con funciones públicas reales, cierre global ficticio, lectura del reporte cerrado e inmutabilidad del snapshot. Cierre revertido y fixtures retirados; no se generaron pagos ni se cambiaron identidades existentes. Mantener el orden de migración de los bloques 43/44. La prueba concurrente usa conexiones PostgreSQL autenticadas mediante contexto de sesión, no carga HTTP sostenida.

## Colaboradores: importes individuales — 7 de octubre de 2026

SQL 17 crea condiciones individuales e historial con RLS y trigger de snapshot; SQL 22 agrega helpers privados de reglas personales y tramos; SQL 20 agrega guardado atómico; SQL 21 agrega precarga autorizada y actualiza ficha; SQL 27 captura tarifa individual de evento; SQL 30 aplica sueldo/tardanza por vigencia. Aplicado selectivamente solo en desarrollo, con 63 comprobaciones backend y fixtures revertidos. Hay nuevas tablas, ALTER TABLE para RLS y DROP/recreación del trigger de historial; no DROP de columnas ni funciones ejecutado. Orden: estructura 17 → helpers 22 → fachada 20/consultas 21 → tarifa 27/simulación 30 → ACL/recarga → frontend. No activar borradores ni reescribir históricos por este despliegue. [Contrato, migración, reversión y evidencias](48_colaborador_importes_individuales.md).

## Vigencia hoy y carga DOM — 7 de octubre de 2026

SQL 20 modifica únicamente `f_patch_tb_compensacion_jornada`; SQL 22 modifica únicamente `f_post_compensacion_configuracion_guardar`: fecha Lima actual sin sumar un día. Conservan autorización, snapshots y bloqueo de períodos APROBADO/CERRADO. Sin cambios estructurales, firmas ni ACL; no se ejecutaron DROP. Cada archivo termina con el generador DROP limitado a su función afectada en este bloque. Aplicar estas definiciones después de las dependencias existentes y antes del frontend actualizado, con COMMIT y recarga PostgREST. El runner `scripts/configuracion-desde-hoy.cjs` respalda definición/ACL, valida ocho casos con rollback y aplica solo las definiciones en desarrollo. Reversión: restaurar definiciones respaldadas y frontend anterior; no borrar fichas ni snapshots de configuración creados por el usuario. La inicialización efectiva posterior y las ocho fichas/siete cuentas se guardaron por DOM, no como fixtures SQL. [Detalle e inferencias](49_carga_colaboradores_capturas_legacy.md).

## Ficha unificada — 7 de octubre de 2026

SQL 20 extiende solo `f_post_compensacion_colaborador_ficha`: asignación y cuentas opcionales dentro del guardado transaccional de ficha/importes, delegando validaciones en SQL 21 y verificando pertenencia de cuentas. Sin nuevas tablas, ALTER, DROP ni cambios de firma/ACL. Generador DROP al final actualizado únicamente a la fachada afectada en esta continuación. Aplicación selectiva en desarrollo tras ocho comprobaciones con rollback de fixtures; respaldo de definición/ACL disponible. Dependencias SQL 20/21/22 existentes → fachada modificada → COMMIT/recarga → frontend. Revertir definición/ACL y frontend, no datos laborales. [Contrato, pruebas y límites](50_ficha_unificada_colaborador.md).
