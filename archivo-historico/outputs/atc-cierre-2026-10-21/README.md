# Ejecución de cierre ATC — desarrollo

Fecha local: 21/10/2026 (America/Lima)  
Ambiente: desarrollo (`DATABASE_ENVIRONMENT=development`, project ref contrastado)  
Resultado: ejecución parcial; no equivale a cierre ni a aprobación de nómina. Producción no fue modificada.

## Resumen

- Seguridad de catálogos de usuario/permisos: guard frontend y migración acotada instalados en desarrollo; pruebas SQL de ambas asesoras, administrador y ACL aprobadas. Matriz integral anterior de 244 checks aún requiere repetición tras la corrección.
- Colaborador del mes: funciones instaladas y reparto decimal probado; consulta bloqueada por asistencia pendiente. No se emitió selección ni premio.
- Meta SafetyPay: registro desde ATC, pago con función existente y atribución al creador validados con pruebas controladas. La prueba revierte sus fixtures y no cambia las RPC operativas de Interbank. Falta reconciliar el resultado en un período salarial de prueba.
- Build y pruebas dirigidas pasan. Falta regresión amplia y comprobante sintético conciliado.

La evaluación detallada por criterio está en [matriz-aceptacion.md](matriz-aceptacion.md), con PASS/PARCIAL/NOT RUN/BLOCKED separados.

## Evidencias reproducibles

- Seguridad/ACL backend y pruebas posteriores a instalación: [resultados.json](../refactorizacion_compensaciones/ejecuciones/atc-seguridad-2026-10-22T02-19-13-531Z/resultados.json).
- Definiciones previas/hash de funciones: [baseline-funciones.json](../refactorizacion_compensaciones/ejecuciones/atc-seguridad-2026-10-22T02-19-13-531Z/baseline-funciones.json).
- Selección mensual, reintento, importe y reparto de centavos: [resultados.json](../refactorizacion_compensaciones/ejecuciones/atc-bonos-2026-10-22T02-28-28-470Z/resultados.json).
- SafetyPay registro → pago → atención válida y atribución de sede: [resultado.json](../refactorizacion_compensaciones/ejecuciones/atc-perfil-safetypay-auto-2026-10-22T02-25-52-325Z/resultado.json).
- Registro SafetyPay aislado: [resultado.json](../refactorizacion_compensaciones/ejecuciones/atc-perfil-safetypay-auto-2026-10-22T02-23-42-918Z/resultado.json).
- Regresión de Storage entre perfiles, sin guardar datos privados ni URLs portadoras: [storage-resultados.json](../seguridad-atc-2026-10-19/storage-resultados.json). Ivonne obtiene su evidencia propia; Nicolle no firma ni descarga la de Ivonne.
- Evidencia DOM histórica de la vista personal y ruta administrativa previamente expuesta: [informe de seguridad](../seguridad-atc-2026-10-19/README.md). Después de esta iteración, la ruta admin en sesión ATC mostró 403; la vista `/compensaciones/atenciones` mostró “Mis atenciones” sin controles administrativos. No se guardó el DOM con nombres, DNI ni operación del cliente.
- Plan actualizado y matriz/pendientes: [72_plan_cierre_atc_seguridad_bonos_safetypay.md](../refactorizacion_compensaciones/72_plan_cierre_atc_seguridad_bonos_safetypay.md#13-bitácora-de-ejecución--21102026-hora-local).

## Cambios fuente asociados

- Migración de control administrativo: [51.seguridad_catalogos_usuario_admin.sql](../backend/backend_implementacion/51.seguridad_catalogos_usuario_admin.sql).
- Idempotencia del reconocimiento: [46.compensaciones_colaborador_mes_seleccion.sql](../backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql).
- Atribución del cálculo SafetyPay: [23.compensaciones_metas_excepciones_penalidades_funciones.sql](../backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql).
- Guard de rutas: [admin-route-guard.tsx](../src/features/sistema/admin-route-guard.tsx).
- Test de guard: [admin-route-guard.test.tsx](../src/features/sistema/admin-route-guard.test.tsx).

## Límites y siguientes pasos

1. Repetir SEC-01…SEC-09 completos después de aplicar cambios, incluyendo positivos administrativos, edición/listados/historiales, ambas direcciones de Storage y concurrencia de sesión.
2. Corregir/completar la fuente de asistencia de octubre y confirmar elegibilidad de puntualidad y disciplina; resolver formalmente reglas de ámbito y desempate que el PDF no determina antes de seleccionar ganadores.
3. Preparar período y fixtures salariales desechables en desarrollo, con alcance aprobado; recorrer registro/pago/meta/sueldo, conciliar centavos y producir comprobante marcado como sintético.
4. Ejecutar suites restantes y regresión amplia de Compensaciones; verificar integridad/fixtures al final.

No se incluyen credenciales, PII, bearer tokens, URLs firmadas ni resultados personales identificables.
