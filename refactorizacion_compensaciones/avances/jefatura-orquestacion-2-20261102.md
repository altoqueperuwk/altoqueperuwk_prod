# Jefatura — Bloque 2: Supervisión Comercial

Fecha: 02/11/2026. **Instalado en desarrollo; no desplegado en producción.**

## Opciones Entregadas

| Opción | Comportamiento de Jefatura |
| --- | --- |
| Registro de Clientes | Misma consulta y cálculo que ATC. Incluye registros propios y del equipo vigente, con columna Registrado por. Solo edita los propios que todavía cumplen el plazo y no tienen operación vinculada. La comisión pertenece al registrador, no al jefe que supervisa. |
| Calificaciones | Filas, indicadores, asesores y detalles del equipo autorizado. El asesor vincula sus operaciones; el jefe consulta esa vinculación y revisa casos sin conflicto. No puede cambiar la selección del compañero ni aprobar ingresos propios. Se conservan las condiciones operativas vigentes. |
| Referidos | Puede revisar la primera operación elegible de un ATC asignado, conforme al plan del rol. En el modal confirma la operación y el enlace de conversación. Evidencia y aprobación son una transacción. Los casos propios/registrados por el jefe, operaciones adicionales y reversas requieren Administración. |
| Llamadas | Captura propia y consulta/revisión del equipo vigente. Registros propios o creados por el revisor no ofrecen aprobación. Sustento y tarifa se validan en servidor. |
| Tarjetas Erróneas | Revisión del equipo vigente. El contexto verifica una tarifa aplicable antes de ofrecer captura propia; la configuración actual de Jefatura no tiene esa tarifa. No se creó una tarifa por inferencia. |
| SafetyPay | Registro propio enlazado automáticamente a Interbank → SafetyPay; consulta de códigos propios y del equipo vigente. Meta conjunta de la sede conservada. Solo modifica/elimina pendientes propios. Los riesgos duplicados siguen considerando la sede sin exponer filas de usuarios no asignados. |

Las opciones mantienen sus nombres y rutas transversales. No se concedieron permisos nuevos sobre bancos, Sueldos, cierres o configuración. Centro de Trabajo y sidebar siguen usando los permisos reales existentes.

## Backend

Archivo: `backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql`.

- Reutiliza la relación explícita y temporal de equipo de SQL82. No deriva membresías de compartir sede ni genera asignaciones reales.
- Aplica alcance antes de contar/paginar y al abrir/revisar un expediente conocido. Una relación revocada impide consultar nuevamente el detalle.
- Reutiliza `f_get_compensacion_clientes_nuevos` para ATC/Jefatura; no duplica el motor de siete días ni fija montos por rol en frontend.
- Amplía la revisión inicial de Referidos a Jefatura sin conflicto, conforme al plan vigente. Mantiene adicionales/reversas administrativos, con capacidades separadas y validación de servidor incluso si se usa la RPC genérica.
- Nueva validación atómica del referido: periodos → evento → referido → operación; confirma evidencia HTTPS, conserva referencias y delega la elegibilidad/cálculo al motor existente. Un fallo revierte también el enlace; repetir una aprobación no duplica la comisión.
- Corrige el trigger que solo enlazaba SafetyPay de ATC: ahora reconoce al jefe con identidad, asignación y permiso SafetyPay vigentes. No cambia la operación a Pagado ni concede permisos bancarios.
- Sin ALTER TABLE, DROP COLUMN ni ejecución de DROP FUNCTION. Consulta generadora de DROP al final, limitada a las quince funciones afectadas.

## Instalación y Evidencia

- [Ejecución de instalación en desarrollo](../../archivo-historico/compensaciones/ejecuciones/jefatura-bloque-2-sql84-2026-11-02T20-50-24-933Z/resultado.json).
- [Último preflight con comparación de comisión entre ATC y supervisor](../ejecuciones/jefatura-bloque-2-sql84-2026-11-02T20-55-38-278Z/resultado.json), sin reinstalar el mismo SQL.
- El directorio conserva definiciones/ACL previas. El hash instalado coincide con SQL84 entregado.
- `scripts/prepare-jefatura-bloque-2.cjs` prepara el parche desde las fuentes; no conecta ni modifica la base.
- `scripts/jefatura-bloque-2-development.cjs` prueba en transacción y revierte todos los fixtures. `--apply` instala exclusivamente SQL84 después de pasar el preflight.
- No se conservaron clientes, operaciones, aprobaciones, relaciones de equipo o referencias de prueba. No se generaron liquidaciones.

## Verificación

- Once escenarios de PostgreSQL/RPC reales: identidad, mismo local sin membresía, conflictos de interés, filtros manipulados, revocación de equipo, selección de operaciones por el asesor, revisión de calificaciones, validación del referido con evidencia, rechazo de adicionales/reversas, SafetyPay pendiente/pagado y aislamiento ATC/Administración.
- Regresión de Compensaciones durante el bloque: 969 aprobadas, 14 omitidas, cero fallos (`tmp/jefatura-bloque-2-compensaciones-final.json`).
- Verificación final de módulos modificados, después del ajuste de evidencia de Referidos: 166 aprobadas, una omitida, cero fallos (`tmp/jefatura-bloque-2-targeted-final.json`).
- TypeScript y compilación Vite aprobados. Permanece el aviso existente de tamaño de chunks.
- Revisión por DOM no ejecutada: el navegador integrado devuelve `browser.user is unavailable`. Las pruebas de componentes no acreditan inspección visual autenticada, móvil o temas.

## Qué Sigue

1. Bloque 3: resultados propios, Liderazgo, bono de meta SafetyPay, Innovación y TikTok Live.
2. Administración debe confirmar las asignaciones reales del equipo y sus fechas; no fueron reemplazadas por datos inferidos o de prueba.
3. La evidencia de conversación de Referidos es un enlace manual revisado. No representa una integración con Pancake, cuya fuente sigue sin estar disponible.
4. Las decisiones pendientes del plan sobre acumulaciones, operaciones adicionales y adjudicación mensual no se dan por resueltas por esta entrega. No se alteraron porcentajes ni condiciones económicas para cerrar artificialmente esos pendientes.
5. Revisión visual con Jefatura y posterior despliegue en producción.
