# Asistencia: pruebas integrales con colaboradores existentes

8/10/2026. Solo desarrollo; sin cambios en SQL, permisos, identidades Auth ni producción. Se añadieron pruebas, no datos permanentes.

## Resultado

41 pruebas aprobadas en los siete archivos de pruebas de Asistencia, incluidas dos integraciones PostgreSQL. TypeScript (`npx tsc --noEmit`) sin errores. No se ejecutó build.

La nueva integración contiene 36 comprobaciones: genera un Excel en memoria con los DNI existentes, lo procesa con el parser real y utiliza las RPC públicas con rol `authenticated`. Valida, confirma, consulta el panel, filtra por sede y solicita corrección. Todo ocurre en una transacción con rollback. Se comprueba después que no persisten cargas de prueba ni jornadas del día seleccionado.

Evidencia: [resultado JSON](ejecuciones/ASISTENCIA-INTEGRAL-2026-10-08T15-01-44-060Z/resultado.json). Archivo de prueba: `src/features/compensaciones/asistencia/asistencia-integral-backend.test.ts`.

## Escenarios inferidos

Se seleccionó el 9/10/2026, laborable, sin asistencia previa y con asignaciones vigentes. Las horas son sintéticas; las fichas, DNI, sedes y horarios son los existentes.

| Usuario | Marcaciones | Resultado comprobado |
|---|---|---|
| bcp_dos | 09:00, 18:00 | Completo; 480 minutos trabajados |
| bcp_uno | 09:12, 18:00 | Completo; 12 minutos de tardanza |
| interbank | 08:55, 09:02, 18:06, 18:06 | Primera/última; duplicado aislado; 6 minutos extra |
| bbva | 09:01 sin tipo | Pendiente; no inventa entrada ni salida |
| scotiabank | 18:02 sin tipo | Pendiente; no infiere salida por la hora |
| jefe_lince | Sin marcas | Ausente en día laborable |
| jefe_sur | Entrada explícita 09:00 | Falta salida |
| atc_nicolle | 14:00, 18:00 | Completo; horario individual, sin tardanza; 180 minutos trabajados |

La carga principal contiene 16 marcaciones: 12 válidas, una duplicada y tres inválidas (documento inexistente, fecha inválida y conflicto entre DNI/código). Se comprobaron bloqueo de revalidación, confirmación idempotente, duplicados entre archivos, rechazo de archivo sin marcas válidas y panel de ocho personas con filtro Sur de dos personas.

Por separado se comprobó el feriado configurado del 8/10/2026: sin marcas, Danna queda en Descanso, no Ausente. Esto no es una consulta a un calendario externo: se prueba la configuración vigente del sistema.

## Correcciones y pendientes

Se verificó que el usuario de Pagos sin acceso a ASISTENCIA no puede solicitar cambios; el administrador sí puede crear una solicitud, pero no aprobarla él mismo. La jornada conserva estado y versión mientras la solicitud está pendiente.

Solo existe un administrador autenticado habilitado y los demás usuarios consultados no tienen acceso ASISTENCIA configurado. Por ello **no se ejecutaron aprobación por segundo actor ni reimportación posterior a una corrección aprobada**. El reporte las identifica como pendientes. No se concedieron permisos ni se crearon identidades para forzar esa cobertura. La prueba ejecutará ese tramo si dispone de dos administradores autenticados.

**Configuración a revisar:** Nicolle tiene jornada 14:00–18:00 con 60 minutos de refrigerio; el cálculo vigente devuelve 180 minutos trabajados. La prueba confirma esa configuración, no valida que el descuento sea la regla laboral deseada. No se cambió automáticamente.

La suite también relee el Excel original (47 marcaciones), sin modificarlo. Sus DNI siguen sin ficha/asignación de septiembre en desarrollo, por lo que no se confirmó ese mes ni se mezclaron sus identidades con los ocho colaboradores.

Estas pruebas cubren parser, contratos/pantalla con servicios simulados y RPC/base de datos. No certifican recorrido DOM autenticado en navegador, concurrencia, teléfono físico, liquidación mensual ni cierre global.

## Reejecución

Definir `ASISTENCIA_TEST_PG` con la ruta del módulo `pg` disponible y `ASISTENCIA_HUELLERO_SAMPLE` con el archivo privado aportado; ejecutar `npx vitest run src/features/compensaciones/asistencia --no-file-parallelism`. El helper exige `DATABASE_ENVIRONMENT=development`; las credenciales no se incluyen en el reporte. Sin las variables se omiten las integraciones externas.
