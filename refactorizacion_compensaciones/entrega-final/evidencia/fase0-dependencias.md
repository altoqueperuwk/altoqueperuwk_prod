# Fase 0 · Evidencia de dependencias

Generado el 22/11/2026 desde la base de **desarrollo** (guarda `DATABASE_ENVIRONMENT=development` del helper del proyecto), en una transacción `READ ONLY` con ROLLBACK. No se escribió nada. Sin credenciales en este archivo.

## Filas por tabla retirada

| Tabla | Filas |
| --- | ---: |
| `tb_asistencia_carga` | 2 |
| `tb_asistencia_carga_his` | 6 |
| `tb_asistencia_jornada` | 113 |
| `tb_asistencia_jornada_his` | 324 |
| `tb_asistencia_marcacion` | 132 |
| `tb_asistencia_marcacion_his` | 132 |
| `tb_asistencia_solicitud` | 0 |
| `tb_asistencia_solicitud_his` | 0 |
| `tb_compensacion_ajuste` | 0 |
| `tb_compensacion_ajuste_his` | 0 |
| `tb_compensacion_aprobacion` | 0 |
| `tb_compensacion_cierre` | 0 |
| `tb_compensacion_cierre_his` | 0 |
| `tb_compensacion_cierre_liquidacion` | 0 |
| `tb_compensacion_cuenta_pago` | 7 |
| `tb_compensacion_cuenta_pago_his` | 7 |
| `tb_compensacion_jornada` | 4 |
| `tb_compensacion_jornada_his` | 9 |
| `tb_compensacion_jornada_vigencia` | 0 |
| `tb_compensacion_liquidacion` | 0 |
| `tb_compensacion_liquidacion_detalle` | 0 |
| `tb_compensacion_liquidacion_his` | 0 |
| `tb_compensacion_liquidacion_tramo` | 0 |
| `tb_compensacion_pago` | 0 |

## Funciones que se retiran completas (59)

Pertenecen solo a lo que sale (asistencia, liquidación, cierre, ajuste, cuentas de depósito, jornada, sueldo, puntualidad, liderazgo).

| Función | Tablas retiradas que usa |
| --- | --- |
| `f_private_compensacion_puntualidad_mes` | `tb_asistencia_jornada` |
| `f_get_tb_asistencia_panel` | `tb_asistencia_jornada`, `tb_asistencia_carga` |
| `f_get_tb_compensacion_cuenta_pago` | `tb_compensacion_cuenta_pago` |
| `f_post_tb_compensacion_cuenta_pago` | `tb_compensacion_cuenta_pago` |
| `f_patch_tb_compensacion_cuenta_pago` | `tb_compensacion_cuenta_pago` |
| `f_post_tb_asistencia_carga_validar` | `tb_asistencia_carga`, `tb_asistencia_marcacion` |
| `f_get_tb_asistencia_carga` | `tb_asistencia_carga` |
| `f_private_compensacion_jornada_tramos` | `tb_compensacion_jornada` |
| `f_post_tb_asistencia_carga` | `tb_asistencia_carga` |
| `f_get_tb_asistencia_marcacion` | `tb_asistencia_marcacion`, `tb_asistencia_carga` |
| `f_post_tb_asistencia_carga_confirmar` | `tb_asistencia_carga` |
| `f_get_tb_asistencia_jornada` | `tb_asistencia_jornada` |
| `f_get_tb_asistencia_solicitud` | `tb_asistencia_solicitud`, `tb_asistencia_jornada` |
| `f_post_tb_asistencia_solicitud_resolver` | `tb_asistencia_solicitud`, `tb_asistencia_jornada`, `tb_compensacion_jornada` |
| `f_post_tb_asistencia_solicitud_anular` | `tb_asistencia_solicitud`, `tb_asistencia_jornada` |
| `f_post_tb_asistencia_solicitud_resolver_lote` | `tb_asistencia_solicitud` |
| `f_private_compensacion_liquidacion_simular` | `tb_asistencia_jornada`, `tb_compensacion_ajuste`, `tb_compensacion_jornada`, `tb_asistencia_solicitud` |
| `f_private_compensacion_pago_resumen` | `tb_compensacion_liquidacion`, `tb_compensacion_pago` |
| `f_private_compensacion_pago_sincronizar` | `tb_compensacion_liquidacion` |
| `f_private_compensacion_liquidacion_decidir` | `tb_compensacion_liquidacion`, `tb_compensacion_aprobacion` |
| `f_get_tb_compensacion_pago_pendiente` | `tb_compensacion_liquidacion`, `tb_compensacion_cuenta_pago` |
| `f_get_tb_compensacion_liquidacion_aprobacion` | `tb_compensacion_liquidacion`, `tb_compensacion_aprobacion` |
| `f_get_tb_compensacion_pago` | `tb_compensacion_liquidacion`, `tb_compensacion_pago` |
| `f_private_compensacion_liquidacion_snapshot` | `tb_compensacion_liquidacion`, `tb_compensacion_aprobacion`, `tb_compensacion_pago` |
| `f_private_compensacion_cierre_prevalidar` | `tb_compensacion_cierre`, `tb_compensacion_liquidacion`, `tb_asistencia_solicitud`, `tb_asistencia_jornada`, `tb_compensacion_ajuste` |
| `f_post_tb_compensacion_cierre` | `tb_compensacion_cierre`, `tb_compensacion_liquidacion`, `tb_compensacion_ajuste`, `tb_asistencia_solicitud`, `tb_asistencia_jornada`, `tb_compensacion_aprobacion` |
| `f_get_tb_compensacion_cierre` | `tb_compensacion_cierre` |
| `f_get_tb_compensacion_cierre_validar_integridad` | `tb_compensacion_cierre`, `tb_compensacion_liquidacion` |
| `f_get_tb_compensacion_ajuste` | `tb_compensacion_ajuste` |
| `f_post_tb_compensacion_ajuste` | `tb_compensacion_ajuste`, `tb_compensacion_liquidacion`, `tb_compensacion_cierre` |
| `f_private_compensacion_reporte_liquidaciones` | `tb_compensacion_cierre`, `tb_compensacion_liquidacion` |
| `f_get_tb_compensacion_reporte_asistencia` | `tb_compensacion_cierre`, `tb_asistencia_jornada` |
| `f_get_tb_compensacion_reporte_pagos` | `tb_compensacion_cierre`, `tb_compensacion_pago` |
| `f_get_tb_compensacion_conciliacion_periodo` | `tb_compensacion_cierre`, `tb_compensacion_pago` |
| `f_get_tb_compensacion_liquidacion` | `tb_compensacion_liquidacion` |
| `f_post_tb_compensacion_liquidacion_calcular` | `tb_compensacion_liquidacion` |
| `f_post_tb_compensacion_liquidacion_calcular_lote` | `tb_compensacion_liquidacion` |
| `f_get_tb_compensacion_jornada` | `tb_compensacion_jornada` |
| `f_post_tb_compensacion_jornada` | `tb_compensacion_jornada` |
| `f_patch_tb_compensacion_jornada` | `tb_compensacion_jornada` |
| `f_private_compensacion_jornada_fecha` | `tb_compensacion_jornada` |
| `f_private_asistencia_consolidar_carga` | `tb_asistencia_carga`, `tb_asistencia_marcacion`, `tb_asistencia_jornada` |
| `f_post_tb_asistencia_solicitud` | `tb_asistencia_jornada`, `tb_asistencia_solicitud` |
| `f_private_compensacion_liderazgo_seguimiento` | `tb_asistencia_jornada`, `tb_asistencia_carga` |
| `f_put_compensacion_equipo_liderazgo` | `tb_compensacion_liquidacion` |
| `f_private_compensacion_sueldo_fuente_vigente` | `tb_compensacion_liquidacion` |
| `f_patch_tb_compensacion_liquidacion_reabrir_revision` | `tb_compensacion_liquidacion`, `tb_compensacion_pago`, `tb_compensacion_aprobacion` |
| `f_post_tb_compensacion_cierre_reabrir` | `tb_compensacion_cierre`, `tb_compensacion_liquidacion`, `tb_compensacion_ajuste` |
| `f_post_tb_compensacion_ajuste_decidir` | `tb_compensacion_ajuste`, `tb_compensacion_liquidacion` |
| `f_post_tb_compensacion_ajuste_anular` | `tb_compensacion_ajuste` |
| `f_private_compensacion_sueldo_version` | `tb_compensacion_liquidacion` |
| `f_get_compensacion_sueldo_revision` | `tb_compensacion_liquidacion`, `tb_compensacion_aprobacion`, `tb_compensacion_pago`, `tb_compensacion_cierre` |
| `f_post_compensacion_sueldo_revision` | `tb_compensacion_liquidacion` |
| `f_private_compensacion_cierre_bloquear` | `tb_compensacion_cierre`, `tb_compensacion_liquidacion`, `tb_compensacion_ajuste`, `tb_asistencia_solicitud`, `tb_asistencia_jornada` |
| `f_private_compensacion_cierre_version` | `tb_compensacion_liquidacion`, `tb_compensacion_ajuste`, `tb_asistencia_jornada`, `tb_asistencia_solicitud`, `tb_compensacion_cierre` |
| `f_post_compensacion_cierre_versionado` | `tb_compensacion_cierre` |
| `f_get_compensacion_cierre_periodos` | `tb_compensacion_cierre` |
| `f_post_tb_compensacion_pago` | `tb_compensacion_liquidacion`, `tb_compensacion_pago`, `tb_compensacion_aprobacion`, `tb_compensacion_cierre`, `tb_compensacion_cuenta_pago` |
| `f_post_tb_compensacion_pago_reversar` | `tb_compensacion_pago`, `tb_compensacion_liquidacion`, `tb_compensacion_cierre`, `tb_compensacion_aprobacion` |

## Funciones que se QUEDAN pero usan tablas retiradas: se reescriben (43)

| Función | Tablas retiradas que usa |
| --- | --- |
| `f_private_compensacion_pancake_abierto` | `tb_compensacion_liquidacion` |
| `f_post_compensacion_mes_adjudicar` | `tb_asistencia_jornada`, `tb_compensacion_liquidacion` |
| `f_private_compensacion_seguimiento_consultar` | `tb_compensacion_liquidacion` |
| `f_get_tb_compensacion_asignacion` | `tb_compensacion_jornada` |
| `f_private_compensacion_marketing_descuento_incidente` | `tb_asistencia_jornada`, `tb_asistencia_carga` |
| `f_post_tb_compensacion_colaborador` | `tb_compensacion_jornada` |
| `f_get_tb_compensacion_reporte_productividad` | `tb_compensacion_cierre` |
| `f_patch_tb_compensacion_periodo` | `tb_compensacion_liquidacion` |
| `f_get_tb_compensacion_periodo` | `tb_compensacion_liquidacion`, `tb_asistencia_solicitud`, `tb_asistencia_jornada`, `tb_compensacion_cierre` |
| `f_private_compensacion_marketing_consolidado` | `tb_compensacion_liquidacion` |
| `f_post_compensacion_parametros_guardar` | `tb_compensacion_jornada` |
| `f_get_compensacion_administracion_panel` | `tb_asistencia_solicitud`, `tb_asistencia_jornada`, `tb_compensacion_liquidacion` |
| `f_private_compensacion_reporte_contexto` | `tb_compensacion_cierre` |
| `f_private_compensacion_reporte_detalles` | `tb_compensacion_cierre`, `tb_compensacion_liquidacion` |
| `f_private_compensacion_validacion_hallazgos` | `tb_compensacion_liquidacion`, `tb_compensacion_pago`, `tb_compensacion_cierre`, `tb_asistencia_solicitud`, `tb_asistencia_jornada` |
| `f_post_compensacion_facturacion_auditoria_reabrir` | `tb_compensacion_liquidacion` |
| `f_get_compensacion_pagos_control` | `tb_compensacion_liquidacion` |
| `f_patch_tb_compensacion_colaborador` | `tb_compensacion_liquidacion` |
| `f_get_tb_compensacion_colaborador` | `tb_compensacion_jornada` |
| `f_post_tb_compensacion_asignacion_cambio` | `tb_compensacion_liquidacion`, `tb_asistencia_jornada`, `tb_compensacion_jornada` |
| `f_get_compensacion_personal_catalogos` | `tb_compensacion_jornada` |
| `f_private_compensacion_horario_asignacion` | `tb_asistencia_jornada`, `tb_compensacion_jornada`, `tb_asistencia_carga` |
| `f_private_compensacion_meta_area_calcular` | `tb_asistencia_jornada` |
| `f_private_compensacion_pagos_cuadro` | `tb_compensacion_ajuste`, `tb_compensacion_liquidacion` |
| `f_get_compensacion_colaborador_mes_admin` | `tb_asistencia_jornada` |
| `f_private_compensacion_administracion_revision` | `tb_compensacion_liquidacion` |
| `f_get_compensacion_expediente` | `tb_compensacion_liquidacion` |
| `f_private_compensacion_atc_descuento_incidente` | `tb_asistencia_jornada`, `tb_asistencia_carga` |
| `f_private_compensacion_facturacion_descuento_incidente` | `tb_asistencia_jornada`, `tb_asistencia_carga` |
| `f_private_compensacion_mis_bonos_datos` | `tb_compensacion_liquidacion`, `tb_asistencia_jornada` |
| `f_private_compensacion_pagos_descuento_incidente` | `tb_asistencia_jornada`, `tb_asistencia_carga` |
| `f_private_compensacion_incidencia_revision_admin` | `tb_compensacion_liquidacion` |
| `f_post_compensacion_colaborador_ficha` | `tb_compensacion_cuenta_pago` |
| `f_get_tb_compensacion_colaborador_ficha` | `tb_compensacion_cuenta_pago` |
| `f_private_compensacion_tolerancia_asignacion` | `tb_compensacion_jornada` |
| `f_private_compensacion_jefatura_descuento_incidente` | `tb_asistencia_jornada`, `tb_asistencia_carga` |
| `f_patch_compensacion_calificacion_administrar` | `tb_compensacion_liquidacion` |
| `f_private_compensacion_jefatura_cuadro` | `tb_compensacion_ajuste`, `tb_compensacion_liquidacion` |
| `f_get_compensacion_jefatura` | `tb_asistencia_solicitud`, `tb_asistencia_jornada` |
| `f_private_compensacion_seguimiento_procesar` | `tb_compensacion_liquidacion` |
| `f_post_compensacion_referido_revertir` | `tb_compensacion_liquidacion` |
| `f_private_compensacion_atc_fraude_digital` | `tb_compensacion_ajuste` |
| `f_private_compensacion_captacion_revision` | `tb_compensacion_liquidacion` |

## Funciones a revisar caso por caso (4)

Controlan vouchers de Pagos pero leen `tb_compensacion_pago`; hay que confirmar si ese pago es de sueldo o del voucher de Control de Pagos.

| Función | Tablas retiradas que usa |
| --- | --- |
| `f_private_compensacion_pagos_periodo_editable` | `tb_compensacion_liquidacion` |
| `f_private_compensacion_pagos_fuentes` | `tb_compensacion_pago` |
| `f_post_compensacion_pagos_voucher` | `tb_compensacion_pago` |
| `f_post_compensacion_pagos_voucher_revisar` | `tb_compensacion_pago` |

## Funciones con nombre retirado que no leen tablas retiradas (17)

- `f_private_compensacion_sin_tardanza_minuto`
- `f_private_asistencia_minutos_tardanza`
- `f_private_asistencia_validar_colaborador`
- `f_patch_tb_compensacion_liquidacion_aprobar`
- `f_patch_tb_compensacion_liquidacion_observar`
- `f_patch_tb_compensacion_liquidacion_rechazar`
- `f_get_tb_compensacion_cierre_prevalidar`
- `f_get_tb_compensacion_liquidacion_simular`
- `f_private_compensacion_validar_configuracion_asistencia`
- `f_private_asistencia_minutos_extra`
- `f_private_asistencia_estados_visualizacion`
- `f_private_compensacion_liderazgo_equipo_seguimiento`
- `f_private_compensacion_liderazgo_mes`
- `f_get_compensacion_puntualidad`
- `f_private_compensacion_liderazgo_equipo`
- `f_get_compensacion_liderazgo`
- `f_private_compensacion_liquidacion_validar_alcance`

## Claves foráneas desde tablas que se quedan

- `tb_compensacion_asignacion` → `tb_compensacion_jornada`
- `tb_compensacion_cierre` → `tb_compensacion_cierre`
- `tb_compensacion_exportacion` → `tb_compensacion_cierre`

## Columnas de sueldo, jornada o puntualidad en tablas que se quedan

- `tb_compensacion_asignacion.id_jornada`
- `tb_compensacion_asignacion_his.id_jornada`
- `tb_compensacion_colaborador_importe.bono_puntualidad`
- `tb_compensacion_colaborador_importe.sueldo_mensual`
- `tb_compensacion_colaborador_importe_his.bono_puntualidad`
- `tb_compensacion_colaborador_importe_his.sueldo_mensual`

Vistas que dependen de lo retirado: **0**.
