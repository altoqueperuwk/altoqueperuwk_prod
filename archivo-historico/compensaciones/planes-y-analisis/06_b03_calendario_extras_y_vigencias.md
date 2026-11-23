# B03 — Calendario, horas extra y vigencias

Fecha: 2026-10-03. Alcance: backend de **desarrollo**. Producción y frontend no se modifican.

Estado: **aplicado y confirmado en desarrollo**, sin publicar la matriz ni generar datos operativos.

## Decisiones de beta

- Se cuentan minutos completos posteriores a la salida programada, exclusivamente con jornada `COMPLETO`, entrada y salida válidas. Una entrada anticipada no genera horas extra. Si el ingreso ocurre después de la salida programada, solamente se cuenta el tiempo efectivamente registrado.
- Consolidación del huellero y corrección aprobada utilizan el mismo helper. Los minutos registrados no representan por sí solos un pago ni una autorización de sobretiempo: la liquidación conserva su aprobación antes del pago.
- Se incorpora `BONO_HORAS_EXTRA` y una regla por cada uno de los siete cargos presenciales de la matriz inicial en borrador. No se incorpora para el perfil virtual.
- Método beta: valor por minuto = sueldo mensual configurado / días laborables programados del mes / minutos ordinarios diarios. Los minutos ordinarios descuentan el refrigerio configurado. Se respeta la confirmación de **60 minutos también en part-time**; no se sustituye por cero.
- Primer tramo: 120 minutos diarios con recargo de 25%; siguientes minutos con 35%. Son parámetros configurables. Estos recargos fueron contrastados con [SUNAFIL](https://www.gob.pe/institucion/sunafil/noticias/1100081-conoce-las-diferencias-entre-trabajo-forzoso-y-trabajo-en-sobretiempo). La elección del divisor por días programados es una **inferencia de beta**, no una certificación de cumplimiento de toda la normativa de planillas.
- Se excluyen del calendario programado los 16 feriados nacionales de 2026, según [PROMPERÚ](https://target2.promperu.gob.pe//blog-viajero/nacional/feriados-2026-las-fechas-que-necesitas-para-planear-tus-viajes). No se incluyen días no laborables exclusivos del sector público ni feriados locales.
- No marcar un feriado no genera ausencia. Si hay trabajo completo en feriado o descanso semanal, el motor bloquea el cálculo con `TRABAJO_NO_LABORABLE_PENDIENTE`: requiere evaluar compensación o descanso. No se aplica silenciosamente la fórmula de horas extra ordinarias.
- El calendario se almacena en la regla de sueldo de la versión, no en un catálogo global mutable. Las reglas sembradas indican `calendario_anio=2026`. En otro año, `CALENDARIO_ANIO_PENDIENTE` exige preparar una nueva versión con su calendario; no se reutilizan automáticamente fechas del año anterior.
- Se verifica el reparto por tramos ante cambios de cargo, jornada o versión de matriz a mitad de mes. No se altera retrospectivamente una versión publicada.

## SQL y contratos

| Archivo | Funciones afectadas / bloque |
|---|---|
| 17 | Bloque aislado `refactor_b03_calendario_extras`: concepto, siete calendarios y siete reglas de extras |
| 22 | Nuevas `f_private_compensacion_fechas_no_laborables`, `f_private_compensacion_validar_configuracion_asistencia`, `f_private_compensacion_calendario_asignacion`; validación en `f_post_tb_compensacion_regla` y `f_patch_tb_compensacion_regla` |
| 25 | Nueva `f_private_asistencia_minutos_extra`; consumo desde `f_private_asistencia_consolidar_carga` |
| 26 | `f_post_tb_asistencia_solicitud_resolver`: recalcula minutos extra tras aprobar la corrección |
| 30 | Nuevas `f_private_compensacion_dias_programados` y `f_private_compensacion_importe_extra`; calendario, valorización y bloqueos en `f_private_compensacion_liquidacion_simular` |

No hay `ALTER TABLE`, `DROP COLUMN` ni cambios de firmas RPC públicas. `tb_usuario` no se modifica. Los seis helpers nuevos tienen `SECURITY DEFINER`, `search_path` explícito y acceso revocado a `PUBLIC`, `anon` y `authenticated`; se consumen internamente. Se conservan firmas y permisos de las cinco funciones existentes.

Las consultas finales para generar `DROP FUNCTION` son solamente diagnósticas: **no se ejecuta un DROP automático de las funciones existentes durante el despliegue**.

## Despliegue reproducible

[aplicar-b03.cjs](scripts/aplicar-b03.cjs) usa la conexión de desarrollo configurada en `.env.example` y exige `DATABASE_ENVIRONMENT=development`. No imprime credenciales ni modifica dependencias del frontend.

```powershell
# Compilación y pruebas dentro de una transacción que termina en ROLLBACK.
node refactorizacion_compensaciones/scripts/aplicar-b03.cjs <ruta_pg>

# Aplicación selectiva: respaldo, validación, semilla e integridad antes de COMMIT.
node refactorizacion_compensaciones/scripts/aplicar-b03.cjs <ruta_pg> --apply-development

# Diagnósticos existentes, exclusivamente lectura.
node refactorizacion_compensaciones/scripts/validar-base.cjs <ruta_pg>
```

El script compara las definiciones del destino con hashes B02 conocidos o con el cuerpo B03 esperado. Si detecta una diferencia ajena, se detiene. No reejecuta íntegramente el archivo 17: extrae únicamente el bloque B03. Este bloque no cambia versiones publicadas, versiones utilizadas por liquidaciones ni calendarios ya personalizados; su segunda ejecución no vuelve a agregar reglas.

## Pruebas y efectos

[pruebas-b03.cjs](scripts/pruebas-b03.cjs) incluye la regresión B02 y casos de minutos extra, nocturnidad, timestamps invertidos, valorización por tramos, recargos configurables, fechas inválidas, calendario duplicado, huellero, corrección aprobada, protección de periodo cerrado y cambio de cargo/jornada/versión dentro del mes.

Los fixtures usan identificadores ficticios negativos y `SAVEPOINT`/`ROLLBACK`; no quedan colaboradores, jornadas, periodos ni liquidaciones de prueba. Las llamadas reales al consolidado y sus triggers pueden consumir valores de secuencias aunque las filas se reviertan: no se promete una numeración continua ni se reinician secuencias.

Cambios persistentes previstos: seis helpers, reemplazo de cinco funciones, un concepto nuevo, configuración de siete reglas de sueldo y siete reglas nuevas de extras, solamente en el borrador inicial. No se publica una matriz, ni se genera pago, periodo, cierre o recalculo de jornadas anteriores.

## Migración futura a producción

1. Requiere autorización explícita y respaldo **del destino productivo**, no reutilizar `baseline.json` de desarrollo.
2. Confirmar despliegue B01/B02, dependencias, firmas, ACL y valores publicados. Comparar cuerpos antes de reemplazar; detenerse ante diferencias no explicadas.
3. En una transacción, crear los tres helpers de 22, reemplazar post/patch; crear el helper de 25 y reemplazar consolidación; reemplazar resolver en 26; crear los dos helpers de 30 y reemplazar simulación. Revocar acceso API de los helpers.
4. Revisar por separado la semilla B03. No reejecutar todas las semillas de 17 ni sobrescribir matrices publicadas. Si producción ya tiene una matriz publicada, preparar su **nueva versión** con vigencia y calendario correspondiente mediante el flujo autorizado; el bloque inicial deliberadamente no la modifica.
5. Ejecutar casos puros y verificación de permisos. El recorrido con fixtures debe hacerse primero en ensayo; no cargar filas ficticias en producción.
6. Conciliar importación, liquidación, aprobación, pagos, cierre y reportes antes de declarar terminado el recorrido. Guardar resultado, hashes y fecha del destino.
7. Ante un fallo previo al COMMIT, ROLLBACK. Tras COMMIT, restaurar funciones/configuraciones del respaldo del destino y retirar solamente nuevas reglas/helpers sin consumidores. No usar `CASCADE` ni alterar cierres.

`rollback.sql` generado es evidencia para desarrollo, no un script universal para producción. Antes de usarlo después de cambios posteriores, comparar el estado: no debe borrar nuevas dependencias ni sobrescribir configuraciones editadas después.

## Pendientes explícitos

- Tratamiento monetario del trabajo en feriado/descanso y autorización específica del sobretiempo: se bloquea o revisa; no se infiere silenciosamente un pago definitivo.
- Marcaciones incompletas y excepciones individuales: terminar revisión antes de declarar B1 completamente cerrado.
- Recorrido integral de pago y cierre con snapshots conciliados: todavía no realizado con datos operativos reales.
- Continuar B2 con contratos agregados que soporten las pantallas familiares de Resumen, Colaboradores y Asistencia.
- El frontend aún no presenta estos nuevos parámetros en su interfaz simple; pertenece al bloque de configuración.

## Evidencia

Primer ensayo transaccional: [resultado](ejecuciones/B03-2026-10-03T14-04-37-812Z/resultado.json), 75 comprobaciones, terminado en ROLLBACK. Se ampliaron posteriormente las pruebas de vigencias y de consolidación; el resultado final del despliegue se registra abajo después de confirmarlo.

- Segundo ensayo: [resultado](ejecuciones/B03-2026-10-03T14-10-17-769Z/resultado.json), 78 comprobaciones, ROLLBACK.
- Aplicación: [resultado y hashes](ejecuciones/B03-2026-10-03T14-13-35-190Z/resultado.json), **79 comprobaciones aprobadas**, COMMIT. Incluye la prueba adicional de consolidación de marcaciones reales ficticias con 180 minutos extra.
- [Respaldo previo de desarrollo](ejecuciones/B03-2026-10-03T14-13-35-190Z/baseline.json) y [reversión del bloque B03](ejecuciones/B03-2026-10-03T14-13-35-190Z/rollback.sql). Este respaldo restaura B02, no el estado anterior a todos los bloques.
- [Diagnóstico posterior](ejecuciones/B0-2026-10-03T14-15-52-700Z/resultado.json): **47 consultas, cero errores y cero advertencias**, inventario de 140 funciones.
- Cambios de semilla confirmados: siete reglas de sueldo actualizadas y siete reglas de horas extra agregadas. Idempotencia y protección de matrices publicadas comprobadas dentro de la transacción.
- Consulta posterior independiente `BEGIN READ ONLY`: cero colaboradores, asignaciones, jornadas, marcaciones, periodos, liquidaciones y cierres; una única versión en estado `BORRADOR`. No quedaron fixtures de las pruebas. No se hizo una prueba real de pago/cierre ni se declara terminada toda la refactorización.
