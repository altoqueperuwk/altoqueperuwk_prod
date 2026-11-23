# Mapa Técnico

Todas las rutas de código siguientes son relativas a la raíz del proyecto. Los archivos enumerados deben leerse en su versión actual; no copiar definiciones de avances históricos sin comparar el código.

## Puntos de entrada

| Responsabilidad | Archivo/carpeta |
| --- | --- |
| Rutas de aplicación | `src/main.tsx` |
| Identidad y clasificación administrativa | `src/providers/auth-provider.tsx` |
| Menú recibido/autorizado | `src/services/permiso-usuario.service.ts`, `src/components/application/sidebar-navigation.tsx` |
| Nombres/grupos transversales | `src/features/compensaciones/shared/compensaciones-navigation.ts` |
| Destinos y Centro de Trabajo | `src/features/compensaciones/shared/compensacion-destinos.ts` |
| Roles y restricciones de ruta | `shared/compensacion-perfil.ts`, `shared/*-route-policy.ts`, `shared/compensacion-route-guard.tsx` |
| Resumen y vistas por perfil | `src/features/compensaciones/resumen/` |
| Panel/captura/modal/tabla | `shared/compensacion-panel.tsx`, `compensacion-registro.tsx`, `compensacion-surface.tsx`, `compensacion-table-styles.ts`, `src/components/shared/data-table.tsx` |
| Fechas/notas | `shared/compensacion-date-picker.tsx`, `compensacion-fecha-cell.tsx`, `compensacion-note-field.tsx` |

Las rutas `shared/` en esta tabla y las siguientes se refieren a `src/features/compensaciones/shared/`.

## Opciones y archivos principales

| Ruta / área | Implementación principal |
| --- | --- |
| `/compensaciones/atenciones` — Registro Nuevo | `src/features/compensaciones/atenciones/`: `clientes-nuevos-page.tsx`, `cliente-nuevo-form.tsx`, servicios de captación y revisión |
| `/compensaciones/otros-bonos/tiktok_live` | `src/features/compensaciones/evidencias/tiktok-clientes*`, componentes compartidos de Atenciones |
| `/compensaciones/calificaciones` | `evidencias/calificaciones-page.tsx`, `calificacion-publica.service.ts`, `calificacion-operaciones.service.ts`; QR en `src/features/atencion/mi-enlace-qr/mi-enlace-qr-panel.tsx` |
| `/compensaciones/referidos` | `evidencias/referidos-page.tsx`, `referidos.service.ts`, `referido-form.tsx`, `referido-review.tsx`, `referido-row-actions.tsx` |
| `/compensaciones/llamadas` | `evidencias/evidencias-page.tsx`, `llamada-form.tsx`, `llamada-actions.tsx`, `evidencias.service.ts` |
| `/compensaciones/tarjetas-erroneas` | `evidencias/evidencias-page.tsx`, `tarjeta-tercero-form.tsx`, `tarjeta-adjuntar-popup.tsx`, `tarjetas-evidence.service.ts` |
| `/compensaciones/otros-bonos/propuesta_innovacion` | `evidencias/otros-bonos-page.tsx`, `innovacion-propuesta-dialog.tsx`, `evidencia-popup.tsx`, `evidencias.service.ts` |
| `/compensaciones/otros-bonos/meta_sede_safetypay` | `evidencias/safetypay-meta-page.tsx`, `safetypay-registro.tsx`, `safetypay-panel.service.ts`, `safetypay-registro.service.ts`, `safetypay-pie-chart.tsx`, `meta-sede-revision*` |
| Puntualidad / Liderazgo | `evidencias/puntualidad-page.tsx`, `puntualidad.service.ts`, `liderazgo-page.tsx`, `liderazgo.service.ts` |
| Asistencia | `src/features/compensaciones/asistencia/`: página, importación, corrección, resolución y servicio |
| Colaboradores / Configuración | `src/features/compensaciones/colaboradores/`, `configuracion/` |
| Incidencias / Auditoría | `src/features/compensaciones/incidencias/`, `evidencias/facturacion-auditoria*`, `pagos/` |
| Marketing / Pancake | `src/features/compensaciones/marketing/`, `pancake-adjudicacion/` |
| Sueldos / Cierres / Reportes | `src/features/compensaciones/liquidaciones/`, `cierres/`, `reportes/` |

Las entradas `evidencias/` son relativas a `src/features/compensaciones/`. El inventario 04 permite encontrar nombres exactos y RPC sin leer toda la carpeta.

## Backend y evolución

`backend/backend_implementacion/00.indice_backend_implementacion.md` explica orden y dependencias. SQL17/18 contienen modelo y evoluciones de tablas. SQL20–34 contienen seguridad, cálculo, asistencia, evidencias, incidencias y finanzas base. Los posteriores amplían y a veces reemplazan funciones previas; el número de archivo no basta para determinar qué está instalado.

| Grupo | Qué consultar |
| --- | --- |
| SQL35–65 | QR público, calificaciones, llamadas, referidos y evoluciones de perfiles; ver índice para archivos concretos |
| SQL66–72 | Facturación, descuentos, SafetyPay/chats/revisión y liderazgo diario |
| SQL73–79 | Cierre ATC, seguimiento asíncrono, Dashboard, Innovación, trazabilidad y adjudicación |
| SQL88–90 | Pagos, cierre/vouchers, conciliación y gestor |
| SQL91–93 | Marketing y consolidación de conceptos |
| SQL94–98 | Cinco bloques administrativos; SQL98 protege y revoca acceso directo a delegados financieros antiguos |
| SQL99–100 | Revisión de captaciones y comisiones independientes, Referidos recurrentes y coincidencias |
| SQL101 | Nombres Registro Nuevo y Atención Calificada en catálogo y tabla |
| SQL102 | Llamadas sin evidencia obligatoria |
| SQL103–104 | Decisión directa sin nota obligatoria y archivos privados de Tarjetas |
| SQL108 | Detalle propio de tardanzas: fecha diaria, marcaciones, tarifa e importes; conserva período automático de SQL107 |
| SQL107 | Período vigente automático, pg_cron y respaldo de consultas; requiere dos evoluciones 107 junto a las tablas de período/historial en SQL19 |

El inventario 04 lista funciones por archivo y todas las ubicaciones repetidas. Para una RPC: encontrar el servicio consumidor, su nombre SQL, definiciones repetidas, avance de instalación y ejecutor correspondiente. Las firmas/sobrecargas, permisos y orden se revisan en el SQL completo.

No reinstalar bases completas para un parche. En particular, SQL100 depende de evoluciones en 99/18; SQL103 del CHECK `REVISION_DIRECTA_103` en 18. Reinstalar 31/32 tras 98 puede reabrir permisos antiguos. Seguir reglas tabla→funciones→consulta DROP final de AGENTS.md. El generador DROP es informativo, no autorización para borrar funciones.

## Documentación especializada

- Edicion de Colaboradores: SQL105 (`105.compensaciones_colaborador_usuario_cuentas.sql`) es el parche selectivo vigente para `f_patch_tb_compensacion_colaborador` y `f_post_compensacion_colaborador_ficha`. Sustituye las versiones anteriores en 95/20; no reinstalar esos historicos para este cambio. El JSON de cuentas admite `eliminar: true` con identificador propio para baja logica. Ejecutar/verificar con `scripts/colaborador-edicion-development.cjs` (ROLLBACK por defecto; `--apply-development` instala solo ambas funciones).

- Planes por opción y por rol: `archivo-historico/compensaciones/plan-implementacion-20261031/` y `roles/`.
- Resultados por bloque: `refactorizacion_compensaciones/avances/`.
- Contratos y despliegues detallados: `backend/documentacion_funcional/`.
- Índice backend: `backend/backend_implementacion/00.indice_backend_implementacion.md`.
- Pruebas SQL/ejecutores: `backend/backend_pruebas/`, `scripts/` y `refactorizacion_compensaciones/scripts/`. Leer antes de ejecutar: algunos aceptan `--apply`.
- Manuales, diagramas y evidencia visual: `archivo-historico/compensaciones/manuales/`, `preview/`, `capturas/` y `archivo-historico/output/`.

No copiar credenciales ni datos personales de sesiones o capturas en documentación nueva.

Colaboradores, refinamiento 07/11: SQL106 extiende el resultado de `f_get_tb_compensacion_colaborador` con `resumen` (colaboradores/activos/inactivos/sedes) antes de paginar, conservado por la ficha B2_01. Usa los mismos filtros, fecha y alcance. `colaboradoresService.getEligibleUsers` descarta vínculos ajenos: alta solo sin ficha, edición solo el vínculo propio bloqueado. La página muestra captura permanente para usuarios autorizados y ya no expone Personal/Equipos.

Ficha de Colaboradores: `colaborador-ficha-popup.tsx` implementa la referencia HTML final de cuatro columnas: etiquetas/valores de texto, Estado en Badge y cuentas Banco/Tipo/Nro. en tres columnas bajo separador. Dos columnas en anchos estrechos. Sin controles de formulario ni gestión. `colaborador-ficha-layout.tsx` organiza solamente el editor. Se mantienen RPC de lectura, fecha/asignación consultada y permiso financiero para getImportes; no requiere SQL nuevo.

Período automático: `scripts/verificar-periodo-automatico.cjs` comprueba reloj, concurrencia y contratos; `scripts/aplicar-periodo-automatico.cjs` valida bases y con `--apply` instala únicamente las dos evoluciones de SQL19 y SQL107 en desarrollo, en una transacción. Requiere pg_cron activo; no reinstalar SQL19, SQL24, SQL93 ni SQL98 completos. Instrucciones: `../avances/periodo-automatico-20261108.md`.

Dashboard de tardanza: `bonos-descuentos/tardanza-detail.tsx` selecciona el detalle de PENALIDAD_TARDANZA en `bonos-descuentos-page.tsx`; conserva la RPC personal de detalle. Instalador/verificador dirigido: `scripts/dashboard-tardanza-development.cjs` (requiere SQL107, --apply solo desarrollo).

Pills globales responsivos: `src/components/base/badges/badges.tsx` limita el ancho y envuelve etiquetas en todas sus variantes. Los consumidores heredan el comportamiento; evitar nowrap/truncate sobre badges (incluido `CompactBadgeLine` de Operaciones).

Jefatura UI (09/11): capturas `incidencias/incidencia-popup.tsx` y `evidencias/llamada-form.tsx`; popups comunes de asistencia, SafetyPay, innovación, incidencias/evidencias y referidos; responsabilidades en `resumen/jefatura-page.tsx`. Matriz del recorrido y verificación: `../avances/jefatura-refinamiento-ui-20261109.md`. Contratos y política de rutas conservados.

SQL109 sustituye el filtro privado f_private_compensacion_equipo_visible de SQL82 por asignaciones vigentes de la misma sede. Catálogo de Responsable: SQL86 → helper109 → incidencias.service.ts → incidencia-popup.tsx. Verificador/instalador dirigido: `scripts/responsables-jefatura-development.cjs` (--apply solo desarrollo). No reinstalar SQL82 para este parche.


Jefatura/PDF, SQL110: `110.compensaciones_jefatura_alcance_pdf.sql` actualiza política privada de rutas, contexto, catálogo/registro/bandeja de incidencias y validación de edición/envío. Catálogo y bandeja del jefe se limitan a Auditoría Activa; lectura de resultados se conserva mediante Resumen. Verificador: `scripts/jefatura-alcance-pdf-development.cjs` (ROLLBACK por defecto; --apply únicamente desarrollo, valida identidad y versiones base). Frontend: jefatura-route-policy, navegación, Centro de Trabajo, breadcrumb y captura/listado de incidencias.

Jefatura/Caza de Errores: SQL111 incremental, instalado en desarrollo el 11/11/2026 mediante `scripts/caza-errores-jefatura-development.cjs`; resultado en `refactorizacion_compensaciones/ejecuciones/caza-errores-jefatura-2026-11-11T13-50-25-051Z`. Registra las tres rutas y asigna permisos individuales a jefes que ya tienen Auditoría Activa. Crea relación FK origen/consecuencia, RPC de captura/envío, comisión pendiente independiente, penalidad Jefe seleccionada por Administración y consultas seguras de estados. Frontend: `incidencias/caza-errores-policy.ts`, `caza-errores-option-page.tsx` (pantalla/listado independiente por ruta), `mal-flujo-safetypay-form.tsx`, `conversacion-proceso-form.tsx`, `error-registro-form.tsx` (tres formularios específicos, con lógica de captura compartida), `caza-errores-form.tsx` (lógica base), `incidencias.service.ts` e `incidencia-detail-modal.tsx`. Las tres pantallas siguen el patrón de Referidos: KPI, captura inline en un panel, filtros con mes y tabla. `IncidenciasPage` conserva la ruta Auditoría Activa/Pagos por separado. Rutas/menús en `shared/compensacion-destinos.ts`, `compensaciones-navigation.ts`, `jefatura-route-policy.ts`, `main.tsx` y breadcrumb. Centro de Trabajo muestra 14 opciones y el menú lateral presenta las tres rutas bajo Control para el usuario Jefe verificado. Dashboard Jefatura presenta consecuencias propias. Producción no actualizada. Ver el alcance y los límites pendientes en `../75_plan_integracion_caza_errores_atc_jefatura.md`.

## Traspaso integral — 12/11

SQL112: backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql, instalado en desarrollo el12/11 junto con113. Retira evidencia obligatoria solo del flujo/vínculos; los adjuntos históricos se conservan. Alta/envío evolucionan en114; resolución/revisión/descargo en115. No reinstalar SQL97/111/112 completos sobre esas versiones. El frontend retiró input/validación en caza-errores-form.tsx y el servicio serializa [] preservando contrato.

El [mapa 06](06-mapa-proyecto-generado.md) amplía 04 a todo src/backend, Edge Functions y scripts; [mapa-proyecto.json](mapa-proyecto.json) contiene imports locales, RPC/definiciones y hashes de cada archivo. El [índice 07](07-fuentes-y-evidencias-generado.md) localiza planes/avances/resultados. Para estado de cada rol y prioridad actual usar [08](08-cierre-y-pendientes.md); para retomar con otro agente, [09](09-traspaso-agente.md).

SQL113 instalado en desarrollo el 12/11: actualiza política Jefatura, contexto, helper de evidencia histórica, alta y envío. Migra tb_permiso_menu conservando IDs/permisos; inactiva solo el acceso antiguo de jefes ordinarios por f_patch_tb_permiso_usuario. Scripts/hallazgos-rutas-development.cjs verifica identidad real y versiones, ROLLBACK predeterminado; --apply instala SQL112 y SQL113. Aliases antiguos en main.tsx y cazaErroresLegacyRoutes; CompensacionRouteGuard exige permiso de destino. Se conserva /compensaciones/auditoria-activa para otros perfiles. Frontend/centro/títulos usan las tres rutas directas; Jefatura ya no accede a la pantalla antigua.

SQL114 (posterior a SQL113) es la versión vigente de f_post_compensacion_caza_errores y f_post_compensacion_caza_errores_enviar: sin revisión BORRADOR inválida y con reenvío PENDIENTE idempotente. Instalado solo en desarrollo el 12/11; scripts/hallazgos-registro-development.cjs ejecuta registros reales con ROLLBACK por defecto; --with-fix prueba SQL114 temporal y --apply-fix instala solo sus dos funciones tras pasar las pruebas. No reinstalar las definiciones de alta/envío de SQL111/113.


## 12/11 — Seguimiento y Expedientes de Jefatura (SQL115)

SQL115, posterior a114, crea tb_compensacion_calidad_diaria y tb_compensacion_hallazgo_correccion con RLS/acceso directo revocado; contiene diez funciones. Las versiones vigentes de resolver, revisión administrativa, descargo y seguimiento de Liderazgo pasan a115. Alta/envío siguen en114. No reinstalar97/112/85 completos sobre estas funciones.

Entradas frontend:
- evidencias/calidad-diaria-panel.tsx → safetypay-meta-page.tsx.
- evidencias/liderazgo-detail-dialog.tsx → bonos-descuentos/bonos-descuentos-page.tsx (incluye botón siempre accesible a Jefatura en Seguimiento).
- incidencias/hallazgo-expediente-dialog.tsx → tres capturas, detalle administrativo y Dashboard.
- resumen/dashboard-personal.tsx → Mis Observaciones y Consecuencias, filtros/paginación del servidor.
- shared/seguimiento-jefatura.service.ts → f_get_compensacion_calidad_diaria, f_put_compensacion_calidad_diaria, f_get_compensacion_expediente, f_put_compensacion_hallazgo_correccion y f_get_compensacion_mis_expedientes.

scripts/jefatura-seguimiento-development.cjs verifica identidad del servidor de desarrollo, versiones conocidas, RPC authenticated y fixtures con rollback. --apply instala solo después de aprobar las pruebas; guarda definiciones y snapshot SQL con SHA256. SQL07 incluye las dos tablas en la lista operativa explícita; no ejecutar reset para continuar esta entrega. Detalle y resultado en [avance SQL115](../avances/jefatura-seguimiento-expedientes-20261112.md).
