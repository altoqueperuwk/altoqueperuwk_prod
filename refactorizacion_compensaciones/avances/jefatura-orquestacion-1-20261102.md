# Jefatura — Bloque 1: Equipo, Asistencia e Incidencias Personales

Fecha: 02/11/2026. Ambiente: **desarrollo**. Producción: **no desplegado**.

## Entrega

1. Centro de Trabajo y menú con accesos equivalentes a Colaboradores, Asistencia, Uniforme e Indisciplina. Las dos últimas son vistas del permiso Incidencias; no multiplican expedientes.
2. Colaboradores con fecha de consulta y vigencia laboral, sin gestión administrativa para Jefatura. Conserva contrato B2_01 y la privacidad monetaria existente.
3. SQL82 limita filas, totales, detalle laboral, marcaciones, panel de asistencia, solicitudes y reportes al equipo explícito y vigente. No genera membresías por sede.
4. Correcciones de asistencia: el jefe revisa la solicitud de un miembro autorizado; el servidor rechaza ajenos y autorrevisión. El lote hereda la validación individual existente.
5. Uniforme e Indisciplina usan catálogo/tarifas vigentes y evidencia; la consulta filtra el concepto antes de contar y paginar. No se habilita a Facturación/ATC para registrar esas incidencias personales.
6. SQL83 registra y envía en la misma transacción. Clave por usuario con bloqueo transaccional: reintento devuelve el mismo expediente; contenido distinto con la misma clave se rechaza. Borrador y envío posterior conservan ID.
7. Hora de captura normalizada a Lima; confirmación positiva de ID, bloqueo de doble clic y descarte de callbacks después del desmontaje.

## Instalación Verificada

- Archivos: `82.compensaciones_jefatura_equipo.sql` y `83.compensaciones_jefatura_registro_personal.sql`.
- Herramienta reproducible: `scripts/jefatura-bloque-1-development.cjs`. Sin `--apply` ejecuta y revierte el preflight; con `--apply` instala solo estas funciones tras pasar las pruebas.
- Resultado: [registro de ejecución](../ejecuciones/jefatura-bloque-1-sql82-83-2026-11-02T20-09-55-645Z/resultado.json).
- Copia previa de definiciones/ACL en el mismo directorio. Los reportes, jornadas y relaciones de prueba se revirtieron. No se crearon liquidaciones.
- Sin ALTER TABLE, DROP COLUMN ni ejecución de DROP FUNCTION. Los archivos conservan al final la consulta generadora de DROP exigida por AGENTS.md.

## Verificación

- 14 escenarios de PostgreSQL/RPC reales aprobados: ámbito temporal, misma sede sin membresía, fin de relación, ficha B2_01, aislamiento ATC/Administración, reportes con evidencia, idempotencia, borrador/envío, autorrevisión, corrección por jefe y protección del helper privado.
- Regresión de `src/features/compensaciones`: 961 aprobadas, 14 omitidas, 0 fallos. Reporte: `tmp/jefatura-bloque-1-compensaciones-final.json`.
- Verificación final de los módulos modificados, incluyendo el nuevo registro atómico y doble clic: 153 aprobadas, 1 omitida, 0 fallos. Reporte: `tmp/jefatura-bloque-1-targeted-final.json`.
- Compilación TypeScript y Vite aprobadas; aviso de tamaño de chunks existente.
- La primera ejecución de todo el repositorio incluyó pruebas históricas en `archivo-historico/outputs/`, expectativas antiguas de navegación, dos tiempos de espera y pruebas de Permisos/Operaciones fuera del alcance. Se corrigieron las expectativas afectadas por este trabajo y se ejecutó la regresión de Compensaciones por separado. No se afirma que toda la suite del repositorio esté verde.

## Pendientes Explícitos

- Revisión visual con sesión Jefatura: navegador integrado no disponible (`browser.user is unavailable`).
- Confirmación administrativa de equipo real y vigencias; no se sustituyó por sede ni por fixtures.
- Precisiones de primer hecho, recurrencia y orden temporal para aplicar descuentos después de la pérdida del bono. Las políticas económicas históricas no quedan certificadas por esta entrega; los nuevos registros permanecen pendientes, sin importe aprobado.
- Despliegue en producción y bloques 2/3.
