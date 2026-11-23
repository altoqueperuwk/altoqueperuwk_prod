# ATC — Orquestación 2 de 3

Fecha: 02/11/2026. Implementación frontend local y SQL80 instalado **solo en desarrollo**. Producción no modificada. [Plan en tres bloques](../../archivo-historico/compensaciones/plan-implementacion-20261031/roles/atc-tres-bloques.md).

## Registro de Clientes y TikTok Live

- Opciones específicas, con títulos y formularios propios; se reutiliza el componente de clientes y el maestro existente. No hay selector que permita entrar a captura LIVE desde Registro de Clientes.
- TikTok exige captura al registrar, usa su RPC y conserva el seguimiento automático de primera operación final pagada en 168 horas. Limpiar conserva el flujo LIVE. Cambiar de tarea/sesión desmonta formulario, evidencia, selección y solicitudes anteriores.
- El enlace anterior `/compensaciones/atenciones?canal=LIVE` redirige a TikTok solamente si el usuario tiene el permiso exacto del destino. La política frontend, menú, Centro de Trabajo y contexto backend reconocen la opción específica.
- Registro de Clientes mantiene la consulta común de clientes y su canal, incluidos LIVE, sin sumar una segunda captación. Se conservan los registros históricos y la clave económica estable `CAPTACION:cliente:colaborador`.
- SQL80 actualiza la política privada y elimina únicamente el remapeo LIVE→Atenciones del contexto instalado. Preserva otras ramas y ACL; aborta si el contrato anterior no coincide. No reinstala SQL73 completo.
- Concede/reactiva TikTok solo para ATC activos ya autorizados a Registro de Clientes, con historial mediante las funciones de permisos. No concede bancos ni cambia otros roles.
- La captura LIVE reutiliza la validación/edición del maestro de Registro de Clientes: para captura completa se conservan **ambos permisos**. Solo TikTok permite consultar su seguimiento, pero no sustituye el permiso del maestro al validar/crear/editar un cliente. No se amplió ese maestro por conveniencia.

## Calificaciones y SafetyPay

- Calificaciones conserva QR/enlace y selección de Efectivización pagada / Pago Deuda final. Se endureció el contrato frontend: consulta incompleta o vínculo sin confirmación del número de operaciones no muestran éxito.
- DNI legible sin saltos; estado ausente no se inventa como Pagado. La vista de vínculos guardados etiqueta explícitamente el estado histórico «Estado al Vincular».
- Guardar vínculos no aprueba la calificación ni desembolsa comisión. El servidor revalida DNI, servicio, estado y referencias; un reintento no duplica la selección.
- SafetyPay espera la identidad antes de consultar. Cambiar de usuario/perfil reinicia datos, editor, confirmación de eliminación y solicitudes anteriores.
- Se conserva registro en la operación real de Interbank → SafetyPay y edición/eliminación restringida por propietario y estado, con última comprobación de servidor.

## Verificación Ejecutada

| Nivel | Resultado | Alcance |
| --- | --- | --- |
| Build | Correcto | TypeScript y Vite; persiste advertencia de tamaño de chunks, sin bloqueo. |
| Vitest dirigido | **163 pruebas aprobadas**, 17 archivos aprobados y 1 archivo/prueba opcional omitido | Clientes, TikTok, Calificaciones, SafetyPay, servicios, navegación y guard. La integración real se ejecutó por separado. |
| PostgreSQL embebido | **25 pruebas aprobadas** | 8 clientes/plazos/motor LIVE, 12 seguridad del panel SafetyPay y 5 del contexto actualizado SQL80. Son fixtures en memoria; no certifican datos de producción. |
| PostgreSQL real desarrollo | **10/10**, ROLLBACK verificado | POS/Link/Efectivización pendiente→pagado→reversa, primera operación única, 168 h inclusivas, fuera de plazo, pago sin fecha y Pago Deuda con comisión final. |
| RPC reales bloque 2 | **5 escenarios aprobados**, ROLLBACK verificado | SafetyPay crear/editar, duplicado, otro ATC, pago que impide cambios, eliminación recuperable; Calificaciones selección múltiple, reintento, POS rechazado y consulta ajena denegada. |
| Concurrencia PostgreSQL local | **4/4** | Writer sin bloqueo indebido, exclusión entre consumidores, commit tardío y bloqueo del período. Modelo local acotado, no todo Sueldos. |
| SQL80 desarrollo | Preflight con ROLLBACK y posterior instalación | Dos ATC habilitados, idempotencia, navegación y permisos de otros roles intactos; respaldo de definiciones/ACL. |

Artefactos:

- `ejecuciones/atc-postgres-integration-2026-11-02T17-15-04-045Z/`
- `ejecuciones/atc-bloque-2-sql80-2026-11-02T17-16-36-126Z/` — prueba revertida.
- `ejecuciones/atc-bloque-2-sql80-2026-11-02T17-16-51-983Z/` — instalación de desarrollo.
- `ejecuciones/atc-bloque-2-integracion-2026-11-02T17-20-13-606Z/`
- `ejecuciones/atc-postgres-concurrency-2026-11-02T17-20-26-100Z/`

La sesión de navegador disponible continúa siendo Administrador: la comprobación visual por DOM no equivale a una captura bajo sesión ATC. Las verificaciones de alcance ATC se realizaron mediante pruebas frontend y RPC autenticadas en desarrollo, con fixtures revertidos.

## Pendiente para Cierre de ATC

- Bloque 3: Referidos, Llamadas, Tarjetas Erróneas, Innovación y aceptación integrada.
- Aceptación visual manual con sesión ATC real, teclado y ambos temas en todas sus opciones.
- Producción requiere preflight/instalación propios; no confundir compilación local con despliegue.
- Fuente real de Pancake y decisiones económicas aún abiertas permanecen pendientes; no se inventó fuente ni adjudicación.
