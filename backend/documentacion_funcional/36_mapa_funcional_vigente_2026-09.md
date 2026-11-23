# Mapa Funcional del Proyecto — Corte12/11/2026

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

El sufijo2026-09 se conserva por compatibilidad de enlaces; este mapa ya describe el corte documental actual. Leer por dominio, no como un plan de instalación.

| Dominio/ruta | Página o fuente | Guía vigente |
| --- | --- | --- |
| /sistema/* | Catálogos, usuarios/permisos, clientes, bancos, empresas/cuentas/reglas/cajas | [Core](01_sistema_tablas_core_y_patron_crud.md), [Auth](38_creacion_usuarios_supabase_auth.md) |
| /atencion/cliente y /atencion/mi-enlace-qr | Maestro de clientes y utilidades de enlace | [Core](01_sistema_tablas_core_y_patron_crud.md), [Compensaciones](compensaciones-estado-vigente.md) |
| /operaciones/bcp, bbva, scotiabank, banbif, interbank, safetypay | BancariaPage por ruta | [Bancaria](03_operaciones_efectivizacion_bancaria.md) |
| /operaciones/pos y /operaciones/linkpago | AsistidaPage | [Asistidas](04_operaciones_efectivizacion_asistida.md) |
| /operaciones/deuda, pago-deuda, pagodeuda | PagoDeudaPage (aliases) | [Pago Deuda](05_operaciones_pago_deuda.md) |
| /seguimientos/operaciones y /seguimientos/pago-deuda | SeguimientoOperacionesPaginadoPage | [Seguimientos](seguimientos-estado-vigente.md) |
| /bandeja | Recordatorios operativos | [Seguimientos](seguimientos-estado-vigente.md) |
| /reportes/cierre-caja | ReporteCierreCajaOperationalPage | [Reportes](08_reportes_contrato_futuro.md) |
| /reportes/metricas-bancarias y subrutas de servicio | Métricas bancarias/Pago Deuda/POS/Link Pago | [Reportes](08_reportes_contrato_futuro.md) |
| /compensaciones/* | Páginas y guardas del módulo por perfil | [Estado actual](compensaciones-estado-vigente.md) |
| /calificar/:token | Calificación pública por token | [Compensaciones](compensaciones-estado-vigente.md) |
| /login, /auth/accept-invite, /403 | Identidad, aceptación y acceso denegado | [Auth](38_creacion_usuarios_supabase_auth.md) |

## Límites y precedencia

Una ruta montada no equivale a permiso para todos los perfiles. La sesión se vincula con tb_usuario; el menú y la RPC tienen sus propias validaciones. El cargo laboral no es el rol de Auth.
Operación, caja, cierre, reporte y beneficio laboral se relacionan por fuentes, pero no son registros intercambiables. Conservar atribución, estado, vigencia y snapshots al cruzarlos.
Las guías actuales reemplazan las propuestas de ESQUEMA9/Legacy cuando difieran. Los incidentes y entregas conservan su fecha y evidencia, no son recetas automáticas de instalación.

## Resolver el código

- [Rutas reales](../../src/main.tsx).
- [Índice SQL completo](../backend_implementacion/00.indice_backend_implementacion.md).
- [Auditoría dirigida de Operaciones](auditoria_operaciones_20261107/README.md).
- [Continuidad de Compensaciones](../../refactorizacion_compensaciones/contexto-actual/README.md).
- [Verificación/despliegue](verificacion-y-despliegue-vigentes.md).
