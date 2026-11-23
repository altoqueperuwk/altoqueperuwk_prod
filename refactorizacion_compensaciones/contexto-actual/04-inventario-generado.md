# Inventario Técnico Generado

Generado: 2026-11-13T04:23:03.641Z. Solo extracción estática del repositorio.

No describe la base instalada. Las funciones repetidas indican evolución o sobrecarga: comprobar firmas, dependencias e informe de instalación. El orden numérico ayuda a localizar, pero no es un instalador.

Los nombres RPC se extraen de llamadas literales; contratos dinámicos y llamadas internas requieren leer el servicio/SQL. Los exports son símbolos, no necesariamente funciones públicas.

## Frontend y consumidores RPC

### [src/features/atencion/mi-enlace-qr/mi-enlace-qr-page.tsx](../../src/features/atencion/mi-enlace-qr/mi-enlace-qr-page.tsx)

Exports: `MiEnlaceQrPage`

### [src/features/atencion/mi-enlace-qr/mi-enlace-qr-panel.tsx](../../src/features/atencion/mi-enlace-qr/mi-enlace-qr-panel.tsx)

Exports: `MiEnlaceQrPanel`

### [src/features/compensaciones/administracion/admin-centro-page.tsx](../../src/features/compensaciones/administracion/admin-centro-page.tsx)

Exports: `AdminCentroTrabajoPage`

### [src/features/compensaciones/administracion/admin-dashboard-page.tsx](../../src/features/compensaciones/administracion/admin-dashboard-page.tsx)

Exports: `AdminDashboardPage`

### [src/features/compensaciones/administracion/admin-dashboard.service.ts](../../src/features/compensaciones/administracion/admin-dashboard.service.ts)

Exports: `adminMesLima`, `adminDashboardService`

RPC: `f_get_compensacion_administracion_panel`

### [src/features/compensaciones/administracion/admin-destinos.ts](../../src/features/compensaciones/administracion/admin-destinos.ts)

Exports: `adminGroups`, `getAdminDestinations`

### [src/features/compensaciones/administracion/admin-revision.service.ts](../../src/features/compensaciones/administracion/admin-revision.service.ts)

Exports: `parseAdminRevision`, `adminRevisionService`

RPC: `f_get_compensacion_administracion_revision`, `f_post_compensacion_administracion_revision`

### [src/features/compensaciones/asistencia/asistencia-bulk-review.ts](../../src/features/compensaciones/asistencia/asistencia-bulk-review.ts)

Exports: `approveAsistenciaBatch`

### [src/features/compensaciones/asistencia/asistencia-correction-modal.tsx](../../src/features/compensaciones/asistencia/asistencia-correction-modal.tsx)

Exports: `AsistenciaCorrectionModal`

### [src/features/compensaciones/asistencia/asistencia-correction-values.ts](../../src/features/compensaciones/asistencia/asistencia-correction-values.ts)

Exports: `limaTime`, `correctionValues`

### [src/features/compensaciones/asistencia/asistencia-excel-parser.ts](../../src/features/compensaciones/asistencia/asistencia-excel-parser.ts)

Exports: `parseAsistenciaExcel`

### [src/features/compensaciones/asistencia/asistencia-header.tsx](../../src/features/compensaciones/asistencia/asistencia-header.tsx)

Exports: `AsistenciaHeader`

### [src/features/compensaciones/asistencia/asistencia-page.tsx](../../src/features/compensaciones/asistencia/asistencia-page.tsx)

Exports: `AsistenciaPage`

### [src/features/compensaciones/asistencia/asistencia-solicitudes-table.tsx](../../src/features/compensaciones/asistencia/asistencia-solicitudes-table.tsx)

Exports: `describeAsistenciaChange`, `AsistenciaSolicitudesTable`

### [src/features/compensaciones/asistencia/asistencia-status-badge.tsx](../../src/features/compensaciones/asistencia/asistencia-status-badge.tsx)

Exports: `asistenciaStatus`, `AsistenciaStatusBadge`

### [src/features/compensaciones/asistencia/asistencia-upload-modal.tsx](../../src/features/compensaciones/asistencia/asistencia-upload-modal.tsx)

Exports: `AsistenciaUploadModal`

### [src/features/compensaciones/asistencia/asistencia.service.ts](../../src/features/compensaciones/asistencia/asistencia.service.ts)

Exports: `asistenciaService`

RPC: `f_get_tb_asistencia_panel`, `f_get_tb_asistencia_solicitud`, `f_post_tb_asistencia_solicitud`, `f_post_tb_asistencia_solicitud_resolver`, `f_get_tb_asistencia_carga`, `f_post_tb_asistencia_carga`, `f_post_tb_asistencia_carga_validar`, `f_post_tb_asistencia_carga_confirmar`

### [src/features/compensaciones/asistencia/asistencia.types.ts](../../src/features/compensaciones/asistencia/asistencia.types.ts)

Exports: Ver archivo (tipos, reexports o implementación interna).

### [src/features/compensaciones/asistencia/solicitud-resolver-modal.tsx](../../src/features/compensaciones/asistencia/solicitud-resolver-modal.tsx)

Exports: `SolicitudResolverModal`

### [src/features/compensaciones/atenciones/atenciones-page.tsx](../../src/features/compensaciones/atenciones/atenciones-page.tsx)

Exports: `AtencionesPage`

### [src/features/compensaciones/atenciones/atenciones.service.ts](../../src/features/compensaciones/atenciones/atenciones.service.ts)

Exports: `atencionesService`

RPC: `f_get_compensacion_atencion_operaciones`, `f_post_compensacion_atencion_trazable`, `f_patch_compensacion_atencion_liberar`, `f_get_compensacion_atenciones`

### [src/features/compensaciones/atenciones/captacion-adjunto-dialog.tsx](../../src/features/compensaciones/atenciones/captacion-adjunto-dialog.tsx)

Exports: `CaptacionAdjuntoDialog`

### [src/features/compensaciones/atenciones/captacion-info-dialog.tsx](../../src/features/compensaciones/atenciones/captacion-info-dialog.tsx)

Exports: `CaptacionInfoDialog`

### [src/features/compensaciones/atenciones/captacion-revision-dialog.tsx](../../src/features/compensaciones/atenciones/captacion-revision-dialog.tsx)

Exports: `CaptacionRevisionDialog`

### [src/features/compensaciones/atenciones/cliente-nuevo-eligibility.ts](../../src/features/compensaciones/atenciones/cliente-nuevo-eligibility.ts)

Exports: `canEditCliente`

### [src/features/compensaciones/atenciones/cliente-nuevo-form.tsx](../../src/features/compensaciones/atenciones/cliente-nuevo-form.tsx)

Exports: `ClienteNuevoForm`

### [src/features/compensaciones/atenciones/clientes-nuevos-page.tsx](../../src/features/compensaciones/atenciones/clientes-nuevos-page.tsx)

Exports: `ClientesNuevosPage`

### [src/features/compensaciones/atenciones/clientes-nuevos.service.ts](../../src/features/compensaciones/atenciones/clientes-nuevos.service.ts)

Exports: `normalizeClientesNuevosResult`, `clientesNuevosService`

RPC: `f_post_compensacion_captacion_nota_concepto`, `f_get_compensacion_captacion_revision_concepto`, `f_post_compensacion_captacion_resolver_concepto`, `f_get_compensacion_cliente_nuevo_validar`, `f_get_compensacion_clientes_nuevos`

### [src/features/compensaciones/bonos-descuentos/bonos-descuentos-page.tsx](../../src/features/compensaciones/bonos-descuentos/bonos-descuentos-page.tsx)

Exports: `BonosDescuentosContent`, `BonosDescuentosPage`

### [src/features/compensaciones/bonos-descuentos/bonos-descuentos.service.ts](../../src/features/compensaciones/bonos-descuentos/bonos-descuentos.service.ts)

Exports: `bonosDescuentosService`

RPC: `f_get_compensacion_mis_bonos_descuentos`, `f_get_compensacion_mis_bonos_descuentos_detalle`

### [src/features/compensaciones/bonos-descuentos/bonos-descuentos.types.ts](../../src/features/compensaciones/bonos-descuentos/bonos-descuentos.types.ts)

Exports: Ver archivo (tipos, reexports o implementación interna).

### [src/features/compensaciones/bonos-descuentos/dashboard-concepto.ts](../../src/features/compensaciones/bonos-descuentos/dashboard-concepto.ts)

Exports: `dashboardConcepto`, `dashboardConceptoNotice`, `dashboardCriterio`

### [src/features/compensaciones/bonos-descuentos/dashboard-filtros.ts](../../src/features/compensaciones/bonos-descuentos/dashboard-filtros.ts)

Exports: `dashboardMes`, `dashboardLimites`

### [src/features/compensaciones/bonos-descuentos/tardanza-detail.tsx](../../src/features/compensaciones/bonos-descuentos/tardanza-detail.tsx)

Exports: `TardanzaDetail`

### [src/features/compensaciones/bonos-descuentos/use-dashboard-consulta.ts](../../src/features/compensaciones/bonos-descuentos/use-dashboard-consulta.ts)

Exports: `dashboardQueryTimeout`, `dashboardRefreshInterval`, `useDashboardConsulta`

### [src/features/compensaciones/centro-trabajo/centro-trabajo-page.tsx](../../src/features/compensaciones/centro-trabajo/centro-trabajo-page.tsx)

Exports: `CentroTrabajoPage`

### [src/features/compensaciones/cierres/ajuste-popup.tsx](../../src/features/compensaciones/cierres/ajuste-popup.tsx)

Exports: `AjustePopup`, `AjusteActionModal`

### [src/features/compensaciones/cierres/cierre-detail-modal.tsx](../../src/features/compensaciones/cierres/cierre-detail-modal.tsx)

Exports: `CierreDetailModal`

### [src/features/compensaciones/cierres/cierre-mes-detalle.tsx](../../src/features/compensaciones/cierres/cierre-mes-detalle.tsx)

Exports: `CierreMesDetalle`

### [src/features/compensaciones/cierres/cierres-page.tsx](../../src/features/compensaciones/cierres/cierres-page.tsx)

Exports: `CierresPage`

### [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

Exports: `cierresService`

RPC: `f_get_compensacion_cierre_periodos`, `f_get_tb_compensacion_cierre_prevalidar`, `f_post_compensacion_cierre_versionado`, `f_post_tb_compensacion_cierre_reabrir`, `f_get_tb_compensacion_cierre`, `f_get_tb_compensacion_cierre_validar_integridad`, `f_get_tb_compensacion_ajuste_catalogo`, `f_get_tb_compensacion_ajuste`, `f_post_tb_compensacion_ajuste`, `f_post_tb_compensacion_ajuste_decidir`, `f_post_tb_compensacion_ajuste_anular`

### [src/features/compensaciones/cierres/cierres.types.ts](../../src/features/compensaciones/cierres/cierres.types.ts)

Exports: Ver archivo (tipos, reexports o implementación interna).

### [src/features/compensaciones/colaboradores/asignacion-popup.tsx](../../src/features/compensaciones/colaboradores/asignacion-popup.tsx)

Exports: `AsignacionPopup`

### [src/features/compensaciones/colaboradores/colaborador-card.tsx](../../src/features/compensaciones/colaboradores/colaborador-card.tsx)

Exports: `ColaboradorCard`

### [src/features/compensaciones/colaboradores/colaborador-ficha-layout.tsx](../../src/features/compensaciones/colaboradores/colaborador-ficha-layout.tsx)

Exports: `ColaboradorFichaLayout`

### [src/features/compensaciones/colaboradores/colaborador-ficha-popup.tsx](../../src/features/compensaciones/colaboradores/colaborador-ficha-popup.tsx)

Exports: `ColaboradorFichaPopup`

### [src/features/compensaciones/colaboradores/colaborador-popup.tsx](../../src/features/compensaciones/colaboradores/colaborador-popup.tsx)

Exports: `ColaboradorPopup`

### [src/features/compensaciones/colaboradores/colaboradores-page.tsx](../../src/features/compensaciones/colaboradores/colaboradores-page.tsx)

Exports: `ColaboradoresPage`

### [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

Exports: `colaboradoresService`

RPC: `f_get_tb_compensacion_usuario_elegible`, `f_get_tb_compensacion_colaborador_ficha`, `f_get_compensacion_personal_catalogos`, `f_get_compensacion_equipo_administracion`, `f_put_compensacion_equipo_liderazgo`, `f_get_tb_compensacion_cargo`, `f_get_tb_compensacion_jornada`, `f_get_tb_compensacion_plan`, `f_post_compensacion_colaborador_ficha`, `f_post_tb_compensacion_colaborador`, `f_patch_tb_compensacion_colaborador`, `f_get_tb_compensacion_asignacion`, `f_post_tb_compensacion_asignacion_cambio`, `f_get_tb_compensacion_cuenta_pago`, `f_patch_tb_compensacion_cuenta_pago`, `f_post_tb_compensacion_cuenta_pago`

### [src/features/compensaciones/colaboradores/colaboradores.types.ts](../../src/features/compensaciones/colaboradores/colaboradores.types.ts)

Exports: Ver archivo (tipos, reexports o implementación interna).

### [src/features/compensaciones/colaboradores/cuenta-pago-popup.tsx](../../src/features/compensaciones/colaboradores/cuenta-pago-popup.tsx)

Exports: `CuentaPagoPopup`

### [src/features/compensaciones/colaboradores/cuentas-deposito-dialog.tsx](../../src/features/compensaciones/colaboradores/cuentas-deposito-dialog.tsx)

Exports: `CuentasDepositoDialog`

### [src/features/compensaciones/colaboradores/cuentas-ficha.tsx](../../src/features/compensaciones/colaboradores/cuentas-ficha.tsx)

Exports: `cuentasFichaError`, `CuentasFicha`

### [src/features/compensaciones/colaboradores/equipos-panel.tsx](../../src/features/compensaciones/colaboradores/equipos-panel.tsx)

Exports: `limaToday`, `teamDateError`, `EquiposPanel`

### [src/features/compensaciones/colaboradores/plan-operativo.ts](../../src/features/compensaciones/colaboradores/plan-operativo.ts)

Exports: `planOperativoId`

### [src/features/compensaciones/configuracion/configuracion-calificaciones.tsx](../../src/features/compensaciones/configuracion/configuracion-calificaciones.tsx)

Exports: `ConfiguracionCalificaciones`

### [src/features/compensaciones/configuracion/configuracion-operativa.tsx](../../src/features/compensaciones/configuracion/configuracion-operativa.tsx)

Exports: `ConfiguracionOperativa`

### [src/features/compensaciones/configuracion/configuracion-page.tsx](../../src/features/compensaciones/configuracion/configuracion-page.tsx)

Exports: `selectBusinessConfiguration`, `ConfiguracionPage`

### [src/features/compensaciones/configuracion/configuracion-parametros.ts](../../src/features/compensaciones/configuracion/configuracion-parametros.ts)

Exports: `prepararCambiosParametros`

### [src/features/compensaciones/configuracion/configuracion-permisos.tsx](../../src/features/compensaciones/configuracion/configuracion-permisos.tsx)

Exports: `ConfiguracionPermisos`

### [src/features/compensaciones/configuracion/configuracion-popup.tsx](../../src/features/compensaciones/configuracion/configuracion-popup.tsx)

Exports: `ConfiguracionPopup`

### [src/features/compensaciones/configuracion/configuracion-section-heading.tsx](../../src/features/compensaciones/configuracion/configuracion-section-heading.tsx)

Exports: `configurationSections`, `ConfiguracionSectionHeading`

### [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

Exports: `configuracionService`

RPC: `f_get_tb_estado`, `f_get_tb_sucursal`, `f_get_tb_compensacion_plan`, `f_patch_tb_compensacion_plan`, `f_post_tb_compensacion_plan`, `f_get_tb_compensacion_plan_version`, `f_patch_tb_compensacion_plan_version`, `f_post_tb_compensacion_plan_version`, `f_post_tb_compensacion_plan_version_publicar`, `f_get_tb_compensacion_concepto`, `f_get_tb_compensacion_cargo`, `f_get_tb_compensacion_jornada`, `f_get_tb_compensacion_evento_tipo`, `f_get_tb_compensacion_usuario_acceso`, `f_get_tb_compensacion_acceso`, `f_put_tb_compensacion_acceso`, `f_get_tb_compensacion_regla`, `f_get_tb_compensacion_meta_sede`, `f_get_tb_compensacion_penalidad_tipo`

### [src/features/compensaciones/configuracion/configuracion.types.ts](../../src/features/compensaciones/configuracion/configuracion.types.ts)

Exports: Ver archivo (tipos, reexports o implementación interna).

### [src/features/compensaciones/evidencias/bono-automatico-page.tsx](../../src/features/compensaciones/evidencias/bono-automatico-page.tsx)

Exports: `BonoAutomaticoPage`

### [src/features/compensaciones/evidencias/bono-automatico.service.ts](../../src/features/compensaciones/evidencias/bono-automatico.service.ts)

Exports: `getBonoSeguimiento`, `getSeleccionBonoMes`, `validarSeleccionBonoMes`

RPC: `f_get_compensacion_atc_bono_seguimiento`, `f_get_compensacion_colaborador_mes_admin`, `f_post_compensacion_colaborador_mes_validar`

### [src/features/compensaciones/evidencias/bono-mes-admin-page.tsx](../../src/features/compensaciones/evidencias/bono-mes-admin-page.tsx)

Exports: `BonoMesAdminPage`

### [src/features/compensaciones/evidencias/calidad-diaria-panel.tsx](../../src/features/compensaciones/evidencias/calidad-diaria-panel.tsx)

Exports: `CalidadDiariaPanel`

### [src/features/compensaciones/evidencias/calificacion-actions.tsx](../../src/features/compensaciones/evidencias/calificacion-actions.tsx)

Exports: `CalificacionActions`

### [src/features/compensaciones/evidencias/calificacion-captcha.tsx](../../src/features/compensaciones/evidencias/calificacion-captcha.tsx)

Exports: `CalificacionCaptcha`

### [src/features/compensaciones/evidencias/calificacion-enlace.tsx](../../src/features/compensaciones/evidencias/calificacion-enlace.tsx)

Exports: `CalificacionEnlace`

### [src/features/compensaciones/evidencias/calificacion-operaciones-modal.tsx](../../src/features/compensaciones/evidencias/calificacion-operaciones-modal.tsx)

Exports: `CalificacionOperacionesModal`

### [src/features/compensaciones/evidencias/calificacion-operaciones.service.ts](../../src/features/compensaciones/evidencias/calificacion-operaciones.service.ts)

Exports: `calificacionOperacionesService`

RPC: `f_get_compensacion_calificacion_operaciones`, `f_post_compensacion_calificacion_operaciones`

### [src/features/compensaciones/evidencias/calificacion-publica-page.tsx](../../src/features/compensaciones/evidencias/calificacion-publica-page.tsx)

Exports: `CalificacionPublicaPage`

### [src/features/compensaciones/evidencias/calificacion-publica.service.ts](../../src/features/compensaciones/evidencias/calificacion-publica.service.ts)

Exports: `calificacionPublicaService`, `calificacionUrl`

RPC: `f_get_compensacion_calificacion_propia_contexto`, `f_post_compensacion_calificacion_propia`, `f_get_compensacion_calificacion_asesores`, `f_post_compensacion_calificacion_enlace`

### [src/features/compensaciones/evidencias/calificacion-validez.tsx](../../src/features/compensaciones/evidencias/calificacion-validez.tsx)

Exports: `CalificacionValidez`

### [src/features/compensaciones/evidencias/calificaciones-chart.tsx](../../src/features/compensaciones/evidencias/calificaciones-chart.tsx)

Exports: `CalificacionesChart`

### [src/features/compensaciones/evidencias/calificaciones-page.tsx](../../src/features/compensaciones/evidencias/calificaciones-page.tsx)

Exports: `CalificacionesPage`

### [src/features/compensaciones/evidencias/colaborador-mes-personal-page.tsx](../../src/features/compensaciones/evidencias/colaborador-mes-personal-page.tsx)

Exports: `ColaboradorMesPersonalPage`

### [src/features/compensaciones/evidencias/evidencia-columns.tsx](../../src/features/compensaciones/evidencias/evidencia-columns.tsx)

Exports: `evidenciaRows`, `evidenciaColumns`

### [src/features/compensaciones/evidencias/evidencia-compact-detail.tsx](../../src/features/compensaciones/evidencias/evidencia-compact-detail.tsx)

Exports: `EvidenciaCompactDetail`

### [src/features/compensaciones/evidencias/evidencia-detail-modal.tsx](../../src/features/compensaciones/evidencias/evidencia-detail-modal.tsx)

Exports: `EvidenciaDetailModal`

### [src/features/compensaciones/evidencias/evidencia-popup.tsx](../../src/features/compensaciones/evidencias/evidencia-popup.tsx)

Exports: `EvidenciaPopup`

### [src/features/compensaciones/evidencias/evidencia-tarifa.ts](../../src/features/compensaciones/evidencias/evidencia-tarifa.ts)

Exports: `leerTarifaRegistro`, `camposTarifa`, `textoTarifa`

### [src/features/compensaciones/evidencias/evidencias-navigation.ts](../../src/features/compensaciones/evidencias/evidencias-navigation.ts)

Exports: `evidenciaScreens`, `expandEvidenciasMenu`

### [src/features/compensaciones/evidencias/evidencias-page.tsx](../../src/features/compensaciones/evidencias/evidencias-page.tsx)

Exports: `EvidenciasPage`

### [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

Exports: `evidenciasService`

RPC: `f_post_compensacion_atc_innovacion_registrar`, `f_get_compensacion_innovacion_implementacion`, `f_post_compensacion_innovacion_implementar`, `f_get_compensacion_tiktok_cuota`, `f_post_compensacion_tiktok_cuota_resolver`, `f_get_compensacion_tiktok_operaciones`, `f_get_compensacion_evidencia_colaboradores`, `f_get_compensacion_calificaciones`, `f_patch_compensacion_calificacion_administrar`, `f_put_compensacion_calificacion_validez`, `f_get_compensacion_llamada_contexto`, `f_get_compensacion_llamadas_contexto`, `f_get_compensacion_tarjeta_contexto`, `f_post_compensacion_llamada_trazable`, `f_post_compensacion_tarjeta_trazable`, `f_post_compensacion_tarjeta_archivo_trazable`, `f_post_compensacion_atc_sustento`, `f_get_tb_compensacion_evento_tipo`, `f_get_tb_compensacion_evento`, `f_post_tb_compensacion_evento`, `f_post_tb_compensacion_evento_enviar`, `f_patch_tb_compensacion_evento`, `f_post_tb_compensacion_evento_resolver`, `f_post_compensacion_meta_jefatura_resolver`, `f_post_tb_compensacion_evento_observar`, `f_post_tb_compensacion_evento_anular`

### [src/features/compensaciones/evidencias/evidencias.types.ts](../../src/features/compensaciones/evidencias/evidencias.types.ts)

Exports: Ver archivo (tipos, reexports o implementación interna).

### [src/features/compensaciones/evidencias/facturacion-auditoria-page.tsx](../../src/features/compensaciones/evidencias/facturacion-auditoria-page.tsx)

Exports: `FacturacionAuditoriaPage`

### [src/features/compensaciones/evidencias/facturacion-auditoria-route.tsx](../../src/features/compensaciones/evidencias/facturacion-auditoria-route.tsx)

Exports: `FacturacionAuditoriaRoute`

### [src/features/compensaciones/evidencias/facturacion-auditoria.service.ts](../../src/features/compensaciones/evidencias/facturacion-auditoria.service.ts)

Exports: `facturacionMesLima`, `facturacionFechasMes`, `facturacionError`, `facturacionAuditoriaService`

RPC: `f_post_compensacion_facturacion_auditoria_reabrir`, `f_get_compensacion_facturacion_auditoria_contexto`, `f_get_compensacion_facturacion_auditoria`, `f_post_compensacion_facturacion_auditoria_guardar`, `f_post_compensacion_auditoria_revision`

### [src/features/compensaciones/evidencias/innovacion-fecha.ts](../../src/features/compensaciones/evidencias/innovacion-fecha.ts)

Exports: `innovacionFechaEvento`

### [src/features/compensaciones/evidencias/innovacion-propuesta-dialog.tsx](../../src/features/compensaciones/evidencias/innovacion-propuesta-dialog.tsx)

Exports: `InnovacionRevisionActions`, `InnovacionPropuestaDialog`

### [src/features/compensaciones/evidencias/liderazgo-detail-dialog.tsx](../../src/features/compensaciones/evidencias/liderazgo-detail-dialog.tsx)

Exports: `LiderazgoDetailDialog`

### [src/features/compensaciones/evidencias/liderazgo-page.tsx](../../src/features/compensaciones/evidencias/liderazgo-page.tsx)

Exports: `LiderazgoPage`

### [src/features/compensaciones/evidencias/liderazgo.service.ts](../../src/features/compensaciones/evidencias/liderazgo.service.ts)

Exports: `liderazgoService`

RPC: `f_get_compensacion_liderazgo`, `f_put_compensacion_equipo_liderazgo`

### [src/features/compensaciones/evidencias/llamada-actions.tsx](../../src/features/compensaciones/evidencias/llamada-actions.tsx)

Exports: `isEvidenceBeneficiary`, `isOwnEvidence`, `canReviewEvidence`, `LlamadaActions`

### [src/features/compensaciones/evidencias/llamada-form.tsx](../../src/features/compensaciones/evidencias/llamada-form.tsx)

Exports: `LlamadaForm`

### [src/features/compensaciones/evidencias/llamadas-filtros.tsx](../../src/features/compensaciones/evidencias/llamadas-filtros.tsx)

Exports: `llamadasRango`, `LlamadasFiltros`

### [src/features/compensaciones/evidencias/meta-sede-revision-modal.tsx](../../src/features/compensaciones/evidencias/meta-sede-revision-modal.tsx)

Exports: `MetaSedeRevisionModal`

### [src/features/compensaciones/evidencias/meta-sede-revision.service.ts](../../src/features/compensaciones/evidencias/meta-sede-revision.service.ts)

Exports: `metaSedeRevisionService`

RPC: `f_post_compensacion_meta_sede_revision`, `f_get_compensacion_meta_sede_revisiones`

### [src/features/compensaciones/evidencias/operacion-trazabilidad.tsx](../../src/features/compensaciones/evidencias/operacion-trazabilidad.tsx)

Exports: `OperacionTrazabilidad`

RPC: `f_get_compensacion_evento_operaciones`, `f_post_compensacion_evento_operacion_vincular`

### [src/features/compensaciones/evidencias/otros-bonos-navigation.ts](../../src/features/compensaciones/evidencias/otros-bonos-navigation.ts)

Exports: `otrosBonosPath`, `otroBonoPath`, `otrosBonosTypes`, `expandOtrosBonosMenu`

### [src/features/compensaciones/evidencias/otros-bonos-page.tsx](../../src/features/compensaciones/evidencias/otros-bonos-page.tsx)

Exports: `OtrosBonosPage`

### [src/features/compensaciones/evidencias/pagos-detecciones-page.tsx](../../src/features/compensaciones/evidencias/pagos-detecciones-page.tsx)

Exports: `PagosDeteccionesPage`

### [src/features/compensaciones/evidencias/pagos-detecciones.service.ts](../../src/features/compensaciones/evidencias/pagos-detecciones.service.ts)

Exports: `pagosDeteccionesService`

RPC: `f_get_compensacion_pagos_operaciones`, `f_post_compensacion_pagos_deteccion`

### [src/features/compensaciones/evidencias/puntualidad-page.tsx](../../src/features/compensaciones/evidencias/puntualidad-page.tsx)

Exports: `PuntualidadPage`

### [src/features/compensaciones/evidencias/puntualidad.service.ts](../../src/features/compensaciones/evidencias/puntualidad.service.ts)

Exports: `puntualidadService`

RPC: `f_get_compensacion_puntualidad`

### [src/features/compensaciones/evidencias/referido-form.tsx](../../src/features/compensaciones/evidencias/referido-form.tsx)

Exports: `ReferidoForm`

### [src/features/compensaciones/evidencias/referido-historial.tsx](../../src/features/compensaciones/evidencias/referido-historial.tsx)

Exports: `ReferidoEfectivizacionActions`, `referidoHistorialColumns`, `ReferidoHistorialTable`

### [src/features/compensaciones/evidencias/referido-operaciones.tsx](../../src/features/compensaciones/evidencias/referido-operaciones.tsx)

Exports: `ReferidoOperaciones`

### [src/features/compensaciones/evidencias/referido-permissions.ts](../../src/features/compensaciones/evidencias/referido-permissions.ts)

Exports: `isOtherReferral`

### [src/features/compensaciones/evidencias/referido-review.tsx](../../src/features/compensaciones/evidencias/referido-review.tsx)

Exports: `ReferidoReview`

### [src/features/compensaciones/evidencias/referido-row-actions.tsx](../../src/features/compensaciones/evidencias/referido-row-actions.tsx)

Exports: `ReferidoRowActions`

### [src/features/compensaciones/evidencias/referido-trazabilidad.tsx](../../src/features/compensaciones/evidencias/referido-trazabilidad.tsx)

Exports: `ReferidoTrazabilidad`

### [src/features/compensaciones/evidencias/referidos-page.tsx](../../src/features/compensaciones/evidencias/referidos-page.tsx)

Exports: `ReferidosPage`

### [src/features/compensaciones/evidencias/referidos.service.ts](../../src/features/compensaciones/evidencias/referidos.service.ts)

Exports: `referidosService`, `referidoError`

RPC: `f_get_compensacion_referido_contexto`, `f_get_tb_compensacion_referido`, `f_get_compensacion_referido_operacion`, `f_get_compensacion_referido_efectivizaciones`, `f_post_compensacion_referido_efectivizacion`, `f_post_compensacion_referido_efectivizacion_resolver`, `f_post_compensacion_referido_revertir`, `f_post_compensacion_referido_validar`, `f_post_tb_compensacion_referido_resolver`

### [src/features/compensaciones/evidencias/safetypay-meta-page.tsx](../../src/features/compensaciones/evidencias/safetypay-meta-page.tsx)

Exports: `SafetyPayMetaPage`

### [src/features/compensaciones/evidencias/safetypay-panel.service.ts](../../src/features/compensaciones/evidencias/safetypay-panel.service.ts)

Exports: `getSafetyPayPanel`

RPC: `f_get_compensacion_atc_safetypay_panel`

### [src/features/compensaciones/evidencias/safetypay-pie-chart.tsx](../../src/features/compensaciones/evidencias/safetypay-pie-chart.tsx)

Exports: `SafetyPayPieChart`

### [src/features/compensaciones/evidencias/safetypay-registro.service.ts](../../src/features/compensaciones/evidencias/safetypay-registro.service.ts)

Exports: `safetypayRegistroService`

RPC: `f_get_compensacion_safetypay_registro_contexto`, `f_get_compensacion_safetypay_operaciones`, `f_patch_compensacion_atc_safetypay_codigo`, `f_delete_compensacion_atc_safetypay_codigo`

### [src/features/compensaciones/evidencias/safetypay-registro.tsx](../../src/features/compensaciones/evidencias/safetypay-registro.tsx)

Exports: `SafetyPayRegistro`, `SafetyPayRegistroForm`

### [src/features/compensaciones/evidencias/tardanza-personal-page.tsx](../../src/features/compensaciones/evidencias/tardanza-personal-page.tsx)

Exports: `TardanzaPersonalPage`

### [src/features/compensaciones/evidencias/tarjeta-adjuntar-popup.tsx](../../src/features/compensaciones/evidencias/tarjeta-adjuntar-popup.tsx)

Exports: `TarjetaAdjuntarPopup`

### [src/features/compensaciones/evidencias/tarjeta-tercero-form.tsx](../../src/features/compensaciones/evidencias/tarjeta-tercero-form.tsx)

Exports: `fechaLima`, `TarjetaTerceroForm`

### [src/features/compensaciones/evidencias/tarjetas-evidence.service.ts](../../src/features/compensaciones/evidencias/tarjetas-evidence.service.ts)

Exports: `tarjetasEvidenceService`

### [src/features/compensaciones/evidencias/tiktok-clientes.service.ts](../../src/features/compensaciones/evidencias/tiktok-clientes.service.ts)

Exports: `tiktokClientesService`

RPC: `f_post_compensacion_tiktok_cliente`, `f_get_compensacion_tiktok_clientes`

### [src/features/compensaciones/incidencias/caza-errores-form.tsx](../../src/features/compensaciones/incidencias/caza-errores-form.tsx)

Exports: `CazaErroresForm`

### [src/features/compensaciones/incidencias/caza-errores-option-page.tsx](../../src/features/compensaciones/incidencias/caza-errores-option-page.tsx)

Exports: `CazaErroresOptionRoute`

### [src/features/compensaciones/incidencias/caza-errores-policy.ts](../../src/features/compensaciones/incidencias/caza-errores-policy.ts)

Exports: `cazaErroresLegacyRoutes`, `cazaErroresConceptChoices`, `cazaErroresOptions`, `cazaErroresDetailOptions`, `cazaErroresLabel`, `cazaErroresCodeFromPath`

### [src/features/compensaciones/incidencias/conversacion-proceso-form.tsx](../../src/features/compensaciones/incidencias/conversacion-proceso-form.tsx)

Exports: `ConversacionProcesoForm`

### [src/features/compensaciones/incidencias/error-registro-form.tsx](../../src/features/compensaciones/incidencias/error-registro-form.tsx)

Exports: `ErrorRegistroForm`

### [src/features/compensaciones/incidencias/hallazgo-expediente-dialog.tsx](../../src/features/compensaciones/incidencias/hallazgo-expediente-dialog.tsx)

Exports: `HallazgoExpedienteDialog`

### [src/features/compensaciones/incidencias/incidencia-columns.tsx](../../src/features/compensaciones/incidencias/incidencia-columns.tsx)

Exports: `incidenciaRows`, `incidenciaColumns`

### [src/features/compensaciones/incidencias/incidencia-detail-modal.tsx](../../src/features/compensaciones/incidencias/incidencia-detail-modal.tsx)

Exports: `IncidenciaDetailModal`

### [src/features/compensaciones/incidencias/incidencia-personal-policy.ts](../../src/features/compensaciones/incidencias/incidencia-personal-policy.ts)

Exports: `personalIncidenceConcept`, `personalIncidenceTitle`, `matchesPersonalIncidence`

### [src/features/compensaciones/incidencias/incidencia-popup.tsx](../../src/features/compensaciones/incidencias/incidencia-popup.tsx)

Exports: `IncidenciaPopup`

### [src/features/compensaciones/incidencias/incidencias-page.tsx](../../src/features/compensaciones/incidencias/incidencias-page.tsx)

Exports: `IncidenciasRoute`, `IncidenciaAuditRoute`, `IncidenciasPage`

### [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

Exports: `incidenciasService`

RPC: `f_get_compensacion_incidencia_revision_admin`, `f_post_compensacion_incidencia_revision_admin`, `f_post_compensacion_jefatura_incidencia_personal`, `f_get_tb_compensacion_incidencia_catalogo`, `f_post_compensacion_pagos_perdida`, `f_post_tb_compensacion_incidencia`, `f_post_compensacion_caza_errores`, `f_post_compensacion_caza_errores_enviar`, `f_post_compensacion_caza_errores_penalidad_jefe`, `f_get_compensacion_caza_errores_consecuencias`, `f_get_compensacion_caza_errores_personal`, `f_patch_tb_compensacion_incidencia`, `f_post_tb_compensacion_incidencia_enviar`, `f_post_tb_compensacion_incidencia_descargo`, `f_post_tb_compensacion_incidencia_resolver`, `f_post_tb_compensacion_incidencia_observar`, `f_post_tb_compensacion_incidencia_anular`

### [src/features/compensaciones/incidencias/incidencias.types.ts](../../src/features/compensaciones/incidencias/incidencias.types.ts)

Exports: Ver archivo (tipos, reexports o implementación interna).

### [src/features/compensaciones/incidencias/mal-flujo-safetypay-form.tsx](../../src/features/compensaciones/incidencias/mal-flujo-safetypay-form.tsx)

Exports: `MalFlujoSafetyPayForm`

### [src/features/compensaciones/liquidaciones/comprobante-sueldo.ts](../../src/features/compensaciones/liquidaciones/comprobante-sueldo.ts)

Exports: `conciliarComprobante`, `comprobanteHtml`, `descargarComprobante`

### [src/features/compensaciones/liquidaciones/descuento-personal-page.tsx](../../src/features/compensaciones/liquidaciones/descuento-personal-page.tsx)

Exports: `DescuentoPersonalPage`

### [src/features/compensaciones/liquidaciones/descuento-personal-table.tsx](../../src/features/compensaciones/liquidaciones/descuento-personal-table.tsx)

Exports: `DescuentoPersonalTable`

RPC: `f_get_compensacion_mis_bonos_descuentos_detalle`, `f_get_compensacion_atc_descuentos`

### [src/features/compensaciones/liquidaciones/liquidacion-columns.tsx](../../src/features/compensaciones/liquidaciones/liquidacion-columns.tsx)

Exports: `liquidationStatus`, `LiquidacionEstado`, `liquidationRows`, `liquidationColumns`

### [src/features/compensaciones/liquidaciones/liquidacion-detail-modal.tsx](../../src/features/compensaciones/liquidaciones/liquidacion-detail-modal.tsx)

Exports: `LiquidacionDetailModal`

### [src/features/compensaciones/liquidaciones/liquidaciones-page.tsx](../../src/features/compensaciones/liquidaciones/liquidaciones-page.tsx)

Exports: `LiquidacionesPage`

### [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

Exports: `liquidacionesService`

RPC: `f_get_compensacion_sueldo_revision`, `f_post_compensacion_sueldo_revision`, `f_get_tb_compensacion_periodo`, `f_get_tb_compensacion_liquidacion`, `f_post_tb_compensacion_liquidacion_calcular_lote`, `f_post_tb_compensacion_liquidacion_calcular`, `f_get_tb_compensacion_liquidacion_simular`, `f_patch_tb_compensacion_liquidacion_aprobar`, `f_patch_tb_compensacion_liquidacion_observar`, `f_patch_tb_compensacion_liquidacion_rechazar`, `f_patch_tb_compensacion_liquidacion_reabrir_revision`, `f_get_tb_compensacion_liquidacion_aprobacion`, `f_get_tb_compensacion_pago`, `f_post_tb_compensacion_pago`, `f_post_tb_compensacion_pago_reversar`

### [src/features/compensaciones/liquidaciones/liquidaciones.types.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.types.ts)

Exports: Ver archivo (tipos, reexports o implementación interna).

### [src/features/compensaciones/liquidaciones/pago-fecha.ts](../../src/features/compensaciones/liquidaciones/pago-fecha.ts)

Exports: `pagoFechaLocal`, `pagoFechaISO`

### [src/features/compensaciones/marketing/marketing-capturas-page.tsx](../../src/features/compensaciones/marketing/marketing-capturas-page.tsx)

Exports: `MarketingCapturasPage`

### [src/features/compensaciones/marketing/marketing.service.ts](../../src/features/compensaciones/marketing/marketing.service.ts)

Exports: `marketingService`

RPC: `f_get_compensacion_marketing`, `f_post_compensacion_marketing_campana`, `f_get_compensacion_marketing_operaciones`, `f_post_compensacion_marketing_revision`

### [src/features/compensaciones/pagos/pagos-control-page.tsx](../../src/features/compensaciones/pagos/pagos-control-page.tsx)

Exports: `PagosControlPage`

### [src/features/compensaciones/pagos/pagos-control.service.ts](../../src/features/compensaciones/pagos/pagos-control.service.ts)

Exports: `pagosControlService`

RPC: `f_get_compensacion_pagos_control`, `f_post_compensacion_pagos_voucher`, `f_post_compensacion_pagos_voucher_revisar`, `f_post_compensacion_pagos_cuadre`, `f_post_tb_compensacion_incidencia_descargo`

### [src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion-page.tsx](../../src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion-page.tsx)

Exports: `PancakeAdjudicacionPage`

### [src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion-panel.tsx](../../src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion-panel.tsx)

Exports: `PancakeAdjudicacionPanel`

### [src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts](../../src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts)

Exports: `validarExportacionPancake`, `pancakeAdjudicacionService`

RPC: `f_post_compensacion_pancake_configurar`, `f_post_compensacion_pancake_importar`, `f_post_compensacion_pancake_certificar`, `f_get_compensacion_mes_ranking`, `f_post_compensacion_mes_adjudicar`

### [src/features/compensaciones/pancake-adjudicacion/pancake-fuente-estado.tsx](../../src/features/compensaciones/pancake-adjudicacion/pancake-fuente-estado.tsx)

Exports: `PancakeFuenteEstado`

RPC: `f_get_compensacion_pancake_estado`

### [src/features/compensaciones/reportes/reporte-columns.tsx](../../src/features/compensaciones/reportes/reporte-columns.tsx)

Exports: `reporteColumns`

### [src/features/compensaciones/reportes/reportes-export.ts](../../src/features/compensaciones/reportes/reportes-export.ts)

Exports: `downloadBlob`, `buildReporteFile`

### [src/features/compensaciones/reportes/reportes-page.tsx](../../src/features/compensaciones/reportes/reportes-page.tsx)

Exports: `ReportesPage`

### [src/features/compensaciones/reportes/reportes-portada.tsx](../../src/features/compensaciones/reportes/reportes-portada.tsx)

Exports: `ReportesPortada`

### [src/features/compensaciones/reportes/reportes.service.ts](../../src/features/compensaciones/reportes/reportes.service.ts)

Exports: `reportesService`

RPC: `f_get_tb_compensacion_exportacion`, `f_post_tb_compensacion_exportacion`

### [src/features/compensaciones/reportes/reportes.types.ts](../../src/features/compensaciones/reportes/reportes.types.ts)

Exports: Ver archivo (tipos, reexports o implementación interna).

### [src/features/compensaciones/resumen/compensaciones-resumen-page.tsx](../../src/features/compensaciones/resumen/compensaciones-resumen-page.tsx)

Exports: `CompensacionesResumenPage`

### [src/features/compensaciones/resumen/compensaciones-resumen-route.tsx](../../src/features/compensaciones/resumen/compensaciones-resumen-route.tsx)

Exports: `CompensacionesResumenRoute`

### [src/features/compensaciones/resumen/compensaciones-resumen.service.ts](../../src/features/compensaciones/resumen/compensaciones-resumen.service.ts)

Exports: `compensacionesResumenService`

RPC: `f_get_tb_compensacion_periodo`

### [src/features/compensaciones/resumen/compensaciones-resumen.types.ts](../../src/features/compensaciones/resumen/compensaciones-resumen.types.ts)

Exports: Ver archivo (tipos, reexports o implementación interna).

### [src/features/compensaciones/resumen/dashboard-personal.tsx](../../src/features/compensaciones/resumen/dashboard-personal.tsx)

Exports: `DashboardPersonal`

### [src/features/compensaciones/resumen/facturacion-page.tsx](../../src/features/compensaciones/resumen/facturacion-page.tsx)

Exports: `facturacionConcepts`, `FacturacionPage`

RPC: `f_get_compensacion_facturacion`

### [src/features/compensaciones/resumen/jefatura-page.tsx](../../src/features/compensaciones/resumen/jefatura-page.tsx)

Exports: `jefaturaConcepts`, `JefaturaPage`

RPC: `f_get_compensacion_jefatura`

### [src/features/compensaciones/resumen/resumen-personal.tsx](../../src/features/compensaciones/resumen/resumen-personal.tsx)

Exports: `ResumenPersonal`

### [src/features/compensaciones/resumen/use-compensaciones-resumen.ts](../../src/features/compensaciones/resumen/use-compensaciones-resumen.ts)

Exports: `useCompensacionesResumen`

### [src/features/compensaciones/shared/admin-auditoria-navigation.tsx](../../src/features/compensaciones/shared/admin-auditoria-navigation.tsx)

Exports: `AdminAuditoriaNavigation`

### [src/features/compensaciones/shared/atc-conceptos.ts](../../src/features/compensaciones/shared/atc-conceptos.ts)

Exports: `atcDescuentos`, `atcConceptLabels`

### [src/features/compensaciones/shared/atc-route-policy.ts](../../src/features/compensaciones/shared/atc-route-policy.ts)

Exports: `advisorRoutes`, `advisorRouteAllowed`, `advisorRouteRedirect`

### [src/features/compensaciones/shared/compensacion-cells.tsx](../../src/features/compensaciones/shared/compensacion-cells.tsx)

Exports: `PersonaCell`, `NotasCell`, `EstrellasCell`, `compensationMoney`, `missingAmountLabel`, `compensationDate`, `compensationStatus`, `compensationStatusColor`

### [src/features/compensaciones/shared/compensacion-date-picker.tsx](../../src/features/compensaciones/shared/compensacion-date-picker.tsx)

Exports: `CompensacionDatePicker`

### [src/features/compensaciones/shared/compensacion-destinos.ts](../../src/features/compensaciones/shared/compensacion-destinos.ts)

Exports: `compensationWorkspaceHref`, `compensationPagosControlHref`, `compensationPath`, `compensationViewKey`, `compensationDestinations`, `getCompensationDestinations`

### [src/features/compensaciones/shared/compensacion-dialog-chrome.tsx](../../src/features/compensaciones/shared/compensacion-dialog-chrome.tsx)

Exports: `CompensacionDialogHeader`, `CompensacionDialogFooter`

### [src/features/compensaciones/shared/compensacion-fecha-cell.tsx](../../src/features/compensaciones/shared/compensacion-fecha-cell.tsx)

Exports: `CompensacionFechaCell`

### [src/features/compensaciones/shared/compensacion-heading.tsx](../../src/features/compensaciones/shared/compensacion-heading.tsx)

Exports: `CompensacionHeading`

### [src/features/compensaciones/shared/compensacion-note-field.tsx](../../src/features/compensaciones/shared/compensacion-note-field.tsx)

Exports: `CompensacionNoteField`

### [src/features/compensaciones/shared/compensacion-options.tsx](../../src/features/compensaciones/shared/compensacion-options.tsx)

Exports: `CompensacionOptions`

### [src/features/compensaciones/shared/compensacion-panel.tsx](../../src/features/compensaciones/shared/compensacion-panel.tsx)

Exports: `CompensacionPanel`

### [src/features/compensaciones/shared/compensacion-perfil.ts](../../src/features/compensaciones/shared/compensacion-perfil.ts)

Exports: `isCompensacionAdvisor`, `isCompensacionStoreManager`, `isCompensacionFacturacion`, `isCompensacionPagos`, `isCompensacionMarketing`, `advisorCanRegisterBonus`, `useCompensacionPerfil`

### [src/features/compensaciones/shared/compensacion-registro.tsx](../../src/features/compensaciones/shared/compensacion-registro.tsx)

Exports: `CompensacionRegistro`

### [src/features/compensaciones/shared/compensacion-route-guard.tsx](../../src/features/compensaciones/shared/compensacion-route-guard.tsx)

Exports: `CompensacionRouteGuard`

### [src/features/compensaciones/shared/compensacion-surface.tsx](../../src/features/compensaciones/shared/compensacion-surface.tsx)

Exports: `CompensacionSurface`

### [src/features/compensaciones/shared/compensacion-table-styles.ts](../../src/features/compensaciones/shared/compensacion-table-styles.ts)

Exports: `compensationTableActionClass`

### [src/features/compensaciones/shared/compensaciones-navigation.ts](../../src/features/compensaciones/shared/compensaciones-navigation.ts)

Exports: `compensacionesMenuLabel`, `groupCompensacionesMenu`, `compensacionesMainMenus`, `sharedCompensacionesMenus`, `atcConceptMenus`, `jefaturaConceptMenus`, `facturacionConceptMenus`, `pagosConceptMenus`, `marketingConceptMenus`, `administracionConceptMenus`

### [src/features/compensaciones/shared/facturacion-route-policy.ts](../../src/features/compensaciones/shared/facturacion-route-policy.ts)

Exports: `facturacionRoutes`, `facturacionRouteAllowed`

### [src/features/compensaciones/shared/jefatura-route-policy.ts](../../src/features/compensaciones/shared/jefatura-route-policy.ts)

Exports: `storeManagerRoutes`, `storeManagerRouteAllowed`

### [src/features/compensaciones/shared/marketing-route-policy.ts](../../src/features/compensaciones/shared/marketing-route-policy.ts)

Exports: `marketingRoutes`, `marketingRouteAllowed`

### [src/features/compensaciones/shared/pagos-route-policy.ts](../../src/features/compensaciones/shared/pagos-route-policy.ts)

Exports: `pagosRoutes`, `pagosRouteAllowed`

### [src/features/compensaciones/shared/seguimiento-jefatura.service.ts](../../src/features/compensaciones/shared/seguimiento-jefatura.service.ts)

Exports: `seguimientoJefaturaService`, `expedienteIdFromKey`

RPC: `f_get_compensacion_calidad_diaria`, `f_put_compensacion_calidad_diaria`, `f_get_compensacion_expediente`, `f_put_compensacion_hallazgo_correccion`

### [src/features/compensaciones/shared/use-compensacion-request-scope.ts](../../src/features/compensaciones/shared/use-compensacion-request-scope.ts)

Exports: `useCompensacionRequestScope`

### [src/features/compensaciones/shared/use-personal-consulta.ts](../../src/features/compensaciones/shared/use-personal-consulta.ts)

Exports: `usePersonalConsulta`

## SQL: tablas y funciones por archivo

### [backend/backend_implementacion/17.compensaciones_personal_configuracion.sql](../../backend/backend_implementacion/17.compensaciones_personal_configuracion.sql)

Tablas creadas: `public.tb_compensacion_cargo`, `public.tb_compensacion_cargo_his`, `public.tb_compensacion_jornada`, `public.tb_compensacion_jornada_his`, `public.tb_compensacion_colaborador`, `public.tb_compensacion_colaborador_importe`, `public.tb_compensacion_colaborador_importe_his`, `public.tb_compensacion_colaborador_his`, `public.tb_compensacion_equipo_liderazgo`, `public.tb_compensacion_equipo_liderazgo_his`, `public.tb_compensacion_plan`, `public.tb_compensacion_plan_his`, `public.tb_compensacion_plan_version`, `public.tb_compensacion_plan_version_his`, `public.tb_compensacion_concepto`, `public.tb_compensacion_concepto_his`, `public.tb_compensacion_regla`, `public.tb_compensacion_regla_his`, `public.tb_compensacion_meta_sede`, `public.tb_compensacion_meta_sede_his`, `public.tb_compensacion_asignacion`, `public.tb_compensacion_asignacion_his`, `public.tb_compensacion_cuenta_pago`, `public.tb_compensacion_cuenta_pago_his`, `public.tb_compensacion_excepcion`, `public.tb_compensacion_excepcion_his`, `public.tb_compensacion_acceso`, `public.tb_compensacion_acceso_his`, `public.tb_compensacion_penalidad_tipo`, `public.tb_compensacion_penalidad_tipo_his`, `public.tb_compensacion_configuracion_efectiva`, `public.tb_compensacion_jornada_vigencia`

Definiciones de función: 0.


### [backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql](../../backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql)

Tablas creadas: `public.tb_asistencia_carga`, `public.tb_asistencia_carga_his`, `public.tb_asistencia_marcacion`, `public.tb_asistencia_marcacion_his`, `public.tb_asistencia_jornada`, `public.tb_asistencia_jornada_his`, `public.tb_asistencia_solicitud`, `public.tb_asistencia_solicitud_his`, `public.tb_compensacion_evento_tipo`, `public.tb_compensacion_evento_tipo_his`, `public.tb_compensacion_evento`, `public.tb_compensacion_evento_his`, `public.tb_compensacion_evento_revision`, `public.tb_compensacion_evento_referencia`, `public.tb_compensacion_referido`, `public.tb_compensacion_referido_his`, `public.tb_compensacion_referido_operacion`

Definiciones de función: 0.


### [backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql](../../backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql)

Tablas creadas: `public.tb_compensacion_periodo`, `public.tb_compensacion_periodo_his`, `public.tb_compensacion_liquidacion`, `public.tb_compensacion_liquidacion_his`, `public.tb_compensacion_liquidacion_tramo`, `public.tb_compensacion_liquidacion_detalle`, `public.tb_compensacion_cierre`, `public.tb_compensacion_cierre_his`, `public.tb_compensacion_cierre_liquidacion`, `public.tb_compensacion_aprobacion`, `public.tb_compensacion_pago`, `public.tb_compensacion_ajuste`, `public.tb_compensacion_ajuste_his`, `public.tb_compensacion_exportacion`

Definiciones de función: 0.


### [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql)

Definiciones de función: 17.

- `public.f_private_compensacion_contexto` — línea 17
- `public.f_private_compensacion_evento_contexto` — línea 199
- `public.f_get_tb_compensacion_acceso` — línea 253
- `public.f_put_tb_compensacion_acceso` — línea 311
- `public.f_get_tb_compensacion_usuario_acceso` — línea 462
- `public.f_get_tb_compensacion_cargo` — línea 512
- `public.f_post_tb_compensacion_cargo` — línea 557
- `public.f_patch_tb_compensacion_cargo` — línea 621
- `public.f_get_tb_compensacion_jornada` — línea 689
- `public.f_post_tb_compensacion_jornada` — línea 738
- `public.f_patch_tb_compensacion_jornada` — línea 805
- `public.f_get_tb_compensacion_colaborador` — línea 886
- `public.f_get_tb_compensacion_usuario_elegible` — línea 1103
- `public.f_private_compensacion_usuario_vincular_auth` — línea 1180
- `public.f_post_tb_compensacion_colaborador` — línea 1213
- `public.f_patch_tb_compensacion_colaborador` — línea 1366
- `public.f_post_compensacion_colaborador_ficha` — línea 1607

### [backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql](../../backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql)

Definiciones de función: 8.

- `public.f_private_compensacion_validar_colaborador` — línea 18
- `public.f_get_tb_compensacion_asignacion` — línea 88
- `public.f_post_tb_compensacion_asignacion_cambio` — línea 155
- `public.f_get_tb_compensacion_cuenta_pago` — línea 392
- `public.f_post_tb_compensacion_cuenta_pago` — línea 482
- `public.f_patch_tb_compensacion_cuenta_pago` — línea 600
- `public.f_get_tb_compensacion_colaborador_ficha` — línea 765
- `public.f_get_compensacion_colaborador_importes` — línea 932

### [backend/backend_implementacion/22.compensaciones_matriz_funciones.sql](../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql)

Definiciones de función: 27.

- `public.f_private_compensacion_jornada_fecha` — línea 19
- `public.f_private_compensacion_jornada_tramos` — línea 38
- `public.f_private_compensacion_horario_asignacion` — línea 51
- `public.f_private_compensacion_configuracion_tramos` — línea 85
- `public.f_private_compensacion_reglas_fecha` — línea 110
- `public.f_private_compensacion_reglas_colaborador_fecha` — línea 135
- `public.f_private_compensacion_importes_tramos` — línea 160
- `public.f_private_compensacion_penalidades_fecha` — línea 171
- `public.f_private_compensacion_fechas_no_laborables` — línea 195
- `public.f_private_compensacion_validar_configuracion_asistencia` — línea 220
- `public.f_private_compensacion_calendario_asignacion` — línea 252
- `public.f_get_tb_compensacion_plan` — línea 271
- `public.f_post_tb_compensacion_plan` — línea 335
- `public.f_patch_tb_compensacion_plan` — línea 393
- `public.f_get_tb_compensacion_plan_version` — línea 452
- `public.f_post_tb_compensacion_plan_version` — línea 522
- `public.f_patch_tb_compensacion_plan_version` — línea 597
- `public.f_post_tb_compensacion_plan_version_publicar` — línea 669
- `public.f_get_tb_compensacion_concepto` — línea 768
- `public.f_post_tb_compensacion_concepto` — línea 827
- `public.f_patch_tb_compensacion_concepto` — línea 907
- `public.f_get_tb_compensacion_regla` — línea 992
- `public.f_post_tb_compensacion_regla` — línea 1060
- `public.f_patch_tb_compensacion_regla` — línea 1196
- `public.f_post_compensacion_configuracion_preparar` — línea 1349
- `public.f_post_compensacion_parametros_guardar` — línea 1392
- `public.f_post_compensacion_configuracion_guardar` — línea 1539

### [backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql](../../backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql)

Definiciones de función: 11.

- `public.f_private_compensacion_meta_evaluar` — línea 21
- `public.f_get_tb_compensacion_meta_sede` — línea 71
- `public.f_post_tb_compensacion_meta_sede` — línea 131
- `public.f_patch_tb_compensacion_meta_sede` — línea 233
- `public.f_get_tb_compensacion_excepcion` — línea 332
- `public.f_post_tb_compensacion_excepcion` — línea 431
- `public.f_patch_tb_compensacion_excepcion` — línea 571
- `public.f_post_tb_compensacion_excepcion_decidir` — línea 719
- `public.f_get_tb_compensacion_penalidad_tipo` — línea 851
- `public.f_post_tb_compensacion_penalidad_tipo` — línea 919
- `public.f_patch_tb_compensacion_penalidad_tipo` — línea 1050

### [backend/backend_implementacion/24.compensaciones_periodos_funciones.sql](../../backend/backend_implementacion/24.compensaciones_periodos_funciones.sql)

Definiciones de función: 4.

- `public.f_private_compensacion_validar_periodo` — línea 17
- `public.f_get_tb_compensacion_periodo` — línea 91
- `public.f_post_tb_compensacion_periodo_abrir` — línea 209
- `public.f_patch_tb_compensacion_periodo` — línea 320

### [backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql](../../backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql)

Definiciones de función: 12.

- `public.f_private_asistencia_minutos_tardanza` — línea 26
- `public.f_private_asistencia_minutos_extra` — línea 51
- `public.f_private_asistencia_consolidar_carga` — línea 68
- `public.f_get_tb_asistencia_carga` — línea 364
- `public.f_post_tb_asistencia_carga` — línea 429
- `public.f_post_tb_asistencia_carga_validar` — línea 539
- `public.f_get_tb_asistencia_marcacion` — línea 840
- `public.f_post_tb_asistencia_carga_confirmar` — línea 957
- `public.f_get_tb_asistencia_jornada` — línea 1046
- `public.f_private_asistencia_estados_visualizacion` — línea 1229
- `public.f_get_tb_asistencia_panel` — línea 1260
- `public.f_private_compensacion_puntualidad_mes` — línea 1359

### [backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql](../../backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql)

Definiciones de función: 6.

- `public.f_private_asistencia_validar_colaborador` — línea 20
- `public.f_get_tb_asistencia_solicitud` — línea 88
- `public.f_post_tb_asistencia_solicitud` — línea 222
- `public.f_post_tb_asistencia_solicitud_resolver` — línea 347
- `public.f_post_tb_asistencia_solicitud_anular` — línea 614
- `public.f_post_tb_asistencia_solicitud_resolver_lote` — línea 682

### [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql)

Definiciones de función: 24.

- `public.f_private_compensacion_evento_validar_alcance` — línea 22
- `public.f_get_compensacion_evidencia_colaboradores` — línea 152
- `public.f_get_tb_compensacion_evento_tipo` — línea 174
- `public.f_post_tb_compensacion_evento_tipo` — línea 236
- `public.f_patch_tb_compensacion_evento_tipo` — línea 310
- `public.f_get_tb_compensacion_evento` — línea 390
- `public.f_private_compensacion_evento_tarifa_registro` — línea 590
- `public.f_post_tb_compensacion_evento` — línea 640
- `public.f_patch_tb_compensacion_evento` — línea 854
- `public.f_post_tb_compensacion_evento_referencia` — línea 902
- `public.f_private_compensacion_tiktok_validar` — línea 967
- `public.f_get_compensacion_tiktok_operaciones` — línea 1036
- `public.f_post_tb_compensacion_evento_enviar` — línea 1103
- `public.f_post_tb_compensacion_evento_resolver` — línea 1200
- `public.f_post_compensacion_meta_jefatura_resolver` — línea 1597
- `public.f_post_tb_compensacion_evento_observar` — línea 1624
- `public.f_post_tb_compensacion_evento_anular` — línea 1681
- `public.f_get_compensacion_llamada_contexto` — línea 1741
- `public.f_get_compensacion_tarjeta_contexto` — línea 1758
- `public.f_post_compensacion_llamada` — línea 1776
- `public.f_post_compensacion_tarjeta_tercero` — línea 1827
- `public.f_private_compensacion_calificacion_valida` — línea 1886
- `public.f_put_compensacion_calificacion_validez` — línea 1900
- `public.f_get_compensacion_calificaciones` — línea 1921

### [backend/backend_implementacion/28.compensaciones_referidos_funciones.sql](../../backend/backend_implementacion/28.compensaciones_referidos_funciones.sql)

Definiciones de función: 12.

- `public.f_private_compensacion_referido_elegible` — línea 21
- `public.f_private_compensacion_referido_validar` — línea 42
- `public.f_private_compensacion_referido_confirmar` — línea 91
- `public.f_get_tb_compensacion_referido` — línea 120
- `public.f_post_tb_compensacion_referido` — línea 275
- `public.f_post_tb_compensacion_referido_resolver` — línea 387
- `public.f_post_tb_compensacion_referido_anular` — línea 440
- `public.f_post_compensacion_referido` — línea 490
- `public.f_get_compensacion_referido_operacion` — línea 535
- `public.f_post_compensacion_referido_efectivizacion` — línea 566
- `public.f_post_compensacion_referido_efectivizacion_resolver` — línea 613
- `public.f_get_compensacion_referido_efectivizaciones` — línea 627

### [backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql](../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql)

Definiciones de función: 12.

- `public.f_private_compensacion_incidencia_validar_alcance` — línea 21
- `public.f_private_compensacion_incidencia_penalidad_registrada` — línea 128
- `public.f_get_tb_compensacion_incidencia_catalogo` — línea 152
- `public.f_get_tb_compensacion_incidencia` — línea 288
- `public.f_post_tb_compensacion_incidencia` — línea 491
- `public.f_post_tb_compensacion_incidencia_referencia` — línea 686
- `public.f_patch_tb_compensacion_incidencia` — línea 741
- `public.f_post_tb_compensacion_incidencia_enviar` — línea 799
- `public.f_post_tb_compensacion_incidencia_descargo` — línea 870
- `public.f_post_tb_compensacion_incidencia_resolver` — línea 964
- `public.f_post_tb_compensacion_incidencia_observar` — línea 1166
- `public.f_post_tb_compensacion_incidencia_anular` — línea 1218

### [backend/backend_implementacion/29.compensaciones_liderazgo_automatico.sql](../../backend/backend_implementacion/29.compensaciones_liderazgo_automatico.sql)

Definiciones de función: 3.

- `public.f_private_compensacion_liderazgo_mes` — línea 6
- `public.f_get_compensacion_liderazgo` — línea 77
- `public.f_put_compensacion_equipo_liderazgo` — línea 107

### [backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql](../../backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql)

Definiciones de función: 11.

- `public.f_private_compensacion_liquidacion_validar_alcance` — línea 27
- `public.f_private_compensacion_dias_laborables` — línea 89
- `public.f_private_compensacion_dias_programados` — línea 109
- `public.f_private_compensacion_importe_extra` — línea 123
- `public.f_private_compensacion_meta_repartir_bolsa` — línea 147
- `public.f_private_compensacion_meta_area_calcular` — línea 167
- `public.f_private_compensacion_liquidacion_simular` — línea 268
- `public.f_get_tb_compensacion_liquidacion_simular` — línea 1260
- `public.f_post_tb_compensacion_liquidacion_calcular` — línea 1296
- `public.f_post_tb_compensacion_liquidacion_calcular_lote` — línea 1509
- `public.f_get_tb_compensacion_liquidacion` — línea 1631

### [backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql](../../backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql)

Definiciones de función: 12.

- `public.f_private_compensacion_pago_resumen` — línea 20
- `public.f_private_compensacion_pago_sincronizar` — línea 96
- `public.f_private_compensacion_liquidacion_decidir` — línea 151
- `public.f_patch_tb_compensacion_liquidacion_aprobar` — línea 348
- `public.f_patch_tb_compensacion_liquidacion_observar` — línea 362
- `public.f_patch_tb_compensacion_liquidacion_rechazar` — línea 376
- `public.f_patch_tb_compensacion_liquidacion_reabrir_revision` — línea 390
- `public.f_get_tb_compensacion_liquidacion_aprobacion` — línea 503
- `public.f_post_tb_compensacion_pago` — línea 555
- `public.f_post_tb_compensacion_pago_reversar` — línea 736
- `public.f_get_tb_compensacion_pago` — línea 869
- `public.f_get_tb_compensacion_pago_pendiente` — línea 936

### [backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql](../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql)

Definiciones de función: 12.

- `public.f_private_compensacion_liquidacion_snapshot` — línea 23
- `public.f_private_compensacion_cierre_prevalidar` — línea 81
- `public.f_get_tb_compensacion_cierre_prevalidar` — línea 375
- `public.f_post_tb_compensacion_cierre` — línea 394
- `public.f_post_tb_compensacion_cierre_reabrir` — línea 748
- `public.f_get_tb_compensacion_cierre` — línea 850
- `public.f_get_tb_compensacion_cierre_validar_integridad` — línea 908
- `public.f_get_tb_compensacion_ajuste_catalogo` — línea 975
- `public.f_get_tb_compensacion_ajuste` — línea 1058
- `public.f_post_tb_compensacion_ajuste` — línea 1135
- `public.f_post_tb_compensacion_ajuste_decidir` — línea 1253
- `public.f_post_tb_compensacion_ajuste_anular` — línea 1376

### [backend/backend_implementacion/33.compensaciones_reportes_exportaciones_funciones.sql](../../backend/backend_implementacion/33.compensaciones_reportes_exportaciones_funciones.sql)

Definiciones de función: 12.

- `public.f_private_compensacion_reporte_contexto` — línea 22
- `public.f_get_tb_compensacion_reporte_asistencia` — línea 119
- `public.f_get_tb_compensacion_reporte_productividad` — línea 253
- `public.f_get_tb_compensacion_reporte_pagos` — línea 442
- `public.f_post_tb_compensacion_exportacion` — línea 555
- `public.f_get_tb_compensacion_exportacion` — línea 681
- `public.f_patch_tb_compensacion_exportacion_anular` — línea 756
- `public.f_private_compensacion_reporte_liquidaciones` — línea 815
- `public.f_private_compensacion_reporte_detalles` — línea 924
- `public.f_get_tb_compensacion_reporte_financiero` — línea 1031
- `public.f_get_tb_compensacion_reporte_conceptos` — línea 1094
- `public.f_get_tb_compensacion_reporte_sedes` — línea 1169

### [backend/backend_implementacion/34.compensaciones_validacion_integral_funciones.sql](../../backend/backend_implementacion/34.compensaciones_validacion_integral_funciones.sql)

Definiciones de función: 3.

- `public.f_private_compensacion_validacion_hallazgos` — línea 17
- `public.f_get_tb_compensacion_validacion_integral` — línea 656
- `public.f_get_tb_compensacion_conciliacion_periodo` — línea 728

### [backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql](../../backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql)

Tablas creadas: `public.tb_compensacion_calificacion_enlace`, `public.tb_compensacion_calificacion_envio`

Definiciones de función: 7.

- `public.f_get_compensacion_calificacion_asesores` — línea 38
- `public.f_post_compensacion_calificacion_enlace` — línea 62
- `public.f_private_compensacion_calificacion_propia` — línea 87
- `public.f_get_compensacion_calificacion_propia_contexto` — línea 108
- `public.f_post_compensacion_calificacion_propia` — línea 114
- `public.f_get_compensacion_calificacion_publica` — línea 139
- `public.f_post_compensacion_calificacion_publica` — línea 169

### [backend/backend_implementacion/35.compensaciones_navegacion.sql](../../backend/backend_implementacion/35.compensaciones_navegacion.sql)

Definiciones de función: 0.


### [backend/backend_implementacion/36.compensaciones_calificaciones_administracion.sql](../../backend/backend_implementacion/36.compensaciones_calificaciones_administracion.sql)

Definiciones de función: 1.

- `public.f_patch_compensacion_calificacion_administrar` — línea 3

### [backend/backend_implementacion/37.compensaciones_llamadas_roles.sql](../../backend/backend_implementacion/37.compensaciones_llamadas_roles.sql)

Definiciones de función: 3.

- `public.f_private_compensacion_llamada_contexto` — línea 3
- `public.f_get_compensacion_llamadas_contexto` — línea 34
- `public.f_post_compensacion_llamada_registrar` — línea 55

### [backend/backend_implementacion/38.compensaciones_referidos_operaciones_consulta.sql](../../backend/backend_implementacion/38.compensaciones_referidos_operaciones_consulta.sql)

Definiciones de función: 3.

- `public.f_get_compensacion_referido_contexto` — línea 2
- `public.f_get_compensacion_referido_operaciones` — línea 19
- `public.f_post_compensacion_referido_declaracion` — línea 68

### [backend/backend_implementacion/39.compensaciones_referidos_reversion.sql](../../backend/backend_implementacion/39.compensaciones_referidos_reversion.sql)

Definiciones de función: 1.

- `public.f_post_compensacion_referido_revertir` — línea 3

### [backend/backend_implementacion/40.compensaciones_puntualidad_automatica.sql](../../backend/backend_implementacion/40.compensaciones_puntualidad_automatica.sql)

Definiciones de función: 1.

- `public.f_get_compensacion_puntualidad` — línea 5

### [backend/backend_implementacion/41.compensaciones_menu_permisos_alineacion.sql](../../backend/backend_implementacion/41.compensaciones_menu_permisos_alineacion.sql)

Definiciones de función: 1.

- `public.f_get_tb_navegacion_x_usuario` — línea 468

### [backend/backend_implementacion/42.compensaciones_atc_perfil_permisos.sql](../../backend/backend_implementacion/42.compensaciones_atc_perfil_permisos.sql)

Definiciones de función: 0.


### [backend/backend_implementacion/43.compensaciones_atc_bonos_seguimiento.sql](../../backend/backend_implementacion/43.compensaciones_atc_bonos_seguimiento.sql)

Definiciones de función: 1.

- `public.f_get_compensacion_atc_bono_seguimiento` — línea 4

### [backend/backend_implementacion/44.compensaciones_atenciones.sql](../../backend/backend_implementacion/44.compensaciones_atenciones.sql)

Tablas creadas: `public.tb_compensacion_atencion`

Definiciones de función: 8.

- `public.f_private_compensacion_atencion_contexto` — línea 27
- `public.f_private_compensacion_atencion_operacion` — línea 55
- `public.f_get_compensacion_atencion_contexto` — línea 93
- `public.f_get_compensacion_atencion_operaciones` — línea 97
- `public.f_get_compensacion_atencion_operaciones` — línea 125
- `public.f_post_compensacion_atencion` — línea 129
- `public.f_get_compensacion_atenciones` — línea 161
- `public.f_patch_compensacion_atencion_liberar` — línea 186

### [backend/backend_implementacion/45.compensaciones_tiktok_evidencia_storage.sql](../../backend/backend_implementacion/45.compensaciones_tiktok_evidencia_storage.sql)

Definiciones de función: 1.

- `public.f_private_compensacion_tiktok_storage` — línea 21

### [backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql](../../backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql)

Definiciones de función: 2.

- `public.f_get_compensacion_colaborador_mes_admin` — línea 4
- `public.f_post_compensacion_colaborador_mes_validar` — línea 110

### [backend/backend_implementacion/47.compensaciones_atenciones_safetypay_auto.sql](../../backend/backend_implementacion/47.compensaciones_atenciones_safetypay_auto.sql)

Definiciones de función: 1.

- `public.f_private_compensacion_atencion_safetypay_insertar` — línea 4

### [backend/backend_implementacion/48.compensaciones_safetypay_registro_atc.sql](../../backend/backend_implementacion/48.compensaciones_safetypay_registro_atc.sql)

Definiciones de función: 5.

- `public.f_private_compensacion_safetypay_usuario` — línea 3
- `public.f_private_compensacion_safetypay_registro_configuracion` — línea 27
- `public.f_get_compensacion_safetypay_registro_contexto` — línea 52
- `public.f_post_compensacion_safetypay_operacion` — línea 59
- `public.f_get_compensacion_safetypay_operaciones` — línea 101

### [backend/backend_implementacion/49.compensaciones_atc_retirar_incidencias.sql](../../backend/backend_implementacion/49.compensaciones_atc_retirar_incidencias.sql)

Definiciones de función: 0.


### [backend/backend_implementacion/50.compensaciones_llamadas_contacto.sql](../../backend/backend_implementacion/50.compensaciones_llamadas_contacto.sql)

Definiciones de función: 1.

- `public.f_post_compensacion_llamada_contacto` — línea 4

### [backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql](../../backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql)

Definiciones de función: 5.

- `public.f_get_compensacion_atc_descuentos` — línea 3
- `public.f_get_compensacion_evento_operaciones` — línea 41
- `public.f_post_compensacion_evento_operacion_vincular` — línea 74
- `public.f_private_compensacion_atc_trazabilidad_validar` — línea 112
- `public.f_post_compensacion_atencion_trazable` — línea 135

### [backend/backend_implementacion/53.compensaciones_safetypay_panel_sede.sql](../../backend/backend_implementacion/53.compensaciones_safetypay_panel_sede.sql)

Definiciones de función: 4.

- `public.f_private_compensacion_safetypay_panel_contexto` — línea 6
- `public.f_private_compensacion_atc_safetypay_filas` — línea 38
- `public.f_get_compensacion_atc_safetypay_panel` — línea 89
- `public.f_post_compensacion_atc_safetypay_codigo` — línea 154

### [backend/backend_implementacion/54.compensaciones_safetypay_edicion_pendiente.sql](../../backend/backend_implementacion/54.compensaciones_safetypay_edicion_pendiente.sql)

Definiciones de función: 3.

- `public.f_private_compensacion_safetypay_bloquear` — línea 3
- `public.f_patch_compensacion_atc_safetypay_codigo` — línea 25
- `public.f_delete_compensacion_atc_safetypay_codigo` — línea 77

### [backend/backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql](../../backend/backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql)

Definiciones de función: 4.

- `public.f_private_compensacion_cliente_nuevo_usuario` — línea 4
- `public.f_get_compensacion_cliente_nuevo_validar` — línea 34
- `public.f_post_compensacion_cliente_nuevo` — línea 54
- `public.f_get_compensacion_clientes_nuevos` — línea 80

### [backend/backend_implementacion/56.compensaciones_cliente_nuevo_edicion.sql](../../backend/backend_implementacion/56.compensaciones_cliente_nuevo_edicion.sql)

Definiciones de función: 1.

- `public.f_patch_compensacion_cliente_nuevo` — línea 2

### [backend/backend_implementacion/57.compensaciones_cliente_nuevo_operacion_final.sql](../../backend/backend_implementacion/57.compensaciones_cliente_nuevo_operacion_final.sql)

Definiciones de función: 1.

- `public.f_private_compensacion_cliente_nuevo_operacion_estado` — línea 3

### [backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql](../../backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql)

Definiciones de función: 6.

- `public.f_private_compensacion_tiktok_clientes` — línea 4
- `public.f_get_compensacion_tiktok_cuota` — línea 76
- `public.f_post_compensacion_tiktok_cuota_resolver` — línea 94
- `public.f_post_compensacion_tiktok_cliente` — línea 104
- `public.f_get_compensacion_tiktok_clientes` — línea 138
- `public.f_private_compensacion_tiktok_detalles` — línea 172

### [backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql](../../backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql)

Definiciones de función: 8.

- `public.f_private_compensacion_mis_bonos_catalogo` — línea 4
- `public.f_private_compensacion_mis_bonos_catalogo` — línea 31
- `public.f_private_compensacion_mis_bonos_datos` — línea 72
- `public.f_private_compensacion_dashboard_filtrar` — línea 209
- `public.f_get_compensacion_mis_bonos_descuentos` — línea 236
- `public.f_get_compensacion_mis_bonos_descuentos_detalle` — línea 270
- `public.f_get_compensacion_mis_bonos_descuentos` — línea 291
- `public.f_get_compensacion_mis_bonos_descuentos_detalle` — línea 298

### [backend/backend_implementacion/60.compensaciones_atc_alcance_personal.sql](../../backend/backend_implementacion/60.compensaciones_atc_alcance_personal.sql)

Definiciones de función: 0.


### [backend/backend_implementacion/61.compensaciones_liquidaciones_admin.sql](../../backend/backend_implementacion/61.compensaciones_liquidaciones_admin.sql)

Definiciones de función: 0.


### [backend/backend_implementacion/62.compensaciones_calificaciones_operaciones.sql](../../backend/backend_implementacion/62.compensaciones_calificaciones_operaciones.sql)

Definiciones de función: 3.

- `public.f_private_compensacion_calificacion_operacion` — línea 3
- `public.f_get_compensacion_calificacion_operaciones` — línea 33
- `public.f_post_compensacion_calificacion_operaciones` — línea 62

### [backend/backend_implementacion/63.compensaciones_jefatura.sql](../../backend/backend_implementacion/63.compensaciones_jefatura.sql)

Definiciones de función: 3.

- `public.f_private_compensacion_jefatura_ruta_permitida` — línea 2
- `public.f_private_compensacion_jefatura_registro_presencial` — línea 16
- `public.f_get_compensacion_jefatura` — línea 52

### [backend/backend_implementacion/64.compensaciones_jefatura_permisos.sql](../../backend/backend_implementacion/64.compensaciones_jefatura_permisos.sql)

Definiciones de función: 0.


### [backend/backend_implementacion/65.compensaciones_jefatura_descuentos.sql](../../backend/backend_implementacion/65.compensaciones_jefatura_descuentos.sql)

Definiciones de función: 2.

- `public.f_private_compensacion_jefatura_descuento_incidente` — línea 8
- `public.f_private_compensacion_jefatura_cuadro` — línea 73

### [backend/backend_implementacion/66.compensaciones_facturacion.sql](../../backend/backend_implementacion/66.compensaciones_facturacion.sql)

Definiciones de función: 2.

- `public.f_private_compensacion_facturacion_ruta_permitida` — línea 2
- `public.f_get_compensacion_facturacion` — línea 7

### [backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql](../../backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql)

Definiciones de función: 10.

- `public.f_private_compensacion_facturacion_auditoria_contexto` — línea 6
- `public.f_private_compensacion_facturacion_auditoria_codigo` — línea 36
- `public.f_get_compensacion_facturacion_auditoria_contexto` — línea 41
- `public.f_private_compensacion_facturacion_auditoria_operacion` — línea 48
- `public.f_get_compensacion_facturacion_auditoria_operaciones` — línea 82
- `public.f_private_compensacion_facturacion_auditoria_bloquear` — línea 99
- `public.f_post_compensacion_facturacion_auditoria_guardar` — línea 121
- `public.f_get_compensacion_facturacion_auditoria` — línea 234
- `public.f_post_compensacion_facturacion_auditoria_resolver` — línea 263
- `public.f_private_compensacion_facturacion_auditoria_detalles` — línea 320

### [backend/backend_implementacion/68.compensaciones_facturacion_permisos.sql](../../backend/backend_implementacion/68.compensaciones_facturacion_permisos.sql)

Definiciones de función: 0.


### [backend/backend_implementacion/69.compensaciones_facturacion_descuentos.sql](../../backend/backend_implementacion/69.compensaciones_facturacion_descuentos.sql)

Definiciones de función: 1.

- `public.f_private_compensacion_facturacion_descuento_incidente` — línea 6

### [backend/backend_implementacion/70.compensaciones_meta_sede_chats.sql](../../backend/backend_implementacion/70.compensaciones_meta_sede_chats.sql)

Definiciones de función: 1.

- `public.f_private_compensacion_meta_sede_chats` — línea 4

### [backend/backend_implementacion/71.compensaciones_meta_sede_revision.sql](../../backend/backend_implementacion/71.compensaciones_meta_sede_revision.sql)

Definiciones de función: 2.

- `public.f_post_compensacion_meta_sede_revision` — línea 3
- `public.f_get_compensacion_meta_sede_revisiones` — línea 45

### [backend/backend_implementacion/72.compensaciones_liderazgo_seguimiento.sql](../../backend/backend_implementacion/72.compensaciones_liderazgo_seguimiento.sql)

Definiciones de función: 2.

- `public.f_private_compensacion_liderazgo_equipo` — línea 4
- `public.f_private_compensacion_liderazgo_seguimiento` — línea 38

### [backend/backend_implementacion/73.compensaciones_atc_navegacion_consolidada.sql](../../backend/backend_implementacion/73.compensaciones_atc_navegacion_consolidada.sql)

Definiciones de función: 4.

- `public.f_private_compensacion_atc_ruta_permitida` — línea 23
- `public.f_private_compensacion_contexto` — línea 35
- `public.f_private_compensacion_calificacion_propia` — línea 248
- `public.f_get_tb_navegacion_x_usuario` — línea 275

### [backend/backend_implementacion/74.compensaciones_clientes_nuevos_motor.sql](../../backend/backend_implementacion/74.compensaciones_clientes_nuevos_motor.sql)

Definiciones de función: 0.


### [backend/backend_implementacion/75.compensaciones_seguimiento_automatico.sql](../../backend/backend_implementacion/75.compensaciones_seguimiento_automatico.sql)

Tablas creadas: `public.tb_compensacion_seguimiento_invalidacion`, `public.tb_compensacion_seguimiento_cola`, `public.tb_compensacion_seguimiento_resultado`, `public.tb_compensacion_seguimiento_historial`

Definiciones de función: 6.

- `public.f_private_compensacion_seguimiento_encolar` — línea 63
- `public.f_private_compensacion_seguimiento_evento` — línea 86
- `public.f_private_compensacion_seguimiento_recuperar` — línea 129
- `public.f_private_compensacion_seguimiento_procesar` — línea 159
- `public.f_private_compensacion_seguimiento_ciclo` — línea 238
- `public.f_private_compensacion_seguimiento_consultar` — línea 249

### [backend/backend_implementacion/76.compensaciones_dashboard_filtros.sql](../../backend/backend_implementacion/76.compensaciones_dashboard_filtros.sql)

Definiciones de función: 6.

- `public.f_private_compensacion_mis_bonos_datos` — línea 7
- `public.f_private_compensacion_dashboard_filtrar` — línea 142
- `public.f_get_compensacion_mis_bonos_descuentos` — línea 169
- `public.f_get_compensacion_mis_bonos_descuentos_detalle` — línea 203
- `public.f_get_compensacion_mis_bonos_descuentos` — línea 223
- `public.f_get_compensacion_mis_bonos_descuentos_detalle` — línea 230

### [backend/backend_implementacion/77.compensaciones_innovacion_implementacion.sql](../../backend/backend_implementacion/77.compensaciones_innovacion_implementacion.sql)

Definiciones de función: 5.

- `public.f_private_compensacion_innovacion_actor` — línea 17
- `public.f_private_compensacion_innovacion_comprobada` — línea 55
- `public.f_private_compensacion_innovacion_distinta` — línea 72
- `public.f_get_compensacion_innovacion_implementacion` — línea 92
- `public.f_post_compensacion_innovacion_implementar` — línea 114

### [backend/backend_implementacion/78.compensaciones_trazabilidad_atc.sql](../../backend/backend_implementacion/78.compensaciones_trazabilidad_atc.sql)

Definiciones de función: 4.

- `public.f_post_compensacion_atc_sustento` — línea 6
- `public.f_post_compensacion_llamada_trazable` — línea 65
- `public.f_post_compensacion_tarjeta_trazable` — línea 79
- `public.f_private_compensacion_atc_trazabilidad_validar` — línea 93

### [backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql](../../backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql)

Tablas creadas: `public.tb_compensacion_pancake_mes`, `public.tb_compensacion_pancake_identidad`, `public.tb_compensacion_pancake_importacion`, `public.tb_compensacion_pancake_conversacion`, `public.tb_compensacion_mes_adjudicacion`, `public.tb_compensacion_mes_premio`

Definiciones de función: 11.

- `public.f_private_compensacion_pancake_actor` — línea 57
- `public.f_private_compensacion_pancake_abierto` — línea 67
- `public.f_post_compensacion_pancake_configurar` — línea 77
- `public.f_private_compensacion_pancake_csv` — línea 109
- `public.f_post_compensacion_pancake_importar` — línea 157
- `public.f_private_compensacion_mes_ranking` — línea 204
- `public.f_post_compensacion_pancake_certificar` — línea 255
- `public.f_get_compensacion_mes_ranking` — línea 273
- `public.f_private_compensacion_mes_premio_guard` — línea 279
- `public.f_post_compensacion_mes_adjudicar` — línea 307
- `public.f_get_compensacion_pancake_estado` — línea 358

### [backend/backend_implementacion/80.compensaciones_atc_tiktok_opcion.sql](../../backend/backend_implementacion/80.compensaciones_atc_tiktok_opcion.sql)

Definiciones de función: 1.

- `public.f_private_compensacion_atc_ruta_permitida` — línea 16

### [backend/backend_implementacion/81.compensaciones_atc_innovacion_registro.sql](../../backend/backend_implementacion/81.compensaciones_atc_innovacion_registro.sql)

Definiciones de función: 1.

- `public.f_post_compensacion_atc_innovacion_registrar` — línea 4

### [backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql](../../backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql)

Definiciones de función: 14.

- `public.f_private_compensacion_equipo_visible` — línea 3
- `public.f_get_tb_compensacion_colaborador` — línea 39
- `public.f_get_tb_asistencia_jornada` — línea 254
- `public.f_get_tb_asistencia_panel` — línea 382
- `public.f_get_tb_asistencia_marcacion` — línea 473
- `public.f_private_asistencia_validar_colaborador` — línea 586
- `public.f_get_tb_asistencia_solicitud` — línea 649
- `public.f_private_compensacion_incidencia_validar_alcance` — línea 780
- `public.f_get_tb_compensacion_incidencia_catalogo` — línea 884
- `public.f_get_tb_compensacion_incidencia` — línea 1020
- `public.f_post_tb_compensacion_incidencia` — línea 1220
- `public.f_post_tb_asistencia_solicitud_resolver` — línea 1423
- `public.f_private_compensacion_validar_colaborador` — línea 1686
- `public.f_get_tb_compensacion_incidencia_personal` — línea 1749

### [backend/backend_implementacion/83.compensaciones_jefatura_registro_personal.sql](../../backend/backend_implementacion/83.compensaciones_jefatura_registro_personal.sql)

Definiciones de función: 1.

- `public.f_post_compensacion_jefatura_incidencia_personal` — línea 3

### [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql)

Definiciones de función: 15.

- `public.f_private_compensacion_evento_validar_alcance` — línea 3
- `public.f_get_compensacion_evidencia_colaboradores` — línea 135
- `public.f_get_tb_compensacion_evento` — línea 155
- `public.f_get_compensacion_calificaciones` — línea 349
- `public.f_post_tb_compensacion_evento` — línea 426
- `public.f_get_compensacion_tarjeta_contexto` — línea 643
- `public.f_get_tb_compensacion_referido` — línea 667
- `public.f_get_compensacion_referido_contexto` — línea 819
- `public.f_post_compensacion_referido_efectivizacion` — línea 835
- `public.f_get_compensacion_referido_operaciones` — línea 885
- `public.f_get_compensacion_referido_operacion` — línea 931
- `public.f_post_compensacion_referido_validar` — línea 964
- `public.f_private_compensacion_atencion_safetypay_insertar` — línea 1002
- `public.f_private_compensacion_atc_safetypay_filas` — línea 1065
- `public.f_get_compensacion_clientes_nuevos` — línea 1117

### [backend/backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql](../../backend/backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql)

Definiciones de función: 6.

- `public.f_private_compensacion_liderazgo_equipo` — línea 4
- `public.f_private_compensacion_liderazgo_seguimiento` — línea 42
- `public.f_post_compensacion_atc_innovacion_registrar` — línea 130
- `public.f_get_compensacion_tiktok_clientes` — línea 186
- `public.f_private_compensacion_tiktok_storage` — línea 220
- `public.f_get_compensacion_jefatura` — línea 308

### [backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql](../../backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql)

Definiciones de función: 7.

- `public.f_private_compensacion_facturacion_concepto_operativo` — línea 3
- `public.f_private_compensacion_facturacion_auditoria_operacion` — línea 9
- `public.f_get_tb_compensacion_incidencia_catalogo` — línea 43
- `public.f_post_tb_compensacion_incidencia` — línea 181
- `public.f_post_compensacion_facturacion_auditoria_guardar` — línea 418
- `public.f_get_compensacion_facturacion_auditoria` — línea 534
- `public.f_post_compensacion_facturacion_auditoria_resolver` — línea 568

### [backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql](../../backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql)

Definiciones de función: 10.

- `public.f_private_compensacion_facturacion_descuento_incidente` — línea 3
- `public.f_post_compensacion_atc_innovacion_registrar` — línea 82
- `public.f_private_compensacion_facturacion_auditoria_vigente` — línea 145
- `public.f_private_compensacion_facturacion_auditoria_detalles` — línea 186
- `public.f_private_compensacion_liquidacion_simular` — línea 207
- `public.f_private_compensacion_mis_bonos_datos` — línea 1203
- `public.f_private_compensacion_dashboard_filtrar` — línea 1355
- `public.f_get_compensacion_mis_bonos_descuentos` — línea 1382
- `public.f_post_compensacion_facturacion_auditoria_reabrir` — línea 1418
- `public.f_get_compensacion_facturacion_auditoria` — línea 1447

### [backend/backend_implementacion/88.compensaciones_pagos_accesos_personales.sql](../../backend/backend_implementacion/88.compensaciones_pagos_accesos_personales.sql)

Definiciones de función: 6.

- `public.f_private_compensacion_pagos_perfil` — línea 2
- `public.f_private_compensacion_pagos_ruta_permitida` — línea 24
- `public.f_private_compensacion_contexto` — línea 35
- `public.f_private_compensacion_mis_bonos_catalogo` — línea 254
- `public.f_private_compensacion_mis_bonos_datos` — línea 331
- `public.f_get_tb_navegacion_x_usuario` — línea 489

### [backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql](../../backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql)

Definiciones de función: 16.

- `public.f_private_compensacion_contexto` — línea 2
- `public.f_private_compensacion_pagos_ruta_permitida` — línea 224
- `public.f_private_compensacion_atencion_contexto` — línea 239
- `public.f_private_compensacion_cliente_nuevo_usuario` — línea 271
- `public.f_post_compensacion_atc_innovacion_registrar` — línea 304
- `public.f_private_compensacion_evento_contexto` — línea 374
- `public.f_get_compensacion_calificacion_operaciones` — línea 425
- `public.f_private_compensacion_tiktok_clientes` — línea 456
- `public.f_private_compensacion_calificacion_propia` — línea 532
- `public.f_post_compensacion_calificacion_publica` — línea 562
- `public.f_get_compensacion_calificaciones` — línea 621
- `public.f_post_tb_compensacion_evento_resolver` — línea 697
- `public.f_get_tb_compensacion_evento_tipo` — línea 1109
- `public.f_private_compensacion_pagos_operacion` — línea 1167
- `public.f_get_compensacion_pagos_operaciones` — línea 1196
- `public.f_post_compensacion_pagos_deteccion` — línea 1215

### [backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql](../../backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql)

Tablas creadas: `public.tb_compensacion_pagos_entrega`

Definiciones de función: 20.

- `public.f_private_compensacion_pagos_periodo_editable` — línea 26
- `public.f_private_compensacion_pagos_fuentes` — línea 36
- `public.f_private_compensacion_pagos_cuadre_fuente` — línea 59
- `public.f_get_compensacion_pagos_control` — línea 74
- `public.f_post_compensacion_pagos_voucher` — línea 114
- `public.f_post_compensacion_pagos_voucher_revisar` — línea 146
- `public.f_private_compensacion_pagos_evento_vigente` — línea 168
- `public.f_private_compensacion_pagos_detalles` — línea 205
- `public.f_post_compensacion_pagos_cuadre` — línea 222
- `public.f_post_compensacion_pagos_perdida` — línea 268
- `public.f_private_compensacion_reglas_colaborador_fecha` — línea 300
- `public.f_private_compensacion_pagos_descuento_incidente` — línea 333
- `public.f_post_tb_compensacion_incidencia_resolver` — línea 414
- `public.f_private_compensacion_pagos_cuadro` — línea 647
- `public.f_post_tb_compensacion_incidencia_descargo` — línea 758
- `public.f_get_compensacion_clientes_nuevos` — línea 851
- `public.f_post_tb_compensacion_evento_resolver` — línea 973
- `public.f_private_compensacion_liquidacion_simular` — línea 1392
- `public.f_private_compensacion_mis_bonos_datos` — línea 2403
- `public.f_private_compensacion_mis_bonos_catalogo` — línea 2561

### [backend/backend_implementacion/91.compensaciones_marketing_accesos_personales.sql](../../backend/backend_implementacion/91.compensaciones_marketing_accesos_personales.sql)

Definiciones de función: 6.

- `public.f_private_compensacion_marketing_perfil` — línea 2
- `public.f_private_compensacion_marketing_ruta_permitida` — línea 26
- `public.f_private_compensacion_contexto` — línea 37
- `public.f_private_compensacion_mis_bonos_catalogo` — línea 270
- `public.f_private_compensacion_mis_bonos_datos` — línea 359
- `public.f_get_tb_navegacion_x_usuario` — línea 518

### [backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql](../../backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql)

Tablas creadas: `public.tb_compensacion_marketing_campana`

Definiciones de función: 17.

- `public.f_private_compensacion_marketing_operacion` — línea 19
- `public.f_get_compensacion_marketing_operaciones` — línea 30
- `public.f_post_compensacion_marketing_campana` — línea 43
- `public.f_private_compensacion_marketing_validar` — línea 71
- `public.f_post_compensacion_marketing_captura` — línea 107
- `public.f_get_compensacion_marketing` — línea 186
- `public.f_private_compensacion_marketing_ruta_permitida` — línea 215
- `public.f_private_compensacion_contexto` — línea 229
- `public.f_private_compensacion_evento_contexto` — línea 461
- `public.f_get_tb_compensacion_evento_tipo` — línea 516
- `public.f_post_compensacion_atc_innovacion_registrar` — línea 576
- `public.f_private_compensacion_cliente_nuevo_usuario` — línea 650
- `public.f_private_compensacion_marketing_cliente_crear` — línea 687
- `public.f_post_compensacion_cliente_nuevo` — línea 718
- `public.f_post_compensacion_tiktok_cliente` — línea 748
- `public.f_patch_compensacion_cliente_nuevo` — línea 786
- `public.f_post_tb_compensacion_evento_resolver` — línea 822

### [backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql](../../backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql)

Definiciones de función: 22.

- `public.f_private_compensacion_marketing_publicacion` — línea 3
- `public.f_private_compensacion_marketing_revisor` — línea 19
- `public.f_private_compensacion_marketing_visible` — línea 45
- `public.f_private_compensacion_marketing_evento_vigente` — línea 54
- `public.f_private_compensacion_marketing_alerta_cubierta` — línea 89
- `public.f_private_compensacion_marketing_confirmar` — línea 101
- `public.f_private_compensacion_marketing_descuentos` — línea 122
- `public.f_private_compensacion_marketing_consolidado` — línea 138
- `public.f_post_compensacion_marketing_revision` — línea 145
- `public.f_private_compensacion_marketing_avisar` — línea 170
- `public.f_private_compensacion_marketing_validar` — línea 191
- `public.f_private_compensacion_marketing_descuento_incidente` — línea 231
- `public.f_post_tb_compensacion_incidencia_resolver` — línea 314
- `public.f_private_compensacion_jefatura_ruta_permitida` — línea 559
- `public.f_private_compensacion_evento_validar_alcance` — línea 574
- `public.f_post_tb_compensacion_evento_resolver` — línea 717
- `public.f_private_compensacion_marketing_captura_base` — línea 1154
- `public.f_post_compensacion_marketing_captura` — línea 1239
- `public.f_get_compensacion_marketing` — línea 1247
- `public.f_private_compensacion_liquidacion_simular` — línea 1281
- `public.f_private_compensacion_mis_bonos_datos` — línea 2302
- `public.f_post_tb_compensacion_incidencia_descargo` — línea 2461

### [backend/backend_implementacion/94.compensaciones_administracion_accesos_dashboard.sql](../../backend/backend_implementacion/94.compensaciones_administracion_accesos_dashboard.sql)

Definiciones de función: 2.

- `public.f_get_compensacion_administracion_panel` — línea 2
- `public.f_get_tb_navegacion_x_usuario` — línea 80

### [backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql](../../backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql)

Definiciones de función: 9.

- `public.f_get_tb_navegacion_x_usuario` — línea 2
- `public.f_private_compensacion_contexto` — línea 111
- `public.f_post_tb_compensacion_asignacion_cambio` — línea 351
- `public.f_post_tb_asistencia_solicitud_resolver` — línea 582
- `public.f_get_tb_asistencia_solicitud` — línea 841
- `public.f_patch_tb_compensacion_colaborador` — línea 962
- `public.f_get_compensacion_personal_catalogos` — línea 1085
- `public.f_get_compensacion_equipo_administracion` — línea 1101
- `public.f_put_compensacion_equipo_liderazgo` — línea 1130

### [backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql](../../backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql)

Definiciones de función: 6.

- `public.f_private_compensacion_administracion_revision` — línea 2
- `public.f_get_compensacion_administracion_revision` — línea 62
- `public.f_post_compensacion_administracion_revision` — línea 69
- `public.f_private_compensacion_contexto` — línea 104
- `public.f_private_compensacion_evento_validar_alcance` — línea 356
- `public.f_post_tb_compensacion_evento_resolver` — línea 506

### [backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql)

Definiciones de función: 18.

- `public.f_private_compensacion_contexto` — línea 2
- `public.f_private_compensacion_administracion_revision` — línea 255
- `public.f_private_compensacion_incidencia_validar_alcance` — línea 318
- `public.f_private_compensacion_atc_descuento_incidente` — línea 427
- `public.f_post_tb_compensacion_incidencia_resolver` — línea 509
- `public.f_private_compensacion_liquidacion_simular` — línea 760
- `public.f_post_tb_compensacion_incidencia_descargo` — línea 1782
- `public.f_post_tb_compensacion_incidencia_enviar` — línea 1878
- `public.f_post_tb_compensacion_incidencia` — línea 1947
- `public.f_private_compensacion_facturacion_auditoria_bloquear` — línea 2191
- `public.f_post_compensacion_facturacion_auditoria_resolver` — línea 2216
- `public.f_get_compensacion_pagos_control` — línea 2286
- `public.f_post_compensacion_pagos_cuadre` — línea 2329
- `public.f_post_compensacion_pagos_voucher_revisar` — línea 2378
- `public.f_private_compensacion_incidencia_revision_admin` — línea 2402
- `public.f_get_compensacion_incidencia_revision_admin` — línea 2454
- `public.f_post_compensacion_incidencia_revision_admin` — línea 2461
- `public.f_post_compensacion_auditoria_revision` — línea 2482

### [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql)

Definiciones de función: 19.

- `public.f_private_compensacion_contexto` — línea 5
- `public.f_private_compensacion_liquidacion_validar_alcance` — línea 270
- `public.f_private_compensacion_liquidacion_decidir` — línea 323
- `public.f_patch_tb_compensacion_liquidacion_reabrir_revision` — línea 509
- `public.f_post_tb_compensacion_cierre_reabrir` — línea 616
- `public.f_post_tb_compensacion_ajuste_decidir` — línea 712
- `public.f_post_tb_compensacion_ajuste_anular` — línea 832
- `public.f_private_compensacion_sueldo_fuente_vigente` — línea 914
- `public.f_private_compensacion_sueldo_version` — línea 971
- `public.f_get_compensacion_sueldo_revision` — línea 978
- `public.f_post_compensacion_sueldo_revision` — línea 1007
- `public.f_private_compensacion_cierre_bloquear` — línea 1028
- `public.f_private_compensacion_cierre_version` — línea 1042
- `public.f_get_tb_compensacion_cierre_prevalidar` — línea 1055
- `public.f_post_compensacion_cierre_versionado` — línea 1061
- `public.f_get_compensacion_cierre_periodos` — línea 1072
- `public.f_post_tb_compensacion_pago` — línea 1082
- `public.f_post_tb_compensacion_pago_reversar` — línea 1270
- `public.f_post_tb_compensacion_ajuste` — línea 1412

### [backend/backend_implementacion/99.compensaciones_captacion_revision.sql](../../backend/backend_implementacion/99.compensaciones_captacion_revision.sql)

Tablas creadas: `public.tb_compensacion_captacion_revision`, `public.tb_compensacion_captacion_nota`

Definiciones de función: 10.

- `public.f_private_compensacion_captacion_fuente` — línea 35
- `public.f_private_compensacion_captacion_huella` — línea 127
- `public.f_private_compensacion_captacion_revision` — línea 139
- `public.f_get_compensacion_captacion_revision` — línea 170
- `public.f_post_compensacion_captacion_nota` — línea 187
- `public.f_post_compensacion_captacion_resolver` — línea 199
- `public.f_private_compensacion_captacion_linea_aprobada` — línea 225
- `public.f_get_compensacion_clientes_nuevos` — línea 239
- `public.f_get_compensacion_tiktok_clientes` — línea 364
- `public.f_private_compensacion_liquidacion_simular` — línea 402

### [backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql)

Definiciones de función: 28.

- `public.f_private_compensacion_captacion_fuente` — línea 4
- `public.f_private_compensacion_captacion_huella` — línea 95
- `public.f_private_compensacion_captacion_fuente_concepto` — línea 111
- `public.f_private_compensacion_captacion_revision` — línea 121
- `public.f_get_compensacion_captacion_revision_concepto` — línea 156
- `public.f_post_compensacion_captacion_resolver_concepto` — línea 176
- `public.f_post_compensacion_captacion_nota_concepto` — línea 205
- `public.f_get_compensacion_captacion_revision` — línea 220
- `public.f_post_compensacion_captacion_nota` — línea 222
- `public.f_post_compensacion_captacion_resolver` — línea 224
- `public.f_get_compensacion_clientes_nuevos` — línea 226
- `public.f_get_compensacion_tiktok_clientes` — línea 344
- `public.f_private_compensacion_captacion_linea_aprobada` — línea 383
- `public.f_private_compensacion_tiktok_detalles` — línea 400
- `public.f_private_compensacion_liquidacion_simular` — línea 422
- `public.f_private_compensacion_referido_coincidencias` — línea 1447
- `public.f_private_compensacion_referido_match` — línea 1464
- `public.f_post_tb_compensacion_referido` — línea 1474
- `public.f_post_compensacion_referido_declaracion` — línea 1577
- `public.f_get_tb_compensacion_referido` — línea 1631
- `public.f_get_compensacion_referido_operacion` — línea 1774
- `public.f_post_tb_compensacion_referido_resolver` — línea 1813
- `public.f_private_compensacion_referido_validar` — línea 1867
- `public.f_post_compensacion_referido_validar` — línea 1922
- `public.f_private_compensacion_atc_trazabilidad_validar` — línea 1962
- `public.f_private_compensacion_referido_confirmar` — línea 2007
- `public.f_private_compensacion_administracion_revision` — línea 2042
- `public.f_post_compensacion_referido_efectivizacion` — línea 2106

### [backend/backend_implementacion/101.compensaciones_nombres_conceptos.sql](../../backend/backend_implementacion/101.compensaciones_nombres_conceptos.sql)

Definiciones de función: 2.

- `public.f_private_compensacion_mis_bonos_catalogo` — línea 10
- `public.f_private_compensacion_mis_bonos_catalogo` — línea 37

### [backend/backend_implementacion/102.compensaciones_llamadas_sin_evidencia_obligatoria.sql](../../backend/backend_implementacion/102.compensaciones_llamadas_sin_evidencia_obligatoria.sql)

Definiciones de función: 2.

- `public.f_post_compensacion_llamada_trazable` — línea 4
- `public.f_private_compensacion_atc_trazabilidad_validar` — línea 19

### [backend/backend_implementacion/103.compensaciones_revision_directa.sql](../../backend/backend_implementacion/103.compensaciones_revision_directa.sql)

Definiciones de función: 3.

- `public.f_post_tb_compensacion_evento_resolver` — línea 5
- `public.f_post_compensacion_administracion_revision` — línea 451
- `public.f_patch_compensacion_calificacion_administrar` — línea 490

### [backend/backend_implementacion/104.compensaciones_tarjetas_archivos_privados.sql](../../backend/backend_implementacion/104.compensaciones_tarjetas_archivos_privados.sql)

Definiciones de función: 5.

- `public.f_private_compensacion_tarjeta_archivo_valido` — línea 9
- `public.f_private_compensacion_tarjeta_storage` — línea 29
- `public.f_post_compensacion_tarjeta_archivo_sustento` — línea 71
- `public.f_private_compensacion_atc_trazabilidad_validar` — línea 132
- `public.f_post_compensacion_tarjeta_archivo_trazable` — línea 178

### [backend/backend_implementacion/105.compensaciones_colaborador_usuario_cuentas.sql](../../backend/backend_implementacion/105.compensaciones_colaborador_usuario_cuentas.sql)

Definiciones de función: 2.

- `public.f_patch_tb_compensacion_colaborador` — línea 5
- `public.f_post_compensacion_colaborador_ficha` — línea 124

### [backend/backend_implementacion/106.compensaciones_colaboradores_resumen.sql](../../backend/backend_implementacion/106.compensaciones_colaboradores_resumen.sql)

Definiciones de función: 1.

- `public.f_get_tb_compensacion_colaborador` — línea 3

### [backend/backend_implementacion/107.compensaciones_periodo_automatico.sql](../../backend/backend_implementacion/107.compensaciones_periodo_automatico.sql)

Definiciones de función: 4.

- `public.f_private_compensacion_periodo_actual_asegurar` — línea 23
- `public.f_get_tb_compensacion_periodo` — línea 46
- `public.f_private_compensacion_mis_bonos_datos` — línea 162
- `public.f_get_compensacion_cierre_periodos` — línea 322

### [backend/backend_implementacion/108.compensaciones_dashboard_tardanza.sql](../../backend/backend_implementacion/108.compensaciones_dashboard_tardanza.sql)

Definiciones de función: 1.

- `public.f_private_compensacion_mis_bonos_datos` — línea 5

### [backend/backend_implementacion/109.compensaciones_equipo_visible_sede.sql](../../backend/backend_implementacion/109.compensaciones_equipo_visible_sede.sql)

Definiciones de función: 1.

- `public.f_private_compensacion_equipo_visible` — línea 6

### [backend/backend_implementacion/110.compensaciones_jefatura_alcance_pdf.sql](../../backend/backend_implementacion/110.compensaciones_jefatura_alcance_pdf.sql)

Definiciones de función: 6.

- `public.f_private_compensacion_jefatura_ruta_permitida` — línea 4
- `public.f_private_compensacion_contexto` — línea 19
- `public.f_get_tb_compensacion_incidencia_catalogo` — línea 307
- `public.f_post_tb_compensacion_incidencia` — línea 446
- `public.f_private_compensacion_incidencia_validar_alcance` — línea 694
- `public.f_get_tb_compensacion_incidencia` — línea 815

### [backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql](../../backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql)

Tablas creadas: `public.tb_compensacion_caza_errores_vinculo`

Definiciones de función: 6.

- `public.f_private_compensacion_jefatura_ruta_permitida` — línea 20
- `public.f_post_compensacion_caza_errores` — línea 101
- `public.f_post_compensacion_caza_errores_enviar` — línea 240
- `public.f_post_compensacion_caza_errores_penalidad_jefe` — línea 291
- `public.f_get_compensacion_caza_errores_consecuencias` — línea 368
- `public.f_get_compensacion_caza_errores_personal` — línea 399

### [backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql](../../backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql)

Definiciones de función: 5.

- `public.f_private_compensacion_caza_errores_sin_evidencia` — línea 6
- `public.f_post_compensacion_caza_errores` — línea 27
- `public.f_post_tb_compensacion_incidencia_enviar` — línea 165
- `public.f_post_tb_compensacion_incidencia_resolver` — línea 236
- `public.f_private_compensacion_incidencia_revision_admin` — línea 488

### [backend/backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql](../../backend/backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql)

Definiciones de función: 5.

- `public.f_private_compensacion_jefatura_ruta_permitida` — línea 37
- `public.f_private_compensacion_contexto` — línea 52
- `public.f_private_compensacion_caza_errores_sin_evidencia` — línea 350
- `public.f_post_compensacion_caza_errores` — línea 371
- `public.f_post_compensacion_caza_errores_enviar` — línea 509

### [backend/backend_implementacion/114.compensaciones_hallazgos_registro_reintento.sql](../../backend/backend_implementacion/114.compensaciones_hallazgos_registro_reintento.sql)

Definiciones de función: 2.

- `public.f_post_compensacion_caza_errores` — línea 5
- `public.f_post_compensacion_caza_errores_enviar` — línea 137

### [backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql](../../backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql)

Tablas creadas: `public.tb_compensacion_calidad_diaria`, `public.tb_compensacion_hallazgo_correccion`

Definiciones de función: 10.

- `public.f_get_compensacion_calidad_diaria` — línea 38
- `public.f_put_compensacion_calidad_diaria` — línea 71
- `public.f_get_compensacion_expediente` — línea 96
- `public.f_put_compensacion_hallazgo_correccion` — línea 144
- `public.f_post_tb_compensacion_incidencia_resolver` — línea 169
- `public.f_private_compensacion_incidencia_revision_admin` — línea 427
- `public.f_post_tb_compensacion_incidencia_descargo` — línea 481
- `public.f_private_compensacion_liderazgo_equipo_seguimiento` — línea 585
- `public.f_private_compensacion_liderazgo_seguimiento` — línea 603
- `public.f_get_compensacion_mis_expedientes` — línea 691

## RPC consumidor → definiciones SQL localizadas

### f_delete_compensacion_atc_safetypay_codigo

Consumidores: [src/features/compensaciones/evidencias/safetypay-registro.service.ts](../../src/features/compensaciones/evidencias/safetypay-registro.service.ts)

- [backend/backend_implementacion/54.compensaciones_safetypay_edicion_pendiente.sql](../../backend/backend_implementacion/54.compensaciones_safetypay_edicion_pendiente.sql) — línea 77

### f_get_compensacion_administracion_panel

Consumidores: [src/features/compensaciones/administracion/admin-dashboard.service.ts](../../src/features/compensaciones/administracion/admin-dashboard.service.ts)

- [backend/backend_implementacion/94.compensaciones_administracion_accesos_dashboard.sql](../../backend/backend_implementacion/94.compensaciones_administracion_accesos_dashboard.sql) — línea 2

### f_get_compensacion_administracion_revision

Consumidores: [src/features/compensaciones/administracion/admin-revision.service.ts](../../src/features/compensaciones/administracion/admin-revision.service.ts)

- [backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql](../../backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql) — línea 62

### f_get_compensacion_atc_bono_seguimiento

Consumidores: [src/features/compensaciones/evidencias/bono-automatico.service.ts](../../src/features/compensaciones/evidencias/bono-automatico.service.ts)

- [backend/backend_implementacion/43.compensaciones_atc_bonos_seguimiento.sql](../../backend/backend_implementacion/43.compensaciones_atc_bonos_seguimiento.sql) — línea 4

### f_get_compensacion_atc_descuentos

Consumidores: [src/features/compensaciones/liquidaciones/descuento-personal-table.tsx](../../src/features/compensaciones/liquidaciones/descuento-personal-table.tsx)

- [backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql](../../backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql) — línea 3

### f_get_compensacion_atc_safetypay_panel

Consumidores: [src/features/compensaciones/evidencias/safetypay-panel.service.ts](../../src/features/compensaciones/evidencias/safetypay-panel.service.ts)

- [backend/backend_implementacion/53.compensaciones_safetypay_panel_sede.sql](../../backend/backend_implementacion/53.compensaciones_safetypay_panel_sede.sql) — línea 89

### f_get_compensacion_atencion_operaciones

Consumidores: [src/features/compensaciones/atenciones/atenciones.service.ts](../../src/features/compensaciones/atenciones/atenciones.service.ts)

- [backend/backend_implementacion/44.compensaciones_atenciones.sql](../../backend/backend_implementacion/44.compensaciones_atenciones.sql) — línea 97
- [backend/backend_implementacion/44.compensaciones_atenciones.sql](../../backend/backend_implementacion/44.compensaciones_atenciones.sql) — línea 125

### f_get_compensacion_atenciones

Consumidores: [src/features/compensaciones/atenciones/atenciones.service.ts](../../src/features/compensaciones/atenciones/atenciones.service.ts)

- [backend/backend_implementacion/44.compensaciones_atenciones.sql](../../backend/backend_implementacion/44.compensaciones_atenciones.sql) — línea 161

### f_get_compensacion_calidad_diaria

Consumidores: [src/features/compensaciones/shared/seguimiento-jefatura.service.ts](../../src/features/compensaciones/shared/seguimiento-jefatura.service.ts)

- [backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql](../../backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql) — línea 38

### f_get_compensacion_calificacion_asesores

Consumidores: [src/features/compensaciones/evidencias/calificacion-publica.service.ts](../../src/features/compensaciones/evidencias/calificacion-publica.service.ts)

- [backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql](../../backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql) — línea 38

### f_get_compensacion_calificacion_operaciones

Consumidores: [src/features/compensaciones/evidencias/calificacion-operaciones.service.ts](../../src/features/compensaciones/evidencias/calificacion-operaciones.service.ts)

- [backend/backend_implementacion/62.compensaciones_calificaciones_operaciones.sql](../../backend/backend_implementacion/62.compensaciones_calificaciones_operaciones.sql) — línea 33
- [backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql](../../backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) — línea 425

### f_get_compensacion_calificacion_propia_contexto

Consumidores: [src/features/compensaciones/evidencias/calificacion-publica.service.ts](../../src/features/compensaciones/evidencias/calificacion-publica.service.ts)

- [backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql](../../backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql) — línea 108

### f_get_compensacion_calificaciones

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 1921
- [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) — línea 349
- [backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql](../../backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) — línea 621

### f_get_compensacion_captacion_revision_concepto

Consumidores: [src/features/compensaciones/atenciones/clientes-nuevos.service.ts](../../src/features/compensaciones/atenciones/clientes-nuevos.service.ts)

- [backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) — línea 156

### f_get_compensacion_caza_errores_consecuencias

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql](../../backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql) — línea 368

### f_get_compensacion_caza_errores_personal

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql](../../backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql) — línea 399

### f_get_compensacion_cierre_periodos

Consumidores: [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 1072
- [backend/backend_implementacion/107.compensaciones_periodo_automatico.sql](../../backend/backend_implementacion/107.compensaciones_periodo_automatico.sql) — línea 322

### f_get_compensacion_cliente_nuevo_validar

Consumidores: [src/features/compensaciones/atenciones/clientes-nuevos.service.ts](../../src/features/compensaciones/atenciones/clientes-nuevos.service.ts)

- [backend/backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql](../../backend/backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql) — línea 34

### f_get_compensacion_clientes_nuevos

Consumidores: [src/features/compensaciones/atenciones/clientes-nuevos.service.ts](../../src/features/compensaciones/atenciones/clientes-nuevos.service.ts)

- [backend/backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql](../../backend/backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql) — línea 80
- [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) — línea 1117
- [backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql](../../backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql) — línea 851
- [backend/backend_implementacion/99.compensaciones_captacion_revision.sql](../../backend/backend_implementacion/99.compensaciones_captacion_revision.sql) — línea 239
- [backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) — línea 226

### f_get_compensacion_colaborador_mes_admin

Consumidores: [src/features/compensaciones/evidencias/bono-automatico.service.ts](../../src/features/compensaciones/evidencias/bono-automatico.service.ts)

- [backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql](../../backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql) — línea 4

### f_get_compensacion_equipo_administracion

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql](../../backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql) — línea 1101

### f_get_compensacion_evento_operaciones

Consumidores: [src/features/compensaciones/evidencias/operacion-trazabilidad.tsx](../../src/features/compensaciones/evidencias/operacion-trazabilidad.tsx)

- [backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql](../../backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql) — línea 41

### f_get_compensacion_evidencia_colaboradores

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 152
- [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) — línea 135

### f_get_compensacion_expediente

Consumidores: [src/features/compensaciones/shared/seguimiento-jefatura.service.ts](../../src/features/compensaciones/shared/seguimiento-jefatura.service.ts)

- [backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql](../../backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql) — línea 96

### f_get_compensacion_facturacion

Consumidores: [src/features/compensaciones/resumen/facturacion-page.tsx](../../src/features/compensaciones/resumen/facturacion-page.tsx)

- [backend/backend_implementacion/66.compensaciones_facturacion.sql](../../backend/backend_implementacion/66.compensaciones_facturacion.sql) — línea 7

### f_get_compensacion_facturacion_auditoria

Consumidores: [src/features/compensaciones/evidencias/facturacion-auditoria.service.ts](../../src/features/compensaciones/evidencias/facturacion-auditoria.service.ts)

- [backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql](../../backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql) — línea 234
- [backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql](../../backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql) — línea 534
- [backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql](../../backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql) — línea 1447

### f_get_compensacion_facturacion_auditoria_contexto

Consumidores: [src/features/compensaciones/evidencias/facturacion-auditoria.service.ts](../../src/features/compensaciones/evidencias/facturacion-auditoria.service.ts)

- [backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql](../../backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql) — línea 41

### f_get_compensacion_incidencia_revision_admin

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) — línea 2454

### f_get_compensacion_innovacion_implementacion

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/77.compensaciones_innovacion_implementacion.sql](../../backend/backend_implementacion/77.compensaciones_innovacion_implementacion.sql) — línea 92

### f_get_compensacion_jefatura

Consumidores: [src/features/compensaciones/resumen/jefatura-page.tsx](../../src/features/compensaciones/resumen/jefatura-page.tsx)

- [backend/backend_implementacion/63.compensaciones_jefatura.sql](../../backend/backend_implementacion/63.compensaciones_jefatura.sql) — línea 52
- [backend/backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql](../../backend/backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql) — línea 308

### f_get_compensacion_liderazgo

Consumidores: [src/features/compensaciones/evidencias/liderazgo.service.ts](../../src/features/compensaciones/evidencias/liderazgo.service.ts)

- [backend/backend_implementacion/29.compensaciones_liderazgo_automatico.sql](../../backend/backend_implementacion/29.compensaciones_liderazgo_automatico.sql) — línea 77

### f_get_compensacion_llamada_contexto

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 1741

### f_get_compensacion_llamadas_contexto

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/37.compensaciones_llamadas_roles.sql](../../backend/backend_implementacion/37.compensaciones_llamadas_roles.sql) — línea 34

### f_get_compensacion_marketing

Consumidores: [src/features/compensaciones/marketing/marketing.service.ts](../../src/features/compensaciones/marketing/marketing.service.ts)

- [backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql](../../backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) — línea 186
- [backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql](../../backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql) — línea 1247

### f_get_compensacion_marketing_operaciones

Consumidores: [src/features/compensaciones/marketing/marketing.service.ts](../../src/features/compensaciones/marketing/marketing.service.ts)

- [backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql](../../backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) — línea 30

### f_get_compensacion_mes_ranking

Consumidores: [src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts](../../src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts)

- [backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql](../../backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql) — línea 273

### f_get_compensacion_meta_sede_revisiones

Consumidores: [src/features/compensaciones/evidencias/meta-sede-revision.service.ts](../../src/features/compensaciones/evidencias/meta-sede-revision.service.ts)

- [backend/backend_implementacion/71.compensaciones_meta_sede_revision.sql](../../backend/backend_implementacion/71.compensaciones_meta_sede_revision.sql) — línea 45

### f_get_compensacion_mis_bonos_descuentos

Consumidores: [src/features/compensaciones/bonos-descuentos/bonos-descuentos.service.ts](../../src/features/compensaciones/bonos-descuentos/bonos-descuentos.service.ts)

- [backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql](../../backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql) — línea 236
- [backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql](../../backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql) — línea 291
- [backend/backend_implementacion/76.compensaciones_dashboard_filtros.sql](../../backend/backend_implementacion/76.compensaciones_dashboard_filtros.sql) — línea 169
- [backend/backend_implementacion/76.compensaciones_dashboard_filtros.sql](../../backend/backend_implementacion/76.compensaciones_dashboard_filtros.sql) — línea 223
- [backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql](../../backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql) — línea 1382

### f_get_compensacion_mis_bonos_descuentos_detalle

Consumidores: [src/features/compensaciones/bonos-descuentos/bonos-descuentos.service.ts](../../src/features/compensaciones/bonos-descuentos/bonos-descuentos.service.ts), [src/features/compensaciones/liquidaciones/descuento-personal-table.tsx](../../src/features/compensaciones/liquidaciones/descuento-personal-table.tsx)

- [backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql](../../backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql) — línea 270
- [backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql](../../backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql) — línea 298
- [backend/backend_implementacion/76.compensaciones_dashboard_filtros.sql](../../backend/backend_implementacion/76.compensaciones_dashboard_filtros.sql) — línea 203
- [backend/backend_implementacion/76.compensaciones_dashboard_filtros.sql](../../backend/backend_implementacion/76.compensaciones_dashboard_filtros.sql) — línea 230

### f_get_compensacion_pagos_control

Consumidores: [src/features/compensaciones/pagos/pagos-control.service.ts](../../src/features/compensaciones/pagos/pagos-control.service.ts)

- [backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql](../../backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql) — línea 74
- [backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) — línea 2286

### f_get_compensacion_pagos_operaciones

Consumidores: [src/features/compensaciones/evidencias/pagos-detecciones.service.ts](../../src/features/compensaciones/evidencias/pagos-detecciones.service.ts)

- [backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql](../../backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) — línea 1196

### f_get_compensacion_pancake_estado

Consumidores: [src/features/compensaciones/pancake-adjudicacion/pancake-fuente-estado.tsx](../../src/features/compensaciones/pancake-adjudicacion/pancake-fuente-estado.tsx)

- [backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql](../../backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql) — línea 358

### f_get_compensacion_personal_catalogos

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql](../../backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql) — línea 1085

### f_get_compensacion_puntualidad

Consumidores: [src/features/compensaciones/evidencias/puntualidad.service.ts](../../src/features/compensaciones/evidencias/puntualidad.service.ts)

- [backend/backend_implementacion/40.compensaciones_puntualidad_automatica.sql](../../backend/backend_implementacion/40.compensaciones_puntualidad_automatica.sql) — línea 5

### f_get_compensacion_referido_contexto

Consumidores: [src/features/compensaciones/evidencias/referidos.service.ts](../../src/features/compensaciones/evidencias/referidos.service.ts)

- [backend/backend_implementacion/38.compensaciones_referidos_operaciones_consulta.sql](../../backend/backend_implementacion/38.compensaciones_referidos_operaciones_consulta.sql) — línea 2
- [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) — línea 819

### f_get_compensacion_referido_efectivizaciones

Consumidores: [src/features/compensaciones/evidencias/referidos.service.ts](../../src/features/compensaciones/evidencias/referidos.service.ts)

- [backend/backend_implementacion/28.compensaciones_referidos_funciones.sql](../../backend/backend_implementacion/28.compensaciones_referidos_funciones.sql) — línea 627

### f_get_compensacion_referido_operacion

Consumidores: [src/features/compensaciones/evidencias/referidos.service.ts](../../src/features/compensaciones/evidencias/referidos.service.ts)

- [backend/backend_implementacion/28.compensaciones_referidos_funciones.sql](../../backend/backend_implementacion/28.compensaciones_referidos_funciones.sql) — línea 535
- [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) — línea 931
- [backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) — línea 1774

### f_get_compensacion_safetypay_operaciones

Consumidores: [src/features/compensaciones/evidencias/safetypay-registro.service.ts](../../src/features/compensaciones/evidencias/safetypay-registro.service.ts)

- [backend/backend_implementacion/48.compensaciones_safetypay_registro_atc.sql](../../backend/backend_implementacion/48.compensaciones_safetypay_registro_atc.sql) — línea 101

### f_get_compensacion_safetypay_registro_contexto

Consumidores: [src/features/compensaciones/evidencias/safetypay-registro.service.ts](../../src/features/compensaciones/evidencias/safetypay-registro.service.ts)

- [backend/backend_implementacion/48.compensaciones_safetypay_registro_atc.sql](../../backend/backend_implementacion/48.compensaciones_safetypay_registro_atc.sql) — línea 52

### f_get_compensacion_sueldo_revision

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 978

### f_get_compensacion_tarjeta_contexto

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 1758
- [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) — línea 643

### f_get_compensacion_tiktok_clientes

Consumidores: [src/features/compensaciones/evidencias/tiktok-clientes.service.ts](../../src/features/compensaciones/evidencias/tiktok-clientes.service.ts)

- [backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql](../../backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql) — línea 138
- [backend/backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql](../../backend/backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql) — línea 186
- [backend/backend_implementacion/99.compensaciones_captacion_revision.sql](../../backend/backend_implementacion/99.compensaciones_captacion_revision.sql) — línea 364
- [backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) — línea 344

### f_get_compensacion_tiktok_cuota

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql](../../backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql) — línea 76

### f_get_compensacion_tiktok_operaciones

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 1036

### f_get_tb_asistencia_carga

Consumidores: [src/features/compensaciones/asistencia/asistencia.service.ts](../../src/features/compensaciones/asistencia/asistencia.service.ts)

- [backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql](../../backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql) — línea 364

### f_get_tb_asistencia_panel

Consumidores: [src/features/compensaciones/asistencia/asistencia.service.ts](../../src/features/compensaciones/asistencia/asistencia.service.ts)

- [backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql](../../backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql) — línea 1260
- [backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql](../../backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql) — línea 382

### f_get_tb_asistencia_solicitud

Consumidores: [src/features/compensaciones/asistencia/asistencia.service.ts](../../src/features/compensaciones/asistencia/asistencia.service.ts)

- [backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql](../../backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql) — línea 88
- [backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql](../../backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql) — línea 649
- [backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql](../../backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql) — línea 841

### f_get_tb_compensacion_acceso

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql) — línea 253

### f_get_tb_compensacion_ajuste

Consumidores: [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

- [backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql](../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql) — línea 1058

### f_get_tb_compensacion_ajuste_catalogo

Consumidores: [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

- [backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql](../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql) — línea 975

### f_get_tb_compensacion_asignacion

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql](../../backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql) — línea 88

### f_get_tb_compensacion_cargo

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts), [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql) — línea 512

### f_get_tb_compensacion_cierre

Consumidores: [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

- [backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql](../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql) — línea 850

### f_get_tb_compensacion_cierre_prevalidar

Consumidores: [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

- [backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql](../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql) — línea 375
- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 1055

### f_get_tb_compensacion_cierre_validar_integridad

Consumidores: [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

- [backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql](../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql) — línea 908

### f_get_tb_compensacion_colaborador_ficha

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql](../../backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql) — línea 765

### f_get_tb_compensacion_concepto

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/22.compensaciones_matriz_funciones.sql](../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql) — línea 768

### f_get_tb_compensacion_cuenta_pago

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql](../../backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql) — línea 392

### f_get_tb_compensacion_evento

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 390
- [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) — línea 155

### f_get_tb_compensacion_evento_tipo

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts), [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 174
- [backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql](../../backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) — línea 1109
- [backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql](../../backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) — línea 516

### f_get_tb_compensacion_exportacion

Consumidores: [src/features/compensaciones/reportes/reportes.service.ts](../../src/features/compensaciones/reportes/reportes.service.ts)

- [backend/backend_implementacion/33.compensaciones_reportes_exportaciones_funciones.sql](../../backend/backend_implementacion/33.compensaciones_reportes_exportaciones_funciones.sql) — línea 681

### f_get_tb_compensacion_incidencia_catalogo

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql](../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql) — línea 152
- [backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql](../../backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql) — línea 884
- [backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql](../../backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql) — línea 43
- [backend/backend_implementacion/110.compensaciones_jefatura_alcance_pdf.sql](../../backend/backend_implementacion/110.compensaciones_jefatura_alcance_pdf.sql) — línea 307

### f_get_tb_compensacion_jornada

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts), [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql) — línea 689

### f_get_tb_compensacion_liquidacion

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql](../../backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql) — línea 1631

### f_get_tb_compensacion_liquidacion_aprobacion

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql](../../backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql) — línea 503

### f_get_tb_compensacion_liquidacion_simular

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql](../../backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql) — línea 1260

### f_get_tb_compensacion_meta_sede

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql](../../backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql) — línea 71

### f_get_tb_compensacion_pago

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql](../../backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql) — línea 869

### f_get_tb_compensacion_penalidad_tipo

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql](../../backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql) — línea 851

### f_get_tb_compensacion_periodo

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts), [src/features/compensaciones/resumen/compensaciones-resumen.service.ts](../../src/features/compensaciones/resumen/compensaciones-resumen.service.ts)

- [backend/backend_implementacion/24.compensaciones_periodos_funciones.sql](../../backend/backend_implementacion/24.compensaciones_periodos_funciones.sql) — línea 91
- [backend/backend_implementacion/107.compensaciones_periodo_automatico.sql](../../backend/backend_implementacion/107.compensaciones_periodo_automatico.sql) — línea 46

### f_get_tb_compensacion_plan

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts), [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/22.compensaciones_matriz_funciones.sql](../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql) — línea 271

### f_get_tb_compensacion_plan_version

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/22.compensaciones_matriz_funciones.sql](../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql) — línea 452

### f_get_tb_compensacion_referido

Consumidores: [src/features/compensaciones/evidencias/referidos.service.ts](../../src/features/compensaciones/evidencias/referidos.service.ts)

- [backend/backend_implementacion/28.compensaciones_referidos_funciones.sql](../../backend/backend_implementacion/28.compensaciones_referidos_funciones.sql) — línea 120
- [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) — línea 667
- [backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) — línea 1631

### f_get_tb_compensacion_regla

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/22.compensaciones_matriz_funciones.sql](../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql) — línea 992

### f_get_tb_compensacion_usuario_acceso

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql) — línea 462

### f_get_tb_compensacion_usuario_elegible

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql) — línea 1103

### f_get_tb_estado

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

Sin definición en los SQL de Compensaciones inventariados: buscar en los SQL operativos/core, wrappers o contrato dinámico.

### f_get_tb_sucursal

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

Sin definición en los SQL de Compensaciones inventariados: buscar en los SQL operativos/core, wrappers o contrato dinámico.

### f_patch_compensacion_atc_safetypay_codigo

Consumidores: [src/features/compensaciones/evidencias/safetypay-registro.service.ts](../../src/features/compensaciones/evidencias/safetypay-registro.service.ts)

- [backend/backend_implementacion/54.compensaciones_safetypay_edicion_pendiente.sql](../../backend/backend_implementacion/54.compensaciones_safetypay_edicion_pendiente.sql) — línea 25

### f_patch_compensacion_atencion_liberar

Consumidores: [src/features/compensaciones/atenciones/atenciones.service.ts](../../src/features/compensaciones/atenciones/atenciones.service.ts)

- [backend/backend_implementacion/44.compensaciones_atenciones.sql](../../backend/backend_implementacion/44.compensaciones_atenciones.sql) — línea 186

### f_patch_compensacion_calificacion_administrar

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/36.compensaciones_calificaciones_administracion.sql](../../backend/backend_implementacion/36.compensaciones_calificaciones_administracion.sql) — línea 3
- [backend/backend_implementacion/103.compensaciones_revision_directa.sql](../../backend/backend_implementacion/103.compensaciones_revision_directa.sql) — línea 490

### f_patch_tb_compensacion_colaborador

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql) — línea 1366
- [backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql](../../backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql) — línea 962
- [backend/backend_implementacion/105.compensaciones_colaborador_usuario_cuentas.sql](../../backend/backend_implementacion/105.compensaciones_colaborador_usuario_cuentas.sql) — línea 5

### f_patch_tb_compensacion_cuenta_pago

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql](../../backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql) — línea 600

### f_patch_tb_compensacion_evento

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 854

### f_patch_tb_compensacion_incidencia

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql](../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql) — línea 741

### f_patch_tb_compensacion_liquidacion_aprobar

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql](../../backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql) — línea 348

### f_patch_tb_compensacion_liquidacion_observar

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql](../../backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql) — línea 362

### f_patch_tb_compensacion_liquidacion_reabrir_revision

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql](../../backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql) — línea 390
- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 509

### f_patch_tb_compensacion_liquidacion_rechazar

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql](../../backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql) — línea 376

### f_patch_tb_compensacion_plan

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/22.compensaciones_matriz_funciones.sql](../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql) — línea 393

### f_patch_tb_compensacion_plan_version

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/22.compensaciones_matriz_funciones.sql](../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql) — línea 597

### f_post_compensacion_administracion_revision

Consumidores: [src/features/compensaciones/administracion/admin-revision.service.ts](../../src/features/compensaciones/administracion/admin-revision.service.ts)

- [backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql](../../backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql) — línea 69
- [backend/backend_implementacion/103.compensaciones_revision_directa.sql](../../backend/backend_implementacion/103.compensaciones_revision_directa.sql) — línea 451

### f_post_compensacion_atc_innovacion_registrar

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/81.compensaciones_atc_innovacion_registro.sql](../../backend/backend_implementacion/81.compensaciones_atc_innovacion_registro.sql) — línea 4
- [backend/backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql](../../backend/backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql) — línea 130
- [backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql](../../backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql) — línea 82
- [backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql](../../backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) — línea 304
- [backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql](../../backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) — línea 576

### f_post_compensacion_atc_sustento

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/78.compensaciones_trazabilidad_atc.sql](../../backend/backend_implementacion/78.compensaciones_trazabilidad_atc.sql) — línea 6

### f_post_compensacion_atencion_trazable

Consumidores: [src/features/compensaciones/atenciones/atenciones.service.ts](../../src/features/compensaciones/atenciones/atenciones.service.ts)

- [backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql](../../backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql) — línea 135

### f_post_compensacion_auditoria_revision

Consumidores: [src/features/compensaciones/evidencias/facturacion-auditoria.service.ts](../../src/features/compensaciones/evidencias/facturacion-auditoria.service.ts)

- [backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) — línea 2482

### f_post_compensacion_calificacion_enlace

Consumidores: [src/features/compensaciones/evidencias/calificacion-publica.service.ts](../../src/features/compensaciones/evidencias/calificacion-publica.service.ts)

- [backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql](../../backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql) — línea 62

### f_post_compensacion_calificacion_operaciones

Consumidores: [src/features/compensaciones/evidencias/calificacion-operaciones.service.ts](../../src/features/compensaciones/evidencias/calificacion-operaciones.service.ts)

- [backend/backend_implementacion/62.compensaciones_calificaciones_operaciones.sql](../../backend/backend_implementacion/62.compensaciones_calificaciones_operaciones.sql) — línea 62

### f_post_compensacion_calificacion_propia

Consumidores: [src/features/compensaciones/evidencias/calificacion-publica.service.ts](../../src/features/compensaciones/evidencias/calificacion-publica.service.ts)

- [backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql](../../backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql) — línea 114

### f_post_compensacion_captacion_nota_concepto

Consumidores: [src/features/compensaciones/atenciones/clientes-nuevos.service.ts](../../src/features/compensaciones/atenciones/clientes-nuevos.service.ts)

- [backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) — línea 205

### f_post_compensacion_captacion_resolver_concepto

Consumidores: [src/features/compensaciones/atenciones/clientes-nuevos.service.ts](../../src/features/compensaciones/atenciones/clientes-nuevos.service.ts)

- [backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) — línea 176

### f_post_compensacion_caza_errores

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql](../../backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql) — línea 101
- [backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql](../../backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql) — línea 27
- [backend/backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql](../../backend/backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql) — línea 371
- [backend/backend_implementacion/114.compensaciones_hallazgos_registro_reintento.sql](../../backend/backend_implementacion/114.compensaciones_hallazgos_registro_reintento.sql) — línea 5

### f_post_compensacion_caza_errores_enviar

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql](../../backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql) — línea 240
- [backend/backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql](../../backend/backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql) — línea 509
- [backend/backend_implementacion/114.compensaciones_hallazgos_registro_reintento.sql](../../backend/backend_implementacion/114.compensaciones_hallazgos_registro_reintento.sql) — línea 137

### f_post_compensacion_caza_errores_penalidad_jefe

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql](../../backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql) — línea 291

### f_post_compensacion_cierre_versionado

Consumidores: [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 1061

### f_post_compensacion_colaborador_ficha

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql) — línea 1607
- [backend/backend_implementacion/105.compensaciones_colaborador_usuario_cuentas.sql](../../backend/backend_implementacion/105.compensaciones_colaborador_usuario_cuentas.sql) — línea 124

### f_post_compensacion_colaborador_mes_validar

Consumidores: [src/features/compensaciones/evidencias/bono-automatico.service.ts](../../src/features/compensaciones/evidencias/bono-automatico.service.ts)

- [backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql](../../backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql) — línea 110

### f_post_compensacion_evento_operacion_vincular

Consumidores: [src/features/compensaciones/evidencias/operacion-trazabilidad.tsx](../../src/features/compensaciones/evidencias/operacion-trazabilidad.tsx)

- [backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql](../../backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql) — línea 74

### f_post_compensacion_facturacion_auditoria_guardar

Consumidores: [src/features/compensaciones/evidencias/facturacion-auditoria.service.ts](../../src/features/compensaciones/evidencias/facturacion-auditoria.service.ts)

- [backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql](../../backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql) — línea 121
- [backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql](../../backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql) — línea 418

### f_post_compensacion_facturacion_auditoria_reabrir

Consumidores: [src/features/compensaciones/evidencias/facturacion-auditoria.service.ts](../../src/features/compensaciones/evidencias/facturacion-auditoria.service.ts)

- [backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql](../../backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql) — línea 1418

### f_post_compensacion_incidencia_revision_admin

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) — línea 2461

### f_post_compensacion_innovacion_implementar

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/77.compensaciones_innovacion_implementacion.sql](../../backend/backend_implementacion/77.compensaciones_innovacion_implementacion.sql) — línea 114

### f_post_compensacion_jefatura_incidencia_personal

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/83.compensaciones_jefatura_registro_personal.sql](../../backend/backend_implementacion/83.compensaciones_jefatura_registro_personal.sql) — línea 3

### f_post_compensacion_llamada_trazable

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/78.compensaciones_trazabilidad_atc.sql](../../backend/backend_implementacion/78.compensaciones_trazabilidad_atc.sql) — línea 65
- [backend/backend_implementacion/102.compensaciones_llamadas_sin_evidencia_obligatoria.sql](../../backend/backend_implementacion/102.compensaciones_llamadas_sin_evidencia_obligatoria.sql) — línea 4

### f_post_compensacion_marketing_campana

Consumidores: [src/features/compensaciones/marketing/marketing.service.ts](../../src/features/compensaciones/marketing/marketing.service.ts)

- [backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql](../../backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) — línea 43

### f_post_compensacion_marketing_revision

Consumidores: [src/features/compensaciones/marketing/marketing.service.ts](../../src/features/compensaciones/marketing/marketing.service.ts)

- [backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql](../../backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql) — línea 145

### f_post_compensacion_mes_adjudicar

Consumidores: [src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts](../../src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts)

- [backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql](../../backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql) — línea 307

### f_post_compensacion_meta_jefatura_resolver

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 1597

### f_post_compensacion_meta_sede_revision

Consumidores: [src/features/compensaciones/evidencias/meta-sede-revision.service.ts](../../src/features/compensaciones/evidencias/meta-sede-revision.service.ts)

- [backend/backend_implementacion/71.compensaciones_meta_sede_revision.sql](../../backend/backend_implementacion/71.compensaciones_meta_sede_revision.sql) — línea 3

### f_post_compensacion_pagos_cuadre

Consumidores: [src/features/compensaciones/pagos/pagos-control.service.ts](../../src/features/compensaciones/pagos/pagos-control.service.ts)

- [backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql](../../backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql) — línea 222
- [backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) — línea 2329

### f_post_compensacion_pagos_deteccion

Consumidores: [src/features/compensaciones/evidencias/pagos-detecciones.service.ts](../../src/features/compensaciones/evidencias/pagos-detecciones.service.ts)

- [backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql](../../backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) — línea 1215

### f_post_compensacion_pagos_perdida

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql](../../backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql) — línea 268

### f_post_compensacion_pagos_voucher

Consumidores: [src/features/compensaciones/pagos/pagos-control.service.ts](../../src/features/compensaciones/pagos/pagos-control.service.ts)

- [backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql](../../backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql) — línea 114

### f_post_compensacion_pagos_voucher_revisar

Consumidores: [src/features/compensaciones/pagos/pagos-control.service.ts](../../src/features/compensaciones/pagos/pagos-control.service.ts)

- [backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql](../../backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql) — línea 146
- [backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) — línea 2378

### f_post_compensacion_pancake_certificar

Consumidores: [src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts](../../src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts)

- [backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql](../../backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql) — línea 255

### f_post_compensacion_pancake_configurar

Consumidores: [src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts](../../src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts)

- [backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql](../../backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql) — línea 77

### f_post_compensacion_pancake_importar

Consumidores: [src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts](../../src/features/compensaciones/pancake-adjudicacion/pancake-adjudicacion.service.ts)

- [backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql](../../backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql) — línea 157

### f_post_compensacion_referido_efectivizacion

Consumidores: [src/features/compensaciones/evidencias/referidos.service.ts](../../src/features/compensaciones/evidencias/referidos.service.ts)

- [backend/backend_implementacion/28.compensaciones_referidos_funciones.sql](../../backend/backend_implementacion/28.compensaciones_referidos_funciones.sql) — línea 566
- [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) — línea 835
- [backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) — línea 2106

### f_post_compensacion_referido_efectivizacion_resolver

Consumidores: [src/features/compensaciones/evidencias/referidos.service.ts](../../src/features/compensaciones/evidencias/referidos.service.ts)

- [backend/backend_implementacion/28.compensaciones_referidos_funciones.sql](../../backend/backend_implementacion/28.compensaciones_referidos_funciones.sql) — línea 613

### f_post_compensacion_referido_revertir

Consumidores: [src/features/compensaciones/evidencias/referidos.service.ts](../../src/features/compensaciones/evidencias/referidos.service.ts)

- [backend/backend_implementacion/39.compensaciones_referidos_reversion.sql](../../backend/backend_implementacion/39.compensaciones_referidos_reversion.sql) — línea 3

### f_post_compensacion_referido_validar

Consumidores: [src/features/compensaciones/evidencias/referidos.service.ts](../../src/features/compensaciones/evidencias/referidos.service.ts)

- [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) — línea 964
- [backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) — línea 1922

### f_post_compensacion_sueldo_revision

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 1007

### f_post_compensacion_tarjeta_archivo_trazable

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/104.compensaciones_tarjetas_archivos_privados.sql](../../backend/backend_implementacion/104.compensaciones_tarjetas_archivos_privados.sql) — línea 178

### f_post_compensacion_tarjeta_trazable

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/78.compensaciones_trazabilidad_atc.sql](../../backend/backend_implementacion/78.compensaciones_trazabilidad_atc.sql) — línea 79

### f_post_compensacion_tiktok_cliente

Consumidores: [src/features/compensaciones/evidencias/tiktok-clientes.service.ts](../../src/features/compensaciones/evidencias/tiktok-clientes.service.ts)

- [backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql](../../backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql) — línea 104
- [backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql](../../backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) — línea 748

### f_post_compensacion_tiktok_cuota_resolver

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql](../../backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql) — línea 94

### f_post_tb_asistencia_carga

Consumidores: [src/features/compensaciones/asistencia/asistencia.service.ts](../../src/features/compensaciones/asistencia/asistencia.service.ts)

- [backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql](../../backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql) — línea 429

### f_post_tb_asistencia_carga_confirmar

Consumidores: [src/features/compensaciones/asistencia/asistencia.service.ts](../../src/features/compensaciones/asistencia/asistencia.service.ts)

- [backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql](../../backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql) — línea 957

### f_post_tb_asistencia_carga_validar

Consumidores: [src/features/compensaciones/asistencia/asistencia.service.ts](../../src/features/compensaciones/asistencia/asistencia.service.ts)

- [backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql](../../backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql) — línea 539

### f_post_tb_asistencia_solicitud

Consumidores: [src/features/compensaciones/asistencia/asistencia.service.ts](../../src/features/compensaciones/asistencia/asistencia.service.ts)

- [backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql](../../backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql) — línea 222

### f_post_tb_asistencia_solicitud_resolver

Consumidores: [src/features/compensaciones/asistencia/asistencia.service.ts](../../src/features/compensaciones/asistencia/asistencia.service.ts)

- [backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql](../../backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql) — línea 347
- [backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql](../../backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql) — línea 1423
- [backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql](../../backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql) — línea 582

### f_post_tb_compensacion_ajuste

Consumidores: [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

- [backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql](../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql) — línea 1135
- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 1412

### f_post_tb_compensacion_ajuste_anular

Consumidores: [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

- [backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql](../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql) — línea 1376
- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 832

### f_post_tb_compensacion_ajuste_decidir

Consumidores: [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

- [backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql](../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql) — línea 1253
- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 712

### f_post_tb_compensacion_asignacion_cambio

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql](../../backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql) — línea 155
- [backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql](../../backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql) — línea 351

### f_post_tb_compensacion_cierre_reabrir

Consumidores: [src/features/compensaciones/cierres/cierres.service.ts](../../src/features/compensaciones/cierres/cierres.service.ts)

- [backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql](../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql) — línea 748
- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 616

### f_post_tb_compensacion_colaborador

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql) — línea 1213

### f_post_tb_compensacion_cuenta_pago

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts)

- [backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql](../../backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql) — línea 482

### f_post_tb_compensacion_evento

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 640
- [backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) — línea 426

### f_post_tb_compensacion_evento_anular

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 1681

### f_post_tb_compensacion_evento_enviar

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 1103

### f_post_tb_compensacion_evento_observar

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 1624

### f_post_tb_compensacion_evento_resolver

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 1200
- [backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql](../../backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) — línea 697
- [backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql](../../backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql) — línea 973
- [backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql](../../backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) — línea 822
- [backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql](../../backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql) — línea 717
- [backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql](../../backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql) — línea 506
- [backend/backend_implementacion/103.compensaciones_revision_directa.sql](../../backend/backend_implementacion/103.compensaciones_revision_directa.sql) — línea 5

### f_post_tb_compensacion_exportacion

Consumidores: [src/features/compensaciones/reportes/reportes.service.ts](../../src/features/compensaciones/reportes/reportes.service.ts)

- [backend/backend_implementacion/33.compensaciones_reportes_exportaciones_funciones.sql](../../backend/backend_implementacion/33.compensaciones_reportes_exportaciones_funciones.sql) — línea 555

### f_post_tb_compensacion_incidencia

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql](../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql) — línea 491
- [backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql](../../backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql) — línea 1220
- [backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql](../../backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql) — línea 181
- [backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) — línea 1947
- [backend/backend_implementacion/110.compensaciones_jefatura_alcance_pdf.sql](../../backend/backend_implementacion/110.compensaciones_jefatura_alcance_pdf.sql) — línea 446

### f_post_tb_compensacion_incidencia_anular

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql](../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql) — línea 1218

### f_post_tb_compensacion_incidencia_descargo

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts), [src/features/compensaciones/pagos/pagos-control.service.ts](../../src/features/compensaciones/pagos/pagos-control.service.ts)

- [backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql](../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql) — línea 870
- [backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql](../../backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql) — línea 758
- [backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql](../../backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql) — línea 2461
- [backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) — línea 1782
- [backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql](../../backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql) — línea 481

### f_post_tb_compensacion_incidencia_enviar

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql](../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql) — línea 799
- [backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) — línea 1878
- [backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql](../../backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql) — línea 165

### f_post_tb_compensacion_incidencia_observar

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql](../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql) — línea 1166

### f_post_tb_compensacion_incidencia_resolver

Consumidores: [src/features/compensaciones/incidencias/incidencias.service.ts](../../src/features/compensaciones/incidencias/incidencias.service.ts)

- [backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql](../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql) — línea 964
- [backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql](../../backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql) — línea 414
- [backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql](../../backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql) — línea 314
- [backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) — línea 509
- [backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql](../../backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql) — línea 236
- [backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql](../../backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql) — línea 169

### f_post_tb_compensacion_liquidacion_calcular

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql](../../backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql) — línea 1296

### f_post_tb_compensacion_liquidacion_calcular_lote

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql](../../backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql) — línea 1509

### f_post_tb_compensacion_pago

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql](../../backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql) — línea 555
- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 1082

### f_post_tb_compensacion_pago_reversar

Consumidores: [src/features/compensaciones/liquidaciones/liquidaciones.service.ts](../../src/features/compensaciones/liquidaciones/liquidaciones.service.ts)

- [backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql](../../backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql) — línea 736
- [backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) — línea 1270

### f_post_tb_compensacion_plan

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/22.compensaciones_matriz_funciones.sql](../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql) — línea 335

### f_post_tb_compensacion_plan_version

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/22.compensaciones_matriz_funciones.sql](../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql) — línea 522

### f_post_tb_compensacion_plan_version_publicar

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/22.compensaciones_matriz_funciones.sql](../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql) — línea 669

### f_post_tb_compensacion_referido_resolver

Consumidores: [src/features/compensaciones/evidencias/referidos.service.ts](../../src/features/compensaciones/evidencias/referidos.service.ts)

- [backend/backend_implementacion/28.compensaciones_referidos_funciones.sql](../../backend/backend_implementacion/28.compensaciones_referidos_funciones.sql) — línea 387
- [backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) — línea 1813

### f_put_compensacion_calidad_diaria

Consumidores: [src/features/compensaciones/shared/seguimiento-jefatura.service.ts](../../src/features/compensaciones/shared/seguimiento-jefatura.service.ts)

- [backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql](../../backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql) — línea 71

### f_put_compensacion_calificacion_validez

Consumidores: [src/features/compensaciones/evidencias/evidencias.service.ts](../../src/features/compensaciones/evidencias/evidencias.service.ts)

- [backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) — línea 1900

### f_put_compensacion_equipo_liderazgo

Consumidores: [src/features/compensaciones/colaboradores/colaboradores.service.ts](../../src/features/compensaciones/colaboradores/colaboradores.service.ts), [src/features/compensaciones/evidencias/liderazgo.service.ts](../../src/features/compensaciones/evidencias/liderazgo.service.ts)

- [backend/backend_implementacion/29.compensaciones_liderazgo_automatico.sql](../../backend/backend_implementacion/29.compensaciones_liderazgo_automatico.sql) — línea 107
- [backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql](../../backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql) — línea 1130

### f_put_compensacion_hallazgo_correccion

Consumidores: [src/features/compensaciones/shared/seguimiento-jefatura.service.ts](../../src/features/compensaciones/shared/seguimiento-jefatura.service.ts)

- [backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql](../../backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql) — línea 144

### f_put_tb_compensacion_acceso

Consumidores: [src/features/compensaciones/configuracion/configuracion.service.ts](../../src/features/compensaciones/configuracion/configuracion.service.ts)

- [backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql](../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql) — línea 311

## Definiciones SQL repetidas

No borrar duplicados automáticamente: pueden ser sobrecargas y reemplazos deliberados.

- `f_get_compensacion_atencion_operaciones`: 44.compensaciones_atenciones.sql:97; 44.compensaciones_atenciones.sql:125
- `f_get_compensacion_calificacion_operaciones`: 62.compensaciones_calificaciones_operaciones.sql:33; 89.compensaciones_pagos_actividad_detecciones.sql:425
- `f_get_compensacion_calificaciones`: 27.compensaciones_evidencias_funciones.sql:1921; 84.compensaciones_jefatura_supervision_comercial.sql:349; 89.compensaciones_pagos_actividad_detecciones.sql:621
- `f_get_compensacion_captacion_revision`: 99.compensaciones_captacion_revision.sql:170; 100.compensaciones_captaciones_conceptos_referidos.sql:220
- `f_get_compensacion_cierre_periodos`: 98.compensaciones_administracion_sueldos_cierre.sql:1072; 107.compensaciones_periodo_automatico.sql:322
- `f_get_compensacion_clientes_nuevos`: 55.compensaciones_clientes_nuevos_atc.sql:80; 84.compensaciones_jefatura_supervision_comercial.sql:1117; 90.compensaciones_pagos_control_consolidacion.sql:851; 99.compensaciones_captacion_revision.sql:239; 100.compensaciones_captaciones_conceptos_referidos.sql:226
- `f_get_compensacion_evidencia_colaboradores`: 27.compensaciones_evidencias_funciones.sql:152; 84.compensaciones_jefatura_supervision_comercial.sql:135
- `f_get_compensacion_facturacion_auditoria`: 67.compensaciones_facturacion_auditoria.sql:234; 86.compensaciones_facturacion_auditoria_operativa.sql:534; 87.compensaciones_facturacion_bonos_consolidacion.sql:1447
- `f_get_compensacion_jefatura`: 63.compensaciones_jefatura.sql:52; 85.compensaciones_jefatura_bonos_propios.sql:308
- `f_get_compensacion_marketing`: 92.compensaciones_marketing_campanas_capturas.sql:186; 93.compensaciones_marketing_economia_revision.sql:1247
- `f_get_compensacion_mis_bonos_descuentos`: 59.compensaciones_mis_bonos_descuentos.sql:236; 59.compensaciones_mis_bonos_descuentos.sql:291; 76.compensaciones_dashboard_filtros.sql:169; 76.compensaciones_dashboard_filtros.sql:223; 87.compensaciones_facturacion_bonos_consolidacion.sql:1382
- `f_get_compensacion_mis_bonos_descuentos_detalle`: 59.compensaciones_mis_bonos_descuentos.sql:270; 59.compensaciones_mis_bonos_descuentos.sql:298; 76.compensaciones_dashboard_filtros.sql:203; 76.compensaciones_dashboard_filtros.sql:230
- `f_get_compensacion_pagos_control`: 90.compensaciones_pagos_control_consolidacion.sql:74; 97.compensaciones_administracion_incidencias_auditoria.sql:2286
- `f_get_compensacion_referido_contexto`: 38.compensaciones_referidos_operaciones_consulta.sql:2; 84.compensaciones_jefatura_supervision_comercial.sql:819
- `f_get_compensacion_referido_operacion`: 28.compensaciones_referidos_funciones.sql:535; 84.compensaciones_jefatura_supervision_comercial.sql:931; 100.compensaciones_captaciones_conceptos_referidos.sql:1774
- `f_get_compensacion_referido_operaciones`: 38.compensaciones_referidos_operaciones_consulta.sql:19; 84.compensaciones_jefatura_supervision_comercial.sql:885
- `f_get_compensacion_tarjeta_contexto`: 27.compensaciones_evidencias_funciones.sql:1758; 84.compensaciones_jefatura_supervision_comercial.sql:643
- `f_get_compensacion_tiktok_clientes`: 58.compensaciones_tiktok_clientes_seguimiento.sql:138; 85.compensaciones_jefatura_bonos_propios.sql:186; 99.compensaciones_captacion_revision.sql:364; 100.compensaciones_captaciones_conceptos_referidos.sql:344
- `f_get_tb_asistencia_jornada`: 25.compensaciones_asistencia_importacion_funciones.sql:1046; 82.compensaciones_jefatura_equipo.sql:254
- `f_get_tb_asistencia_marcacion`: 25.compensaciones_asistencia_importacion_funciones.sql:840; 82.compensaciones_jefatura_equipo.sql:473
- `f_get_tb_asistencia_panel`: 25.compensaciones_asistencia_importacion_funciones.sql:1260; 82.compensaciones_jefatura_equipo.sql:382
- `f_get_tb_asistencia_solicitud`: 26.compensaciones_asistencia_correcciones_funciones.sql:88; 82.compensaciones_jefatura_equipo.sql:649; 95.compensaciones_administracion_personal_reglas.sql:841
- `f_get_tb_compensacion_cierre_prevalidar`: 32.compensaciones_cierres_ajustes_funciones.sql:375; 98.compensaciones_administracion_sueldos_cierre.sql:1055
- `f_get_tb_compensacion_colaborador`: 20.compensaciones_seguridad_personal_funciones.sql:886; 82.compensaciones_jefatura_equipo.sql:39; 106.compensaciones_colaboradores_resumen.sql:3
- `f_get_tb_compensacion_evento`: 27.compensaciones_evidencias_funciones.sql:390; 84.compensaciones_jefatura_supervision_comercial.sql:155
- `f_get_tb_compensacion_evento_tipo`: 27.compensaciones_evidencias_funciones.sql:174; 89.compensaciones_pagos_actividad_detecciones.sql:1109; 92.compensaciones_marketing_campanas_capturas.sql:516
- `f_get_tb_compensacion_incidencia`: 29.compensaciones_incidencias_funciones.sql:288; 82.compensaciones_jefatura_equipo.sql:1020; 110.compensaciones_jefatura_alcance_pdf.sql:815
- `f_get_tb_compensacion_incidencia_catalogo`: 29.compensaciones_incidencias_funciones.sql:152; 82.compensaciones_jefatura_equipo.sql:884; 86.compensaciones_facturacion_auditoria_operativa.sql:43; 110.compensaciones_jefatura_alcance_pdf.sql:307
- `f_get_tb_compensacion_periodo`: 24.compensaciones_periodos_funciones.sql:91; 107.compensaciones_periodo_automatico.sql:46
- `f_get_tb_compensacion_referido`: 28.compensaciones_referidos_funciones.sql:120; 84.compensaciones_jefatura_supervision_comercial.sql:667; 100.compensaciones_captaciones_conceptos_referidos.sql:1631
- `f_get_tb_navegacion_x_usuario`: 41.compensaciones_menu_permisos_alineacion.sql:468; 73.compensaciones_atc_navegacion_consolidada.sql:275; 88.compensaciones_pagos_accesos_personales.sql:489; 91.compensaciones_marketing_accesos_personales.sql:518; 94.compensaciones_administracion_accesos_dashboard.sql:80; 95.compensaciones_administracion_personal_reglas.sql:2
- `f_patch_compensacion_calificacion_administrar`: 36.compensaciones_calificaciones_administracion.sql:3; 103.compensaciones_revision_directa.sql:490
- `f_patch_compensacion_cliente_nuevo`: 56.compensaciones_cliente_nuevo_edicion.sql:2; 92.compensaciones_marketing_campanas_capturas.sql:786
- `f_patch_tb_compensacion_colaborador`: 20.compensaciones_seguridad_personal_funciones.sql:1366; 95.compensaciones_administracion_personal_reglas.sql:962; 105.compensaciones_colaborador_usuario_cuentas.sql:5
- `f_patch_tb_compensacion_liquidacion_reabrir_revision`: 31.compensaciones_aprobaciones_pagos_funciones.sql:390; 98.compensaciones_administracion_sueldos_cierre.sql:509
- `f_post_compensacion_administracion_revision`: 96.compensaciones_administracion_registros_revision.sql:69; 103.compensaciones_revision_directa.sql:451
- `f_post_compensacion_atc_innovacion_registrar`: 81.compensaciones_atc_innovacion_registro.sql:4; 85.compensaciones_jefatura_bonos_propios.sql:130; 87.compensaciones_facturacion_bonos_consolidacion.sql:82; 89.compensaciones_pagos_actividad_detecciones.sql:304; 92.compensaciones_marketing_campanas_capturas.sql:576
- `f_post_compensacion_calificacion_publica`: 35.compensaciones_calificaciones_publicas.sql:169; 89.compensaciones_pagos_actividad_detecciones.sql:562
- `f_post_compensacion_captacion_nota`: 99.compensaciones_captacion_revision.sql:187; 100.compensaciones_captaciones_conceptos_referidos.sql:222
- `f_post_compensacion_captacion_resolver`: 99.compensaciones_captacion_revision.sql:199; 100.compensaciones_captaciones_conceptos_referidos.sql:224
- `f_post_compensacion_caza_errores`: 111.compensaciones_jefatura_caza_errores.sql:101; 112.compensaciones_caza_errores_sin_evidencia.sql:27; 113.compensaciones_hallazgos_rutas_directas.sql:371; 114.compensaciones_hallazgos_registro_reintento.sql:5
- `f_post_compensacion_caza_errores_enviar`: 111.compensaciones_jefatura_caza_errores.sql:240; 113.compensaciones_hallazgos_rutas_directas.sql:509; 114.compensaciones_hallazgos_registro_reintento.sql:137
- `f_post_compensacion_cliente_nuevo`: 55.compensaciones_clientes_nuevos_atc.sql:54; 92.compensaciones_marketing_campanas_capturas.sql:718
- `f_post_compensacion_colaborador_ficha`: 20.compensaciones_seguridad_personal_funciones.sql:1607; 105.compensaciones_colaborador_usuario_cuentas.sql:124
- `f_post_compensacion_facturacion_auditoria_guardar`: 67.compensaciones_facturacion_auditoria.sql:121; 86.compensaciones_facturacion_auditoria_operativa.sql:418
- `f_post_compensacion_facturacion_auditoria_resolver`: 67.compensaciones_facturacion_auditoria.sql:263; 86.compensaciones_facturacion_auditoria_operativa.sql:568; 97.compensaciones_administracion_incidencias_auditoria.sql:2216
- `f_post_compensacion_llamada_trazable`: 78.compensaciones_trazabilidad_atc.sql:65; 102.compensaciones_llamadas_sin_evidencia_obligatoria.sql:4
- `f_post_compensacion_marketing_captura`: 92.compensaciones_marketing_campanas_capturas.sql:107; 93.compensaciones_marketing_economia_revision.sql:1239
- `f_post_compensacion_pagos_cuadre`: 90.compensaciones_pagos_control_consolidacion.sql:222; 97.compensaciones_administracion_incidencias_auditoria.sql:2329
- `f_post_compensacion_pagos_voucher_revisar`: 90.compensaciones_pagos_control_consolidacion.sql:146; 97.compensaciones_administracion_incidencias_auditoria.sql:2378
- `f_post_compensacion_referido_declaracion`: 38.compensaciones_referidos_operaciones_consulta.sql:68; 100.compensaciones_captaciones_conceptos_referidos.sql:1577
- `f_post_compensacion_referido_efectivizacion`: 28.compensaciones_referidos_funciones.sql:566; 84.compensaciones_jefatura_supervision_comercial.sql:835; 100.compensaciones_captaciones_conceptos_referidos.sql:2106
- `f_post_compensacion_referido_validar`: 84.compensaciones_jefatura_supervision_comercial.sql:964; 100.compensaciones_captaciones_conceptos_referidos.sql:1922
- `f_post_compensacion_tiktok_cliente`: 58.compensaciones_tiktok_clientes_seguimiento.sql:104; 92.compensaciones_marketing_campanas_capturas.sql:748
- `f_post_tb_asistencia_solicitud_resolver`: 26.compensaciones_asistencia_correcciones_funciones.sql:347; 82.compensaciones_jefatura_equipo.sql:1423; 95.compensaciones_administracion_personal_reglas.sql:582
- `f_post_tb_compensacion_ajuste`: 32.compensaciones_cierres_ajustes_funciones.sql:1135; 98.compensaciones_administracion_sueldos_cierre.sql:1412
- `f_post_tb_compensacion_ajuste_anular`: 32.compensaciones_cierres_ajustes_funciones.sql:1376; 98.compensaciones_administracion_sueldos_cierre.sql:832
- `f_post_tb_compensacion_ajuste_decidir`: 32.compensaciones_cierres_ajustes_funciones.sql:1253; 98.compensaciones_administracion_sueldos_cierre.sql:712
- `f_post_tb_compensacion_asignacion_cambio`: 21.compensaciones_asignaciones_cuentas_funciones.sql:155; 95.compensaciones_administracion_personal_reglas.sql:351
- `f_post_tb_compensacion_cierre_reabrir`: 32.compensaciones_cierres_ajustes_funciones.sql:748; 98.compensaciones_administracion_sueldos_cierre.sql:616
- `f_post_tb_compensacion_evento`: 27.compensaciones_evidencias_funciones.sql:640; 84.compensaciones_jefatura_supervision_comercial.sql:426
- `f_post_tb_compensacion_evento_resolver`: 27.compensaciones_evidencias_funciones.sql:1200; 89.compensaciones_pagos_actividad_detecciones.sql:697; 90.compensaciones_pagos_control_consolidacion.sql:973; 92.compensaciones_marketing_campanas_capturas.sql:822; 93.compensaciones_marketing_economia_revision.sql:717; 96.compensaciones_administracion_registros_revision.sql:506; 103.compensaciones_revision_directa.sql:5
- `f_post_tb_compensacion_incidencia`: 29.compensaciones_incidencias_funciones.sql:491; 82.compensaciones_jefatura_equipo.sql:1220; 86.compensaciones_facturacion_auditoria_operativa.sql:181; 97.compensaciones_administracion_incidencias_auditoria.sql:1947; 110.compensaciones_jefatura_alcance_pdf.sql:446
- `f_post_tb_compensacion_incidencia_descargo`: 29.compensaciones_incidencias_funciones.sql:870; 90.compensaciones_pagos_control_consolidacion.sql:758; 93.compensaciones_marketing_economia_revision.sql:2461; 97.compensaciones_administracion_incidencias_auditoria.sql:1782; 115.compensaciones_jefatura_seguimiento_expediente.sql:481
- `f_post_tb_compensacion_incidencia_enviar`: 29.compensaciones_incidencias_funciones.sql:799; 97.compensaciones_administracion_incidencias_auditoria.sql:1878; 112.compensaciones_caza_errores_sin_evidencia.sql:165
- `f_post_tb_compensacion_incidencia_resolver`: 29.compensaciones_incidencias_funciones.sql:964; 90.compensaciones_pagos_control_consolidacion.sql:414; 93.compensaciones_marketing_economia_revision.sql:314; 97.compensaciones_administracion_incidencias_auditoria.sql:509; 112.compensaciones_caza_errores_sin_evidencia.sql:236; 115.compensaciones_jefatura_seguimiento_expediente.sql:169
- `f_post_tb_compensacion_pago`: 31.compensaciones_aprobaciones_pagos_funciones.sql:555; 98.compensaciones_administracion_sueldos_cierre.sql:1082
- `f_post_tb_compensacion_pago_reversar`: 31.compensaciones_aprobaciones_pagos_funciones.sql:736; 98.compensaciones_administracion_sueldos_cierre.sql:1270
- `f_post_tb_compensacion_referido`: 28.compensaciones_referidos_funciones.sql:275; 100.compensaciones_captaciones_conceptos_referidos.sql:1474
- `f_post_tb_compensacion_referido_resolver`: 28.compensaciones_referidos_funciones.sql:387; 100.compensaciones_captaciones_conceptos_referidos.sql:1813
- `f_private_asistencia_validar_colaborador`: 26.compensaciones_asistencia_correcciones_funciones.sql:20; 82.compensaciones_jefatura_equipo.sql:586
- `f_private_compensacion_administracion_revision`: 96.compensaciones_administracion_registros_revision.sql:2; 97.compensaciones_administracion_incidencias_auditoria.sql:255; 100.compensaciones_captaciones_conceptos_referidos.sql:2042
- `f_private_compensacion_atc_ruta_permitida`: 73.compensaciones_atc_navegacion_consolidada.sql:23; 80.compensaciones_atc_tiktok_opcion.sql:16
- `f_private_compensacion_atc_safetypay_filas`: 53.compensaciones_safetypay_panel_sede.sql:38; 84.compensaciones_jefatura_supervision_comercial.sql:1065
- `f_private_compensacion_atc_trazabilidad_validar`: 52.compensaciones_atc_conceptos_trazabilidad.sql:112; 78.compensaciones_trazabilidad_atc.sql:93; 100.compensaciones_captaciones_conceptos_referidos.sql:1962; 102.compensaciones_llamadas_sin_evidencia_obligatoria.sql:19; 104.compensaciones_tarjetas_archivos_privados.sql:132
- `f_private_compensacion_atencion_contexto`: 44.compensaciones_atenciones.sql:27; 89.compensaciones_pagos_actividad_detecciones.sql:239
- `f_private_compensacion_atencion_safetypay_insertar`: 47.compensaciones_atenciones_safetypay_auto.sql:4; 84.compensaciones_jefatura_supervision_comercial.sql:1002
- `f_private_compensacion_calificacion_propia`: 35.compensaciones_calificaciones_publicas.sql:87; 73.compensaciones_atc_navegacion_consolidada.sql:248; 89.compensaciones_pagos_actividad_detecciones.sql:532
- `f_private_compensacion_captacion_fuente`: 99.compensaciones_captacion_revision.sql:35; 100.compensaciones_captaciones_conceptos_referidos.sql:4
- `f_private_compensacion_captacion_huella`: 99.compensaciones_captacion_revision.sql:127; 100.compensaciones_captaciones_conceptos_referidos.sql:95
- `f_private_compensacion_captacion_linea_aprobada`: 99.compensaciones_captacion_revision.sql:225; 100.compensaciones_captaciones_conceptos_referidos.sql:383
- `f_private_compensacion_captacion_revision`: 99.compensaciones_captacion_revision.sql:139; 100.compensaciones_captaciones_conceptos_referidos.sql:121
- `f_private_compensacion_caza_errores_sin_evidencia`: 112.compensaciones_caza_errores_sin_evidencia.sql:6; 113.compensaciones_hallazgos_rutas_directas.sql:350
- `f_private_compensacion_cliente_nuevo_usuario`: 55.compensaciones_clientes_nuevos_atc.sql:4; 89.compensaciones_pagos_actividad_detecciones.sql:271; 92.compensaciones_marketing_campanas_capturas.sql:650
- `f_private_compensacion_contexto`: 20.compensaciones_seguridad_personal_funciones.sql:17; 73.compensaciones_atc_navegacion_consolidada.sql:35; 88.compensaciones_pagos_accesos_personales.sql:35; 89.compensaciones_pagos_actividad_detecciones.sql:2; 91.compensaciones_marketing_accesos_personales.sql:37; 92.compensaciones_marketing_campanas_capturas.sql:229; 95.compensaciones_administracion_personal_reglas.sql:111; 96.compensaciones_administracion_registros_revision.sql:104; 97.compensaciones_administracion_incidencias_auditoria.sql:2; 98.compensaciones_administracion_sueldos_cierre.sql:5; 110.compensaciones_jefatura_alcance_pdf.sql:19; 113.compensaciones_hallazgos_rutas_directas.sql:52
- `f_private_compensacion_dashboard_filtrar`: 59.compensaciones_mis_bonos_descuentos.sql:209; 76.compensaciones_dashboard_filtros.sql:142; 87.compensaciones_facturacion_bonos_consolidacion.sql:1355
- `f_private_compensacion_equipo_visible`: 82.compensaciones_jefatura_equipo.sql:3; 109.compensaciones_equipo_visible_sede.sql:6
- `f_private_compensacion_evento_contexto`: 20.compensaciones_seguridad_personal_funciones.sql:199; 89.compensaciones_pagos_actividad_detecciones.sql:374; 92.compensaciones_marketing_campanas_capturas.sql:461
- `f_private_compensacion_evento_validar_alcance`: 27.compensaciones_evidencias_funciones.sql:22; 84.compensaciones_jefatura_supervision_comercial.sql:3; 93.compensaciones_marketing_economia_revision.sql:574; 96.compensaciones_administracion_registros_revision.sql:356
- `f_private_compensacion_facturacion_auditoria_bloquear`: 67.compensaciones_facturacion_auditoria.sql:99; 97.compensaciones_administracion_incidencias_auditoria.sql:2191
- `f_private_compensacion_facturacion_auditoria_detalles`: 67.compensaciones_facturacion_auditoria.sql:320; 87.compensaciones_facturacion_bonos_consolidacion.sql:186
- `f_private_compensacion_facturacion_auditoria_operacion`: 67.compensaciones_facturacion_auditoria.sql:48; 86.compensaciones_facturacion_auditoria_operativa.sql:9
- `f_private_compensacion_facturacion_descuento_incidente`: 69.compensaciones_facturacion_descuentos.sql:6; 87.compensaciones_facturacion_bonos_consolidacion.sql:3
- `f_private_compensacion_incidencia_revision_admin`: 97.compensaciones_administracion_incidencias_auditoria.sql:2402; 112.compensaciones_caza_errores_sin_evidencia.sql:488; 115.compensaciones_jefatura_seguimiento_expediente.sql:427
- `f_private_compensacion_incidencia_validar_alcance`: 29.compensaciones_incidencias_funciones.sql:21; 82.compensaciones_jefatura_equipo.sql:780; 97.compensaciones_administracion_incidencias_auditoria.sql:318; 110.compensaciones_jefatura_alcance_pdf.sql:694
- `f_private_compensacion_jefatura_ruta_permitida`: 63.compensaciones_jefatura.sql:2; 93.compensaciones_marketing_economia_revision.sql:559; 110.compensaciones_jefatura_alcance_pdf.sql:4; 111.compensaciones_jefatura_caza_errores.sql:20; 113.compensaciones_hallazgos_rutas_directas.sql:37
- `f_private_compensacion_liderazgo_equipo`: 72.compensaciones_liderazgo_seguimiento.sql:4; 85.compensaciones_jefatura_bonos_propios.sql:4
- `f_private_compensacion_liderazgo_seguimiento`: 72.compensaciones_liderazgo_seguimiento.sql:38; 85.compensaciones_jefatura_bonos_propios.sql:42; 115.compensaciones_jefatura_seguimiento_expediente.sql:603
- `f_private_compensacion_liquidacion_decidir`: 31.compensaciones_aprobaciones_pagos_funciones.sql:151; 98.compensaciones_administracion_sueldos_cierre.sql:323
- `f_private_compensacion_liquidacion_simular`: 30.compensaciones_preliquidacion_funciones.sql:268; 87.compensaciones_facturacion_bonos_consolidacion.sql:207; 90.compensaciones_pagos_control_consolidacion.sql:1392; 93.compensaciones_marketing_economia_revision.sql:1281; 97.compensaciones_administracion_incidencias_auditoria.sql:760; 99.compensaciones_captacion_revision.sql:402; 100.compensaciones_captaciones_conceptos_referidos.sql:422
- `f_private_compensacion_liquidacion_validar_alcance`: 30.compensaciones_preliquidacion_funciones.sql:27; 98.compensaciones_administracion_sueldos_cierre.sql:270
- `f_private_compensacion_marketing_ruta_permitida`: 91.compensaciones_marketing_accesos_personales.sql:26; 92.compensaciones_marketing_campanas_capturas.sql:215
- `f_private_compensacion_marketing_validar`: 92.compensaciones_marketing_campanas_capturas.sql:71; 93.compensaciones_marketing_economia_revision.sql:191
- `f_private_compensacion_mis_bonos_catalogo`: 59.compensaciones_mis_bonos_descuentos.sql:4; 59.compensaciones_mis_bonos_descuentos.sql:31; 88.compensaciones_pagos_accesos_personales.sql:254; 90.compensaciones_pagos_control_consolidacion.sql:2561; 91.compensaciones_marketing_accesos_personales.sql:270; 101.compensaciones_nombres_conceptos.sql:10; 101.compensaciones_nombres_conceptos.sql:37
- `f_private_compensacion_mis_bonos_datos`: 59.compensaciones_mis_bonos_descuentos.sql:72; 76.compensaciones_dashboard_filtros.sql:7; 87.compensaciones_facturacion_bonos_consolidacion.sql:1203; 88.compensaciones_pagos_accesos_personales.sql:331; 90.compensaciones_pagos_control_consolidacion.sql:2403; 91.compensaciones_marketing_accesos_personales.sql:359; 93.compensaciones_marketing_economia_revision.sql:2302; 107.compensaciones_periodo_automatico.sql:162; 108.compensaciones_dashboard_tardanza.sql:5
- `f_private_compensacion_pagos_ruta_permitida`: 88.compensaciones_pagos_accesos_personales.sql:24; 89.compensaciones_pagos_actividad_detecciones.sql:224
- `f_private_compensacion_referido_confirmar`: 28.compensaciones_referidos_funciones.sql:91; 100.compensaciones_captaciones_conceptos_referidos.sql:2007
- `f_private_compensacion_referido_validar`: 28.compensaciones_referidos_funciones.sql:42; 100.compensaciones_captaciones_conceptos_referidos.sql:1867
- `f_private_compensacion_reglas_colaborador_fecha`: 22.compensaciones_matriz_funciones.sql:135; 90.compensaciones_pagos_control_consolidacion.sql:300
- `f_private_compensacion_tiktok_clientes`: 58.compensaciones_tiktok_clientes_seguimiento.sql:4; 89.compensaciones_pagos_actividad_detecciones.sql:456
- `f_private_compensacion_tiktok_detalles`: 58.compensaciones_tiktok_clientes_seguimiento.sql:172; 100.compensaciones_captaciones_conceptos_referidos.sql:400
- `f_private_compensacion_tiktok_storage`: 45.compensaciones_tiktok_evidencia_storage.sql:21; 85.compensaciones_jefatura_bonos_propios.sql:220
- `f_private_compensacion_validar_colaborador`: 21.compensaciones_asignaciones_cuentas_funciones.sql:18; 82.compensaciones_jefatura_equipo.sql:1686
- `f_put_compensacion_equipo_liderazgo`: 29.compensaciones_liderazgo_automatico.sql:107; 95.compensaciones_administracion_personal_reglas.sql:1130
