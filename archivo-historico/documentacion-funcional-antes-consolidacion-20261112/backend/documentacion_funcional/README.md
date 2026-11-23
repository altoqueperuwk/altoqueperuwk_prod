# Documentación Funcional — Contexto Vigente

Corte documental: **12/11/2026, America/Lima**. Actualización limitada a Markdown, contrastada con rutas, servicios y SQL locales. No se consultó una base, no se ejecutaron RPC/SQL, no se inspeccionó el navegador y no se instalaron cambios por esta revisión.

## Por dónde empezar

1. Leer [AGENTS.md](../../AGENTS.md).
2. Localizar el módulo en la tabla siguiente y leer solo su guía vigente.
3. Usar el [índice SQL](../backend_implementacion/00.indice_backend_implementacion.md) para resolver las definiciones y sus evoluciones. Un número de archivo no es una orden de instalación.
4. Consultar pruebas e informes fechados únicamente cuando la tarea necesite esa evidencia.

No recorrer todos los documentos ni leer archivo-historico por defecto. Las propuestas, incidentes, capturas de Legacy y entregas anteriores conservan valor histórico; sus apartados de «situación actual» describen su propia fecha. El bloque de vigencia de cada archivo identifica su guía de reemplazo.

## Guías que explican el producto actual

| Área | Entrada vigente | Qué resuelve |
| --- | --- | --- |
| Mapa general | [Mapa funcional](36_mapa_funcional_vigente_2026-09.md) | Rutas reales y relación entre dominios; el nombre de archivo se conserva por compatibilidad. |
| Sistema, seguridad y clientes | [Core y CRUD](01_sistema_tablas_core_y_patron_crud.md) | Identidad, catálogos, permisos, cliente compartido e historial. |
| Usuarios y Auth | [Usuarios actuales](38_creacion_usuarios_supabase_auth.md) | Edge admin-user, auth_user_id, invitación y restricciones de acceso. |
| Operaciones | [Visión general](02_operaciones_vision_general.md) y [Bancaria](03_operaciones_efectivizacion_bancaria.md) | Bandejas, importación, pago, retención y caja. |
| POS y Link Pago | [Asistidas](04_operaciones_efectivizacion_asistida.md) | Solicitud frente a atención bancaria, POS sin envío y eliminación. |
| Pago Deuda | [Flujo actual](05_operaciones_pago_deuda.md) | Solicitud, transferencia, retornos, match y comisión final. |
| Cajas y cierre | [Caja y cierre](34_cajas_operativas_modal_y_cierre.md) | Reconciliación, snapshot, nuevo ciclo y automatización no certificada en remoto. |
| Recaudación y SafetyPay | [Estado vigente](recaudacion-estado-vigente.md) | Operación comercial, lotes, políticas de retención y separación de bonos laborales. |
| Reportes y métricas | [Contratos actuales](08_reportes_contrato_futuro.md) | Cierre vivo/histórico, Excel/PDF, métricas bancarias y por servicio. |
| Compensaciones | [Estado vigente por módulo](compensaciones-estado-vigente.md) | Roles, rutas, SQL115, decisiones recientes y pendientes reales. |
| Verificación y despliegue | [Guía actual](verificacion-y-despliegue-vigentes.md) | Fuentes, alcance de pruebas, instalación dirigida y límites de certificación. |

## Qué significa cada estado

- **Implementado local:** el comportamiento o contrato existe en el código revisado; no prueba instalación remota.
- **Verificación de desarrollo reportada:** hay un resultado/informe fechado; no se considera repetido en esta revisión documental.
- **Producción reportada en una entrega:** acredita únicamente el alcance y fecha descritos por ese informe; no certifica el catálogo productivo actual.
- **Propuesta o antecedente:** conserva una intención o decisión anterior; contrastar con la guía vigente antes de ejecutar trabajo.
- **Pendiente:** falta evidencia, aceptación o definición. No convertir ausencia de datos en cumplimiento ni acceso.

Los permisos del menú, el rol, el cargo laboral y la pertenencia a una sede son conceptos distintos. Registrar un hecho, aprobar su efecto económico y pagar son pasos separados.

## Documentos anteriores y auditoría de Operaciones

El [catálogo de documentos](00_orden_de_lectura.md) clasifica todos los Markdown de esta carpeta. No requiere leer los antecedentes para empezar una tarea.

La [auditoría de Operaciones](auditoria_operaciones_20261107/README.md) conserva un mapa especializado. Sus Markdown se actualizaron con fuentes locales; su inventario JSON mantiene el corte original y no sustituye la revisión Markdown actual. Los cuerpos SQL completos deben leerse en sus archivos fuente, no ejecutarse desde un anexo documental.

Para Compensaciones prevalece el [dossier de continuidad](../../refactorizacion_compensaciones/contexto-actual/README.md), las decisiones posteriores del usuario y el código. Sus fuentes PDF12 y PDF9 son referencia económica e histórica, respectivamente; Legacy no amplía permisos ni fija tarifas por sí mismo.

## Mantenimiento

Actualizar primero la guía del área y las ubicaciones del índice cuando cambie el contrato. Preservar las fechas originales de incidentes y entregas. No declarar instalado o probado algo por haber actualizado esta documentación. Esta revisión conserva sin cambios SQL, TypeScript, scripts y JSON; los inventarios JSON con hashes de Markdown corresponden a su generación anterior y requieren regeneración separada para una nueva comprobación de hashes.
