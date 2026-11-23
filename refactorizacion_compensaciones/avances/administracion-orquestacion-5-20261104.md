# Administración — Bloque 5: Sueldos y Cierre

04/11/2026, Lima. SQL98 instalado exclusivamente en desarrollo; los cinco bloques administrativos tienen implementación en ese entorno. Producción y aceptación funcional pendientes.

## Flujo Entregado

| Opción | Trabajo |
| --- | --- |
| Sueldos | Seleccionar período, calcular, revisar el desglose y solicitar una decisión independiente. Calcular no aprueba ni paga. |
| Revisión | Consulta de capacidades y versión vigentes; motivo suficiente y nueva comprobación al decidir. El calculador y el beneficiario no aprueban su liquidación. |
| Pagos | Registrar sueldo, comisiones/bonos o total; conservar modalidad y saldos. La referencia identifica el desembolso y permite controlar reintentos. |
| Reversas | Añadir un movimiento vinculado al original, con referencia y motivo; no borrar el historial ni ejecutar una devolución bancaria. |
| Cierre | Prevalidar el período y su política, resolver bloqueos y confirmar la versión consultada. Conservar snapshots e integridad del cierre. |
| Ajustes | Solicitud sustentada, revisión independiente e incorporación al cálculo del período destino. No modificar silenciosamente un sueldo consolidado. |

Sueldos y Cierres requieren sus permisos administrativos exactos. No se conceden accesos nuevos con este bloque. La sesión administrativa consultada ya tiene ambos destinos asignados.

## Interfaz y Seguridad

Se aplica la guía `compensaciones-ui`: cabeceras separadas, KPI con tokens semánticos, tabla compacta, iconos Untitled UI y acciones explícitas. Cambiar período o política invalida la prevalidación anterior; una respuesta tardía de otro contexto no habilita el cierre.

Una respuesta de pagos incompleta produce error, sin convertir saldos ausentes en S/ 0.00. El detalle requiere las capacidades obtenidas del servidor antes de decidir. La fecha de pago se interpreta expresamente en Lima, independientemente de la zona del navegador. Abrir un período debe ser una acción explícita, separada de la consulta.

Los pagos registrados son movimientos del sistema; no ordenan transferencias bancarias. El cierre tampoco paga saldos pendientes. Permitir cuentas por pagar conserva la obligación y sus advertencias, sin omitir los demás bloqueos.

## Verificación e Instalación

Proyecto de desarrollo: `ouehhtlrcvcixurgonrb`. SQL98 SHA256: `ca61e95937ba2826fd384f13fe48b0e1c3e8ae758f6499ebddf70a9c6441218b`.

[Resultado SQL instalado](../ejecuciones/administracion-bloque-5-sql98-2026-11-04T21-42-44-693Z/resultado.json): **15 grupos aprobados**, fixtures revertidos antes de instalar, recarga de esquema notificada y hash de las 19 definiciones instaladas comprobado. Incluyen permisos exactos/roles, bloqueo de revisión/pago propio, revisión independiente, versiones/fuentes, modalidades de pago, reintentos, sobrepagos, reversas, cuentas por pagar, snapshots íntegros y alteración detectable, reapertura histórica y ajustes incorporados al cálculo posterior.

El control de rollback compara las tablas de negocio, permisos y funciones. Excluye las tablas `tb_compensacion_seguimiento_*` porque el job real de seguimiento las actualiza concurrentemente; no se usan como fixtures. Comprueba además la ausencia del usuario sintético tras el rollback. Las secuencias PostgreSQL pueden avanzar aunque las filas se reviertan.

Frontend: **120 pruebas dirigidas aprobadas**, una omitida; TypeScript y build Vite aprobados. Regresión completa: 1250 aprobadas, 14 omitidas y dos fallos en pruebas de Colaboradores/Calificaciones bajo ejecución con seis workers. Los dos archivos se repitieron aisladamente: **16 pruebas aprobadas, cero fallidas**, sin cambios al código de esos módulos. Los reportes JSON se conservan junto a la evidencia SQL. El build mantiene la advertencia existente sobre tamaño de bundles.

Revisión DOM de Sueldos y Cierre Mensual con la sesión administrativa y datos reales de noviembre: ausencia de liquidaciones/cierres/ajustes y tres bloqueos válidos de cierre (estado abierto, sin liquidaciones y 13 colaboradores asignados sin liquidación). El botón Cerrar permanece deshabilitado. No se rellenaron tablas para producir capturas ni se ejecutó cálculo, pago, reversa o cierre real. Ambos temas y ancho móvil de 390×844 comprobados; documento de 390px sin desbordamiento. Tema oscuro y ancho original restaurados. [Evidencia DOM](../ejecuciones/administracion-bloque-5-dom-20261104/).

## SQL98 y Permisos

Archivo: `backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql`. Requiere SQL97 y los delegados existentes de 30/31/32. No hay tablas nuevas, ALTER TABLE ni DROP ejecutado. La consulta DROP final es informativa y enumera las 23 funciones afectadas; 19 tienen definición y cuatro adicionales cambian únicamente ACL.

| Funciones | Cambio |
| --- | --- |
| `f_private_compensacion_contexto`, `f_private_compensacion_liquidacion_validar_alcance` | Ruta administrativa exacta y prohibición de revisar/pagar la propia ficha. |
| `f_private_compensacion_liquidacion_decidir`, `f_patch_tb_compensacion_liquidacion_reabrir_revision` | Justificación suficiente; independencia y fuente económica conservadas. |
| `f_private_compensacion_sueldo_fuente_vigente`, `f_private_compensacion_sueldo_version`, `f_get_compensacion_sueldo_revision`, `f_post_compensacion_sueldo_revision` | Capacidades y revisión versionada; precisión de importes y protección de snapshots aprobados. |
| `f_post_tb_compensacion_pago`, `f_post_tb_compensacion_pago_reversar` | Referencias normalizadas, idempotencia de contenido exacto y saldos; reversa implícita estable y fecha de cuenta evaluada en Lima. Observación de pago conserva su carácter opcional; la reversa exige motivo. |
| `f_private_compensacion_cierre_bloquear`, `f_private_compensacion_cierre_version`, `f_get_tb_compensacion_cierre_prevalidar`, `f_post_compensacion_cierre_versionado`, `f_get_compensacion_cierre_periodos` | Bloqueos y versión por período/política; catálogo mínimo propio sin totales salariales ajenos. |
| `f_post_tb_compensacion_cierre_reabrir` | Motivo suficiente y conservación de la versión previa. No se inventa una segunda aprobación del cierre. |
| `f_post_tb_compensacion_ajuste`, `f_post_tb_compensacion_ajuste_decidir`, `f_post_tb_compensacion_ajuste_anular` | Clave estable, contenido reservado del servidor, revisión independiente y motivos. |
| `f_post_tb_compensacion_cierre`, `f_patch_tb_compensacion_liquidacion_aprobar`, `f_patch_tb_compensacion_liquidacion_observar`, `f_patch_tb_compensacion_liquidacion_rechazar` | Revocación de ejecución pública/autenticada: conservan uso interno desde los wrappers versionados. La reapertura de revisión recibe la misma restricción. |

No se cambiaron tarifas, asignaciones, permisos de usuario ni decisiones económicas reales. Consultar Cierres no concede acceso a gestionar Sueldos: sus detalles/ajustes mantienen los permisos salariales correspondientes.

## Límites de Entrega

No se aprueban, pagan, revierten ni cierran períodos reales para demostrar el funcionamiento. La aceptación por responsables, el revisor administrativo suplente autorizado y la puesta en producción permanecen separados de esta implementación. Pancake aún no tiene una fuente auténtica configurada; no se inventan datos ni adjudicaciones.

Manual breve: [Sueldos y Cierre](../../archivo-historico/compensaciones/manuales/administracion-sueldos-cierre.md).
