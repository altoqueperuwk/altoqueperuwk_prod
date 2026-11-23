# Configuración simple 05 — Horarios por fecha y jornada registrada

Fecha: 2026-10-04. Entrega parcial, aplicada exclusivamente en desarrollo.

## Comportamiento operativo

Cambiar un horario, tolerancia o refrigerio tiene efecto desde mañana en Lima. La persona administra el horario y guarda: no crea ni publica versiones. Una jornada de asistencia nueva conserva el horario empleado; reimportaciones y correcciones posteriores usan esa captura. La cabecera muestra los horarios de las jornadas consultadas, incluso si dos días usaron parámetros distintos del mismo horario.

El cálculo de sueldos separa los cambios de horario dentro del mes. La valoración de horas extra usa las horas programadas y el refrigerio capturado en la jornada. Los pagos/liquidaciones persistidos no se modifican durante el despliegue.

## Objetos y orden de migración

1. SQL 17: tabla privada `tb_compensacion_jornada_vigencia`, índice por horario/fecha/id, RLS y sin acceso directo para PUBLIC/anon/authenticated. Guarda capturas automáticas, no requiere gestión visible de versiones.
2. SQL 18: `ALTER TABLE ... ADD COLUMN IF NOT EXISTS horario_snapshot jsonb` en `tb_asistencia_jornada` y `tb_asistencia_jornada_his`, debajo del CREATE de cada tabla. CHECK objeto/NULL en la tabla operativa. Sin backfill.
3. SQL 22: helpers privados `f_private_compensacion_jornada_fecha`, `f_private_compensacion_jornada_tramos` y `f_private_compensacion_horario_asignacion`.
4. SQL 20: `f_patch_tb_compensacion_jornada` conserva el estado conocido antes del primer cambio y añade la captura efectiva desde mañana. Bloquea cambios cuyo periodo de aplicación esté APROBADO/CERRADO. Repetir valores no duplica vigencias, aunque el patch directo conserva su auditoría anterior.
5. SQL 22: `f_post_compensacion_configuracion_guardar` informa `horarios_desde` si el lote contiene cambios de jornada. Mantiene la transacción conjunta y el contrato anterior.
6. SQL 25: `f_private_asistencia_consolidar_carga` captura/preserva el horario de la jornada; `f_get_tb_asistencia_panel` muestra horarios registrados y compatibilidad por fecha, conservando filtros y alcance.
7. SQL 26: `f_post_tb_asistencia_solicitud_resolver` recalcula con el horario registrado; conserva aprobación, concurrencia por versión del registro y bloqueo de periodos cerrados.
8. SQL 30: `f_private_compensacion_liquidacion_simular` intersecta vigencias de tarifas, asignaciones y horarios. Horas extra usan duración/refrigerio registrados cuando existen.

El orden de tablas y helpers anterior es deliberado: no ejecutar las funciones consumidoras antes de instalar sus dependencias. Requiere CONFIG-SIMPLE-01–04. No reejecutar semillas completas ni modificar tb_usuario.

## Compatibilidad y límites

- En el primer cambio, el estado previo conocido se registra con fecha `-infinity`. Esto no reconstruye cambios históricos desconocidos.
- Jornadas anteriores sin captura conservan sus horas programadas conocidas. La tolerancia/refrigerio no registrados se resuelven por vigencia/catálogo compatible: no afirmar que sus parámetros históricos fueron recuperados.
- Las nuevas capturas preservan los parámetros mientras se mantenga la asignación de la jornada. Una reasignación explícita requiere revisión de contexto; no se promete inmovilidad histórica frente a reasignaciones manuales.
- Se conserva la política existente de prorrateo. No se redefine en este bloque el salario para cambios de días laborables dentro del mes.
- Metas, referidos/otras vistas, catálogo editable automático, retiro de configuración avanzada y recorrido integral/DOM siguen pendientes. No se ocultan controles antes de resolver esos consumidores.

## Verificación y aplicación

Validación previa: `ejecuciones/CONFIG-SIMPLE-05-2026-10-04T12-40-14-489Z/resultado.json`, 155 comprobaciones, ROLLBACK. Aplicación: `ejecuciones/CONFIG-SIMPLE-05-2026-10-04T12-41-32-281Z/resultado.json`, 155 comprobaciones, COMMIT de DDL tras revertir fixtures.

Casos nuevos: horario anterior hoy/nuevo mañana, guardado repetido, reimportación, tolerancia y refrigerio preservados, corrección, nueva jornada, horarios mixtos, compatibilidad sin snapshot, separación mensual y auditoría. Regresiones de CONFIG-SIMPLE-02/03/04 y B04. No equivalen a prueba integral en navegador.

Verificación posterior ampliada: `ejecuciones/CONFIG-SIMPLE-05-2026-10-04T12-43-56-790Z/resultado.json`, 162 comprobaciones, ROLLBACK. Añade importes de horas extra con refrigerio registrado/nuevo y privacidad de tabla/helper. La cifra incluye tres verificaciones de contratos de helpers ya presentes tras la aplicación; no significa siete escenarios de negocio adicionales. Consulta independiente posterior: cero vigencias/capturas de negocio y cero filas ficticias de horario/colaborador.

Frontend: 25 pruebas focalizadas aprobadas y `tsc --noEmit -p tsconfig.app.json` sin errores. Texto de efecto desde mañana y cabecera compatibles con horarios mixtos. Sin npm run build.

```powershell
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-05.cjs <ruta_pg>
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-05.cjs <ruta_pg> --apply-development
```

Destino autorizado: development en .env.example. Aplicación selectiva de tabla/columnas y nueve funciones, firmas/ACL anteriores comprobadas, helpers privados, PostgREST recargado. Los datos ficticios se revierten antes de confirmar definiciones. Se generan baseline.json, resultado.json y rollback.sql.

El rollback solo permite retirar tabla/columnas nuevas si no contienen capturas; con datos de negocio requiere recuperación específica. No ejecutar backups ni fixtures de desarrollo en producción. Producción requiere autorización, preflight y respaldo propios.
