# 03 · Plan de base de datos

Corte: 22/11/2026. Solo planificación: no se ejecutó SQL ni se consultó la base. La clasificación de archivos de abajo sale de buscar en cada `.sql` las palabras de lo retirado (asistencia, jornada, liquidación, cierre, pago/ajuste, sueldo, puntualidad, tardanza, liderazgo, cuentas de depósito). Es una **primera aproximación por texto**: la Fase 0 la confirma con las dependencias reales de PostgreSQL (`pg_depend`) en desarrollo.

## 1. Qué hay en la base de desarrollo hoy

- 136 archivos `.sql` de Compensaciones (17–151) más sus evoluciones, instalados de forma incremental. Una función puede tener hasta 5–10 versiones en archivos distintos; solo la última está viva en la base.
- Por eso el **estado real es la base de desarrollo, no la suma de los archivos**. El plan se apoya en eso: se limpia la base y desde ella se genera el estado final.

## 2. Objetos que salen de la base (según el Excel aprobado)

| Tipo | Objetos |
| --- | --- |
| Tablas de asistencia | `tb_asistencia_carga`, `_marcacion`, `_jornada`, `_solicitud` y sus `_his` |
| Jornada | `tb_compensacion_jornada` (+ `_his`), `tb_compensacion_jornada_vigencia` |
| Liquidación | `tb_compensacion_liquidacion` (+ `_his`), `_tramo`, `_detalle` |
| Cierre | `tb_compensacion_cierre` (+ `_his`), `tb_compensacion_cierre_liquidacion` |
| Pagos y ajustes | `tb_compensacion_pago`, `tb_compensacion_aprobacion`, `tb_compensacion_ajuste` (+ `_his`) |
| Cuentas de depósito | `tb_compensacion_cuenta_pago` (+ `_his`) |
| Columnas | `tb_compensacion_colaborador.sueldo_mensual`; importes de sueldo en `tb_compensacion_colaborador_importe` |
| Catálogo (filas) | Conceptos y reglas: `SUELDO_BASE`, horas extra, prorrateo, `BONO_PUNTUALIDAD`, `PENALIDAD_TARDANZA`, `BONO_LIDERAZGO`; tipos de evento asociados |
| Menú y permisos (filas) | Rutas `/compensaciones/asistencia`, `liquidaciones`, `cierres`, `otros-bonos/bono_puntualidad`, `otros-bonos/liderazgo_subordinado` en las tablas de menú y permisos |
| Funciones | Todas las que lean o escriban lo anterior (se listan en la Fase 0 con `pg_depend`) |
| Por decidir en Fase 0 | `tb_compensacion_exportacion`, `tb_compensacion_periodo` (se quedan si el reporte de bonos los usa) |

## 3. Objetos nuevos

Ver [05 · Pantalla Bonos del mes](05-pantalla-bonos-del-mes.md): una tabla de descuentos del mes, una de confirmación del reporte y sus funciones.

## 4. Riesgo principal: el motor de bonos puede depender de la liquidación

Documentos del propio proyecto indican que el Dashboard y Mis Bonos reutilizan una **liquidación simulada** (`f_private_compensacion_mis_bonos_datos` y similares) para calcular importes. Los archivos grandes (30, 87, 90, 93, 95, 97, 99, 100, 118, 123) mezclan ese motor con reglas de cada perfil. Si el cálculo de bonos y penalidades pasa por tablas de liquidación, **borrar la liquidación rompe todo lo que se queda**.

Por eso el orden es: primero separar el motor y probarlo (Fase 1), después borrar (Fase 2). No se invierte.

## 5. Clasificación de los archivos `.sql`

- **A · Se retiran completos** (12): pertenecen solo a lo retirado.
- **B · Se dividen o reescriben** (38): mezclan lo retirado con lo que se queda; su parte útil entra al baseline consolidado.
- **C · Se mantienen con revisión** (36): tienen referencias menores (textos, una columna, una ruta); se limpian dentro del baseline.
- **D · Se mantienen tal cual** (50): sin referencias a lo retirado.

Importante: "se retiran" y "se mantienen" se refiere a si sigue siendo fuente del despliegue. **Todos los archivos físicos se mueven al respaldo** (ver [04](04-respaldo-sql-y-despliegue.md)); en el despliegue solo se usa el baseline.

### A · Se retiran completos

| N° | Archivo | Líneas | Funciones | Referencias a lo retirado |
| --- | --- | ---: | ---: | ---: |
| 18 | [18.compensaciones_asistencia_evidencias.sql](../../backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql) | 867 | 0 | 132 |
| 25 | [25.compensaciones_asistencia_importacion_funciones.sql](../../backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql) | 1481 | 12 | 150 |
| 26 | [26.compensaciones_asistencia_correcciones_funciones.sql](../../backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql) | 796 | 6 | 128 |
| 29 | [29.compensaciones_liderazgo_automatico.sql](../../backend/backend_implementacion/29.compensaciones_liderazgo_automatico.sql) | 146 | 3 | 48 |
| 31 | [31.compensaciones_aprobaciones_pagos_funciones.sql](../../backend/backend_implementacion/31.compensaciones_aprobaciones_pagos_funciones.sql) | 1134 | 12 | 291 |
| 32 | [32.compensaciones_cierres_ajustes_funciones.sql](../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql) | 1534 | 12 | 215 |
| 40 | [40.compensaciones_puntualidad_automatica.sql](../../backend/backend_implementacion/40.compensaciones_puntualidad_automatica.sql) | 41 | 1 | 8 |
| 61 | [61.compensaciones_liquidaciones_admin.sql](../../backend/backend_implementacion/61.compensaciones_liquidaciones_admin.sql) | 40 | 0 | 5 |
| 72 | [72.compensaciones_liderazgo_seguimiento.sql](../../backend/backend_implementacion/72.compensaciones_liderazgo_seguimiento.sql) | 132 | 2 | 41 |
| 98 | [98.compensaciones_administracion_sueldos_cierre.sql](../../backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql) | 1596 | 19 | 402 |
| 108 | [108.compensaciones_dashboard_tardanza.sql](../../backend/backend_implementacion/108.compensaciones_dashboard_tardanza.sql) | 191 | 1 | 38 |
| 121 | [121.compensaciones_liderazgo_mes_actual.sql](../../backend/backend_implementacion/121.compensaciones_liderazgo_mes_actual.sql) | 85 | 1 | 22 |

### B · Se dividen o reescriben

| N° | Archivo | Líneas | Funciones | Referencias a lo retirado |
| --- | --- | ---: | ---: | ---: |
| 17 | [17.compensaciones_personal_configuracion.sql](../../backend/backend_implementacion/17.compensaciones_personal_configuracion.sql) | 1727 | 0 | 142 |
| 19 | [19.compensaciones_liquidaciones_cierres_reportes.sql](../../backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql) | 789 | 0 | 220 |
| 20 | [20.compensaciones_seguridad_personal_funciones.sql](../../backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql) | 1757 | 17 | 91 |
| 21 | [21.compensaciones_asignaciones_cuentas_funciones.sql](../../backend/backend_implementacion/21.compensaciones_asignaciones_cuentas_funciones.sql) | 968 | 8 | 60 |
| 22 | [22.compensaciones_matriz_funciones.sql](../../backend/backend_implementacion/22.compensaciones_matriz_funciones.sql) | 1710 | 27 | 57 |
| 24 | [24.compensaciones_periodos_funciones.sql](../../backend/backend_implementacion/24.compensaciones_periodos_funciones.sql) | 431 | 4 | 23 |
| 30 | [30.compensaciones_preliquidacion_funciones.sql](../../backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql) | 1801 | 11 | 216 |
| 33 | [33.compensaciones_reportes_exportaciones_funciones.sql](../../backend/backend_implementacion/33.compensaciones_reportes_exportaciones_funciones.sql) | 1295 | 12 | 79 |
| 34 | [34.compensaciones_validacion_integral_funciones.sql](../../backend/backend_implementacion/34.compensaciones_validacion_integral_funciones.sql) | 898 | 3 | 105 |
| 41 | [41.compensaciones_menu_permisos_alineacion.sql](../../backend/backend_implementacion/41.compensaciones_menu_permisos_alineacion.sql) | 621 | 1 | 14 |
| 46 | [46.compensaciones_colaborador_mes_seleccion.sql](../../backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql) | 220 | 2 | 21 |
| 59 | [59.compensaciones_mis_bonos_descuentos.sql](../../backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql) | 315 | 5 | 49 |
| 73 | [73.compensaciones_atc_navegacion_consolidada.sql](../../backend/backend_implementacion/73.compensaciones_atc_navegacion_consolidada.sql) | 464 | 4 | 9 |
| 76 | [76.compensaciones_dashboard_filtros.sql](../../backend/backend_implementacion/76.compensaciones_dashboard_filtros.sql) | 249 | 4 | 27 |
| 79 | [79.compensaciones_pancake_adjudicacion.sql](../../backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql) | 385 | 11 | 12 |
| 82 | [82.compensaciones_jefatura_equipo.sql](../../backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql) | 1960 | 14 | 106 |
| 85 | [85.compensaciones_jefatura_bonos_propios.sql](../../backend/backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql) | 396 | 6 | 46 |
| 87 | [87.compensaciones_facturacion_bonos_consolidacion.sql](../../backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql) | 1490 | 10 | 170 |
| 88 | [88.compensaciones_pagos_accesos_personales.sql](../../backend/backend_implementacion/88.compensaciones_pagos_accesos_personales.sql) | 602 | 6 | 57 |
| 90 | [90.compensaciones_pagos_control_consolidacion.sql](../../backend/backend_implementacion/90.compensaciones_pagos_control_consolidacion.sql) | 2643 | 20 | 204 |
| 91 | [91.compensaciones_marketing_accesos_personales.sql](../../backend/backend_implementacion/91.compensaciones_marketing_accesos_personales.sql) | 631 | 6 | 62 |
| 93 | [93.compensaciones_marketing_economia_revision.sql](../../backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql) | 2558 | 22 | 181 |
| 94 | [94.compensaciones_administracion_accesos_dashboard.sql](../../backend/backend_implementacion/94.compensaciones_administracion_accesos_dashboard.sql) | 193 | 2 | 15 |
| 95 | [95.compensaciones_administracion_personal_reglas.sql](../../backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql) | 1187 | 9 | 104 |
| 97 | [97.compensaciones_administracion_incidencias_auditoria.sql](../../backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) | 2496 | 18 | 163 |
| 99 | [99.compensaciones_captacion_revision.sql](../../backend/backend_implementacion/99.compensaciones_captacion_revision.sql) | 1426 | 10 | 129 |
| 100 | [100.compensaciones_captaciones_conceptos_referidos.sql](../../backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) | 2164 | 28 | 139 |
| 101 | [101.compensaciones_nombres_conceptos.sql](../../backend/backend_implementacion/101.compensaciones_nombres_conceptos.sql) | 137 | 1 | 30 |
| 105 | [105.compensaciones_colaborador_usuario_cuentas.sql](../../backend/backend_implementacion/105.compensaciones_colaborador_usuario_cuentas.sql) | 253 | 2 | 38 |
| 106 | [106.compensaciones_colaboradores_resumen.sql](../../backend/backend_implementacion/106.compensaciones_colaboradores_resumen.sql) | 231 | 1 | 12 |
| 107 | [107.compensaciones_periodo_automatico.sql](../../backend/backend_implementacion/107.compensaciones_periodo_automatico.sql) | 355 | 4 | 51 |
| 115 | [115.compensaciones_jefatura_seguimiento_expediente.sql](../../backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql) | 724 | 10 | 57 |
| 118 | [118.compensaciones_tolerancia_tardanza_por_cargo.sql](../../backend/backend_implementacion/118.compensaciones_tolerancia_tardanza_por_cargo.sql) | 2444 | 15 | 338 |
| 123 | [123.compensaciones_tolerancia_cero_digital.sql](../../backend/backend_implementacion/123.compensaciones_tolerancia_cero_digital.sql) | 1877 | 8 | 157 |
| 141 | [141.compensaciones_pagos_rutas_incidencias_puntualidad.sql](../../backend/backend_implementacion/141.compensaciones_pagos_rutas_incidencias_puntualidad.sql) | 23 | 1 | 3 |
| 144 | [144.compensaciones_marketing_rutas_incidencias_puntualidad.sql](../../backend/backend_implementacion/144.compensaciones_marketing_rutas_incidencias_puntualidad.sql) | 26 | 1 | 3 |
| 149 | [149.compensaciones_pagos_asistente_sin_tardanza.sql](../../backend/backend_implementacion/149.compensaciones_pagos_asistente_sin_tardanza.sql) | 111 | 2 | 12 |
| 151 | [151.compensaciones_puntualidad_pagos_marketing_contexto.sql](../../backend/backend_implementacion/151.compensaciones_puntualidad_pagos_marketing_contexto.sql) | 308 | 1 | 17 |

### C · Se mantienen con revisión

| N° | Archivo | Líneas | Funciones | Referencias a lo retirado |
| --- | --- | ---: | ---: | ---: |
| 23 | [23.compensaciones_metas_excepciones_penalidades_funciones.sql](../../backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql) | 1289 | 11 | 1 |
| 27 | [27.compensaciones_evidencias_funciones.sql](../../backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql) | 2115 | 24 | 6 |
| 28 | [28.compensaciones_referidos_funciones.sql](../../backend/backend_implementacion/28.compensaciones_referidos_funciones.sql) | 706 | 12 | 1 |
| 29 | [29.compensaciones_incidencias_funciones.sql](../../backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql) | 1366 | 12 | 4 |
| 35 | [35.compensaciones_navegacion.sql](../../backend/backend_implementacion/35.compensaciones_navegacion.sql) | 352 | 0 | 5 |
| 36 | [36.compensaciones_calificaciones_administracion.sql](../../backend/backend_implementacion/36.compensaciones_calificaciones_administracion.sql) | 79 | 1 | 5 |
| 39 | [39.compensaciones_referidos_reversion.sql](../../backend/backend_implementacion/39.compensaciones_referidos_reversion.sql) | 61 | 1 | 5 |
| 43 | [43.compensaciones_atc_bonos_seguimiento.sql](../../backend/backend_implementacion/43.compensaciones_atc_bonos_seguimiento.sql) | 70 | 1 | 2 |
| 44 | [44.compensaciones_atenciones.sql](../../backend/backend_implementacion/44.compensaciones_atenciones.sql) | 253 | 7 | 1 |
| 58 | [58.compensaciones_tiktok_clientes_seguimiento.sql](../../backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql) | 194 | 6 | 1 |
| 63 | [63.compensaciones_jefatura.sql](../../backend/backend_implementacion/63.compensaciones_jefatura.sql) | 127 | 3 | 6 |
| 65 | [65.compensaciones_jefatura_descuentos.sql](../../backend/backend_implementacion/65.compensaciones_jefatura_descuentos.sql) | 195 | 2 | 10 |
| 66 | [66.compensaciones_facturacion.sql](../../backend/backend_implementacion/66.compensaciones_facturacion.sql) | 77 | 2 | 1 |
| 67 | [67.compensaciones_facturacion_auditoria.sql](../../backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql) | 369 | 10 | 1 |
| 69 | [69.compensaciones_facturacion_descuentos.sql](../../backend/backend_implementacion/69.compensaciones_facturacion_descuentos.sql) | 95 | 1 | 6 |
| 74 | [74.compensaciones_clientes_nuevos_motor.sql](../../backend/backend_implementacion/74.compensaciones_clientes_nuevos_motor.sql) | 57 | 0 | 3 |
| 75 | [75.compensaciones_seguimiento_automatico.sql](../../backend/backend_implementacion/75.compensaciones_seguimiento_automatico.sql) | 296 | 6 | 10 |
| 77 | [77.compensaciones_innovacion_implementacion.sql](../../backend/backend_implementacion/77.compensaciones_innovacion_implementacion.sql) | 200 | 5 | 3 |
| 84 | [84.compensaciones_jefatura_supervision_comercial.sql](../../backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) | 1239 | 15 | 4 |
| 89 | [89.compensaciones_pagos_actividad_detecciones.sql](../../backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) | 1293 | 16 | 13 |
| 92 | [92.compensaciones_marketing_campanas_capturas.sql](../../backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) | 1251 | 17 | 13 |
| 96 | [96.compensaciones_administracion_registros_revision.sql](../../backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql) | 951 | 6 | 19 |
| 103 | [103.compensaciones_revision_directa.sql](../../backend/backend_implementacion/103.compensaciones_revision_directa.sql) | 573 | 3 | 6 |
| 109 | [109.compensaciones_equipo_visible_sede.sql](../../backend/backend_implementacion/109.compensaciones_equipo_visible_sede.sql) | 63 | 1 | 2 |
| 110 | [110.compensaciones_jefatura_alcance_pdf.sql](../../backend/backend_implementacion/110.compensaciones_jefatura_alcance_pdf.sql) | 1021 | 6 | 12 |
| 112 | [112.compensaciones_caza_errores_sin_evidencia.sql](../../backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql) | 547 | 5 | 13 |
| 113 | [113.compensaciones_hallazgos_rutas_directas.sql](../../backend/backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql) | 564 | 5 | 12 |
| 117 | [117.compensaciones_queja_tardia_excepcion_independencia.sql](../../backend/backend_implementacion/117.compensaciones_queja_tardia_excepcion_independencia.sql) | 490 | 4 | 13 |
| 119 | [119.compensaciones_calificacion_comunidades_elegibles.sql](../../backend/backend_implementacion/119.compensaciones_calificacion_comunidades_elegibles.sql) | 630 | 6 | 8 |
| 120 | [120.compensaciones_innovacion_jefe_importe_variable.sql](../../backend/backend_implementacion/120.compensaciones_innovacion_jefe_importe_variable.sql) | 584 | 3 | 1 |
| 122 | [122.compensaciones_chats_dni.sql](../../backend/backend_implementacion/122.compensaciones_chats_dni.sql) | 393 | 11 | 6 |
| 137 | [137.compensaciones_mis_registros_lista_plana.sql](../../backend/backend_implementacion/137.compensaciones_mis_registros_lista_plana.sql) | 77 | 1 | 1 |
| 138 | [138.compensaciones_mis_dashboard_una_consulta.sql](../../backend/backend_implementacion/138.compensaciones_mis_dashboard_una_consulta.sql) | 115 | 1 | 5 |
| 142 | [142.compensaciones_pagos_control_jefe_superior.sql](../../backend/backend_implementacion/142.compensaciones_pagos_control_jefe_superior.sql) | 57 | 1 | 4 |
| 146 | [146.compensaciones_marketing_alerta_vinculo_lectura.sql](../../backend/backend_implementacion/146.compensaciones_marketing_alerta_vinculo_lectura.sql) | 47 | 1 | 1 |
| 147 | [147.compensaciones_jefe_revisa_alerta_recuperacion.sql](../../backend/backend_implementacion/147.compensaciones_jefe_revisa_alerta_recuperacion.sql) | 207 | 3 | 4 |

### D · Se mantienen tal cual

| N° | Archivo | Líneas | Funciones | Referencias a lo retirado |
| --- | --- | ---: | ---: | ---: |
| 35 | [35.compensaciones_calificaciones_publicas.sql](../../backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql) | 252 | 7 | 0 |
| 37 | [37.compensaciones_llamadas_roles.sql](../../backend/backend_implementacion/37.compensaciones_llamadas_roles.sql) | 135 | 3 | 0 |
| 38 | [38.compensaciones_referidos_operaciones_consulta.sql](../../backend/backend_implementacion/38.compensaciones_referidos_operaciones_consulta.sql) | 116 | 3 | 0 |
| 42 | [42.compensaciones_atc_perfil_permisos.sql](../../backend/backend_implementacion/42.compensaciones_atc_perfil_permisos.sql) | 32 | 0 | 0 |
| 45 | [45.compensaciones_tiktok_evidencia_storage.sql](../../backend/backend_implementacion/45.compensaciones_tiktok_evidencia_storage.sql) | 141 | 1 | 0 |
| 47 | [47.compensaciones_atenciones_safetypay_auto.sql](../../backend/backend_implementacion/47.compensaciones_atenciones_safetypay_auto.sql) | 77 | 1 | 0 |
| 48 | [48.compensaciones_safetypay_registro_atc.sql](../../backend/backend_implementacion/48.compensaciones_safetypay_registro_atc.sql) | 149 | 5 | 0 |
| 49 | [49.compensaciones_atc_retirar_incidencias.sql](../../backend/backend_implementacion/49.compensaciones_atc_retirar_incidencias.sql) | 36 | 0 | 0 |
| 50 | [50.compensaciones_llamadas_contacto.sql](../../backend/backend_implementacion/50.compensaciones_llamadas_contacto.sql) | 58 | 1 | 0 |
| 52 | [52.compensaciones_atc_conceptos_trazabilidad.sql](../../backend/backend_implementacion/52.compensaciones_atc_conceptos_trazabilidad.sql) | 161 | 5 | 0 |
| 53 | [53.compensaciones_safetypay_panel_sede.sql](../../backend/backend_implementacion/53.compensaciones_safetypay_panel_sede.sql) | 194 | 4 | 0 |
| 54 | [54.compensaciones_safetypay_edicion_pendiente.sql](../../backend/backend_implementacion/54.compensaciones_safetypay_edicion_pendiente.sql) | 105 | 3 | 0 |
| 55 | [55.compensaciones_clientes_nuevos_atc.sql](../../backend/backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql) | 195 | 4 | 0 |
| 56 | [56.compensaciones_cliente_nuevo_edicion.sql](../../backend/backend_implementacion/56.compensaciones_cliente_nuevo_edicion.sql) | 37 | 1 | 0 |
| 57 | [57.compensaciones_cliente_nuevo_operacion_final.sql](../../backend/backend_implementacion/57.compensaciones_cliente_nuevo_operacion_final.sql) | 54 | 1 | 0 |
| 60 | [60.compensaciones_atc_alcance_personal.sql](../../backend/backend_implementacion/60.compensaciones_atc_alcance_personal.sql) | 31 | 0 | 0 |
| 62 | [62.compensaciones_calificaciones_operaciones.sql](../../backend/backend_implementacion/62.compensaciones_calificaciones_operaciones.sql) | 111 | 3 | 0 |
| 64 | [64.compensaciones_jefatura_permisos.sql](../../backend/backend_implementacion/64.compensaciones_jefatura_permisos.sql) | 33 | 0 | 0 |
| 68 | [68.compensaciones_facturacion_permisos.sql](../../backend/backend_implementacion/68.compensaciones_facturacion_permisos.sql) | 38 | 0 | 0 |
| 70 | [70.compensaciones_meta_sede_chats.sql](../../backend/backend_implementacion/70.compensaciones_meta_sede_chats.sql) | 29 | 1 | 0 |
| 71 | [71.compensaciones_meta_sede_revision.sql](../../backend/backend_implementacion/71.compensaciones_meta_sede_revision.sql) | 84 | 2 | 0 |
| 78 | [78.compensaciones_trazabilidad_atc.sql](../../backend/backend_implementacion/78.compensaciones_trazabilidad_atc.sql) | 135 | 4 | 0 |
| 80 | [80.compensaciones_atc_tiktok_opcion.sql](../../backend/backend_implementacion/80.compensaciones_atc_tiktok_opcion.sql) | 85 | 1 | 0 |
| 81 | [81.compensaciones_atc_innovacion_registro.sql](../../backend/backend_implementacion/81.compensaciones_atc_innovacion_registro.sql) | 65 | 1 | 0 |
| 83 | [83.compensaciones_jefatura_registro_personal.sql](../../backend/backend_implementacion/83.compensaciones_jefatura_registro_personal.sql) | 64 | 1 | 0 |
| 86 | [86.compensaciones_facturacion_auditoria_operativa.sql](../../backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql) | 640 | 7 | 0 |
| 102 | [102.compensaciones_llamadas_sin_evidencia_obligatoria.sql](../../backend/backend_implementacion/102.compensaciones_llamadas_sin_evidencia_obligatoria.sql) | 71 | 2 | 0 |
| 104 | [104.compensaciones_tarjetas_archivos_privados.sql](../../backend/backend_implementacion/104.compensaciones_tarjetas_archivos_privados.sql) | 202 | 5 | 0 |
| 111 | [111.compensaciones_jefatura_caza_errores.sql](../../backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql) | 431 | 6 | 0 |
| 114 | [114.compensaciones_hallazgos_registro_reintento.sql](../../backend/backend_implementacion/114.compensaciones_hallazgos_registro_reintento.sql) | 198 | 2 | 0 |
| 116 | [116.compensaciones_calidad_diaria_cuota_configuracion.sql](../../backend/backend_implementacion/116.compensaciones_calidad_diaria_cuota_configuracion.sql) | 63 | 1 | 0 |
| 124 | [124.compensaciones_incidencias_equipo_jefe.sql](../../backend/backend_implementacion/124.compensaciones_incidencias_equipo_jefe.sql) | 139 | 3 | 0 |
| 125 | [125.compensaciones_incidencias_equipo_filtros.sql](../../backend/backend_implementacion/125.compensaciones_incidencias_equipo_filtros.sql) | 80 | 1 | 0 |
| 126 | [126.compensaciones_incidencias_personal_sin_enlace.sql](../../backend/backend_implementacion/126.compensaciones_incidencias_personal_sin_enlace.sql) | 86 | 2 | 0 |
| 127 | [127.compensaciones_registro_nuevo_filtros_separados.sql](../../backend/backend_implementacion/127.compensaciones_registro_nuevo_filtros_separados.sql) | 177 | 2 | 0 |
| 128 | [128.compensaciones_referidos_busqueda_documento_exacto.sql](../../backend/backend_implementacion/128.compensaciones_referidos_busqueda_documento_exacto.sql) | 156 | 1 | 0 |
| 129 | [129.compensaciones_llamadas_busqueda_documento_exacto.sql](../../backend/backend_implementacion/129.compensaciones_llamadas_busqueda_documento_exacto.sql) | 208 | 1 | 0 |
| 130 | [130.compensaciones_tarjetas_busqueda_documento_exacto.sql](../../backend/backend_implementacion/130.compensaciones_tarjetas_busqueda_documento_exacto.sql) | 208 | 1 | 0 |
| 131 | [131.compensaciones_incidencias_equipo_documento_exacto.sql](../../backend/backend_implementacion/131.compensaciones_incidencias_equipo_documento_exacto.sql) | 87 | 1 | 0 |
| 132 | [132.compensaciones_referidos_filtros_separados.sql](../../backend/backend_implementacion/132.compensaciones_referidos_filtros_separados.sql) | 163 | 1 | 0 |
| 133 | [133.compensaciones_llamadas_filtros_separados.sql](../../backend/backend_implementacion/133.compensaciones_llamadas_filtros_separados.sql) | 218 | 1 | 0 |
| 134 | [134.compensaciones_tarjetas_filtros_separados.sql](../../backend/backend_implementacion/134.compensaciones_tarjetas_filtros_separados.sql) | 219 | 1 | 0 |
| 135 | [135.compensaciones_calificaciones_filtros_separados.sql](../../backend/backend_implementacion/135.compensaciones_calificaciones_filtros_separados.sql) | 155 | 1 | 0 |
| 136 | [136.compensaciones_safetypay_filtros_separados.sql](../../backend/backend_implementacion/136.compensaciones_safetypay_filtros_separados.sql) | 95 | 1 | 0 |
| 139 | [139.compensaciones_dashboard_estado_grupos.sql](../../backend/backend_implementacion/139.compensaciones_dashboard_estado_grupos.sql) | 55 | 2 | 0 |
| 140 | [140.compensaciones_pagos_actividad.sql](../../backend/backend_implementacion/140.compensaciones_pagos_actividad.sql) | 108 | 1 | 0 |
| 143 | [143.compensaciones_incidencias_lectura_pagos.sql](../../backend/backend_implementacion/143.compensaciones_incidencias_lectura_pagos.sql) | 545 | 4 | 0 |
| 145 | [145.compensaciones_incidencias_lectura_marketing.sql](../../backend/backend_implementacion/145.compensaciones_incidencias_lectura_marketing.sql) | 37 | 1 | 0 |
| 148 | [148.compensaciones_pagos_montos_referencia.sql](../../backend/backend_implementacion/148.compensaciones_pagos_montos_referencia.sql) | 39 | 1 | 0 |
| 150 | [150.compensaciones_pagos_lista_error_manual.sql](../../backend/backend_implementacion/150.compensaciones_pagos_lista_error_manual.sql) | 191 | 1 | 0 |

## 6. Cómo se hace la baja en desarrollo

1. Script `152.compensaciones_baja_sueldos_asistencia.sql` (el siguiente número libre al 22/11/2026), en una sola transacción:
   1. Desactiva menús y permisos de las rutas retiradas.
   2. Elimina las funciones dependientes (lista de la Fase 0, nunca con `CASCADE` a ciegas).
   3. Elimina tablas e historiales, de hijas a padres.
   4. Quita columnas y filas de catálogo.
2. Se valida con **ROLLBACK** en desarrollo: debe terminar sin error y las pruebas de lo que se queda deben seguir pasando.
3. Se instala en desarrollo y se comprueba el cuerpo/ACL de las funciones que quedan, como pide `AGENTS.md`.
4. El script lleva al final la consulta informativa de `DROP FUNCTION` que exige `AGENTS.md`. La consulta no autoriza ejecutar sus resultados.

## 7. Datos de prueba en desarrollo

- Los fixtures persistentes de Ivonne no se tocan.
- Los datos de prueba de asistencia, liquidaciones y cierres se pierden con las tablas; no hay nada productivo en ellos (Compensaciones no está en producción).
- Antes de borrar se exporta un conteo de filas por tabla a `entrega-final/evidencia/` para dejar constancia de qué se descartó.
