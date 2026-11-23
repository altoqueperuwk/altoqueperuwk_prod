# Jefatura: Seguimiento Diario, Correcciones y Expedientes

12/11/2026, America/Lima. Implementación de los cinco puntos aprobados después del [análisis PDF](jefatura-pdf-opciones-pendientes-20261112.md). SQL115 instalado únicamente en desarrollo. No se agregaron accesos al menú ni se aprobaron/pagaron hechos reales.

## Resultado por punto

| Punto aprobado | Implementación | Límite vigente |
| --- | --- | --- |
| Control diario de calidad/cuota | SafetyPay incorpora captura por colaborador/fecha: mensajes, respuestas, calidad y sustento. Tabla del equipo con controles guardados y personas pendientes; actualización versionada e historial de cambios. | Fuente manual auditada, sin integración Pancake. Lince 300/150; Norte/Sur 350/175 según PDF12; otras sedes sin cuota definida aparecen por definir. No se aplica una tolerancia inferida de 10–15 mensajes ni se concede/anula automáticamente un bono desde esta captura. La política económica mensual y su revisión siguen independientes. |
| Corrección de hallazgos | Las tres rutas abren expediente con pendiente/corregido, quién corrigió, fecha/hora de Lima, detalle y confirmación anterior a escalamiento. | Solo el autor puede corregir un original propio aún editable, dentro del alcance vigente. Consecuencias aprobadas y períodos/sueldos protegidos bloquean modificaciones. No reaparece Evidencia URL. |
| Detalle de Liderazgo | Dashboard tiene acceso incluso si el concepto no genera importe. Tabla por integrante, estado, causa/fecha, vigencia y aporte de tarifa vigente. Selector separa seguimiento diario del mes y base confirmada del mes anterior. | El seguimiento operativo resuelve la última asignación activa de la sede con un helper independiente. No se cambia el cálculo confirmado ni snapshots. Liquidado conserva el detalle histórico del Dashboard; no se reemplaza por asistencia actual. El aviso mensual de falta de equipo puede corresponder al mes fuente anterior, aunque exista equipo hoy. |
| Observaciones/descargos propios | Dashboard → Mis Observaciones y Consecuencias, con mes/estado y paginación del servidor. Permite abrir penalidades propias, incluso rechazadas, consultar historial y presentar el descargo autorizado. | Solo pendiente, responsable propio, período editable, requisito según snapshot y sin descargo vigente. Una comisión no admite descargo de penalidad. Tardanza mantiene su desglose de asistencia y corrección desde el flujo autorizado. |
| Expediente de consecuencias | Acciones de ojo desde Dashboard y las tres capturas; Administración también abre el expediente desde su detalle existente. Se muestra original/corrección y consecuencias independientes. | Jefe ve sus consecuencias económicas; ATC las suyas. Ser autor no permite inspeccionar la consecuencia ajena por ID. Administración conserva decisión independiente por consecuencia. |

## Backend y seguridad

[115.compensaciones_jefatura_seguimiento_expediente.sql](../../backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql):

- Tablas nuevas `tb_compensacion_calidad_diaria` y `tb_compensacion_hallazgo_correccion`, con RLS y acceso directo revocado. Sus ALTER de RLS quedan debajo de la creación correspondiente.
- `f_get_compensacion_calidad_diaria`: catálogo ATC por fecha/sede, registros y resultado diario sin inventar cumplimiento por ausencia de datos.
- `f_put_compensacion_calidad_diaria`: autorización, validación de valores, período protegido, exclusión mutua, versión e historial; snapshot de cuota al crear el control.
- `f_get_compensacion_expediente`: origen, corrección, historial y consecuencias propias; capacidades resueltas en servidor y sin volcar JSON económico de otra persona.
- `f_put_compensacion_hallazgo_correccion`: autor/equipo, cronología, período, versión y auditoría de corrección.
- `f_get_compensacion_mis_expedientes`: consulta personal de Jefatura, incluye estados no económicos y paginación de servidor.
- `f_post_tb_compensacion_incidencia_resolver`: aprobación de comisión vinculada exige corrección documentada antes de escalar. No fuerza aprobación/rechazo simultáneo de las otras consecuencias.
- `f_private_compensacion_incidencia_revision_admin`: refleja esa condición y añade la corrección a la huella de versión de revisión.
- `f_post_tb_compensacion_incidencia_descargo`: Jefe usa consulta personal, bloqueos período→evento y rechazo de descargo sobre comisión; conserva requisitos y un descargo por envío.
- `f_private_compensacion_liderazgo_equipo_seguimiento` y `f_private_compensacion_liderazgo_seguimiento`: equipo operativo por última asignación vigente, separado del helper del cálculo confirmado.

Consulta DROP final informativa, sin ejecutarla. No se modificaron tarifas, permisos del menú ni reglas de pago. [07.limpieza_operaciones_global.sql](../../backend/backend_implementacion/07.limpieza_operaciones_global.sql) incluye las dos tablas nuevas en la lista operativa explícita; se conserva candado de desarrollo y preservación de clientes/configuración/colaboradores. **No se ejecutó el reinicio.**

## Mapa frontend

- `shared/seguimiento-jefatura.service.ts`: contratos de cuota, expediente, corrección y bandeja propia. Las identidades/sedes nunca se pasan como autoridad desde el navegador.
- `evidencias/calidad-diaria-panel.tsx` → `safetypay-meta-page.tsx`: captura y consulta diaria Jefe/Admin, con valores anteriores y versión al editar.
- `incidencias/hallazgo-expediente-dialog.tsx` → `caza-errores-option-page.tsx`, `incidencia-detail-modal.tsx`, `resumen/dashboard-personal.tsx`, `bonos-descuentos/bonos-descuentos-page.tsx`: mismo popup operativo, chrome compacto y scroll del cuerpo.
- `evidencias/liderazgo-detail-dialog.tsx` → `bonos-descuentos/bonos-descuentos-page.tsx`: acceso desde Dashboard y detalle del concepto en Seguimiento. No sustituye snapshots de Liquidado.
- Nuevas pruebas: `shared/seguimiento-jefatura.service.test.ts`, `incidencias/hallazgo-expediente-dialog.test.tsx`, `evidencias/jefatura-detalles.test.tsx`.

## Verificación real

- `scripts/jefatura-seguimiento-development.cjs --apply`: **7 grupos de integración**, RPC con rol authenticated, con fixtures revertidos; instalación posterior en transacción distinta. Verifica servidor real de desarrollo, versiones conocidas y guarda definiciones previas. Conserva snapshot SHA256 del SQL instalado. [Resultado final](../ejecuciones/jefatura-seguimiento-2026-11-12T16-36-52-804Z/resultado.json).
- Cobertura: cuota/auditoría/versiones, ATC y otra sede bloqueados, período cerrado, cantidades/fechas inválidas, equipo Liderazgo, corrección/fecha/versiones, comisión sin corrección bloqueada, revisión obsoleta rechazada, aprobación independiente, penalidad propia/descargo, rechazo visible, privacidad ATC/Jefe y tablas sin acceso directo.
- `scripts/hallazgos-registro-development.cjs`: **10 grupos** de regresión de seis variantes, permisos, idempotencia y envío sin adjuntos, ROLLBACK y cero eventos residuales. [Resultado](../ejecuciones/hallazgos-registro-2026-11-12T16-36-04-963Z/resultado.json).
- **102 pruebas frontend en 11 archivos**: contratos, expedientes/descargos/corrección/respuestas atrasadas, cuota/Liderazgo y regresión de Dashboard, SafetyPay, Caza de Errores y revisión administrativa. [Registro de verificación frontend/DOM](../ejecuciones/jefatura-seguimiento-ui-20261112/resultado.json).
- `npm run build` correcto; advertencia conocida de chunks grandes.
- Navegador con usuario de Jefatura iniciado por el propio usuario: SafetyPay muestra ATC de Lince sin captura como pendiente, cuota300/150; Dashboard muestra seis comisiones QA; Liderazgo muestra causas de pérdida por tardanza; expediente original abre y conserva solo consecuencia propia. Comisión no ofrece descargo. Popups revisados a1024×768 y768×1024, sin desbordamiento del documento; cabecera/cierre visibles y scroll interno. No se guardaron formularios ni decisiones desde navegador. Viewport restaurado y Dashboard disponible.
- Capturas locales: `tmp/jefatura-seguimiento-ui/expediente-1024.png`, `expediente-768.png`, `liderazgo-1024.png`, `liderazgo-768.png`. Datos de QA ya solicitados para Ivonne se conservan; no se corrigieron/aprobaron ni anularon esos fixtures.

## Pendientes reales

Fuente auténtica Pancake, definición operativa del margen y candado completo de cuota/calidad mensual; aceptación económica integral hasta liquidación/cierre, escenarios históricos completos y producción. La captura auditada y siete pruebas no certifican esos puntos. El cálculo confirmado de Liderazgo mantiene el contrato anterior; contrastarlo con negocio antes de sustituir equipo/mes fuente o snapshots.
