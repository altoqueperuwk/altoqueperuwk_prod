# 02. Inventario de consultas y funciones

> Corte: 19/11/2026. **Verificado** significa comprobado en el código local, no ejecutado en desarrollo o producción. **Inferido**, **Propuesto** y **Pendiente** señalan expresamente otros niveles de evidencia.


## Método y lectura de las fichas

Las firmas, RETURNS y fragmentos se extraen de los archivos activos listados al final. Se distinguen **escrituras directas**, **posibles escrituras transitivas** y bloqueos: un prefijo `f_get` no prueba ausencia de efectos. Las relaciones de tablas son referencias léxicas del cuerpo, no un esquema de claves foráneas. Los fragmentos de JOIN/WHERE/cálculo son **extractos no exhaustivos**; la firma y enlace permiten revisar el cuerpo íntegro. Los comentarios de intención se atribuyen a la fuente y no sustituyen la implementación.

Las referencias de consumidor incluyen wrappers declarados: no prueban que cada método esté activo en cada ruta. Los consumidores efectivos de bandeja, KPI y cierre se describen en 01/04. Si una función se llama desde otra, se registra el llamador. Las sobrecargas se conservan separadas; no seleccionar la última declaración sólo por su posición.

## Transporte, errores y concurrencia

[src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts) y [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts) envían `supabase.rpc(fn, params)`. Un error SDK se convierte en excepción; también se rechazan resultados JSON con `error`. No se observó una consulta directa `.from('tabla')` o Edge en las raíces financieras rastreadas. La definición de SELECT y filtros está dentro de las RPC; no hay que inventar una segunda consulta del navegador.

[src/lib/rpc-lock-retry.ts](../../../src/lib/rpc-lock-retry.ts) reintenta únicamente código 55P03 para seis RPC: pago bancario individual/lote, pago de deuda pagado, match individual/múltiple y salida de deuda. Un intento inicial y hasta tres reintentos (750/1500/3000 ms más jitter 0–250 ms). No es un reintento general de red, importación o errores JSON.

Hay `SECURITY DEFINER`, GRANT/REVOKE y algunas guardas JWT en el SQL. Esos textos no certifican ACL/RLS instaladas ni autorización integral por actor. El documento 07 separa las comprobaciones pendientes.

## Índice de funciones por fuente

### 01.core_catalogos_permisos.sql

- [f_get_tb_estado (97)](#f-get-tb-estado-97)
- [f_get_tb_comunidad (558)](#f-get-tb-comunidad-558)
- [f_get_tb_usuario (779)](#f-get-tb-usuario-779)

### 02.core_clientes_servicios_empresas_reglas.sql

- [f_get_tb_cliente (159)](#f-get-tb-cliente-159)
- [f_post_tb_cliente (307)](#f-post-tb-cliente-307)
- [f_patch_tb_cliente (354)](#f-patch-tb-cliente-354)
- [f_get_tb_codigo_servicio (671)](#f-get-tb-codigo-servicio-671)
- [f_get_tb_banco (861)](#f-get-tb-banco-861)
- [f_get_tb_empresa (1076)](#f-get-tb-empresa-1076)
- [f_post_tb_empresa (1149)](#f-post-tb-empresa-1149)
- [f_patch_tb_empresa (1186)](#f-patch-tb-empresa-1186)
- [f_get_tb_empresa_cuenta_bancaria (1327)](#f-get-tb-empresa-cuenta-bancaria-1327)
- [f_post_tb_empresa_cuenta_bancaria (1434)](#f-post-tb-empresa-cuenta-bancaria-1434)
- [f_patch_tb_empresa_cuenta_bancaria (1485)](#f-patch-tb-empresa-cuenta-bancaria-1485)
- [f_get_tb_reglas_efectivizacion (1601)](#f-get-tb-reglas-efectivizacion-1601)
- [f_post_tb_reglas_efectivizacion (1700)](#f-post-tb-reglas-efectivizacion-1700)
- [f_patch_tb_reglas_efectivizacion (1764)](#f-patch-tb-reglas-efectivizacion-1764)
- [f_get_tb_pos (1879)](#f-get-tb-pos-1879)
- [f_get_tb_pos_his (1913)](#f-get-tb-pos-his-1913)
- [f_post_tb_pos (1927)](#f-post-tb-pos-1927)
- [f_patch_tb_pos (1964)](#f-patch-tb-pos-1964)

### 03.operacion_proceso_y_excel.sql

- [f_get_tb_documento_tipo_codigo (622)](#f-get-tb-documento-tipo-codigo-622)
- [f_get_tb_operacion_proceso (650)](#f-get-tb-operacion-proceso-650)
- [f_patch_tb_operacion_proceso_eliminar (874)](#f-patch-tb-operacion-proceso-eliminar-874)
- [f_patch_tb_operacion_proceso_restaurar (1168)](#f-patch-tb-operacion-proceso-restaurar-1168)
- [f_get_tb_operacion_proceso_flag_pendiente_kpi (1269)](#f-get-tb-operacion-proceso-flag-pendiente-kpi-1269)
- [f_get_tb_operacion_comision_efectivizacion_cliente (1291)](#f-get-tb-operacion-comision-efectivizacion-cliente-1291)
- [f_get_tb_operacion_clasificacion_horaria (1350)](#f-get-tb-operacion-clasificacion-horaria-1350)
- [f_get_tb_operacion_clasificacion_horaria_ruta (1407)](#f-get-tb-operacion-clasificacion-horaria-ruta-1407)
- [f_get_tb_operacion_retencion_hardcodeada (1479)](#f-get-tb-operacion-retencion-hardcodeada-1479)
- [f_post_tb_operacion_proceso (1565)](#f-post-tb-operacion-proceso-1565)
- [f_patch_tb_operacion_proceso_base (2255)](#f-patch-tb-operacion-proceso-base-2255)
- [f_patch_tb_operacion_proceso_comision_recurrente (2531)](#f-patch-tb-operacion-proceso-comision-recurrente-2531)
- [f_patch_tb_operacion_proceso_estado (2652)](#f-patch-tb-operacion-proceso-estado-2652)
- [f_patch_tb_operacion_proceso_comision_extra (2708)](#f-patch-tb-operacion-proceso-comision-extra-2708)
- [f_patch_tb_operacion_proceso_usuario (2787)](#f-patch-tb-operacion-proceso-usuario-2787)
- [f_patch_tb_operacion_proceso_derivacion (2827)](#f-patch-tb-operacion-proceso-derivacion-2827)
- [f_patch_tb_operacion_proceso_devolver_derivacion (3007)](#f-patch-tb-operacion-proceso-devolver-derivacion-3007)
- [f_patch_tb_operacion_proceso_retencion (3121)](#f-patch-tb-operacion-proceso-retencion-3121)
- [f_patch_tb_operacion_proceso_empresa (3213)](#f-patch-tb-operacion-proceso-empresa-3213)
- [f_patch_tb_operacion_proceso_pagado (3288)](#f-patch-tb-operacion-proceso-pagado-3288)
- [f_patch_tb_operacion_proceso_pagado_lote (3475)](#f-patch-tb-operacion-proceso-pagado-lote-3475)
- [f_patch_tb_operacion_proceso_directo_caja (3641)](#f-patch-tb-operacion-proceso-directo-caja-3641)
- [f_patch_tb_operacion_proceso_directo_caja_lote (3722)](#f-patch-tb-operacion-proceso-directo-caja-lote-3722)
- [f_patch_tb_operacion_proceso_revertir_directo_caja (3788)](#f-patch-tb-operacion-proceso-revertir-directo-caja-3788)
- [f_patch_tb_operacion_proceso_reanudar (3959)](#f-patch-tb-operacion-proceso-reanudar-3959)
- [f_patch_tb_operacion_proceso_reanudar_post_cierre (4121)](#f-patch-tb-operacion-proceso-reanudar-post-cierre-4121)
- [f_patch_tb_operacion_proceso_reanudar_lote (4226)](#f-patch-tb-operacion-proceso-reanudar-lote-4226)
- [f_get_tb_parse_documento (4324)](#f-get-tb-parse-documento-4324)
- [f_get_tb_parsear_fecha (4368)](#f-get-tb-parsear-fecha-4368)
- [f_get_tb_operacion_calculo_comision_servicio (4416)](#f-get-tb-operacion-calculo-comision-servicio-4416)
- [f_get_tb_operacion_calculo_comision_banco_ingreso (4464)](#f-get-tb-operacion-calculo-comision-banco-ingreso-4464)
- [f_get_tb_operacion_calculo_comision_banco_salida (4516)](#f-get-tb-operacion-calculo-comision-banco-salida-4516)
- [f_get_tb_operacion_proceso_calculo (4576)](#f-get-tb-operacion-proceso-calculo-4576)
- [f_post_tb_operacion_proceso_excel (4654)](#f-post-tb-operacion-proceso-excel-4654)
- [f_post_tb_operacion_proceso_excel_ganancia (5533)](#f-post-tb-operacion-proceso-excel-ganancia-5533)
- [f_get_tb_operacion_carga_excel_rollback (6201)](#f-get-tb-operacion-carga-excel-rollback-6201)
- [f_delete_tb_operacion_carga_excel_rollback (6280)](#f-delete-tb-operacion-carga-excel-rollback-6280)
- [f_patch_tb_operacion_proceso_tipo_recaudacion_sf (6446)](#f-patch-tb-operacion-proceso-tipo-recaudacion-sf-6446)
- [f_patch_tb_operacion_proceso_fuera_horario (6507)](#f-patch-tb-operacion-proceso-fuera-horario-6507)

### 04.pago_deuda.sql

- [f_get_tb_pago_deuda_empresa_comision (50)](#f-get-tb-pago-deuda-empresa-comision-50)
- [f_patch_tb_pago_deuda_empresa_comision (93)](#f-patch-tb-pago-deuda-empresa-comision-93)
- [f_get_tb_pago_deuda_tiene_cierre (181)](#f-get-tb-pago-deuda-tiene-cierre-181)
- [f_get_tb_pago_deuda (248)](#f-get-tb-pago-deuda-248)
- [f_get_tb_pago_deuda_kpi (474)](#f-get-tb-pago-deuda-kpi-474)
- [f_get_tb_pago_deuda_match (584)](#f-get-tb-pago-deuda-match-584)
- [f_get_tb_pago_deuda_match_lote (721)](#f-get-tb-pago-deuda-match-lote-721)
- [f_get_tb_pago_deuda_match_flags_lote (833)](#f-get-tb-pago-deuda-match-flags-lote-833)
- [f_get_tb_pago_deuda_bandeja (906)](#f-get-tb-pago-deuda-bandeja-906)
- [f_patch_tb_pago_deuda_codigo_operacion (1034)](#f-patch-tb-pago-deuda-codigo-operacion-1034)
- [f_sync_tb_pago_deuda_comision_caja (1143)](#f-sync-tb-pago-deuda-comision-caja-1143)
- [f_post_tb_pago_deuda_solicitud (1378)](#f-post-tb-pago-deuda-solicitud-1378)
- [f_patch_tb_pago_deuda_comision_especial (1845)](#f-patch-tb-pago-deuda-comision-especial-1845)
- [f_patch_tb_pago_deuda_comision_extra (1934)](#f-patch-tb-pago-deuda-comision-extra-1934)
- [f_delete_tb_pago_deuda_solicitud (2039)](#f-delete-tb-pago-deuda-solicitud-2039)
- [f_patch_tb_pago_deuda_salida (2168)](#f-patch-tb-pago-deuda-salida-2168)
- [f_patch_tb_pago_deuda_empresa (2363)](#f-patch-tb-pago-deuda-empresa-2363)
- [f_patch_tb_pago_deuda_comision_cuenta (2471)](#f-patch-tb-pago-deuda-comision-cuenta-2471)
- [f_lock_tb_pago_deuda_familia (2574)](#f-lock-tb-pago-deuda-familia-2574)
- [f_patch_tb_pago_deuda_match (2597)](#f-patch-tb-pago-deuda-match-2597)
- [f_patch_tb_pago_deuda_match_multiple (2847)](#f-patch-tb-pago-deuda-match-multiple-2847)
- [f_patch_tb_pago_deuda_pagado (2961)](#f-patch-tb-pago-deuda-pagado-2961)
- [f_patch_tb_pago_deuda_directo (3218)](#f-patch-tb-pago-deuda-directo-3218)
- [f_post_tb_pago_deuda_comision (3293)](#f-post-tb-pago-deuda-comision-3293)
- [f_patch_tb_pago_deuda_reiniciar_transferencia (3353)](#f-patch-tb-pago-deuda-reiniciar-transferencia-3353)
- [f_patch_tb_pago_deuda_derivar_banco (3489)](#f-patch-tb-pago-deuda-derivar-banco-3489)

### 05.ruta_operacion_y_cajas.sql

- [f_get_tb_ruta_operacion_caja (54)](#f-get-tb-ruta-operacion-caja-54)
- [f_get_tb_ruta_operacion_caja_ingreso_principal (129)](#f-get-tb-ruta-operacion-caja-ingreso-principal-129)
- [f_sync_tb_ruta_operacion_caja_principal (158)](#f-sync-tb-ruta-operacion-caja-principal-158)
- [f_patch_tb_ruta_operacion_caja_principal (220)](#f-patch-tb-ruta-operacion-caja-principal-220)
- [f_post_tb_ruta_operacion_caja (286)](#f-post-tb-ruta-operacion-caja-286)
- [f_get_tb_ruta_operacion_kpi (592)](#f-get-tb-ruta-operacion-kpi-592)
- [f_get_tb_ruta_operacion_ganancias_efectivizacion (1437)](#f-get-tb-ruta-operacion-ganancias-efectivizacion-1437)
- [f_get_tb_ruta_operacion_ganancias_efectivizacion_v2 (1534)](#f-get-tb-ruta-operacion-ganancias-efectivizacion-v2-1534)
- [f_sync_tb_ruta_operacion_kpi_operacion (1730)](#f-sync-tb-ruta-operacion-kpi-operacion-1730)
- [f_sync_tb_ruta_operacion_kpi_operacion (1862)](#f-sync-tb-ruta-operacion-kpi-operacion-1862)
- [f_get_tb_operacion_bandeja_badges (1884)](#f-get-tb-operacion-bandeja-badges-1884)
- [f_get_tb_operacion_empresa_badges (1990)](#f-get-tb-operacion-empresa-badges-1990)
- [f_sync_tb_ruta_operacion_kpi_caja (2109)](#f-sync-tb-ruta-operacion-kpi-caja-2109)
- [f_get_tb_caja_operativa (2620)](#f-get-tb-caja-operativa-2620)
- [f_post_tb_caja_operativa (2701)](#f-post-tb-caja-operativa-2701)
- [f_patch_tb_caja_operativa (2813)](#f-patch-tb-caja-operativa-2813)
- [f_patch_tb_caja_operativa_saldo_inicial (2947)](#f-patch-tb-caja-operativa-saldo-inicial-2947)
- [f_get_tb_caja_operativa_cierre (3205)](#f-get-tb-caja-operativa-cierre-3205)
- [f_sync_tb_operacion_cierre_atribucion_v2 (3351)](#f-sync-tb-operacion-cierre-atribucion-v2-3351)
- [f_post_tb_caja_operativa_cierre (3453)](#f-post-tb-caja-operativa-cierre-3453)
- [f_post_tb_caja_operativa_cierre_ruta (4098)](#f-post-tb-caja-operativa-cierre-ruta-4098)
- [f_delete_tb_caja_operativa_cierre_ultimo_dia (4190)](#f-delete-tb-caja-operativa-cierre-ultimo-dia-4190)
- [f_get_tb_ruta_operacion_kpi_safetypay (4317)](#f-get-tb-ruta-operacion-kpi-safetypay-4317)
- [f_get_reporte_cierre (4498)](#f-get-reporte-cierre-4498)
- [f_get_tb_operacion_caja (5443)](#f-get-tb-operacion-caja-5443)
- [f_lock_tb_cajas_operativas (5688)](#f-lock-tb-cajas-operativas-5688)
- [f_sync_tb_caja_operativa_despues_movimiento (5703)](#f-sync-tb-caja-operativa-despues-movimiento-5703)
- [f_post_tb_operacion_caja (5762)](#f-post-tb-operacion-caja-5762)
- [f_post_tb_operacion_caja_contraparte (6027)](#f-post-tb-operacion-caja-contraparte-6027)
- [f_apply_tb_operacion_caja_delta (6135)](#f-apply-tb-operacion-caja-delta-6135)
- [f_patch_tb_operacion_caja_revertir_informativa (6238)](#f-patch-tb-operacion-caja-revertir-informativa-6238)
- [f_post_tb_operacion_caja_desde_proceso (6334)](#f-post-tb-operacion-caja-desde-proceso-6334)
- [f_patch_tb_operacion_caja (6955)](#f-patch-tb-operacion-caja-6955)
- [f_post_tb_operacion_caja_transferencia (7028)](#f-post-tb-operacion-caja-transferencia-7028)
- [f_delete_tb_operacion_caja_manual (7171)](#f-delete-tb-operacion-caja-manual-7171)
- [f_patch_tb_operacion_caja_confirmar_retencion (7291)](#f-patch-tb-operacion-caja-confirmar-retencion-7291)
- [f_patch_tb_operacion_proceso_confirmar_retencion (7412)](#f-patch-tb-operacion-proceso-confirmar-retencion-7412)
- [f_patch_tb_operacion_proceso_retornar_retencion (7529)](#f-patch-tb-operacion-proceso-retornar-retencion-7529)
- [f_get_tb_ruta_operacion_kpi_operaciones_v2 (7893)](#f-get-tb-ruta-operacion-kpi-operaciones-v2-7893)
- [f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2 (8367)](#f-get-tb-ruta-operacion-kpi-cierre-operaciones-v2-8367)
- [f_get_tb_ruta_operacion_gastos_salida_v2 (8700)](#f-get-tb-ruta-operacion-gastos-salida-v2-8700)

### 10.retenciones_scotiabank_banbif.sql

- [f_get_tb_operacion_retencion_bandeja (17)](#f-get-tb-operacion-retencion-bandeja-17)
- [f_get_tb_operacion_bandeja_unificada (270)](#f-get-tb-operacion-bandeja-unificada-270)
- [f_get_tb_operacion_retencion_bandeja_badges (387)](#f-get-tb-operacion-retencion-bandeja-badges-387)
- [f_get_tb_operacion_retencion_empresa_badges (549)](#f-get-tb-operacion-retencion-empresa-badges-549)

### 11.operaciones_asistidas_pos_linkpago.sql

- [f_get_tb_operacion_asistida_kpi (22)](#f-get-tb-operacion-asistida-kpi-22)
- [f_get_tb_operacion_asistida_bandeja (138)](#f-get-tb-operacion-asistida-bandeja-138)
- [f_post_tb_operacion_asistida (270)](#f-post-tb-operacion-asistida-270)
- [f_post_tb_operacion_asistida_pos_sin_envio (798)](#f-post-tb-operacion-asistida-pos-sin-envio-798)
- [f_patch_tb_operacion_asistida_fecha_deposito (1098)](#f-patch-tb-operacion-asistida-fecha-deposito-1098)
- [f_patch_tb_operacion_asistida (1208)](#f-patch-tb-operacion-asistida-1208)

### 12.recaudacion_cortes_abonos.sql

- [f_get_tb_recaudacion_cuenta_flag_retenida (131)](#f-get-tb-recaudacion-cuenta-flag-retenida-131)
- [f_get_tb_calendario_habil_sumar (202)](#f-get-tb-calendario-habil-sumar-202)
- [f_get_tb_calendario_es_habil (264)](#f-get-tb-calendario-es-habil-264)
- [f_get_tb_recaudacion_fecha_liberacion (317)](#f-get-tb-recaudacion-fecha-liberacion-317)
- [f_sync_tb_recaudacion_lotes (412)](#f-sync-tb-recaudacion-lotes-412)
- [f_run_tb_recaudacion_liberar_retenciones (623)](#f-run-tb-recaudacion-liberar-retenciones-623)
- [f_patch_tb_recaudacion_confirmar_si_vencida (713)](#f-patch-tb-recaudacion-confirmar-si-vencida-713)
- [f_get_tb_recaudacion_regla_abono (778)](#f-get-tb-recaudacion-regla-abono-778)
- [f_patch_tb_recaudacion_regla_abono (809)](#f-patch-tb-recaudacion-regla-abono-809)
- [f_get_tb_recaudacion_operacion_info (917)](#f-get-tb-recaudacion-operacion-info-917)
- [f_job_cerrar_cajas_operativas_2230 (978)](#f-job-cerrar-cajas-operativas-2230-978)

### 14.reportes_cierre_caja.sql

- [f_get_tb_reporte_cierre_caja_fechas (8)](#f-get-tb-reporte-cierre-caja-fechas-8)
- [f_get_tb_reporte_cierre_caja_bandeja (32)](#f-get-tb-reporte-cierre-caja-bandeja-32)

### 51.seguridad_catalogos_usuario_admin.sql

- [f_private_sistema_es_admin_actual (4)](#f-private-sistema-es-admin-actual-4)
- [f_get_tb_usuario (24)](#f-get-tb-usuario-24)

<a id="f-get-tb-estado-97"></a>

### f_get_tb_estado — 97

**Fuente:** [backend/backend_implementacion/01.core_catalogos_permisos.sql:97](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L97). **Objetivo:** Intención declarada en la fuente: Consultar estados con filtros opcionales.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/services/estado.service.ts:4](../../../src/services/estado.service.ts#L4).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_nombre IS NULL OR t.nombre ILIKE '%' || p_nombre || '%')
    AND (p_id_usuario IS NULL OR t.id_usuario = p_id_usuario)
-- […]
  ORDER BY t.id;

```

<a id="f-get-tb-comunidad-558"></a>

### f_get_tb_comunidad — 558

**Fuente:** [backend/backend_implementacion/01.core_catalogos_permisos.sql:558](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L558). **Objetivo:** Intención declarada en la fuente: Consultar comunidades con filtros opcionales.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_comunidad`, `tb_estado`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/services/comunidad.service.ts:4](../../../src/services/comunidad.service.ts#L4).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_estado e ON t.id_estado = e.id
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_nombre IS NULL OR t.nombre ILIKE '%' || p_nombre || '%')
    AND (p_id_estado IS NULL OR t.id_estado = p_id_estado)
-- […]
  ORDER BY t.id;

```

<a id="f-get-tb-usuario-779"></a>

### f_get_tb_usuario — 779

**Fuente:** [backend/backend_implementacion/01.core_catalogos_permisos.sql:779](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L779). **Objetivo:** Consultar usuarios y datos relacionados con filtros del contrato; hay más de una definición/sobrecarga en el material alcanzado y debe comprobarse la aplicada.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_username character varying DEFAULT NULL,
  p_password character varying DEFAULT NULL,
  p_email character varying DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_flag_super_admin boolean DEFAULT NULL,
  p_id_rol bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_rol`, `tb_sucursal`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/services/usuario.service.ts:22](../../../src/services/usuario.service.ts#L22).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_rol r ON t.id_rol = r.id
  LEFT JOIN public.tb_estado e ON t.id_estado = e.id
  LEFT JOIN public.tb_sucursal s ON t.id_sucursal = s.id
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_username IS NULL OR t.username ILIKE '%' || p_username || '%')
    AND (p_password IS NULL OR t.password = p_password)
-- […]
  ORDER BY t.id;

```

<a id="f-get-tb-cliente-159"></a>

### f_get_tb_cliente — 159

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:159](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L159). **Objetivo:** Intención declarada en la fuente: Consultar clientes con enriquecimiento de comunidad, estado y usuario.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_tipo_documento bigint DEFAULT NULL,
  p_numero_documento character varying DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_celular bigint DEFAULT NULL,
  p_id_comunidad bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL,
  p_flag_sin_nombre boolean DEFAULT NULL,
  p_flag_sin_celular boolean DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_cliente`, `tb_comunidad`, `tb_estado`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/services/cliente.service.ts:4](../../../src/services/cliente.service.ts#L4); [src/services/cliente.service.ts:10](../../../src/services/cliente.service.ts#L10).

**Llamadores SQL:** `f_post_tb_cliente`, `f_patch_tb_cliente`.

**Dependencia temporal/contextual de entrada:** `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_comunidad c ON t.id_comunidad = c.id
  LEFT JOIN public.tb_estado e ON t.id_estado = e.id
  LEFT JOIN public.tb_usuario u ON t.id_usuario = u.id
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_tipo_documento IS NULL OR t.tipo_documento = p_tipo_documento)
    AND (p_numero_documento IS NULL OR t.numero_documento ILIKE '%' || p_numero_documento || '%')
-- […]
  ORDER BY t.id DESC;

```

<a id="f-post-tb-cliente-307"></a>

### f_post_tb_cliente — 307

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:307](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L307). **Objetivo:** Intención declarada en la fuente: Crear un cliente con un unico Whatsapp.

**Efectos:** escritura directa detectada en `tb_cliente`; la cadena puede escribir en `tb_cliente`. 

**Contrato de entrada exacto:**

```sql
p_tipo_documento bigint,
  p_numero_documento character varying,
  p_nombre character varying DEFAULT NULL,
  p_celular bigint DEFAULT NULL,
  p_id_comunidad bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_cliente`, `tb_estado`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_cliente`.

**Consumidor declarado:** [src/services/cliente.service.ts:16](../../../src/services/cliente.service.ts#L16).

**Llamadores SQL:** `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_post_tb_pago_deuda_solicitud`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  WHERE u.auth_user_id=auth.uid();
  IF auth.uid() IS NOT NULL AND v_actor_id IS NULL THEN RAISE EXCEPTION 'Usuario activo no disponible'; END IF;
  -- Una alta nueva acredita a quien la registra; no confiar en un ID arbitrario del navegador.
  IF v_actor_rol=4 THEN
    IF p_id_usuario IS NOT NULL AND p_id_usuario<>v_actor_id THEN RAISE EXCEPTION 'El usuario creador debe ser el ATC autenticado'; END IF;
    p_id_usuario:=v_actor_id;
  ELSE
-- […]
  INSERT INTO public.tb_cliente (tipo_documento, numero_documento, nombre, celular, id_comunidad, id_estado, id_usuario)
  VALUES (p_tipo_documento, p_numero_documento, p_nombre, p_celular, p_id_comunidad, p_id_estado, p_id_usuario)
  RETURNING id INTO v_id;
```

<a id="f-patch-tb-cliente-354"></a>

### f_patch_tb_cliente — 354

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:354](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L354). **Objetivo:** Intención declarada en la fuente: Actualizar un cliente existente.

**Efectos:** escritura directa detectada en `tb_cliente`; la cadena puede escribir en `tb_cliente`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_tipo_documento bigint DEFAULT NULL,
  p_numero_documento character varying DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_celular bigint DEFAULT NULL,
  p_id_comunidad bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_flag_limpiar_celular boolean DEFAULT false
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_cliente`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_cliente`.

**Consumidor declarado:** [src/services/cliente.service.ts:22](../../../src/services/cliente.service.ts#L22).

**Llamadores SQL:** `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_base`, `f_post_tb_pago_deuda_solicitud`, `f_post_tb_operacion_asistida`, `f_post_tb_operacion_asistida_pos_sin_envio`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  UPDATE public.tb_cliente
  SET tipo_documento = COALESCE(p_tipo_documento, tipo_documento),
      numero_documento = COALESCE(p_numero_documento, numero_documento),
-- […]
      id_usuario = CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=4)
                        THEN id_usuario ELSE COALESCE(id_usuario, p_id_usuario) END
  WHERE id = p_id;

  RETURN (
```

<a id="f-get-tb-codigo-servicio-671"></a>

### f_get_tb_codigo_servicio — 671

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:671](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L671). **Objetivo:** Intención declarada en la fuente: Consultar codigos de servicio con filtros y estado enriquecido.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_tipo character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_codigo_servicio`, `tb_estado`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/services/codigo-servicio.service.ts:4](../../../src/services/codigo-servicio.service.ts#L4).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_estado e ON t.id_estado = e.id
  LEFT JOIN public.tb_usuario u ON t.id_usuario = u.id
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_nombre IS NULL OR t.nombre ILIKE '%' || p_nombre || '%')
    AND (p_tipo IS NULL OR t.tipo ILIKE '%' || p_tipo || '%')
-- […]
  ORDER BY t.id;

```

<a id="f-get-tb-banco-861"></a>

### f_get_tb_banco — 861

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:861](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L861). **Objetivo:** Intención declarada en la fuente: Consultar bancos con filtros opcionales.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_nombre_abreviatura character varying DEFAULT NULL,
  p_nombre_equivalencia jsonb DEFAULT NULL,
  p_flag_permite_deposito boolean DEFAULT NULL,
  p_tipo character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_estado`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/services/banco.service.ts:4](../../../src/services/banco.service.ts#L4).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_estado e ON t.id_estado = e.id
  LEFT JOIN public.tb_usuario u ON t.id_usuario = u.id
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_nombre IS NULL OR t.nombre ILIKE '%' || p_nombre || '%')
    AND (p_nombre_abreviatura IS NULL OR COALESCE(t.nombre_abreviatura, '') ILIKE '%' || p_nombre_abreviatura || '%')
-- […]
  ORDER BY t.id;

```

<a id="f-get-tb-empresa-1076"></a>

### f_get_tb_empresa — 1076

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1076](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1076). **Objetivo:** Intención declarada en la fuente: Consultar empresas con filtros y estado enriquecido.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_abreviatura character varying DEFAULT NULL,
  p_flag_transferencia boolean DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_empresa`, `tb_estado`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/services/empresa.service.ts:4](../../../src/services/empresa.service.ts#L4).

**Llamadores SQL:** `f_post_tb_empresa`, `f_patch_tb_empresa`.

**Dependencia temporal/contextual de entrada:** `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_estado e ON t.id_estado = e.id
  LEFT JOIN public.tb_usuario u ON t.id_usuario = u.id
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_nombre IS NULL OR t.nombre ILIKE '%' || p_nombre || '%')
    AND (p_abreviatura IS NULL OR COALESCE(t.abreviatura, '') ILIKE '%' || p_abreviatura || '%')
-- […]
  ORDER BY t.id;

```

<a id="f-post-tb-empresa-1149"></a>

### f_post_tb_empresa — 1149

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1149](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1149). **Objetivo:** Intención declarada en la fuente: Crear una empresa nueva.

**Efectos:** escritura directa detectada en `tb_empresa`; la cadena puede escribir en `tb_empresa`. 

**Contrato de entrada exacto:**

```sql
p_nombre character varying,
  p_abreviatura character varying DEFAULT NULL,
  p_flag_transferencia boolean DEFAULT false,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_empresa`.

**Dependencias invocadas:** `f_get_tb_empresa`.

**Consumidor declarado:** [src/services/empresa.service.ts:16](../../../src/services/empresa.service.ts#L16).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  INSERT INTO public.tb_empresa (
    nombre, abreviatura, flag_transferencia,
    id_estado, id_usuario
```

<a id="f-patch-tb-empresa-1186"></a>

### f_patch_tb_empresa — 1186

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1186](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1186). **Objetivo:** Intención declarada en la fuente: Actualizar una empresa existente.

**Efectos:** escritura directa detectada en `tb_empresa`; la cadena puede escribir en `tb_empresa`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_nombre character varying DEFAULT NULL,
  p_abreviatura character varying DEFAULT NULL,
  p_flag_transferencia boolean DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_empresa`.

**Dependencias invocadas:** `f_get_tb_empresa`.

**Consumidor declarado:** [src/services/empresa.service.ts:22](../../../src/services/empresa.service.ts#L22).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  UPDATE public.tb_empresa
  SET nombre = COALESCE(p_nombre, nombre),
      abreviatura = COALESCE(p_abreviatura, abreviatura),
-- […]
  WHERE id = p_id;

  RETURN (
```

<a id="f-get-tb-empresa-cuenta-bancaria-1327"></a>

### f_get_tb_empresa_cuenta_bancaria — 1327

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1327](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1327). **Objetivo:** Intención declarada en la fuente: Consultar cuentas bancarias de empresa con empresa y banco enriquecidos.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_id_empresa bigint DEFAULT NULL,
  p_id_banco bigint DEFAULT NULL,
  p_flag_por_sol_comision_banco_ingreso boolean DEFAULT NULL,
  p_comision_itf_ingreso_salida numeric DEFAULT NULL,
  p_comision_banco_ingreso numeric DEFAULT NULL,
  p_comision_minimo_banco_ingreso numeric DEFAULT NULL,
  p_comision_igv_banco_ingreso numeric DEFAULT NULL,
  p_comision_transf_banco_salida numeric DEFAULT NULL,
  p_comision_transf_inter_banco_salida numeric DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/services/empresa-cuenta-bancaria.service.ts:4](../../../src/services/empresa-cuenta-bancaria.service.ts#L4).

**Llamadores SQL:** `f_post_tb_empresa_cuenta_bancaria`, `f_patch_tb_empresa_cuenta_bancaria`.

**Dependencia temporal/contextual de entrada:** `p_id_empresa`, `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_empresa e ON t.id_empresa = e.id
  LEFT JOIN public.tb_banco b ON t.id_banco = b.id
  LEFT JOIN public.tb_estado es ON t.id_estado = es.id
  LEFT JOIN public.tb_usuario u ON t.id_usuario = u.id
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_id_empresa IS NULL OR t.id_empresa = p_id_empresa)
    AND (p_id_banco IS NULL OR t.id_banco = p_id_banco)
-- […]
  ORDER BY t.id;

```

<a id="f-post-tb-empresa-cuenta-bancaria-1434"></a>

### f_post_tb_empresa_cuenta_bancaria — 1434

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1434](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1434). **Objetivo:** Intención declarada en la fuente: Crear una cuenta bancaria operativa asociada a una empresa.

**Efectos:** escritura directa detectada en `tb_empresa_cuenta_bancaria`; la cadena puede escribir en `tb_empresa_cuenta_bancaria`. 

**Contrato de entrada exacto:**

```sql
p_id_empresa bigint,
  p_id_banco bigint,
  p_flag_por_sol_comision_banco_ingreso boolean DEFAULT false,
  p_comision_itf_ingreso_salida numeric DEFAULT 0,
  p_comision_banco_ingreso numeric DEFAULT 0,
  p_comision_minimo_banco_ingreso numeric DEFAULT 0,
  p_comision_igv_banco_ingreso numeric DEFAULT 0,
  p_comision_transf_banco_salida numeric DEFAULT 0,
  p_comision_transf_inter_banco_salida numeric DEFAULT 0,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_empresa_cuenta_bancaria`.

**Dependencias invocadas:** `f_get_tb_empresa_cuenta_bancaria`.

**Consumidor declarado:** [src/services/empresa-cuenta-bancaria.service.ts:16](../../../src/services/empresa-cuenta-bancaria.service.ts#L16).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  INSERT INTO public.tb_empresa_cuenta_bancaria (
    id_empresa, id_banco, flag_por_sol_comision_banco_ingreso,
    comision_itf_ingreso_salida, comision_banco_ingreso,
```

<a id="f-patch-tb-empresa-cuenta-bancaria-1485"></a>

### f_patch_tb_empresa_cuenta_bancaria — 1485

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1485](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1485). **Objetivo:** Intención declarada en la fuente: Actualizar una cuenta bancaria operativa existente.

**Efectos:** escritura directa detectada en `tb_empresa_cuenta_bancaria`; la cadena puede escribir en `tb_empresa_cuenta_bancaria`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_empresa bigint DEFAULT NULL,
  p_id_banco bigint DEFAULT NULL,
  p_flag_por_sol_comision_banco_ingreso boolean DEFAULT NULL,
  p_comision_itf_ingreso_salida numeric DEFAULT NULL,
  p_comision_banco_ingreso numeric DEFAULT NULL,
  p_comision_minimo_banco_ingreso numeric DEFAULT NULL,
  p_comision_igv_banco_ingreso numeric DEFAULT NULL,
  p_comision_transf_banco_salida numeric DEFAULT NULL,
  p_comision_transf_inter_banco_salida numeric DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_empresa_cuenta_bancaria`.

**Dependencias invocadas:** `f_get_tb_empresa_cuenta_bancaria`.

**Consumidor declarado:** [src/services/empresa-cuenta-bancaria.service.ts:22](../../../src/services/empresa-cuenta-bancaria.service.ts#L22).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  SELECT * INTO v_actual FROM public.tb_empresa_cuenta_bancaria WHERE id = p_id LIMIT 1;

  UPDATE public.tb_empresa_cuenta_bancaria
  SET id_empresa = COALESCE(p_id_empresa, id_empresa),
      id_banco = COALESCE(p_id_banco, id_banco),
-- […]
  WHERE id = p_id;

  RETURN (
```

<a id="f-get-tb-reglas-efectivizacion-1601"></a>

### f_get_tb_reglas_efectivizacion — 1601

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1601](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1601). **Objetivo:** Intención declarada en la fuente: Consultar reglas de efectivizacion con enriquecimiento de FK.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_id_codigo_servicio bigint DEFAULT NULL,
  p_id_banco bigint DEFAULT NULL,
  p_id_comunidad bigint DEFAULT NULL,
  p_tipo_deposito character varying DEFAULT NULL,
  p_comision_servicio numeric DEFAULT NULL,
  p_monto_minimo_deposito_servicio numeric DEFAULT NULL,
  p_comision_minima_servicio numeric DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_codigo_servicio`, `tb_comunidad`, `tb_estado`, `tb_reglas_efectivizacion`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/services/reglas-efectivizacion.service.ts:10](../../../src/services/reglas-efectivizacion.service.ts#L10).

**Llamadores SQL:** `f_post_tb_reglas_efectivizacion`, `f_patch_tb_reglas_efectivizacion`.

**Dependencia temporal/contextual de entrada:** `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_codigo_servicio cs ON t.id_codigo_servicio = cs.id
  LEFT JOIN public.tb_banco b ON t.id_banco = b.id
  LEFT JOIN public.tb_comunidad c ON t.id_comunidad = c.id
  LEFT JOIN public.tb_estado e ON t.id_estado = e.id
  LEFT JOIN public.tb_usuario u ON t.id_usuario = u.id
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_id_codigo_servicio IS NULL OR t.id_codigo_servicio = p_id_codigo_servicio)
    AND (p_id_banco IS NULL OR t.id_banco = p_id_banco)
-- […]
  ORDER BY t.id;

```

<a id="f-post-tb-reglas-efectivizacion-1700"></a>

### f_post_tb_reglas_efectivizacion — 1700

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1700](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1700). **Objetivo:** Intención declarada en la fuente: Crear una regla nueva de efectivizacion.

**Efectos:** escritura directa detectada en `tb_reglas_efectivizacion`; la cadena puede escribir en `tb_reglas_efectivizacion`. 

**Contrato de entrada exacto:**

```sql
p_id_codigo_servicio bigint,
  p_id_banco bigint DEFAULT NULL,
  p_id_comunidad bigint DEFAULT NULL,
  p_tipo_deposito character varying DEFAULT NULL,
  p_comision_servicio numeric DEFAULT 0,
  p_monto_minimo_deposito_servicio numeric DEFAULT 0,
  p_comision_minima_servicio numeric DEFAULT 0,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_reglas_efectivizacion`.

**Dependencias invocadas:** `f_get_tb_reglas_efectivizacion`.

**Consumidor declarado:** [src/services/reglas-efectivizacion.service.ts:22](../../../src/services/reglas-efectivizacion.service.ts#L22).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE UPPER(BTRIM(COALESCE(nombre, ''))) = 'ACTIVO'
  ORDER BY id
  LIMIT 1;

-- […]
       WHERE r.id_codigo_servicio = p_id_codigo_servicio
         AND COALESCE(r.id_banco, 0) = COALESCE(p_id_banco, 0)
         AND COALESCE(r.id_comunidad, 0) = COALESCE(p_id_comunidad, 0)
-- […]
  INSERT INTO public.tb_reglas_efectivizacion (
    id_codigo_servicio, id_banco, id_comunidad, tipo_deposito,
    comision_servicio, monto_minimo_deposito_servicio, comision_minima_servicio,
```

<a id="f-patch-tb-reglas-efectivizacion-1764"></a>

### f_patch_tb_reglas_efectivizacion — 1764

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1764](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1764). **Objetivo:** Intención declarada en la fuente: Actualizar una regla de efectivizacion existente.

**Efectos:** escritura directa detectada en `tb_reglas_efectivizacion`; la cadena puede escribir en `tb_reglas_efectivizacion`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_codigo_servicio bigint DEFAULT NULL,
  p_id_banco bigint DEFAULT NULL,
  p_id_comunidad bigint DEFAULT NULL,
  p_tipo_deposito character varying DEFAULT NULL,
  p_comision_servicio numeric DEFAULT NULL,
  p_monto_minimo_deposito_servicio numeric DEFAULT NULL,
  p_comision_minima_servicio numeric DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_reglas_efectivizacion`.

**Dependencias invocadas:** `f_get_tb_reglas_efectivizacion`.

**Consumidor declarado:** [src/services/reglas-efectivizacion.service.ts:29](../../../src/services/reglas-efectivizacion.service.ts#L29).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La regla de efectivizacion no existe.');
  END IF;
-- […]
  WHERE UPPER(BTRIM(COALESCE(nombre, ''))) = 'ACTIVO'
  ORDER BY id
  LIMIT 1;

-- […]
       WHERE r.id <> p_id
         AND r.id_codigo_servicio = v_id_codigo_servicio
         AND COALESCE(r.id_banco, 0) = COALESCE(v_id_banco, 0)
-- […]
  UPDATE public.tb_reglas_efectivizacion
  SET id_codigo_servicio = COALESCE(p_id_codigo_servicio, id_codigo_servicio),
      id_banco = COALESCE(p_id_banco, id_banco),
-- […]
  WHERE id = p_id;

  RETURN (
```

<a id="f-get-tb-pos-1879"></a>

### f_get_tb_pos — 1879

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1879](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1879). **Objetivo:** Intención declarada en la fuente: Consultar el catalogo POS con filtros opcionales y estado enriquecido.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_pos`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/services/pos.service.ts:4](../../../src/services/pos.service.ts#L4).

**Llamadores SQL:** `f_post_tb_pos`, `f_patch_tb_pos`.

**Dependencia temporal/contextual de entrada:** `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_estado e ON e.id = t.id_estado
  LEFT JOIN public.tb_usuario u ON u.id = t.id_usuario
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_nombre IS NULL OR t.nombre ILIKE '%' || p_nombre || '%')
    AND (p_id_estado IS NULL OR t.id_estado = p_id_estado)
-- […]
  ORDER BY t.id;

```

<a id="f-get-tb-pos-his-1913"></a>

### f_get_tb_pos_his — 1913

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1913](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1913). **Objetivo:** Consultar el historial del catálogo de proveedores POS; no es el historial de pagos de una operación.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_pos_his`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/services/pos.service.ts:10](../../../src/services/pos.service.ts#L10).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE p_id IS NULL OR t.id = p_id
  ORDER BY t.fecha_registro DESC, t.id DESC;

```

<a id="f-post-tb-pos-1927"></a>

### f_post_tb_pos — 1927

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1927](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1927). **Objetivo:** Crear un proveedor en el catálogo POS con datos y estado; no registra una transacción de tarjeta.

**Efectos:** escritura directa detectada en `tb_pos`; la cadena puede escribir en `tb_pos`. 

**Contrato de entrada exacto:**

```sql
p_nombre character varying,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_pos`.

**Dependencias invocadas:** `f_get_tb_pos`.

**Consumidor declarado:** [src/services/pos.service.ts:16](../../../src/services/pos.service.ts#L16).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    (SELECT id FROM public.tb_estado WHERE UPPER(BTRIM(COALESCE(nombre, ''))) = 'ACTIVO' ORDER BY id LIMIT 1)
  );
  v_id bigint;
-- […]
  IF v_nombre IS NULL THEN
    RETURN jsonb_build_object('error', 'El nombre del POS es obligatorio.');
  END IF;
-- […]
  IF v_id_estado IS NULL OR NOT EXISTS (SELECT 1 FROM public.tb_estado WHERE id = v_id_estado) THEN
    RETURN jsonb_build_object('error', 'El estado seleccionado no es valido.');
  END IF;
-- […]
  IF EXISTS (SELECT 1 FROM public.tb_pos WHERE LOWER(BTRIM(nombre)) = LOWER(v_nombre)) THEN
    RETURN jsonb_build_object('error', 'Ya existe un POS con ese nombre.');
  END IF;
-- […]
  INSERT INTO public.tb_pos (nombre, id_estado, id_usuario)
  VALUES (v_nombre, v_id_estado, p_id_usuario)
  RETURNING id INTO v_id;
```

<a id="f-patch-tb-pos-1964"></a>

### f_patch_tb_pos — 1964

**Fuente:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1964](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1964). **Objetivo:** Actualizar datos/estado del proveedor POS; no altera por sí misma el pago de sus operaciones.

**Efectos:** escritura directa detectada en `tb_pos`; la cadena puede escribir en `tb_pos`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_nombre character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_pos`.

**Dependencias invocadas:** `f_get_tb_pos`.

**Consumidor declarado:** [src/services/pos.service.ts:22](../../../src/services/pos.service.ts#L22).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  SELECT * INTO v_actual FROM public.tb_pos WHERE id = p_id LIMIT 1;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'El POS no existe.');
  END IF;
-- […]
  IF v_nombre IS NULL THEN
    RETURN jsonb_build_object('error', 'El nombre del POS es obligatorio.');
  END IF;
-- […]
  IF v_id_estado IS NULL OR NOT EXISTS (SELECT 1 FROM public.tb_estado WHERE id = v_id_estado) THEN
    RETURN jsonb_build_object('error', 'El estado seleccionado no es valido.');
  END IF;
-- […]
    WHERE id <> p_id
      AND LOWER(BTRIM(nombre)) = LOWER(v_nombre)
  ) THEN
-- […]
  UPDATE public.tb_pos
  SET nombre = v_nombre,
      id_estado = v_id_estado,
-- […]
  WHERE id = p_id;

  RETURN (SELECT x FROM public.f_get_tb_pos(p_id := p_id) AS x LIMIT 1);
```

<a id="f-get-tb-documento-tipo-codigo-622"></a>

### f_get_tb_documento_tipo_codigo — 622

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:622](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L622). **Objetivo:** Intención declarada en la fuente: Traducir el tipo de documento textual del parseo compacto a un codigo numerico persistible en `tb_cliente`.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_tipo character varying
```

**Resultado declarado:**

```sql
bigint
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_operacion_proceso`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_post_tb_pago_deuda_solicitud`, `f_post_tb_operacion_asistida`, `f_post_tb_operacion_asistida_pos_sin_envio`, `f_patch_tb_operacion_asistida`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
  SELECT CASE UPPER(COALESCE(p_tipo, ''))
    WHEN 'DNI' THEN 1
    WHEN 'CE' THEN 2
    WHEN 'RUC' THEN 3
    ELSE 1
  END;
```

<a id="f-get-tb-operacion-proceso-650"></a>

### f_get_tb_operacion_proceso — 650

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:650](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L650). **Objetivo:** Consultar procesos operativos con filtros de identidad, ruta, contexto, estado y fechas; base de vistas específicas y consulta por ID.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_id_codigo_servicio bigint DEFAULT NULL,
  p_nombre_codigo_servicio character varying DEFAULT NULL,
  p_tipo_servicio character varying DEFAULT NULL,
  p_id_comunidad bigint DEFAULT NULL,
  p_nombre_comunidad character varying DEFAULT NULL,
  p_nombre_tipo_deposito character varying DEFAULT NULL,
  p_id_cliente bigint DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_nombre_cliente character varying DEFAULT NULL,
  p_id_banco_cliente bigint DEFAULT NULL,
  p_nombre_banco_cliente character varying DEFAULT NULL,
  p_monto_deposito_cliente numeric DEFAULT NULL,
  p_codigo_operacion_deposito_cliente character varying DEFAULT NULL,
  p_fecha_deposito_desde timestamp with time zone DEFAULT NULL,
  p_fecha_deposito_hasta timestamp with time zone DEFAULT NULL,
  p_id_empresa_ingreso bigint DEFAULT NULL,
  p_nombre_empresa_ingreso character varying DEFAULT NULL,
  p_id_empresa_cuenta_ingreso bigint DEFAULT NULL,
  p_id_banco_empresa_cuenta_ingreso bigint DEFAULT NULL,
  p_nombre_banco_empresa_cuenta_ingreso character varying DEFAULT NULL,
  p_comision_servicio numeric DEFAULT NULL,
  p_comision_monto_extra_servicio numeric DEFAULT NULL,
  p_resultado_comision_servicio numeric DEFAULT NULL,
  p_id_empresa_salida bigint DEFAULT NULL,
  p_nombre_empresa_salida character varying DEFAULT NULL,
  p_id_empresa_cuenta_salida bigint DEFAULT NULL,
  p_id_banco_empresa_cuenta_salida bigint DEFAULT NULL,
  p_nombre_banco_empresa_cuenta_salida character varying DEFAULT NULL,
  p_resultado_comision_banco_ingreso numeric DEFAULT NULL,
  p_resultado_comision_banco_salida numeric DEFAULT NULL,
  p_monto_transferencia_cliente numeric DEFAULT NULL,
  p_id_banco_cliente_transferencia bigint DEFAULT NULL,
  p_nombre_banco_cliente_transferencia character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_nombre_estado character varying DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL,
  p_id_usuario_reasignado bigint DEFAULT NULL,
  p_nombre_usuario_reasignado character varying DEFAULT NULL,
  p_id_usuario_solicitud bigint DEFAULT NULL,
  p_nombre_usuario_solicitud character varying DEFAULT NULL,
  p_ruta_origen character varying DEFAULT NULL,
  p_ruta_destino character varying DEFAULT NULL,
  p_flag_derivado boolean DEFAULT NULL,
  p_fecha_derivacion_desde timestamp with time zone DEFAULT NULL,
  p_fecha_derivacion_hasta timestamp with time zone DEFAULT NULL,
  p_id_usuario_deriva bigint DEFAULT NULL,
  p_nombre_usuario_deriva character varying DEFAULT NULL,
  p_flag_retenido boolean DEFAULT NULL,
  p_fecha_retencion_desde timestamp with time zone DEFAULT NULL,
  p_fecha_retencion_hasta timestamp with time zone DEFAULT NULL,
  p_id_usuario_retiene bigint DEFAULT NULL,
  p_nombre_usuario_retiene character varying DEFAULT NULL,
  p_motivo_retencion character varying DEFAULT NULL,
  p_fecha_pendiente_desde timestamp with time zone DEFAULT NULL,
  p_fecha_pendiente_hasta timestamp with time zone DEFAULT NULL,
  p_fecha_pagado_desde timestamp with time zone DEFAULT NULL,
  p_fecha_pagado_hasta timestamp with time zone DEFAULT NULL,
  p_error_motivo character varying DEFAULT NULL,
  p_observacion_tiempo character varying DEFAULT NULL,
  p_tipo_facturacion character varying DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL,
  p_id_caja_cierre bigint DEFAULT NULL,
  p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL,
  p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL,
  p_incluir_cerradas boolean DEFAULT false
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:158](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L158).

**Llamadores SQL:** `f_patch_tb_operacion_proceso_restaurar`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_base`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_patch_tb_operacion_proceso_estado`, `f_patch_tb_operacion_proceso_comision_extra`, `f_patch_tb_operacion_proceso_usuario`, `f_patch_tb_operacion_proceso_derivacion`, `f_patch_tb_operacion_proceso_devolver_derivacion`, `f_patch_tb_operacion_proceso_retencion`, `f_patch_tb_operacion_proceso_empresa`, `f_patch_tb_operacion_proceso_pagado`, `f_patch_tb_operacion_proceso_directo_caja`, `f_patch_tb_operacion_proceso_revertir_directo_caja`, `f_patch_tb_operacion_proceso_reanudar`, `f_patch_tb_operacion_proceso_reanudar_post_cierre`, `f_patch_tb_operacion_proceso_tipo_recaudacion_sf`, `f_patch_tb_operacion_proceso_fuera_horario`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_empresa`, `f_patch_tb_pago_deuda_match`, `f_patch_tb_pago_deuda_match_multiple`, `f_patch_tb_pago_deuda_pagado`, `f_patch_tb_pago_deuda_directo`, `f_patch_tb_pago_deuda_reiniciar_transferencia`, `f_patch_tb_pago_deuda_derivar_banco`, `f_patch_tb_operacion_proceso_confirmar_retencion`, `f_patch_tb_operacion_proceso_retornar_retencion`, `f_post_tb_operacion_asistida`, `f_post_tb_operacion_asistida_pos_sin_envio`, `f_patch_tb_operacion_asistida_fecha_deposito`, `f_patch_tb_operacion_asistida`.

**Dependencia temporal/contextual de entrada:** `p_fecha_deposito_desde`, `p_fecha_deposito_hasta`, `p_id_empresa_ingreso`, `p_nombre_empresa_ingreso`, `p_id_empresa_cuenta_ingreso`, `p_id_banco_empresa_cuenta_ingreso`, `p_nombre_banco_empresa_cuenta_ingreso`, `p_id_empresa_salida`, `p_nombre_empresa_salida`, `p_id_empresa_cuenta_salida`, `p_id_banco_empresa_cuenta_salida`, `p_nombre_banco_empresa_cuenta_salida`, `p_ruta_origen`, `p_ruta_destino`, `p_fecha_derivacion_desde`, `p_fecha_derivacion_hasta`, `p_fecha_retencion_desde`, `p_fecha_retencion_hasta`, `p_fecha_pendiente_desde`, `p_fecha_pendiente_hasta`, `p_fecha_pagado_desde`, `p_fecha_pagado_hasta`, `p_fecha_registro_desde`, `p_fecha_registro_hasta`, `p_id_caja_cierre`, `p_fecha_caja_cierre_desde`, `p_fecha_caja_cierre_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_id_estado IS NOT NULL OR COALESCE(t.id_estado, 0) <> 10)
    AND (p_id_codigo_servicio IS NULL OR t.id_codigo_servicio = p_id_codigo_servicio)
-- […]
  ORDER BY
    CASE
      WHEN LOWER(BTRIM(COALESCE(p_ruta_destino, p_ruta_origen, ''))) IN (
```

<a id="f-patch-tb-operacion-proceso-eliminar-874"></a>

### f_patch_tb_operacion_proceso_eliminar — 874

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:874](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L874). **Objetivo:** Intención declarada en la fuente: Aplicar soft delete conservando un snapshot para restaurar. Link Pago y POS pagado admiten administrador o jefe de tienda autenticados. Las demas rutas conservan sus validaciones y reversiones de caja.

**Efectos:** escritura directa detectada en `tb_caja_operativa`, `tb_operacion_proceso_eliminada`, `tb_operacion_caja`, `tb_operacion_proceso`; la cadena puede escribir en `tb_caja_operativa`, `tb_operacion_proceso_eliminada`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_operacion_proceso_eliminada`, `tb_rol`, `tb_usuario`.

**Dependencias invocadas:** `f_apply_tb_operacion_caja_delta`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:297](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L297).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
  IF v_es_linkpago OR v_es_pos_pagado THEN
    IF auth.uid() IS NULL THEN
      RETURN jsonb_build_object('error', 'Sesion autenticada requerida para eliminar Link Pago o POS pagado.');
    END IF;
-- […]
    LEFT JOIN public.tb_rol r ON r.id = u.id_rol
    WHERE u.auth_user_id = auth.uid()
       OR (
         u.auth_user_id IS NULL
-- […]
    ORDER BY (u.auth_user_id = auth.uid()) DESC NULLS LAST, u.id
    LIMIT 1;

    IF NOT COALESCE(v_actor_autorizado, false) THEN
      RETURN jsonb_build_object('error', 'Solo administrador o jefe de tienda activo puede eliminar Link Pago o POS pagado.');
    END IF;
    IF p_id_usuario IS NOT NULL AND p_id_usuario IS DISTINCT FROM v_actor_id THEN
      RETURN jsonb_build_object('error', 'El usuario indicado no corresponde a la sesion autenticada.');
    END IF;
-- […]
       LEFT JOIN public.tb_rol r ON r.id = u.id_rol
-- […]
    LOOP
      PERFORM public.f_apply_tb_operacion_caja_delta(
-- […]
        p_monto_ingreso := v_mov.monto_ingreso,
        p_monto_gasto := v_mov.monto_gasto,
        p_monto_ganancia := v_mov.monto_ganancia,
        p_monto_salida := v_mov.monto_salida,
        p_flag_contabiliza_operacion := v_mov.flag_contabiliza_operacion,
        p_factor := -1,
-- […]
      UPDATE public.tb_operacion_caja
      SET id_operacion_caja_relacionada = NULL
      WHERE id_operacion_caja_relacionada = v_mov.id;

      DELETE FROM public.tb_operacion_caja WHERE id = v_mov.id;
    END LOOP;
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET id_estado = v_estado_eliminado_id,
      nombre_estado = v_estado_eliminado_nombre,
-- […]
  WHERE id = p_id;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta, v_usuario);
  IF NOT v_es_linkpago THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(v_ruta, v_usuario);
  END IF;
```

<a id="f-patch-tb-operacion-proceso-restaurar-1168"></a>

### f_patch_tb_operacion_proceso_restaurar — 1168

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:1168](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L1168). **Objetivo:** Intención declarada en la fuente: Restaurar una operacion eliminada al estado y flujo que tenia antes del soft delete, reconstruyendo sus movimientos abiertos.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`, `tb_operacion_proceso_eliminada`; la cadena puede escribir en `tb_operacion_proceso`, `tb_operacion_proceso_eliminada`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_operacion_proceso`, `tb_operacion_proceso_eliminada`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_post_tb_operacion_caja_desde_proceso`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:301](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L301).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
  WHERE id_operacion_proceso = p_id
  FOR UPDATE;

  IF v_backup.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No existe respaldo para restaurar la operacion.');
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET id_estado = v_previous_id,
      nombre_estado = v_previous_name,
-- […]
  WHERE id = p_id;

  FOR v_mov IN SELECT value FROM jsonb_array_elements(v_backup.movimientos_snapshot)
-- […]
    IF v_restored IS NULL OR v_restored ? 'error' THEN
      RAISE EXCEPTION '%', COALESCE(v_restored->>'error', 'No se pudo reconstruir un movimiento de la operacion.');
    END IF;
-- […]
  DELETE FROM public.tb_operacion_proceso_eliminada WHERE id_operacion_proceso = p_id;

  RETURN (
-- […]
  UPDATE public.tb_operacion_proceso
  SET id_estado = 10,
      nombre_estado = COALESCE((SELECT nombre FROM public.tb_estado WHERE id = 10), 'Eliminado'),
      flag_retenido = false
  WHERE id = p_id;
  RETURN jsonb_build_object('error', SQLERRM);
END;
```

<a id="f-get-tb-operacion-proceso-flag-pendiente-kpi-1269"></a>

### f_get_tb_operacion_proceso_flag_pendiente_kpi — 1269

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:1269](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L1269). **Objetivo:** Intención declarada en la fuente: Determinar si una operacion debe sumar al KPI materializado `pendiente_depositar` de la ruta.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_nombre_estado character varying,
  p_flag_retenido boolean DEFAULT false
```

**Resultado declarado:**

```sql
boolean
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_get_tb_ruta_operacion_kpi`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
  SELECT CASE
    WHEN COALESCE(p_flag_retenido, false) THEN false
    WHEN UPPER(BTRIM(COALESCE(p_nombre_estado, ''))) IN ('PENDIENTE', 'RECHAZADO') THEN true
    ELSE false
  END;
```

<a id="f-get-tb-operacion-comision-efectivizacion-cliente-1291"></a>

### f_get_tb_operacion_comision_efectivizacion_cliente — 1291

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:1291](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L1291). **Objetivo:** Intención declarada en la fuente: Resolver la comision efectiva de Efectivizacion considerando la configuracion recurrente del cliente. Las rutas asistidas no llaman esta funcion.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id_cliente bigint,
  p_monto_deposito_cliente numeric,
  p_comision_servicio_regla numeric,
  p_monto_minimo_deposito_servicio numeric,
  p_comision_minima_servicio numeric
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_cliente`.

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_servicio`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_base`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_patch_tb_operacion_proceso_revertir_directo_caja`, `f_post_tb_operacion_proceso_excel`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_id_cliente IS NOT NULL THEN
    SELECT c.comision_servicio_recurrente, c.comision_monto_extra_servicio_recurrente
    INTO v_porcentaje_recurrente, v_extra_recurrente
-- […]
    WHERE c.id = p_id_cliente
    LIMIT 1;
  END IF;
```

<a id="f-get-tb-operacion-clasificacion-horaria-1350"></a>

### f_get_tb_operacion_clasificacion_horaria — 1350

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:1350](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L1350). **Objetivo:** Clasificación temporal general con hora de corte; no es idéntica a todas las variantes por ruta.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_fecha_deposito timestamp with time zone,
  p_fecha_referencia timestamp with time zone DEFAULT now(),
  p_hora_corte time DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_get_tb_operacion_clasificacion_horaria_ruta`.

**Dependencia temporal/contextual de entrada:** `p_fecha_deposito`, `p_fecha_referencia`, `p_hora_corte`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_fecha_deposito IS NULL OR p_hora_corte IS NULL THEN
    RETURN jsonb_build_object('flag_fuera_horario', false, 'flag_retenido', false);
  END IF;
-- […]
  v_deposito_local := p_fecha_deposito AT TIME ZONE 'America/Lima';
  v_referencia_local := COALESCE(p_fecha_referencia, now()) AT TIME ZONE 'America/Lima';
  v_es_ayer := v_deposito_local::date = v_referencia_local::date - 1;
  v_es_hoy := v_deposito_local::date = v_referencia_local::date
-- […]
  IF v_es_ayer AND p_hora_corte = '00:00:00'::time THEN
    v_fuera_horario := true;
  ELSIF v_es_ayer AND v_deposito_local::time < p_hora_corte THEN
```

<a id="f-get-tb-operacion-clasificacion-horaria-ruta-1407"></a>

### f_get_tb_operacion_clasificacion_horaria_ruta — 1407

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:1407](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L1407). **Objetivo:** Clasificación por ruta que conserva una ventana 21:00 diferente de la variante hardcodeada; requiere contrastar el consumidor.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_fecha_deposito timestamp with time zone,
  p_fecha_referencia timestamp with time zone DEFAULT now(),
  p_ruta character varying DEFAULT NULL,
  p_hora_corte time DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** `f_get_tb_operacion_clasificacion_horaria`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_deposito`, `p_fecha_referencia`, `p_ruta`, `p_hora_corte`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF LOWER(BTRIM(COALESCE(p_ruta, ''))) NOT IN ('scotiabank', 'banbif') THEN
    RETURN public.f_get_tb_operacion_clasificacion_horaria(
      p_fecha_deposito,
-- […]
  IF p_fecha_deposito IS NULL THEN
    RETURN jsonb_build_object('flag_fuera_horario', false, 'flag_retenido', false);
  END IF;
-- […]
  IF p_hora_corte IS NULL THEN
    RETURN jsonb_build_object('flag_fuera_horario', false, 'flag_retenido', false);
  END IF;
-- […]
  v_deposito_local := p_fecha_deposito AT TIME ZONE 'America/Lima';
  v_referencia_local := COALESCE(p_fecha_referencia, now()) AT TIME ZONE 'America/Lima';
  v_inicio_ventana := (v_referencia_local::date - 1) + '21:00:00'::time;
  v_fin_ventana := v_referencia_local::date + '21:00:00'::time;
```

<a id="f-get-tb-operacion-retencion-hardcodeada-1479"></a>

### f_get_tb_operacion_retencion_hardcodeada — 1479

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:1479](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L1479). **Objetivo:** Clasificar retención con ocho tuplas fijas de empresa/cuenta/banco; no lee la configuración general de abonos.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id_empresa bigint,
  p_id_empresa_cuenta_bancaria bigint,
  p_id_banco bigint,
  p_fecha_deposito timestamp with time zone
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_retencion`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`.

**Dependencia temporal/contextual de entrada:** `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_fecha_deposito`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF v_aplica_retencion AND p_fecha_deposito IS NOT NULL THEN
    v_deposito_local := p_fecha_deposito AT TIME ZONE 'America/Lima';
    v_referencia_local := CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima';
    IF v_hora_corte = '00:00:00'::time THEN
      v_inicio_ventana := v_referencia_local::date;
      v_fin_ventana := v_referencia_local::date + 1;
```

<a id="f-post-tb-operacion-proceso-1565"></a>

### f_post_tb_operacion_proceso — 1565

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:1565](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L1565). **Objetivo:** Intención declarada en la fuente: Crear una operacion manual ya resuelta y con resultados congelados. Uso esperado: - registro manual desde Operaciones - insercion programatica cuando el frontend ya resolvio la regla aplicada Regla de fase: - la operacion se registra en `tb_operacion_proceso` - el impacto de caja se delega a `f_post_tb_operacion_caja_desde_proceso` - si la ruta bancaria viene informada, el ingreso se valida contra el banco de la ruta; la caja primaria solo se usa como default si no llega empresa

**Efectos:** escritura directa detectada en `tb_cliente`, `tb_operacion_proceso`; la cadena puede escribir en `tb_cliente`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`, `tb_recaudacion_lote`, `tb_recaudacion_lote_operacion`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_codigo_servicio bigint DEFAULT NULL,
  p_nombre_codigo_servicio character varying DEFAULT NULL,
  p_tipo_servicio character varying DEFAULT NULL,
  p_id_comunidad bigint DEFAULT NULL,
  p_nombre_comunidad character varying DEFAULT NULL,
  p_nombre_tipo_deposito character varying DEFAULT NULL,
  p_id_cliente bigint DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_nombre_cliente character varying DEFAULT NULL,
  p_id_banco_cliente bigint DEFAULT NULL,
  p_nombre_banco_cliente character varying DEFAULT NULL,
  p_monto_deposito_cliente numeric DEFAULT NULL,
  p_codigo_operacion_deposito_cliente character varying DEFAULT NULL,
  p_fecha_deposito_cliente timestamp with time zone DEFAULT NULL,
  p_id_empresa_ingreso bigint DEFAULT NULL,
  p_nombre_empresa_ingreso character varying DEFAULT NULL,
  p_id_empresa_cuenta_ingreso bigint DEFAULT NULL,
  p_id_banco_empresa_cuenta_ingreso bigint DEFAULT NULL,
  p_nombre_banco_empresa_cuenta_ingreso character varying DEFAULT NULL,
  p_flag_por_sol_comision_banco_ingreso boolean DEFAULT NULL,
  p_comision_banco_ingreso numeric DEFAULT NULL,
  p_comision_minimo_banco_ingreso numeric DEFAULT NULL,
  p_comision_igv_banco_ingreso numeric DEFAULT NULL,
  p_resultado_comision_banco_ingreso numeric DEFAULT NULL,
  p_monto_itf_ingreso numeric DEFAULT NULL,
  p_comision_servicio numeric DEFAULT NULL,
  p_monto_minimo_deposito_servicio numeric DEFAULT NULL,
  p_comision_minima_servicio numeric DEFAULT NULL,
  p_comision_monto_extra_servicio numeric DEFAULT NULL,
  p_resultado_comision_servicio numeric DEFAULT NULL,
  p_id_empresa_salida bigint DEFAULT NULL,
  p_nombre_empresa_salida character varying DEFAULT NULL,
  p_id_empresa_cuenta_salida bigint DEFAULT NULL,
  p_id_banco_empresa_cuenta_salida bigint DEFAULT NULL,
  p_nombre_banco_empresa_cuenta_salida character varying DEFAULT NULL,
  p_comision_transf_banco_salida numeric DEFAULT NULL,
  p_comision_transf_inter_banco_salida numeric DEFAULT NULL,
  p_resultado_comision_banco_salida numeric DEFAULT NULL,
  p_monto_transferencia_cliente numeric DEFAULT NULL,
  p_monto_itf_salida numeric DEFAULT NULL,
  p_id_banco_cliente_transferencia bigint DEFAULT NULL,
  p_nombre_banco_cliente_transferencia character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_nombre_estado character varying DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL,
  p_id_usuario_reasignado bigint DEFAULT NULL,
  p_nombre_usuario_reasignado character varying DEFAULT NULL,
  p_id_usuario_solicitud bigint DEFAULT NULL,
  p_nombre_usuario_solicitud character varying DEFAULT NULL,
  p_ruta_origen character varying DEFAULT NULL,
  p_ruta_destino character varying DEFAULT NULL,
  p_flag_derivado boolean DEFAULT false,
  p_fecha_derivacion timestamp with time zone DEFAULT NULL,
  p_id_usuario_deriva bigint DEFAULT NULL,
  p_nombre_usuario_deriva character varying DEFAULT NULL,
  p_flag_retenido boolean DEFAULT false,
  p_fecha_retencion timestamp with time zone DEFAULT NULL,
  p_id_usuario_retiene bigint DEFAULT NULL,
  p_nombre_usuario_retiene character varying DEFAULT NULL,
  p_motivo_retencion text DEFAULT NULL,
  p_fecha_pendiente timestamp with time zone DEFAULT NULL,
  p_fecha_pagado timestamp with time zone DEFAULT NULL,
  p_error_motivo character varying DEFAULT NULL,
  p_observacion_tiempo text DEFAULT NULL,
  p_tipo_facturacion character varying DEFAULT NULL,
  p_ruta_actual character varying DEFAULT NULL,
  p_tipo_documento_cliente bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_cliente`, `tb_codigo_servicio`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_proceso`, `tb_reglas_efectivizacion`.

**Dependencias invocadas:** `f_get_tb_documento_tipo_codigo`, `f_get_tb_operacion_calculo_comision_banco_ingreso`, `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_calculo_comision_servicio`, `f_get_tb_operacion_comision_efectivizacion_cliente`, `f_get_tb_operacion_proceso`, `f_get_tb_operacion_retencion_hardcodeada`, `f_get_tb_ruta_operacion_caja_ingreso_principal`, `f_patch_tb_cliente`, `f_patch_tb_recaudacion_confirmar_si_vencida`, `f_post_tb_operacion_caja_desde_proceso`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:210](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L210).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_deposito_cliente`, `p_id_empresa_ingreso`, `p_nombre_empresa_ingreso`, `p_id_empresa_cuenta_ingreso`, `p_id_banco_empresa_cuenta_ingreso`, `p_nombre_banco_empresa_cuenta_ingreso`, `p_id_empresa_salida`, `p_nombre_empresa_salida`, `p_id_empresa_cuenta_salida`, `p_id_banco_empresa_cuenta_salida`, `p_nombre_banco_empresa_cuenta_salida`, `p_ruta_origen`, `p_ruta_destino`, `p_fecha_derivacion`, `p_fecha_retencion`, `p_fecha_pendiente`, `p_fecha_pagado`, `p_ruta_actual`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    WHERE cs.id = p_id_codigo_servicio
      AND LOWER(BTRIM(cs.nombre)) = 'safetypay'
  ) INTO v_es_safetypay;
  IF p_monto_deposito_cliente IS NOT NULL THEN
    p_monto_deposito_cliente := ROUND(p_monto_deposito_cliente::numeric, 2);
  END IF;

-- […]
  IF v_tipo_servicio IS NULL AND p_id_codigo_servicio IS NOT NULL THEN
    SELECT cs.tipo
    INTO v_tipo_servicio
-- […]
    WHERE cs.id = p_id_codigo_servicio
    LIMIT 1;
  END IF;
-- […]
  IF v_cliente_id IS NULL AND COALESCE(p_dni_cliente, '') <> '' THEN
    p_dni_cliente := REGEXP_REPLACE(COALESCE(p_dni_cliente, ''), '[^0-9]', '', 'g');

    IF p_tipo_documento_cliente IS NOT NULL THEN
      IF p_tipo_documento_cliente NOT IN (1, 2) THEN
        RETURN jsonb_build_object('error', 'Tipo de documento invalido.');
      END IF;
-- […]
      IF v_tipo_documento = 1 AND LENGTH(p_dni_cliente) <> 8 THEN
        RETURN jsonb_build_object('error', 'El DNI debe tener exactamente 8 dígitos.');
      END IF;
-- […]
      IF v_tipo_documento = 2 AND LENGTH(p_dni_cliente) <> 9 THEN
-- […]
    AND r.id_estado  = (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1)
  LIMIT 1;

  IF v_regla.id IS NULL THEN
    RETURN jsonb_build_object(
      'error', 'No se encontro una regla activa de efectivizacion para la combinacion seleccionada.'
-- […]
  IF v_sincroniza_cliente THEN
    v_comision_efectivizacion := public.f_get_tb_operacion_comision_efectivizacion_cliente(
      v_cliente_id,
-- […]
  INSERT INTO public.tb_operacion_proceso (
    id_codigo_servicio,
    nombre_codigo_servicio,
-- […]
  IF v_caja_result ? 'error' THEN
    RETURN v_caja_result;
  END IF;
-- […]
  IF to_regprocedure('public.f_patch_tb_recaudacion_confirmar_si_vencida(bigint,bigint,character varying)') IS NOT NULL THEN
    PERFORM public.f_patch_tb_recaudacion_confirmar_si_vencida(v_id, p_id_usuario, p_nombre_usuario);
  END IF;
-- […]
  IF UPPER(COALESCE(p_nombre_estado, '')) = 'PAGADO' THEN
    v_caja_result := public.f_post_tb_operacion_caja_desde_proceso(
      p_id_operacion_proceso := v_id,
-- […]
    IF v_caja_result ? 'error' THEN
      RETURN v_caja_result;
    END IF;
```

<a id="f-patch-tb-operacion-proceso-base-2255"></a>

### f_patch_tb_operacion_proceso_base — 2255

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:2255](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L2255). **Objetivo:** Intención declarada en la fuente: Actualizar la base operativa de una operacion sin entrar todavia a acciones especiales como pagado, reanudacion o carga masiva. Casos de uso: - editar operacion manual - autoguardado inline - recalculo posterior a cambios de comunidad, banco, empresa o transferencia Restriccion: - esta fase solo persiste cambios operativos congelados - no debe generar efectos contables

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_cliente`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_tipo_servicio character varying DEFAULT NULL,
  p_id_comunidad bigint DEFAULT NULL,
  p_nombre_comunidad character varying DEFAULT NULL,
  p_nombre_tipo_deposito character varying DEFAULT NULL,
  p_id_cliente bigint DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_nombre_cliente character varying DEFAULT NULL,
  p_id_banco_cliente bigint DEFAULT NULL,
  p_nombre_banco_cliente character varying DEFAULT NULL,
  p_monto_deposito_cliente numeric DEFAULT NULL,
  p_codigo_operacion_deposito_cliente character varying DEFAULT NULL,
  p_fecha_deposito_cliente timestamp with time zone DEFAULT NULL,
  p_id_empresa_ingreso bigint DEFAULT NULL,
  p_nombre_empresa_ingreso character varying DEFAULT NULL,
  p_id_empresa_cuenta_ingreso bigint DEFAULT NULL,
  p_id_banco_empresa_cuenta_ingreso bigint DEFAULT NULL,
  p_nombre_banco_empresa_cuenta_ingreso character varying DEFAULT NULL,
  p_flag_por_sol_comision_banco_ingreso boolean DEFAULT NULL,
  p_comision_banco_ingreso numeric DEFAULT NULL,
  p_comision_minimo_banco_ingreso numeric DEFAULT NULL,
  p_comision_igv_banco_ingreso numeric DEFAULT NULL,
  p_resultado_comision_banco_ingreso numeric DEFAULT NULL,
  p_monto_itf_ingreso numeric DEFAULT NULL,
  p_comision_servicio numeric DEFAULT NULL,
  p_monto_minimo_deposito_servicio numeric DEFAULT NULL,
  p_comision_minima_servicio numeric DEFAULT NULL,
  p_comision_monto_extra_servicio numeric DEFAULT NULL,
  p_resultado_comision_servicio numeric DEFAULT NULL,
  p_id_empresa_salida bigint DEFAULT NULL,
  p_nombre_empresa_salida character varying DEFAULT NULL,
  p_id_empresa_cuenta_salida bigint DEFAULT NULL,
  p_id_banco_empresa_cuenta_salida bigint DEFAULT NULL,
  p_nombre_banco_empresa_cuenta_salida character varying DEFAULT NULL,
  p_comision_transf_banco_salida numeric DEFAULT NULL,
  p_comision_transf_inter_banco_salida numeric DEFAULT NULL,
  p_resultado_comision_banco_salida numeric DEFAULT NULL,
  p_monto_transferencia_cliente numeric DEFAULT NULL,
  p_monto_itf_salida numeric DEFAULT NULL,
  p_id_banco_cliente_transferencia bigint DEFAULT NULL,
  p_nombre_banco_cliente_transferencia character varying DEFAULT NULL,
  p_tipo_facturacion character varying DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL,
  p_id_usuario_reasignado bigint DEFAULT NULL,
  p_nombre_usuario_reasignado character varying DEFAULT NULL,
  p_id_usuario_solicitud bigint DEFAULT NULL,
  p_nombre_usuario_solicitud character varying DEFAULT NULL,
  p_ruta_origen character varying DEFAULT NULL,
  p_ruta_destino character varying DEFAULT NULL,
  p_flag_derivado boolean DEFAULT NULL,
  p_fecha_derivacion timestamp with time zone DEFAULT NULL,
  p_id_usuario_deriva bigint DEFAULT NULL,
  p_nombre_usuario_deriva character varying DEFAULT NULL,
  p_flag_retenido boolean DEFAULT NULL,
  p_fecha_retencion timestamp with time zone DEFAULT NULL,
  p_id_usuario_retiene bigint DEFAULT NULL,
  p_nombre_usuario_retiene character varying DEFAULT NULL,
  p_motivo_retencion text DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_reglas_efectivizacion`.

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_banco_ingreso`, `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_comision_efectivizacion_cliente`, `f_get_tb_operacion_proceso`, `f_patch_tb_cliente`, `f_post_tb_operacion_caja_desde_proceso`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:230](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L230).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_deposito_cliente`, `p_id_empresa_ingreso`, `p_nombre_empresa_ingreso`, `p_id_empresa_cuenta_ingreso`, `p_id_banco_empresa_cuenta_ingreso`, `p_nombre_banco_empresa_cuenta_ingreso`, `p_id_empresa_salida`, `p_nombre_empresa_salida`, `p_id_empresa_cuenta_salida`, `p_id_banco_empresa_cuenta_salida`, `p_nombre_banco_empresa_cuenta_salida`, `p_ruta_origen`, `p_ruta_destino`, `p_fecha_derivacion`, `p_fecha_retencion`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  UPDATE public.tb_operacion_proceso
  SET tipo_servicio = COALESCE(p_tipo_servicio, tipo_servicio),
      id_comunidad = COALESCE(p_id_comunidad, id_comunidad),
-- […]
  WHERE id = p_id;

  v_ruta_actual := COALESCE(v_actual.ruta_destino, v_actual.ruta_origen);
-- […]
  WHERE id = p_id
  LIMIT 1;

-- […]
    WHERE r.id_codigo_servicio = v_actualizada.id_codigo_servicio
      AND r.id_banco = v_actualizada.id_banco_empresa_cuenta_ingreso
      AND r.id_comunidad = p_id_comunidad
-- […]
      AND r.id_estado = (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1)
    LIMIT 1;

    IF v_regla_recurrente.id IS NULL THEN
      RETURN jsonb_build_object('error', 'No se encontro una regla activa para la nueva comunidad.');
    END IF;
-- […]
    UPDATE public.tb_operacion_proceso
    SET comision_servicio = (v_calc_recurrente->>'comision_servicio')::numeric,
        monto_minimo_deposito_servicio = (v_calc_recurrente->>'monto_minimo_deposito_servicio')::numeric,
-- […]
    WHERE id = p_id;
  END IF;

-- […]
  IF v_sync_result ? 'error' THEN
    RETURN v_sync_result;
  END IF;
-- […]
       WHERE c.id_operacion_proceso = p_id
         AND c.tipo_movimiento = 'SALIDA'
     ) THEN
-- […]
    IF v_sync_result ? 'error' THEN
      RETURN v_sync_result;
    END IF;
-- […]
  IF v_ruta_actual IS NOT NULL THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(
      v_ruta_actual,
-- […]
  IF v_ruta_final IS DISTINCT FROM v_ruta_actual THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(
      v_ruta_final,
```

<a id="f-patch-tb-operacion-proceso-comision-recurrente-2531"></a>

### f_patch_tb_operacion_proceso_comision_recurrente — 2531

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:2531](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L2531). **Objetivo:** Guardar o limpiar la comisión especial/extra recurrente del cliente y recalcular la efectivización elegible. Rechaza pagada, eliminada, retenida o derivada congelada; selecciona regla activa del banco y comunidad.

**Efectos:** escritura directa detectada en `tb_cliente`, `tb_operacion_proceso`; la cadena puede escribir en `tb_cliente`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_tipo_comision character varying,
  p_valor numeric DEFAULT NULL,
  p_limpiar boolean DEFAULT false,
  p_ruta_actual character varying DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_cliente`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_reglas_efectivizacion`.

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_banco_ingreso`, `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_comision_efectivizacion_cliente`, `f_get_tb_operacion_proceso`, `f_post_tb_operacion_caja_desde_proceso`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:238](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L238).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta_actual`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  SELECT * INTO v_op FROM public.tb_operacion_proceso WHERE id = p_id FOR UPDATE;
  IF NOT FOUND THEN RETURN jsonb_build_object('error', 'La operacion no existe.'); END IF;
  IF UPPER(BTRIM(COALESCE(v_op.tipo_servicio, ''))) <> 'EFECTIVIZACION'
     OR LOWER(BTRIM(COALESCE(v_op.ruta_origen, v_op.ruta_destino, ''))) NOT IN ('bcp','bbva','scotiabank','banbif','interbank','safetypay') THEN
-- […]
  IF UPPER(BTRIM(COALESCE(v_op.nombre_estado, ''))) IN ('PAGADO','ELIMINADO') OR COALESCE(v_op.flag_retenido, false) THEN
    RETURN jsonb_build_object('error', 'La operacion no permite modificar comisiones recurrentes.');
  END IF;
-- […]
  IF v_tipo NOT IN ('especial','extra') THEN RETURN jsonb_build_object('error', 'Tipo de comision recurrente invalido.'); END IF;
  IF NOT p_limpiar AND p_valor IS NULL THEN RETURN jsonb_build_object('error', 'Ingresa un valor o utiliza la opcion de limpiar.'); END IF;
  IF NOT p_limpiar AND p_valor < 0 THEN RETURN jsonb_build_object('error', 'La comision recurrente debe ser mayor o igual a 0.'); END IF;
  IF v_tipo = 'extra' AND NOT p_limpiar AND p_valor <> trunc(p_valor) THEN RETURN jsonb_build_object('error', 'La comision extra recurrente debe ser un monto entero en soles.'); END IF;
  v_cliente_id := v_op.id_cliente;
  IF v_cliente_id IS NULL THEN
    SELECT c.id INTO v_cliente_id
    FROM public.tb_cliente c
    WHERE c.numero_documento = REGEXP_REPLACE(COALESCE(v_op.dni_cliente, ''), '[^0-9]', '', 'g')
      AND c.tipo_documento = CASE WHEN LENGTH(REGEXP_REPLACE(COALESCE(v_op.dni_cliente, ''), '[^0-9]', '', 'g')) = 9 THEN 2 ELSE 1 END
    LIMIT 1;
-- […]
  IF v_cliente_id IS NULL OR NOT EXISTS (SELECT 1 FROM public.tb_cliente WHERE id = v_cliente_id) THEN
    RETURN jsonb_build_object('error', 'La operacion no tiene un cliente relacionado.');
  END IF;
-- […]
  WHERE r.id_codigo_servicio = v_op.id_codigo_servicio
    AND r.id_banco = v_op.id_banco_empresa_cuenta_ingreso
    AND r.id_comunidad = v_op.id_comunidad
-- […]
  IF v_tipo = 'especial' THEN
    UPDATE public.tb_cliente SET comision_servicio_recurrente = CASE WHEN p_limpiar THEN NULL ELSE p_valor END, id_usuario = COALESCE(id_usuario, p_id_usuario_gestor) WHERE id = v_cliente_id;
  ELSE
    UPDATE public.tb_cliente SET comision_monto_extra_servicio_recurrente = CASE WHEN p_limpiar THEN NULL ELSE p_valor END, id_usuario = COALESCE(id_usuario, p_id_usuario_gestor) WHERE id = v_cliente_id;
  END IF;

  v_calc := public.f_get_tb_operacion_comision_efectivizacion_cliente(v_cliente_id, COALESCE(v_op.monto_deposito_cliente,0), v_regla.comision_servicio, v_regla.monto_minimo_deposito_servicio, v_regla.comision_minima_servicio);
  v_calc_ing := public.f_get_tb_operacion_calculo_comision_banco_ingreso(COALESCE(v_op.flag_por_sol_comision_banco_ingreso,false), COALESCE(v_op.monto_deposito_cliente,0), COALESCE(v_op.comision_banco_ingreso,0), COALESCE(v_op.comision_minimo_banco_ingreso,0), COALESCE(v_op.comision_igv_banco_ingreso,0), COALESCE(v_op.monto_itf_ingreso,0));
  v_calc_sal := public.f_get_tb_operacion_calculo_comision_banco_salida((v_calc->>'monto_transferencia_cliente')::numeric, COALESCE(v_op.comision_transf_banco_salida,0), COALESCE(v_op.comision_transf_inter_banco_salida,0), COALESCE(v_op.monto_itf_salida,0), v_op.id_empresa_salida, v_op.id_empresa_cuenta_salida, v_op.id_banco_empresa_cuenta_salida, v_op.id_banco_cliente_transferencia);
  UPDATE public.tb_operacion_proceso SET
    comision_servicio = (v_calc->>'comision_servicio')::numeric,
    monto_minimo_deposito_servicio = (v_calc->>'monto_minimo_deposito_servicio')::numeric,
-- […]
  WHERE id = p_id;

  v_sync_result := public.f_post_tb_operacion_caja_desde_proceso(
-- […]
  IF v_sync_result ? 'error' THEN
    RAISE EXCEPTION '%', v_sync_result->>'error';
  END IF;
-- […]
     OR EXISTS (SELECT 1 FROM public.tb_operacion_caja c WHERE c.id_operacion_proceso = p_id AND c.tipo_movimiento = 'SALIDA') THEN
    v_sync_result := public.f_post_tb_operacion_caja_desde_proceso(
      p_id_operacion_proceso := p_id,
-- […]
    IF v_sync_result ? 'error' THEN
      RAISE EXCEPTION '%', v_sync_result->>'error';
    END IF;
```

<a id="f-patch-tb-operacion-proceso-estado-2652"></a>

### f_patch_tb_operacion_proceso_estado — 2652

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:2652](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L2652). **Objetivo:** Intención declarada en la fuente: Actualizar el estado operativo y sus campos de seguimiento.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_estado bigint DEFAULT NULL,
  p_nombre_estado character varying DEFAULT NULL,
  p_fecha_pendiente timestamp with time zone DEFAULT NULL,
  p_fecha_pagado timestamp with time zone DEFAULT NULL,
  p_error_motivo character varying DEFAULT NULL,
  p_observacion_tiempo text DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:242](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L242).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_pendiente`, `p_fecha_pagado`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  UPDATE public.tb_operacion_proceso
  SET id_estado = COALESCE(p_id_estado, id_estado),
      nombre_estado = COALESCE(p_nombre_estado, nombre_estado),
-- […]
  WHERE id = p_id;

  v_ruta_kpi := COALESCE(v_actual.ruta_destino, v_actual.ruta_origen);
```

<a id="f-patch-tb-operacion-proceso-comision-extra-2708"></a>

### f_patch_tb_operacion_proceso_comision_extra — 2708

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:2708](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L2708). **Objetivo:** Intención declarada en la fuente: Aplicar una comision extra ya recalculada por el flujo de negocio.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_comision_monto_extra_servicio numeric,
  p_resultado_comision_servicio numeric DEFAULT NULL,
  p_resultado_comision_banco_ingreso numeric DEFAULT NULL,
  p_resultado_comision_banco_salida numeric DEFAULT NULL,
  p_monto_transferencia_cliente numeric DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_get_tb_operacion_proceso_calculo`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:234](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L234).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  IF v_actual.id IS NULL THEN
    RAISE EXCEPTION 'No existe la operacion %.', p_id;
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET comision_monto_extra_servicio = p_comision_monto_extra_servicio,
      resultado_comision_servicio = (v_calc->>'resultado_comision_servicio')::numeric,
-- […]
  WHERE id = p_id;

  v_ruta_kpi := COALESCE(v_actual.ruta_destino, v_actual.ruta_origen);
```

<a id="f-patch-tb-operacion-proceso-usuario-2787"></a>

### f_patch_tb_operacion_proceso_usuario — 2787

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:2787](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L2787). **Objetivo:** Intención declarada en la fuente: Reasignar responsable operativo de una operacion.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_usuario_gestor bigint,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:325](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L325).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  UPDATE public.tb_operacion_proceso
  SET id_usuario_gestor = p_id_usuario_gestor,
      nombre_usuario_gestor = COALESCE(p_nombre_usuario_gestor, nombre_usuario_gestor),
-- […]
  WHERE id = p_id;

  RETURN (
```

<a id="f-patch-tb-operacion-proceso-derivacion-2827"></a>

### f_patch_tb_operacion_proceso_derivacion — 2827

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:2827](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L2827). **Objetivo:** Intención declarada en la fuente: Persistir la metadata de derivacion de una operacion sin tocar todavia caja.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_ruta_origen character varying DEFAULT NULL,
  p_ruta_destino character varying DEFAULT NULL,
  p_flag_derivado boolean DEFAULT true,
  p_fecha_derivacion timestamp with time zone DEFAULT now(),
  p_id_usuario_deriva bigint DEFAULT NULL,
  p_nombre_usuario_deriva character varying DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL,
  p_id_ruta_operacion_caja_destino bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_proceso`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:317](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L317).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta_origen`, `p_ruta_destino`, `p_fecha_derivacion`, `p_id_ruta_operacion_caja_destino`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
  IF UPPER(BTRIM(COALESCE(v_actual.nombre_estado, ''))) <> 'PENDIENTE' THEN
    RETURN jsonb_build_object('error', 'Solo se pueden derivar operaciones en estado Pendiente.');
  END IF;
-- […]
  IF p_id_ruta_operacion_caja_destino IS NOT NULL THEN
    SELECT
      rc.ruta,
-- […]
    JOIN public.tb_empresa e ON e.id = rc.id_empresa
    JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = rc.id_empresa_cuenta_bancaria
    JOIN public.tb_banco b ON b.id = ecb.id_banco
    WHERE rc.id = p_id_ruta_operacion_caja_destino
      AND rc.id_estado = 1
      AND e.id_estado = 1
-- […]
    FOR UPDATE OF rc;

    v_tiene_cuenta_destino := FOUND;
-- […]
    JOIN public.tb_empresa e ON e.id = rc.id_empresa
    JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = rc.id_empresa_cuenta_bancaria
-- […]
      AND e.id_estado = 1
-- […]
    ORDER BY rc.flag_caja_ingreso_principal DESC, rc.id ASC
    LIMIT 1
    FOR UPDATE OF rc;

    v_tiene_cuenta_destino := FOUND;
-- […]
  IF COALESCE(p_ruta_destino, '') <> '' AND NOT v_tiene_cuenta_destino THEN
    RETURN jsonb_build_object('error', 'La ruta o empresa/cuenta destino no tiene una asociacion operativa activa.');
  END IF;
-- […]
  IF p_id_ruta_operacion_caja_destino IS NOT NULL AND NOT v_tiene_cuenta_destino THEN
    RETURN jsonb_build_object('error', 'La empresa y cuenta destino no tienen una asociacion operativa activa.');
  END IF;
-- […]
  IF v_tiene_cuenta_destino THEN
    v_calc_salida := public.f_get_tb_operacion_calculo_comision_banco_salida(
      COALESCE(v_actual.monto_transferencia_cliente, 0),
-- […]
  UPDATE public.tb_operacion_proceso
  SET ruta_origen = CASE
        WHEN v_es_primera_derivacion THEN COALESCE(p_ruta_origen, ruta_origen)
-- […]
  WHERE id = p_id;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_actual, COALESCE(p_id_usuario_gestor, p_id_usuario_deriva, v_actual.id_usuario_gestor, v_actual.id_usuario));
  IF NOT v_es_misma_ruta THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_final, COALESCE(p_id_usuario_gestor, p_id_usuario_deriva, v_actual.id_usuario_gestor, v_actual.id_usuario));
  END IF;
```

<a id="f-patch-tb-operacion-proceso-devolver-derivacion-3007"></a>

### f_patch_tb_operacion_proceso_devolver_derivacion — 3007

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:3007](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L3007). **Objetivo:** Intención declarada en la fuente: Devolver una operacion de efectivizacion a la empresa y cuenta que la derivaron originalmente, sin tratar la devolucion como una nueva derivacion.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_empresa_actual bigint DEFAULT NULL,
  p_id_empresa_cuenta_actual bigint DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_proceso`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:321](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L321).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_actual`, `p_id_empresa_cuenta_actual`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
  IF COALESCE(v_actual.monto_deposito_cliente, 0) <= 0 THEN
    RETURN jsonb_build_object('error', 'La operacion no tiene monto de deposito para caja.');
  END IF;
-- […]
  IF UPPER(BTRIM(COALESCE(v_actual.tipo_servicio, ''))) <> 'EFECTIVIZACION' THEN
    RETURN jsonb_build_object('error', 'Solo se pueden devolver operaciones de Efectivizacion.');
  END IF;
-- […]
  IF UPPER(BTRIM(COALESCE(v_actual.nombre_estado, ''))) <> 'PENDIENTE' THEN
    RETURN jsonb_build_object('error', 'Solo se pueden devolver operaciones en estado Pendiente.');
  END IF;
-- […]
  IF NOT COALESCE(v_actual.flag_derivado, false) THEN
    RETURN jsonb_build_object('error', 'La operacion no se encuentra derivada.');
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET ruta_destino = COALESCE(v_actual.ruta_origen, v_actual.ruta_destino),
      id_empresa_salida = v_actual.id_empresa_salida_origen,
-- […]
  WHERE id = p_id;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_actual, v_usuario);
  IF v_ruta_origen IS DISTINCT FROM v_ruta_actual THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_origen, v_usuario);
  END IF;
```

<a id="f-patch-tb-operacion-proceso-retencion-3121"></a>

### f_patch_tb_operacion_proceso_retencion — 3121

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:3121](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L3121). **Objetivo:** Intención declarada en la fuente: Marcar o desmarcar la retencion de una operacion con trazabilidad propia.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_flag_retenido boolean DEFAULT true,
  p_fecha_retencion timestamp with time zone DEFAULT now(),
  p_id_usuario_retiene bigint DEFAULT NULL,
  p_nombre_usuario_retiene character varying DEFAULT NULL,
  p_motivo_retencion text DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_nombre_estado character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_get_tb_operacion_retencion_hardcodeada`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:333](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L333).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_retencion`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
  IF v_flag_retenido_deseado THEN
    v_clasificacion_hardcodeada := public.f_get_tb_operacion_retencion_hardcodeada(
      v_actual.id_empresa_ingreso,
-- […]
    IF COALESCE((v_clasificacion_hardcodeada->>'flag_retenido')::boolean, false) = false THEN
      RETURN jsonb_build_object(
        'error', 'La operacion no cumple la regla de retencion hardcodeada: cuenta no habilitada o deposito anterior a las 21:00 hora Lima.'
-- […]
  UPDATE public.tb_operacion_proceso
  SET flag_retenido = v_flag_retenido_deseado,
      fecha_retencion = CASE
-- […]
  WHERE id = p_id;

  v_ruta_kpi := COALESCE(v_actual.ruta_destino, v_actual.ruta_origen);
```

<a id="f-patch-tb-operacion-proceso-empresa-3213"></a>

### f_patch_tb_operacion_proceso_empresa — 3213

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:3213](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L3213). **Objetivo:** Intención declarada en la fuente: Cambiar la empresa y los datos asociados de ingreso/salida para una operacion ya recalculada. Uso esperado: - cambio de empresa desde acciones de datatable - ajustes de ruta operativa sin tocar todavia caja

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_empresa_ingreso bigint DEFAULT NULL,
  p_nombre_empresa_ingreso character varying DEFAULT NULL,
  p_id_empresa_cuenta_ingreso bigint DEFAULT NULL,
  p_id_banco_empresa_cuenta_ingreso bigint DEFAULT NULL,
  p_nombre_banco_empresa_cuenta_ingreso character varying DEFAULT NULL,
  p_id_empresa_salida bigint DEFAULT NULL,
  p_nombre_empresa_salida character varying DEFAULT NULL,
  p_id_empresa_cuenta_salida bigint DEFAULT NULL,
  p_id_banco_empresa_cuenta_salida bigint DEFAULT NULL,
  p_nombre_banco_empresa_cuenta_salida character varying DEFAULT NULL,
  p_nombre_codigo_servicio character varying DEFAULT NULL,
  p_resultado_comision_banco_ingreso numeric DEFAULT NULL,
  p_resultado_comision_servicio numeric DEFAULT NULL,
  p_resultado_comision_banco_salida numeric DEFAULT NULL,
  p_monto_transferencia_cliente numeric DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:329](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L329).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_ingreso`, `p_nombre_empresa_ingreso`, `p_id_empresa_cuenta_ingreso`, `p_id_banco_empresa_cuenta_ingreso`, `p_nombre_banco_empresa_cuenta_ingreso`, `p_id_empresa_salida`, `p_nombre_empresa_salida`, `p_id_empresa_cuenta_salida`, `p_id_banco_empresa_cuenta_salida`, `p_nombre_banco_empresa_cuenta_salida`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  UPDATE public.tb_operacion_proceso
  SET id_empresa_ingreso = COALESCE(p_id_empresa_ingreso, id_empresa_ingreso),
      nombre_empresa_ingreso = COALESCE(p_nombre_empresa_ingreso, nombre_empresa_ingreso),
-- […]
  WHERE id = p_id;

  v_ruta_kpi := COALESCE(v_actual.ruta_destino, v_actual.ruta_origen);
```

<a id="f-patch-tb-operacion-proceso-pagado-3288"></a>

### f_patch_tb_operacion_proceso_pagado — 3288

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:3288](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L3288). **Objetivo:** Intención declarada en la fuente: Marcar una operacion como pagada y asegurar el impacto de caja. Regla de fase: - para POS: solo genera SALIDA (no tiene ingreso porque es solicitud) - para efectivizacion: asegura INGRESO + SALIDA - la funcion de caja es idempotente por id_operacion_proceso + tipo_movimiento

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_estado bigint,
  p_nombre_estado character varying,
  p_fecha_pagado timestamp with time zone DEFAULT now(),
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_post_tb_operacion_caja_desde_proceso`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:277](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L277).

**Llamadores SQL:** `f_patch_tb_operacion_proceso_pagado_lote`.

**Dependencia temporal/contextual de entrada:** `p_fecha_pagado`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
  WHERE UPPER(nombre) = 'RETENIDO'
  LIMIT 1;

-- […]
    UPDATE public.tb_operacion_proceso
    SET monto_transferencia_cliente = 0,
        resultado_comision_servicio = 0,
-- […]
    WHERE id = p_id;
  END IF;

  UPDATE public.tb_operacion_proceso
  SET id_estado = p_id_estado,
      nombre_estado = p_nombre_estado,
-- […]
  WHERE id = p_id;

  IF v_es_flujo_sin_salida THEN
    v_ruta_kpi := COALESCE(v_actual.ruta_destino, v_actual.ruta_origen);
    IF current_setting('app.defer_kpi_sync', true) IS DISTINCT FROM 'on' THEN
-- […]
    IF NOT v_tiene_salida THEN
      v_salida_result := public.f_post_tb_operacion_caja_desde_proceso(
        p_id_operacion_proceso := p_id,
-- […]
      IF v_salida_result ? 'error' THEN
        RETURN v_salida_result;
      END IF;
-- […]
    IF COALESCE(v_actual.flag_fuera_horario, false) THEN
      -- Fuera de Horario ya fue reconocido informativamente al cargarlo.
      -- Al pagarse solo debe ejecutar la salida real de la caja; no debe
-- […]
      IF NOT v_tiene_ingreso THEN
        v_ingreso_result := public.f_post_tb_operacion_caja_desde_proceso(
          p_id_operacion_proceso := p_id,
-- […]
        IF v_ingreso_result ? 'error' THEN
          RETURN v_ingreso_result;
        END IF;
-- […]
      IF v_ingreso_result ? 'error' THEN
        RETURN v_ingreso_result;
      END IF;
-- […]
    IF v_salida_result ? 'error' THEN
      RETURN v_salida_result;
    END IF;
-- […]
  IF current_setting('app.defer_kpi_sync', true) IS DISTINCT FROM 'on' THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_kpi, COALESCE(p_id_usuario_gestor, v_actual.id_usuario_gestor, v_actual.id_usuario), false);
  END IF;
```

<a id="f-patch-tb-operacion-proceso-pagado-lote-3475"></a>

### f_patch_tb_operacion_proceso_pagado_lote — 3475

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:3475](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L3475). **Objetivo:** Intención declarada en la fuente: Marcar como pagadas varias operaciones operativas en una sola RPC.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; la cadena puede escribir en `tb_operacion_proceso`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_ids_operaciones jsonb,
  p_id_estado bigint,
  p_nombre_estado character varying,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_patch_tb_operacion_proceso_pagado`, `f_sync_tb_caja_operativa_despues_movimiento`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:281](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L281).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_ids_operaciones IS NULL OR jsonb_typeof(p_ids_operaciones) <> 'array' THEN
    RETURN jsonb_build_object(
      'error', 'p_ids_operaciones debe ser un arreglo JSON.'
-- […]
  SELECT array_agg(DISTINCT value::bigint ORDER BY value::bigint)
  INTO v_ids
  FROM jsonb_array_elements_text(p_ids_operaciones) AS item(value);
-- […]
  IF COALESCE(array_length(v_ids, 1), 0) = 0 THEN
    RETURN jsonb_build_object(
      'error', 'No se recibieron operaciones para pagar.'
-- […]
    WHERE id = v_id
    FOR UPDATE;

    IF NOT FOUND THEN
      v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
        'id', v_id,
-- […]
    IF UPPER(BTRIM(COALESCE(v_actual.tipo_servicio, ''))) NOT IN ('EFECTIVIZACION', 'POS') THEN
      v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
        'id', v_id,
-- […]
  IF jsonb_array_length(v_detalle) > 0 THEN
    RETURN jsonb_build_object(
      'error', 'No se pudo procesar el lote completo.',
-- […]
  SELECT array_agg(ruta ORDER BY ruta)
  INTO v_rutas
  FROM (
-- […]
    WHERE op.id = ANY(v_ids)
      AND NULLIF(BTRIM(COALESCE(op.ruta_destino, op.ruta_origen, '')), '') IS NOT NULL
  ) rutas;
-- […]
    IF v_result ? 'error' THEN
      RAISE EXCEPTION 'No se pudo pagar la operacion %: %', v_id, v_result->>'error';
    END IF;
-- […]
    IF v_ruta_sync IN ('bcp', 'interbank', 'scotiabank', 'bbva', 'banbif') THEN
      FOR v_id_caja_sync IN
        SELECT DISTINCT oc.id_caja FROM public.tb_operacion_caja oc
        WHERE oc.id_operacion_proceso = ANY(v_ids) AND oc.id_caja_cierre IS NULL
        ORDER BY oc.id_caja
      LOOP
        PERFORM public.f_sync_tb_caja_operativa_despues_movimiento(v_id_caja_sync, p_id_usuario_gestor);
```

<a id="f-patch-tb-operacion-proceso-directo-caja-3641"></a>

### f_patch_tb_operacion_proceso_directo_caja — 3641

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:3641](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L3641). **Objetivo:** Intención declarada en la fuente: Clasificar una operacion de efectivizacion como ingreso directo a caja.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:305](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L305).

**Llamadores SQL:** `f_patch_tb_operacion_proceso_directo_caja_lote`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
  IF v_actual.id_caja_cierre IS NOT NULL THEN
    RETURN jsonb_build_object('error', 'La operacion ya pertenece a un cierre de caja.');
  END IF;
-- […]
  WHERE UPPER(nombre) = 'PAGADO'
  LIMIT 1;

  IF v_estado_pagado_id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro el estado Pagado.');
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET tipo_flujo_pago_deuda = 'DIRECTO_CAJA',
      id_estado = v_estado_pagado_id,
-- […]
  WHERE id = p_id;

  RETURN (
```

<a id="f-patch-tb-operacion-proceso-directo-caja-lote-3722"></a>

### f_patch_tb_operacion_proceso_directo_caja_lote — 3722

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:3722](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L3722). **Objetivo:** Intención declarada en la fuente: Procesar en una sola llamada las operaciones seleccionadas como Directo.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; la cadena puede escribir en `tb_operacion_proceso`. 

**Contrato de entrada exacto:**

```sql
p_ids_operaciones bigint[],
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** `f_patch_tb_operacion_proceso_directo_caja`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:313](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L313).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF COALESCE(array_length(p_ids_operaciones, 1), 0) = 0 THEN
    RETURN jsonb_build_object(
      'cantidad_procesada', 0,
-- […]
    IF v_result IS NULL OR v_result ? 'error' THEN
      v_errores := v_errores || jsonb_build_array(
        jsonb_build_object(
```

<a id="f-patch-tb-operacion-proceso-revertir-directo-caja-3788"></a>

### f_patch_tb_operacion_proceso_revertir_directo_caja — 3788

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:3788](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L3788). **Objetivo:** Intención declarada en la fuente: Devolver una operacion de Efectivizacion clasificada como DIRECTO_CAJA al flujo operativo pendiente, para corregir una clasificacion accidental.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_ruta_operacion_kpi`, `tb_caja_operativa`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_estado bigint DEFAULT NULL,
  p_nombre_estado character varying DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_proceso`, `tb_reglas_efectivizacion`.

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_servicio`, `f_get_tb_operacion_comision_efectivizacion_cliente`, `f_get_tb_operacion_proceso`, `f_get_tb_operacion_proceso_calculo`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:309](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L309).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
  IF UPPER(BTRIM(COALESCE(v_actual.nombre_estado, ''))) <> 'PAGADO' THEN
    RETURN jsonb_build_object('error', 'La operacion no se encuentra en estado Pagado.');
  END IF;
-- […]
  WHERE UPPER(BTRIM(nombre)) = 'PENDIENTE'
  LIMIT 1;

  IF v_id_estado_pendiente IS NULL OR v_nombre_estado_pendiente IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro el estado Pendiente.');
  END IF;
-- […]
  WHERE r.id_codigo_servicio = v_actual.id_codigo_servicio
    AND r.id_banco = v_actual.id_banco_empresa_cuenta_ingreso
    AND r.id_comunidad = v_actual.id_comunidad
-- […]
    AND r.id_estado = (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1)
  LIMIT 1;

  IF v_regla.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro una regla activa para reconstruir la operacion.');
  END IF;
-- […]
  WHERE c.id = v_actual.id_empresa_cuenta_ingreso
    AND (v_actual.id_empresa_ingreso IS NULL OR c.id_empresa = v_actual.id_empresa_ingreso)
  LIMIT 1;
-- […]
  UPDATE public.tb_operacion_proceso
  SET tipo_flujo_pago_deuda = NULL,
      id_estado = p_id_estado,
-- […]
  WHERE id = p_id;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta, v_usuario);
```

<a id="f-patch-tb-operacion-proceso-reanudar-3959"></a>

### f_patch_tb_operacion_proceso_reanudar — 3959

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:3959](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L3959). **Objetivo:** Intención declarada en la fuente: Devolver una operacion pagada al flujo pendiente, revirtiendo el impacto de caja que se genero al pagar.

**Efectos:** escritura directa detectada en `tb_operacion_caja`, `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_caja`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_estado bigint,
  p_nombre_estado character varying,
  p_fecha_pendiente timestamp with time zone DEFAULT now(),
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_apply_tb_operacion_caja_delta`, `f_get_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_reanudar_post_cierre`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:285](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L285).

**Llamadores SQL:** `f_patch_tb_operacion_proceso_reanudar_lote`.

**Dependencia temporal/contextual de entrada:** `p_fecha_pendiente`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
         WHERE c.id_operacion_proceso = p_id
           AND UPPER(BTRIM(COALESCE(c.tipo_movimiento, ''))) = 'SALIDA'
           AND c.id_caja_cierre IS NOT NULL
-- […]
           WHERE c.id_operacion_proceso = p_id
         )
       )
-- […]
       WHERE c.id_operacion_proceso = p_id
         AND UPPER(BTRIM(COALESCE(c.tipo_movimiento, ''))) = 'SALIDA'
         AND c.id_caja_cierre IS NULL
-- […]
      p_fecha_pendiente := p_fecha_pendiente,
      p_id_usuario_gestor := p_id_usuario_gestor,
      p_nombre_usuario_gestor := p_nombre_usuario_gestor
-- […]
    WHERE c.id_operacion_proceso = p_id
      AND c.id_caja_cierre IS NOT NULL
      AND c.tipo_origen <> 'PAGO_DEUDA_COMISION'
-- […]
    WHERE c.id_operacion_proceso = p_id
      AND UPPER(BTRIM(COALESCE(c.tipo_movimiento, ''))) = 'SALIDA'
      AND c.id_caja_cierre IS NULL
-- […]
      p_factor := -1,
-- […]
    UPDATE public.tb_operacion_caja
    SET id_operacion_caja_relacionada = NULL
    WHERE id_operacion_caja_relacionada = v_mov.id;

    DELETE FROM public.tb_operacion_caja
    WHERE id = v_mov.id;
  END LOOP;

  UPDATE public.tb_operacion_caja
  SET id_estado = p_id_estado,
      nombre_estado = p_nombre_estado,
-- […]
  WHERE id_operacion_proceso = p_id
    AND UPPER(BTRIM(COALESCE(tipo_movimiento, ''))) = 'INGRESO'
    AND id_caja_cierre IS NULL
-- […]
  UPDATE public.tb_operacion_proceso
  SET id_estado = p_id_estado,
      nombre_estado = p_nombre_estado,
-- […]
  WHERE id = p_id;

  v_ruta_kpi := COALESCE(v_actual.ruta_destino, v_actual.ruta_origen);
  IF current_setting('app.defer_kpi_sync', true) IS DISTINCT FROM 'on' THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_kpi, v_id_usuario_final);
    PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(v_ruta_kpi, v_id_usuario_final);
```

<a id="f-patch-tb-operacion-proceso-reanudar-post-cierre-4121"></a>

### f_patch_tb_operacion_proceso_reanudar_post_cierre — 4121

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4121](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4121). **Objetivo:** Intención declarada en la fuente: Reabrir una operacion de Efectivizacion de BanBif, Scotiabank o Interbank que ya fue pagada y cuyo movimiento de salida pertenece a un cierre historico.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_ruta_operacion_kpi`, `tb_caja_operativa`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_estado bigint,
  p_nombre_estado character varying,
  p_fecha_pendiente timestamp with time zone DEFAULT now(),
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:293](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L293).

**Llamadores SQL:** `f_patch_tb_operacion_proceso_reanudar`.

**Dependencia temporal/contextual de entrada:** `p_fecha_pendiente`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
  IF UPPER(BTRIM(COALESCE(v_actual.nombre_estado, ''))) <> 'PAGADO' THEN
    RETURN jsonb_build_object('error', 'La operacion no se encuentra en estado Pagado.');
  END IF;
-- […]
  IF v_actual.id_operacion_match IS NOT NULL THEN
    RETURN jsonb_build_object('error', 'No se puede reiniciar una operacion enlazada a un match de Pago Deuda.');
  END IF;
-- […]
    WHERE c.id_operacion_proceso = p_id
      AND UPPER(BTRIM(COALESCE(c.tipo_movimiento, ''))) = 'SALIDA'
      AND c.id_caja_cierre IS NOT NULL
-- […]
    WHERE c.id_operacion_proceso = p_id
      AND UPPER(BTRIM(COALESCE(c.tipo_movimiento, ''))) = 'SALIDA'
      AND c.id_caja_cierre IS NULL
-- […]
  UPDATE public.tb_operacion_proceso
  SET id_estado = p_id_estado,
      nombre_estado = p_nombre_estado,
-- […]
  WHERE id = p_id;

  IF current_setting('app.defer_kpi_sync', true) IS DISTINCT FROM 'on' THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta, v_id_usuario_final);
    PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(v_ruta, v_id_usuario_final);
```

<a id="f-patch-tb-operacion-proceso-reanudar-lote-4226"></a>

### f_patch_tb_operacion_proceso_reanudar_lote — 4226

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4226](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4226). **Objetivo:** Intención declarada en la fuente: Reiniciar varias operaciones pagadas en una sola llamada RPC.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; la cadena puede escribir en `tb_operacion_caja`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_ids_operaciones bigint[],
  p_id_estado bigint,
  p_nombre_estado character varying,
  p_fecha_pendiente timestamp with time zone DEFAULT now(),
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** `f_patch_tb_operacion_proceso_reanudar`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:289](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L289).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_pendiente`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  SELECT array_agg(item.id ORDER BY item.id)
  INTO v_ids
  FROM (
-- […]
    WHERE value IS NOT NULL
  ) item;

  IF COALESCE(array_length(v_ids, 1), 0) = 0 THEN
    RETURN jsonb_build_object(
      'cantidad_procesada', 0,
-- […]
  SELECT array_agg(ruta ORDER BY ruta)
  INTO v_rutas
  FROM (
-- […]
    WHERE op.id = ANY(v_ids)
      AND NULLIF(BTRIM(COALESCE(op.ruta_destino, op.ruta_origen, '')), '') IS NOT NULL
  ) rutas;
-- […]
      p_fecha_pendiente := p_fecha_pendiente,
      p_id_usuario_gestor := p_id_usuario_gestor,
      p_nombre_usuario_gestor := p_nombre_usuario_gestor
-- […]
    IF v_result IS NULL OR v_result ? 'error' THEN
      v_errores := v_errores || jsonb_build_array(
        jsonb_build_object(
```

<a id="f-get-tb-parse-documento-4324"></a>

### f_get_tb_parse_documento — 4324

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4324](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4324). **Objetivo:** Intención declarada en la fuente: Normalizar un documento desde texto libre y devolver su valor util y tipo. Uso: - cargas Excel - procesos de parseo previos a crear cliente u operacion

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_raw text,
  p_id_codigo_servicio bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE(valor character varying, tipo character varying)
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_post_tb_pago_deuda_solicitud`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF LENGTH(v_digits) = 0 THEN
    RETURN QUERY SELECT NULL::varchar, 'DESCONOCIDO'::varchar;
    RETURN;
-- […]
  IF LENGTH(v_candidate) = 11 AND LEFT(v_candidate, 1) IN ('1', '2') THEN
    RETURN QUERY SELECT v_candidate::varchar, 'RUC'::varchar;
    RETURN;
-- […]
  IF LENGTH(v_clean) < 8 THEN
    IF p_id_codigo_servicio = 3 THEN
      v_clean := LPAD(v_clean, 8, '0');
    ELSE
```

<a id="f-get-tb-parsear-fecha-4368"></a>

### f_get_tb_parsear_fecha — 4368

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4368](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4368). **Objetivo:** Intención declarada en la fuente: Parsear fechas heterogeneas provenientes de flujos manuales o Excel.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_fecha text
```

**Resultado declarado:**

```sql
timestamp
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`.

**Dependencia temporal/contextual de entrada:** `p_fecha`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  p_fecha := TRIM(REGEXP_REPLACE(p_fecha, '[\r\n\t' || CHR(160) || ']', ' ', 'g'));

  IF p_fecha IS NULL OR p_fecha = '' THEN
    RETURN NULL;
  END IF;
-- […]
  IF p_fecha ~ '^\d{4}-\d{2}-\d{2}[T\s]\d{2}:\d{2}' THEN
    RETURN p_fecha::timestamp;
  END IF;
-- […]
  IF p_fecha ~ '^\d{4}-\d{2}-\d{2}$' THEN
    RETURN p_fecha::timestamp;
  END IF;
-- […]
  IF p_fecha ~ '^\d{2}/\d{2}/\d{4} \d{2}:\d{2}' THEN
    RETURN TO_TIMESTAMP(p_fecha, 'DD/MM/YYYY HH24:MI:SS');
  END IF;
-- […]
  IF p_fecha ~ '^\d{2}/\d{2}/\d{4}$' THEN
    RETURN TO_TIMESTAMP(p_fecha, 'DD/MM/YYYY');
  END IF;
-- […]
  IF p_fecha ~ '^\d{2}-\d{2}-\d{4} \d{2}:\d{2}' THEN
    RETURN TO_TIMESTAMP(p_fecha, 'DD-MM-YYYY HH24:MI:SS');
  END IF;
-- […]
  IF p_fecha ~ '^\d{2}-\d{2}-\d{4}$' THEN
    RETURN TO_TIMESTAMP(p_fecha, 'DD-MM-YYYY');
  END IF;
```

<a id="f-get-tb-operacion-calculo-comision-servicio-4416"></a>

### f_get_tb_operacion_calculo_comision_servicio — 4416

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4416](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4416). **Objetivo:** Calcular comisión mínima o porcentual más extra; redondear a centavos y evitar transferencia negativa.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_monto_deposito_cliente numeric,
  p_comision_servicio numeric,
  p_monto_minimo_deposito_servicio numeric,
  p_comision_minima_servicio numeric,
  p_comision_monto_extra_servicio numeric DEFAULT 0
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_get_tb_operacion_comision_efectivizacion_cliente`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_revertir_directo_caja`, `f_get_tb_operacion_proceso_calculo`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_comision_especial`, `f_patch_tb_pago_deuda_comision_extra`, `f_post_tb_operacion_asistida`, `f_patch_tb_operacion_asistida`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_monto_deposito_cliente < p_monto_minimo_deposito_servicio THEN
    v_resultado := COALESCE(p_comision_minima_servicio, 0);
  ELSE
    v_resultado := (COALESCE(p_comision_servicio, 0) / 100) * COALESCE(p_monto_deposito_cliente, 0);
  END IF;

  IF COALESCE(p_comision_monto_extra_servicio, 0) > 0 THEN
    v_resultado := v_resultado + p_comision_monto_extra_servicio;
  END IF;

-- […]
  v_transferencia := GREATEST(
    COALESCE(p_monto_deposito_cliente, 0) - COALESCE(v_resultado, 0),
    0
```

<a id="f-get-tb-operacion-calculo-comision-banco-ingreso-4464"></a>

### f_get_tb_operacion_calculo_comision_banco_ingreso — 4464

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4464](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4464). **Objetivo:** Calcular ITF por bloques completos, comisión fija o porcentual/mínima e IGV según la rama aplicable.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_flag_por_sol_comision_banco_ingreso boolean,
  p_monto_deposito_cliente numeric,
  p_comision_banco_ingreso numeric,
  p_comision_minimo_banco_ingreso numeric DEFAULT 0,
  p_comision_igv_banco_ingreso numeric DEFAULT 0,
  p_monto_itf_ingreso numeric DEFAULT 0
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_base`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_get_tb_operacion_proceso_calculo`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_post_tb_operacion_asistida`, `f_patch_tb_operacion_asistida`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  v_itf := FLOOR(GREATEST(COALESCE(p_monto_deposito_cliente, 0), 0) / 1000) * 0.05;

  IF COALESCE(p_flag_por_sol_comision_banco_ingreso, false) THEN
    v_resultado := v_itf + COALESCE(p_comision_banco_ingreso, 0);
  ELSE
-- […]
    v_comision := (COALESCE(p_comision_banco_ingreso, 0) / 100) * COALESCE(p_monto_deposito_cliente, 0);

    IF v_comision <= COALESCE(p_comision_minimo_banco_ingreso, 0) THEN
      v_comision := COALESCE(p_comision_minimo_banco_ingreso, 0);
    END IF;
-- […]
    IF COALESCE(p_comision_igv_banco_ingreso, 0) > 0 THEN
      v_resultado := v_resultado + ((p_comision_igv_banco_ingreso / 100) * v_resultado);
    END IF;
```

<a id="f-get-tb-operacion-calculo-comision-banco-salida-4516"></a>

### f_get_tb_operacion_calculo_comision_banco_salida — 4516

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4516](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4516). **Objetivo:** Calcular ITF y comisión de transferencia propia/interbancaria según cuenta de salida y banco del cliente.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_monto_transferencia_cliente numeric,
  p_comision_transf_banco_salida numeric DEFAULT 0,
  p_comision_transf_inter_banco_salida numeric DEFAULT 0,
  p_monto_itf_salida numeric DEFAULT 0,
  p_id_empresa_salida bigint DEFAULT NULL,
  p_id_empresa_cuenta_salida bigint DEFAULT NULL,
  p_id_banco_empresa_cuenta_salida bigint DEFAULT NULL,
  p_id_banco_cliente_transferencia bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_empresa_cuenta_bancaria`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_base`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_patch_tb_operacion_proceso_derivacion`, `f_patch_tb_operacion_proceso_devolver_derivacion`, `f_get_tb_operacion_proceso_calculo`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_empresa`, `f_patch_tb_pago_deuda_derivar_banco`, `f_post_tb_operacion_asistida`, `f_patch_tb_operacion_asistida`.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_salida`, `p_id_empresa_cuenta_salida`, `p_id_banco_empresa_cuenta_salida`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  v_itf := FLOOR(GREATEST(COALESCE(p_monto_transferencia_cliente, 0), 0) / 1000) * 0.05;

  v_comision_transf := COALESCE(p_comision_transf_banco_salida, 0);
-- […]
  IF p_id_empresa_cuenta_salida IS NOT NULL THEN
    SELECT
      c.comision_transf_banco_salida,
-- […]
    WHERE c.id = p_id_empresa_cuenta_salida
      AND (p_id_empresa_salida IS NULL OR c.id_empresa = p_id_empresa_salida)
      AND (p_id_banco_empresa_cuenta_salida IS NULL OR c.id_banco = p_id_banco_empresa_cuenta_salida)
-- […]
    IF COALESCE(p_id_banco_cliente_transferencia, 0) = COALESCE(p_id_banco_empresa_cuenta_salida, 0) THEN
      v_comision_transf := COALESCE(v_cuenta.comision_transf_banco_salida, 0);
      v_comision_inter := 0;
```

<a id="f-get-tb-operacion-proceso-calculo-4576"></a>

### f_get_tb_operacion_proceso_calculo — 4576

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4576](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4576). **Objetivo:** Intención declarada en la fuente: Exponer un contrato compacto y semantico para el calculo unificado de una operacion antes de guardar.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_monto_deposito_cliente numeric,
  p_comision_servicio numeric,
  p_monto_minimo_deposito_servicio numeric,
  p_comision_minima_servicio numeric,
  p_comision_monto_extra_servicio numeric,
  p_flag_por_sol_comision_banco_ingreso boolean,
  p_comision_banco_ingreso numeric,
  p_comision_minimo_banco_ingreso numeric,
  p_comision_igv_banco_ingreso numeric,
  p_monto_itf_ingreso numeric,
  p_comision_transf_banco_salida numeric,
  p_comision_transf_inter_banco_salida numeric,
  p_monto_itf_salida numeric,
  p_id_empresa_salida bigint,
  p_id_empresa_cuenta_salida bigint,
  p_id_banco_empresa_cuenta_salida bigint,
  p_id_banco_cliente_transferencia bigint
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_banco_ingreso`, `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_calculo_comision_servicio`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:246](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L246).

**Llamadores SQL:** `f_patch_tb_operacion_proceso_comision_extra`, `f_patch_tb_operacion_proceso_revertir_directo_caja`.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_salida`, `p_id_empresa_cuenta_salida`, `p_id_banco_empresa_cuenta_salida`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
DECLARE
  v_calc_serv jsonb;
  v_calc_ing jsonb;
  v_calc_sal jsonb;
BEGIN
  v_calc_serv := public.f_get_tb_operacion_calculo_comision_servicio(
    p_monto_deposito_cliente,
    p_comision_servicio,
    p_monto_minimo_deposito_servicio,
    p_comision_minima_servicio,
    p_comision_monto_extra_servicio
  );
  v_calc_ing := public.f_get_tb_operacion_calculo_comision_banco_ingreso(
    p_flag_por_sol_comision_banco_ingreso,
    p_monto_deposito_cliente,
```

<a id="f-post-tb-operacion-proceso-excel-4654"></a>

### f_post_tb_operacion_proceso_excel — 4654

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:4654](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L4654). **Objetivo:** Intención declarada en la fuente: Procesar una carga masiva Excel bajo un contrato compacto orientado al flujo de negocio, no al CRUD fila por fila. Regla de fase: - inserta operaciones en `tb_operacion_proceso` - registra el movimiento de caja por cada operacion procesada - congela `tipo_servicio` desde `tb_codigo_servicio` - si la ruta bancaria viene informada, se respeta la empresa seleccionada y se valida que tenga cuenta del banco de la ruta

**Efectos:** escritura directa detectada en `tb_operacion_carga_excel`, `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_carga_excel`, `tb_operacion_proceso`, `tb_cliente`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_datos_excel_json jsonb,
  p_id_codigo_servicio bigint,
  p_nombre_codigo_servicio character varying,
  p_id_comunidad bigint,
  p_nombre_comunidad character varying,
  p_nombre_tipo_deposito character varying,
  p_id_empresa_ingreso bigint,
  p_nombre_empresa_ingreso character varying,
  p_id_banco bigint,
  p_id_usuario bigint,
  p_nombre_usuario character varying DEFAULT NULL,
  p_ruta_actual character varying DEFAULT NULL,
  p_tipo_recaudacion_sf character varying DEFAULT NULL,
  p_nombre_archivo character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_cliente`, `tb_codigo_servicio`, `tb_comunidad`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_carga_excel`, `tb_operacion_proceso`, `tb_reglas_efectivizacion`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_documento_tipo_codigo`, `f_get_tb_operacion_calculo_comision_banco_ingreso`, `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_calculo_comision_servicio`, `f_get_tb_operacion_comision_efectivizacion_cliente`, `f_get_tb_operacion_retencion_hardcodeada`, `f_get_tb_parse_documento`, `f_get_tb_parsear_fecha`, `f_get_tb_ruta_operacion_caja_ingreso_principal`, `f_post_tb_cliente`, `f_post_tb_operacion_caja_desde_proceso`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:377](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L377).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_ingreso`, `p_nombre_empresa_ingreso`, `p_ruta_actual`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    WHERE cs.id = p_id_codigo_servicio
      AND LOWER(BTRIM(cs.nombre)) = 'safetypay'
  ) INTO v_es_safetypay;
-- […]
  WHERE id = p_id_usuario;

  IF NOT FOUND THEN
    v_username := 'Sistema';
  END IF;
-- […]
  WHERE UPPER(nombre) = 'PENDIENTE'
  LIMIT 1;

-- […]
  WHERE UPPER(nombre) = 'ERROR'
  LIMIT 1;

-- […]
  IF p_id_empresa_ingreso IS NOT NULL THEN
    SELECT COALESCE(cs.nombre, p_nombre_codigo_servicio), cs.tipo
    INTO v_excel_nombre_codigo_servicio, v_excel_tipo_servicio
-- […]
    CROSS JOIN public.tb_codigo_servicio cs
    WHERE e.id = p_id_empresa_ingreso
      AND cs.id = p_id_codigo_servicio
    LIMIT 1;
-- […]
    WHERE cs.id = p_id_codigo_servicio
    LIMIT 1;
  END IF;
-- […]
      0,
-- […]
      COALESCE(v_nombre_banco_ingreso_final, (SELECT nombre FROM public.tb_banco WHERE id = v_id_banco_ingreso_final LIMIT 1)),
      v_estado_pendiente_id,
      v_estado_pendiente_nombre,
-- […]
    IF v_caja_result ? 'error' THEN
      v_detalle := v_detalle || jsonb_build_object(
        'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
-- […]
  IF v_id_carga_excel IS NOT NULL THEN
    IF v_filas_procesadas = 0
       AND NOT EXISTS (
-- […]
         WHERE id_carga_excel = v_id_carga_excel
       ) THEN
      DELETE FROM public.tb_operacion_carga_excel
      WHERE id = v_id_carga_excel;
    ELSE
      UPDATE public.tb_operacion_carga_excel
      SET filas_procesadas = v_filas_procesadas,
          filas_omitidas = v_filas_omitidas,
-- […]
      WHERE id = v_id_carga_excel;
    END IF;
  END IF;
-- […]
  IF v_filas_procesadas > 0 THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(p_ruta_actual, p_id_usuario);
  END IF;
```

<a id="f-post-tb-operacion-proceso-excel-ganancia-5533"></a>

### f_post_tb_operacion_proceso_excel_ganancia — 5533

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:5533](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L5533). **Objetivo:** Intención declarada en la fuente: Procesar la variante de carga masiva cuya entrada viene orientada a ganancia. Regla de fase: - sigue siendo un registro operativo/comercial - registra el ingreso de caja asociado a la ganancia cargada - congela `tipo_servicio` desde `tb_codigo_servicio` - si la ruta bancaria viene informada, se respeta la empresa seleccionada y se valida que tenga cuenta del banco de la ruta

**Efectos:** escritura directa detectada en `tb_operacion_carga_excel`, `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_carga_excel`, `tb_operacion_proceso`, `tb_cliente`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_datos_excel_json jsonb,
  p_id_codigo_servicio bigint,
  p_nombre_codigo_servicio character varying,
  p_id_comunidad bigint,
  p_nombre_comunidad character varying,
  p_nombre_tipo_deposito character varying,
  p_id_empresa_ingreso bigint,
  p_nombre_empresa_ingreso character varying,
  p_id_banco bigint,
  p_id_usuario bigint,
  p_nombre_usuario character varying DEFAULT NULL,
  p_ruta_actual character varying DEFAULT NULL,
  p_nombre_archivo character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_cliente`, `tb_codigo_servicio`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_carga_excel`, `tb_operacion_proceso`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_documento_tipo_codigo`, `f_get_tb_operacion_calculo_comision_banco_ingreso`, `f_get_tb_operacion_retencion_hardcodeada`, `f_get_tb_parse_documento`, `f_get_tb_parsear_fecha`, `f_get_tb_ruta_operacion_caja_ingreso_principal`, `f_post_tb_cliente`, `f_post_tb_operacion_caja_desde_proceso`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:381](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L381).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_ingreso`, `p_nombre_empresa_ingreso`, `p_ruta_actual`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    WHERE cs.id = p_id_codigo_servicio
      AND LOWER(BTRIM(cs.nombre)) = 'safetypay'
  ) INTO v_es_safetypay;
-- […]
  WHERE id = p_id_usuario;

  IF NOT FOUND THEN
    v_username := 'Sistema';
  END IF;
-- […]
  WHERE UPPER(nombre) = 'PAGADO'
  LIMIT 1;

-- […]
  IF p_id_empresa_ingreso IS NOT NULL THEN
    SELECT COALESCE(cs.nombre, p_nombre_codigo_servicio), cs.tipo
    INTO v_excel_nombre_codigo_servicio, v_excel_tipo_servicio
-- […]
    CROSS JOIN public.tb_codigo_servicio cs
    WHERE e.id = p_id_empresa_ingreso
      AND cs.id = p_id_codigo_servicio
    LIMIT 1;
-- […]
    WHERE cs.id = p_id_codigo_servicio
    LIMIT 1;
  END IF;
-- […]
  IF COALESCE(p_ruta_actual, '') <> '' THEN
    SELECT b.id, b.nombre
    INTO v_id_banco_ruta, v_nombre_banco_ruta
-- […]
      v_estado_pagado_nombre,
-- […]
    IF v_caja_result ? 'error' THEN
      v_detalle := v_detalle || jsonb_build_object(
        'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
-- […]
    IF v_caja_result ? 'error' THEN
      v_detalle := v_detalle || jsonb_build_object(
        'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
-- […]
  IF v_id_carga_excel IS NOT NULL THEN
    IF v_filas_procesadas = 0
       AND NOT EXISTS (
-- […]
         WHERE id_carga_excel = v_id_carga_excel
       ) THEN
      DELETE FROM public.tb_operacion_carga_excel
      WHERE id = v_id_carga_excel;
    ELSE
      UPDATE public.tb_operacion_carga_excel
      SET filas_procesadas = v_filas_procesadas,
          filas_omitidas = v_filas_omitidas,
-- […]
      WHERE id = v_id_carga_excel;
    END IF;
  END IF;
-- […]
  IF v_filas_procesadas > 0 THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(p_ruta_actual, p_id_usuario);
  END IF;
```

<a id="f-get-tb-operacion-carga-excel-rollback-6201"></a>

### f_get_tb_operacion_carga_excel_rollback — 6201

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:6201](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L6201). **Objetivo:** Intención declarada en la fuente: Listar los lotes Excel disponibles para rollback operativo por ruta y cuenta activa. Un lote solo esta disponible si todas sus operaciones siguen Pendiente y ningun movimiento asociado pertenece a un cierre de caja.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying DEFAULT NULL,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_fecha_carga_desde timestamp with time zone DEFAULT NULL,
  p_fecha_carga_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_carga_excel`, `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:178](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L178).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_fecha_carga_desde`, `p_fecha_carga_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
        WHERE UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'PENDIENTE'
      )::integer AS operaciones_no_pendientes,
      COUNT(DISTINCT oc.id) FILTER (
        WHERE oc.id_caja_cierre IS NOT NULL
      )::integer AS movimientos_cerrados
    FROM public.tb_operacion_carga_excel ce
    JOIN public.tb_operacion_proceso op ON op.id_carga_excel = ce.id
    LEFT JOIN public.tb_operacion_caja oc ON oc.id_operacion_proceso = op.id
    WHERE (p_ruta IS NULL OR LOWER(COALESCE(ce.ruta, '')) = LOWER(p_ruta))
      AND (p_id_empresa IS NULL OR ce.id_empresa_ingreso = p_id_empresa)
      AND (p_id_empresa_cuenta_bancaria IS NULL OR ce.id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria)
-- […]
    GROUP BY
      ce.id,
      ce.nombre_archivo,
-- […]
  WHERE lr.total_operaciones > 0
  ORDER BY lr.fecha_carga DESC, lr.id DESC;
END;

```

<a id="f-delete-tb-operacion-carga-excel-rollback-6280"></a>

### f_delete_tb_operacion_carga_excel_rollback — 6280

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:6280](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L6280). **Objetivo:** Intención declarada en la fuente: Revertir y eliminar fisicamente un lote Excel completo cuando todas sus operaciones siguen pendientes y sin movimientos cerrados.

**Efectos:** escritura directa detectada en `tb_operacion_carga_excel`, `tb_operacion_caja`, `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_carga_excel`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_carga_excel bigint,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_carga_excel`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_apply_tb_operacion_caja_delta`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:182](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L182).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_carga_excel
  LIMIT 1
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('error', 'La carga Excel no existe.');
  END IF;
-- […]
  WHERE op.id_carga_excel = p_id_carga_excel;

  IF v_operaciones_eliminadas = 0 THEN
    DELETE FROM public.tb_operacion_carga_excel
    WHERE id = p_id_carga_excel;

    RETURN jsonb_build_object(
-- […]
    WHERE op.id_carga_excel = p_id_carga_excel
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'PENDIENTE'
  ) THEN
-- […]
    JOIN public.tb_operacion_proceso op ON op.id = oc.id_operacion_proceso
    WHERE op.id_carga_excel = p_id_carga_excel
      AND oc.id_caja_cierre IS NOT NULL
  ) THEN
-- […]
      WHERE id_carga_excel = p_id_carga_excel

      UNION
-- […]

  UPDATE public.tb_operacion_proceso op
  SET id_operacion_match = NULL
  WHERE op.id_operacion_match IN (
    SELECT id
    FROM public.tb_operacion_proceso
    WHERE id_carga_excel = p_id_carga_excel
  );

  UPDATE public.tb_operacion_proceso op
  SET id_operacion_padre = NULL
  WHERE op.id_operacion_padre IN (
    SELECT id
    FROM public.tb_operacion_proceso
    WHERE id_carga_excel = p_id_carga_excel
  );

  DELETE FROM public.tb_operacion_proceso
  WHERE id_carga_excel = p_id_carga_excel;

  DELETE FROM public.tb_operacion_carga_excel
  WHERE id = p_id_carga_excel;

  FOREACH v_ruta IN ARRAY COALESCE(v_rutas, ARRAY[]::character varying[]) LOOP
```

<a id="f-patch-tb-operacion-proceso-tipo-recaudacion-sf-6446"></a>

### f_patch_tb_operacion_proceso_tipo_recaudacion_sf — 6446

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:6446](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L6446). **Objetivo:** Intención declarada en la fuente: Corregir la modalidad informativa de recaudacion SafetyPay de una operacion cuando el usuario cargo el Excel con la modalidad equivocada.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_tipo_recaudacion_sf character varying,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:341](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L341).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
  IF LOWER(COALESCE(v_actual.ruta_destino, v_actual.ruta_origen, '')) <> 'safetypay' THEN
    RETURN jsonb_build_object('error', 'La modalidad de recaudacion solo aplica a SafetyPay.');
  END IF;
-- […]
  IF v_tipo_recaudacion_sf IS NULL THEN
    RETURN jsonb_build_object('error', 'tipo_recaudacion_sf debe ser Manual o Automatico.');
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET tipo_recaudacion_sf = v_tipo_recaudacion_sf,
      id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
-- […]
  WHERE id = p_id;

  SELECT x
```

<a id="f-patch-tb-operacion-proceso-fuera-horario-6507"></a>

### f_patch_tb_operacion_proceso_fuera_horario — 6507

**Fuente:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:6507](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L6507). **Objetivo:** Intención declarada en la fuente: Cambiar la clasificacion informativa antes del cierre. Si la operacion tenia un movimiento abierto creado antes de la reclasificacion, ese impacto se revierte sin tocar movimientos historicos cerrados.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_operacion_caja`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_flag_fuera_horario boolean,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_patch_tb_operacion_caja_revertir_informativa`, `f_sync_tb_ruta_operacion_kpi_caja`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:337](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L337).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_flag_fuera_horario`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  FOR UPDATE;

  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;
-- […]
  IF v_op.id_caja_cierre IS NOT NULL THEN
    RETURN jsonb_build_object('error', 'La clasificacion no puede cambiarse despues del cierre de caja.');
  END IF;
-- […]
  WHERE id = v_op.id_estado;

  IF v_estado IN ('PAGADO', 'ELIMINADO') THEN
    RETURN jsonb_build_object('error', 'La clasificacion no puede cambiarse en una operacion finalizada.');
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET flag_fuera_horario = COALESCE(p_flag_fuera_horario, false),
      flag_retenido = NOT COALESCE(p_flag_fuera_horario, false),
-- […]
  WHERE id = p_id;

  IF COALESCE(p_flag_fuera_horario, false)
-- […]
  IF to_regprocedure('public.f_sync_tb_ruta_operacion_kpi_caja(character varying,bigint)') IS NOT NULL THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(COALESCE(v_op.ruta_destino, v_op.ruta_origen), p_id_usuario_gestor);
  END IF;
```

<a id="f-get-tb-pago-deuda-empresa-comision-50"></a>

### f_get_tb_pago_deuda_empresa_comision — 50

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:50](../../../backend/backend_implementacion/04.pago_deuda.sql#L50). **Objetivo:** Intención declarada en la fuente: Listar cuentas empresariales con su configuracion para deposito de comision de Pago Deuda. Incluye cuentas sin configuracion para permitir activarlas.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_flag_deposito_comision boolean DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_pago_deuda_empresa_comision`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:76](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L76).

**Llamadores SQL:** `f_patch_tb_pago_deuda_empresa_comision`.

**Dependencia temporal/contextual de entrada:** `p_id_empresa`, `p_id_empresa_cuenta_bancaria`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  JOIN public.tb_empresa e ON e.id = ecb.id_empresa
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  LEFT JOIN public.tb_pago_deuda_empresa_comision cfg
    ON cfg.id_empresa_cuenta_bancaria = ecb.id
  WHERE e.id_estado = 1
    AND ecb.id_estado = 1
    AND (p_id_empresa IS NULL OR e.id = p_id_empresa)
-- […]
  ORDER BY e.nombre, b.nombre, ecb.id;

```

<a id="f-patch-tb-pago-deuda-empresa-comision-93"></a>

### f_patch_tb_pago_deuda_empresa_comision — 93

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:93](../../../backend/backend_implementacion/04.pago_deuda.sql#L93). **Objetivo:** Intención declarada en la fuente: Crear o actualizar la configuracion de deposito de comision de una cuenta.

**Efectos:** escritura directa detectada en `tb_pago_deuda_empresa_comision`; la cadena puede escribir en `tb_pago_deuda_empresa_comision`. 

**Contrato de entrada exacto:**

```sql
p_id_empresa bigint,
  p_id_empresa_cuenta_bancaria bigint,
  p_billetera_digital character varying DEFAULT NULL,
  p_flag_deposito_comision boolean DEFAULT false,
  p_id_estado bigint DEFAULT 1,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_pago_deuda_empresa_comision`.

**Dependencias invocadas:** `f_get_tb_pago_deuda_empresa_comision`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:80](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L80).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa`, `p_id_empresa_cuenta_bancaria`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_id_empresa IS NULL OR p_id_empresa_cuenta_bancaria IS NULL THEN
    RETURN jsonb_build_object('error', 'Empresa y cuenta son requeridas.');
  END IF;
-- […]
    JOIN public.tb_empresa e ON e.id = ecb.id_empresa
    WHERE ecb.id = p_id_empresa_cuenta_bancaria
      AND ecb.id_empresa = p_id_empresa
      AND ecb.id_estado = 1
-- […]
  IF v_billetera IS NOT NULL THEN
    v_billetera := CASE
      WHEN UPPER(v_billetera) = 'QR' THEN 'QR'
-- […]
  INSERT INTO public.tb_pago_deuda_empresa_comision (
    id_empresa,
    id_empresa_cuenta_bancaria,
```

<a id="f-get-tb-pago-deuda-tiene-cierre-181"></a>

### f_get_tb_pago_deuda_tiene_cierre — 181

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:181](../../../backend/backend_implementacion/04.pago_deuda.sql#L181). **Objetivo:** Intención declarada en la fuente: Resolver si una operacion Pago Deuda o cualquiera de sus operaciones relacionadas ya pertenece a un cierre. Se utiliza como guardia comun para impedir modificaciones posteriores al cierre.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint
```

**Resultado declarado:**

```sql
boolean
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_proceso`, `tb_pago_deuda_match_distribucion`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_get_tb_pago_deuda`, `f_patch_tb_pago_deuda_codigo_operacion`, `f_sync_tb_pago_deuda_comision_caja`, `f_post_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_comision_extra`, `f_delete_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_comision_cuenta`, `f_patch_tb_pago_deuda_match_multiple`, `f_patch_tb_pago_deuda_pagado`, `f_patch_tb_pago_deuda_directo`, `f_post_tb_pago_deuda_comision`, `f_patch_tb_pago_deuda_reiniciar_transferencia`, `f_patch_tb_pago_deuda_derivar_banco`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    WHERE op.id = p_id_operacion
  ), relacionadas AS (
    SELECT id FROM raiz
-- […]
    JOIN raiz r ON op.id_operacion_padre = r.id
    UNION
    SELECT op.id
-- […]
    JOIN raiz r ON op.id_operacion_match = r.id
    UNION
    SELECT op.id
-- […]
    WHERE op.id_operacion_match IN (
      SELECT id
      FROM public.tb_operacion_proceso
      WHERE id_operacion_padre IN (SELECT id FROM raiz)
    )
    UNION
-- […]
    JOIN public.tb_operacion_proceso d ON d.id=a.id_pago_deuda
    JOIN raiz r ON r.id=COALESCE(d.id_operacion_padre,d.id)
  )
  SELECT EXISTS (
-- […]
    JOIN relacionadas r ON r.id = op.id
    WHERE op.id_caja_cierre IS NOT NULL
       OR op.id_caja_cierre_ingreso IS NOT NULL
       OR op.id_caja_cierre_salida IS NOT NULL
-- […]
    JOIN relacionadas r ON r.id = oc.id_operacion_proceso
    WHERE oc.id_caja_cierre IS NOT NULL
  );

```

<a id="f-get-tb-pago-deuda-248"></a>

### f_get_tb_pago_deuda — 248

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:248](../../../backend/backend_implementacion/04.pago_deuda.sql#L248). **Objetivo:** Intención declarada en la fuente: Listar solo solicitudes raiz para `/operaciones/pagodeuda`. La atencion bancaria se consulta desde la fila hija en las rutas de efectivizacion. Regla de fecha: - muestra solicitudes registradas estrictamente dentro del intervalo consultado, sin arrastrar pendientes de fechas anteriores.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_codigo_operacion character varying DEFAULT NULL,
  p_fecha_desde timestamp with time zone DEFAULT NULL,
  p_fecha_hasta timestamp with time zone DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_id_usuario_solicitud bigint DEFAULT NULL,
  p_id_usuario_consulta bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_codigo_servicio`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_pago_deuda_match_distribucion`, `tb_rol`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_pago_deuda_tiene_cierre`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:28](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L28).

**Llamadores SQL:** `f_post_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_comision_especial`, `f_patch_tb_pago_deuda_comision_extra`, `f_patch_tb_pago_deuda_comision_cuenta`.

**Dependencia temporal/contextual de entrada:** `p_fecha_desde`, `p_fecha_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_id_usuario_consulta IS NOT NULL THEN
    SELECT
      u.id_sucursal,
-- […]
    LEFT JOIN public.tb_rol r ON r.id = u.id_rol
    WHERE u.id = p_id_usuario_consulta;
  END IF;

-- […]
  WHERE UPPER(COALESCE(cs.nombre, '')) LIKE '%PAGO%DEUDA%'
  ORDER BY cs.id
  LIMIT 1;

  IF v_id_codigo_servicio_pago_deuda IS NULL THEN
    RETURN;
  END IF;
-- […]
      WHERE h.id_operacion_padre = op.id
        AND UPPER(COALESCE(h.tipo_flujo_pago_deuda, '')) = 'BANCO'
      ORDER BY h.id
      LIMIT 1
    ),
-- […]
        WHERE c.id_operacion_proceso = op.id
          AND c.id_caja_cierre IS NOT NULL
      )
-- […]
        WHERE (
          relacionada.id_operacion_padre = op.id
-- […]
        COALESCE(r.monto_transferencia_cliente, 0)
-- […]
        ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id
      ) AS empresas_cuentas
    FROM public.tb_operacion_proceso r
    LEFT JOIN LATERAL (
      SELECT SUM(a.monto) AS monto FROM public.tb_pago_deuda_match_distribucion a
      JOIN public.tb_operacion_proceso d ON d.id=a.id_pago_deuda
      WHERE a.id_operacion_retorno=r.id AND (d.id=op.id OR d.id_operacion_padre=op.id)
    ) reparto ON true
    WHERE UPPER(COALESCE(r.tipo_flujo_pago_deuda, '')) IN ('RETORNO', 'RETORNO_DIRECTO')
      AND (
        r.id = op.id_operacion_match
-- […]
          WHERE h.id_operacion_padre = op.id
            AND UPPER(COALESCE(h.tipo_flujo_pago_deuda, '')) = 'BANCO'
        )
-- […]
  WHERE op.id_codigo_servicio = v_id_codigo_servicio_pago_deuda
    AND op.id_operacion_padre IS NULL
    AND UPPER(COALESCE(op.tipo_flujo_pago_deuda, 'SOLICITUD')) = 'SOLICITUD'
-- […]
                WHERE creador.id = op.id_usuario_solicitud
                  AND creador.id_rol = 4
                  AND creador.id_sucursal = v_consulta_id_sucursal
-- […]
  ORDER BY op.id DESC;
END;

```

<a id="f-get-tb-pago-deuda-kpi-474"></a>

### f_get_tb_pago_deuda_kpi — 474

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:474](../../../backend/backend_implementacion/04.pago_deuda.sql#L474). **Objetivo:** Intención declarada en la fuente: Consultar KPIs informativos de Pago Deuda por fecha de registro. No depende de caja operativa ni de cierre. El intervalo recibido se aplica de forma estricta a fecha_registro, incluidos los estados pendientes.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_fecha_desde timestamp with time zone DEFAULT NULL,
  p_fecha_hasta timestamp with time zone DEFAULT NULL,
  p_id_usuario_solicitud bigint DEFAULT NULL,
  p_id_usuario_consulta bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  total_operaciones_pendientes integer,
  total_operaciones_pagados integer,
  monto_solicitados numeric,
  comisiones numeric,
  monto_devueltos numeric
)
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`, `tb_rol`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:32](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L32).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_desde`, `p_fecha_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    LEFT JOIN public.tb_rol r ON r.id = u.id_rol
    WHERE u.id = p_id_usuario_consulta
  )
  SELECT
-- […]
      WHERE UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'PAGADO'
    )::integer AS total_operaciones_pendientes,
    COUNT(*) FILTER (
      WHERE UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
    )::integer AS total_operaciones_pagados,
    COALESCE(SUM(COALESCE(op.monto_deposito_cliente, 0)), 0)::numeric AS monto_solicitados,
    COALESCE(
      SUM(COALESCE(op.resultado_comision_servicio, 0)) FILTER (
        WHERE UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
      ),
      0
-- […]
      SUM(
        CASE
          WHEN op.id_operacion_match IS NOT NULL
-- […]
  LEFT JOIN consulta c ON true
  WHERE op.id_operacion_padre IS NULL
    AND UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'SOLICITUD'
    AND (
-- […]
                WHERE creador.id = op.id_usuario_solicitud
                  AND creador.id_rol = 4
                  AND creador.id_sucursal = c.id_sucursal
```

<a id="f-get-tb-pago-deuda-match-584"></a>

### f_get_tb_pago_deuda_match — 584

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:584](../../../backend/backend_implementacion/04.pago_deuda.sql#L584). **Objetivo:** Intención declarada en la fuente: Buscar candidatos de efectivizacion para hacer match con una solicitud de Pago Deuda.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id_operacion_pago_deuda bigint DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_monto_deposito_cliente numeric DEFAULT NULL,
  p_id_operacion_efectivizacion bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_codigo_servicio`, `tb_estado`, `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:36](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L36).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE UPPER(COALESCE(cs.nombre, '')) LIKE '%PAGO%DEUDA%'
  ORDER BY cs.id
  LIMIT 1;

  IF p_id_operacion_efectivizacion IS NOT NULL THEN
    SELECT op.dni_cliente, op.monto_deposito_cliente, op.id_banco_empresa_cuenta_ingreso, op.fecha_deposito_cliente
    INTO v_dni_cliente, v_monto_deposito_cliente, v_banco_cliente, v_fecha_operacion
-- […]
    WHERE op.id = p_id_operacion_efectivizacion
    LIMIT 1;
  ELSIF p_id_operacion_pago_deuda IS NOT NULL THEN
-- […]
    WHERE op.id = p_id_operacion_pago_deuda
    LIMIT 1;
  ELSE
-- […]
    v_monto_deposito_cliente := p_monto_deposito_cliente;
  END IF;

  IF COALESCE(v_dni_cliente, '') = '' THEN
    RETURN;
  END IF;
-- […]
  IF p_id_operacion_efectivizacion IS NOT NULL THEN
    RETURN QUERY
    SELECT jsonb_build_object(
-- […]
    WHERE op.dni_cliente = v_dni_cliente
      AND UPPER(COALESCE(op.tipo_servicio, '')) LIKE '%PAGO%DEUDA%'
      AND UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'BANCO'
-- […]
    ORDER BY op.id DESC
    LIMIT 20;
    RETURN;
-- […]
  JOIN public.tb_estado e ON op.id_estado = e.id
  WHERE op.dni_cliente = v_dni_cliente
    AND (v_monto_deposito_cliente IS NULL OR op.monto_deposito_cliente = v_monto_deposito_cliente)
    AND (v_id_codigo_servicio_pago_deuda IS NULL OR op.id_codigo_servicio <> v_id_codigo_servicio_pago_deuda)
-- […]
        WHERE pd.id = p_id_operacion_pago_deuda
        LIMIT 1
      )
-- […]
  ORDER BY op.fecha_deposito_cliente DESC NULLS LAST, op.fecha_registro DESC
  LIMIT 20;
END;
```

<a id="f-get-tb-pago-deuda-match-lote-721"></a>

### f_get_tb_pago_deuda_match_lote — 721

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:721](../../../backend/backend_implementacion/04.pago_deuda.sql#L721). **Objetivo:** Intención declarada en la fuente: Buscar candidatos de Pago Deuda para varias operaciones de efectivizacion en una sola consulta. La respuesta conserva la relacion entre cada operacion origen y sus candidatos para que el frontend no tenga que ejecutar una RPC por cada fila.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ids_operaciones jsonb
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:40](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L40).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    WHERE item.value ~ '^[0-9]+$'
  ),
  operaciones_efectivizacion AS (
-- […]
    INNER JOIN ids ON ids.id = op.id
  ),
  candidatos_ranked AS (
-- […]
        ORDER BY candidato.id DESC
      ) AS numero_candidato
    FROM operaciones_efectivizacion origen
    INNER JOIN public.tb_operacion_proceso candidato
      ON candidato.dni_cliente = origen.dni_cliente
    WHERE UPPER(COALESCE(candidato.tipo_servicio, '')) LIKE '%PAGO%DEUDA%'
      AND UPPER(COALESCE(candidato.tipo_flujo_pago_deuda, '')) = 'BANCO'
      AND UPPER(COALESCE(candidato.nombre_estado, '')) = 'PROCESADO'
-- […]
        ORDER BY id_candidato DESC
      ) AS matches
    FROM candidatos_ranked
    WHERE numero_candidato <= 20
    GROUP BY id_operacion_efectivizacion
  )
  SELECT jsonb_build_object(
-- […]
  ORDER BY agrupados.id_operacion_efectivizacion;

```

<a id="f-get-tb-pago-deuda-match-flags-lote-833"></a>

### f_get_tb_pago_deuda_match_flags_lote — 833

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:833](../../../backend/backend_implementacion/04.pago_deuda.sql#L833). **Objetivo:** Intención declarada en la fuente: Indicar rapidamente si varias operaciones de efectivizacion tienen al menos un candidato de Pago Deuda. El detalle completo se consulta al abrir el modal de match.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ids_operaciones jsonb
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:44](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L44).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    WHERE item.value ~ '^[0-9]+$'
  ),
  operaciones_efectivizacion AS (
-- […]
    INNER JOIN ids ON ids.id = op.id
    -- Solo evaluar origenes operativos; conservar PROCESADO en el candidato de Pago Deuda.
    WHERE op.id_estado IN (3, 4)
  )
  SELECT jsonb_build_object(
-- […]
      WHERE candidato.dni_cliente = origen.dni_cliente
        AND candidato.id_estado <> 10
        AND UPPER(COALESCE(candidato.tipo_servicio, '')) LIKE '%PAGO%DEUDA%'
-- […]
  ORDER BY origen.id;

```

<a id="f-get-tb-pago-deuda-bandeja-906"></a>

### f_get_tb_pago_deuda_bandeja — 906

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:906](../../../backend/backend_implementacion/04.pago_deuda.sql#L906). **Objetivo:** Intención declarada en la fuente: Listar solo filas BANCO para el tab Pago Deuda dentro de las rutas bancarias (bcp, bbva, scotiabank, banbif, interbank). Excluye RETORNO y SOLICITUD.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa_salida bigint DEFAULT NULL,
  p_id_empresa_cuenta_salida bigint DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_codigo_operacion character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL,
  p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_proceso`, `tb_pago_deuda_match_distribucion`, `tb_sucursal`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:186](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L186); [src/features/reportes/services/reporte-cierre-caja.service.ts:329](../../../src/features/reportes/services/reporte-cierre-caja.service.ts#L329).

**Llamadores SQL:** `f_get_tb_operacion_empresa_badges`, `f_get_tb_operacion_retencion_empresa_badges`.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa_salida`, `p_id_empresa_cuenta_salida`, `p_fecha_caja_cierre_desde`, `p_fecha_caja_cierre_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
      WHERE c.id_operacion_proceso = op.id_operacion_padre
        AND c.tipo_origen = 'PAGO_DEUDA_COMISION'
    ),
-- […]
    EXISTS (SELECT 1 FROM public.tb_pago_deuda_match_distribucion a WHERE a.id_pago_deuda=op.id),
    'pd_retorno_monto_devolucion',
    op_retorno.monto_devolucion,
-- […]
  LEFT JOIN public.tb_operacion_proceso op_solicitud
    ON op_solicitud.id = op.id_operacion_padre
   AND UPPER(COALESCE(op_solicitud.tipo_flujo_pago_deuda, '')) = 'SOLICITUD'
  LEFT JOIN public.tb_usuario usuario_atencion_cliente
    ON usuario_atencion_cliente.id = COALESCE(op_solicitud.id_usuario_solicitud, op_solicitud.id_usuario)
  LEFT JOIN public.tb_sucursal sucursal_atencion_cliente
    ON sucursal_atencion_cliente.id = usuario_atencion_cliente.id_sucursal
  LEFT JOIN LATERAL (
    SELECT
      (ARRAY_AGG(r.id ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS id,
      (ARRAY_AGG(r.id_empresa_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS id_empresa_ingreso,
      (ARRAY_AGG(r.id_empresa_cuenta_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS id_empresa_cuenta_ingreso,
      (ARRAY_AGG(r.nombre_empresa_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS nombre_empresa_ingreso,
      (ARRAY_AGG(r.nombre_banco_empresa_cuenta_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS nombre_banco_empresa_cuenta_ingreso,
      SUM(COALESCE(reparto.monto, r.monto_deposito_cliente, r.monto_transferencia_cliente, 0)) AS monto_devolucion,
      STRING_AGG(NULLIF(BTRIM(COALESCE(r.codigo_operacion_deposito_cliente, '')), ''), E'\n' ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id) AS codigos_operacion,
      JSONB_AGG(
        jsonb_build_object(
-- […]
        ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id
      ) AS empresas_cuentas
    FROM public.tb_operacion_proceso r
    LEFT JOIN public.tb_pago_deuda_match_distribucion reparto
      ON reparto.id_operacion_retorno=r.id AND reparto.id_pago_deuda=op.id
    WHERE UPPER(COALESCE(r.tipo_flujo_pago_deuda, '')) IN ('RETORNO', 'RETORNO_DIRECTO')
      AND (
        r.id = op.id_operacion_match
-- […]
  WHERE UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'BANCO'
    AND op.ruta_destino = p_ruta
    AND (p_id_empresa_salida IS NULL OR op.id_empresa_salida = p_id_empresa_salida)
-- […]
  ORDER BY op.id DESC;

```

<a id="f-patch-tb-pago-deuda-codigo-operacion-1034"></a>

### f_patch_tb_pago_deuda_codigo_operacion — 1034

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:1034](../../../backend/backend_implementacion/04.pago_deuda.sql#L1034). **Objetivo:** Intención declarada en la fuente: Guardar el codigo de transferencia en la fila BANCO o el codigo de comision en la solicitud raiz, sin alterar los codigos de devolucion RETORNO.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`. 

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_tipo_codigo character varying,
  p_codigo_operacion character varying,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_pago_deuda_tiene_cierre`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:72](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L72).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion
  LIMIT 1;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de Pago Deuda no encontrada.');
  END IF;
-- […]
  IF UPPER(COALESCE(v_input.tipo_flujo_pago_deuda, '')) = 'SOLICITUD' THEN
    v_root := v_input;
    SELECT *
-- […]
    WHERE id_operacion_padre = v_root.id
      AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
    ORDER BY id
    LIMIT 1;
  ELSE
-- […]
    IF UPPER(COALESCE(v_banco.tipo_flujo_pago_deuda, '')) <> 'BANCO' THEN
      RETURN jsonb_build_object('error', 'La operacion no corresponde a una fila BANCO de Pago Deuda.');
    END IF;
-- […]
    WHERE id = v_banco.id_operacion_padre
    LIMIT 1;
  END IF;
-- […]
  IF v_banco.id IS NULL OR v_root.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontraron las operaciones relacionadas de Pago Deuda.');
  END IF;
-- […]
  IF public.f_get_tb_pago_deuda_tiene_cierre(v_root.id) THEN
    RETURN jsonb_build_object('error', 'La solicitud de Pago Deuda ya pertenece a un cierre de caja.');
  END IF;
-- […]
  IF v_banco.id_estado = 10 OR v_root.id_estado = 10 THEN
    RETURN jsonb_build_object('error', 'No se puede modificar una operacion eliminada.');
  END IF;
-- […]
  IF v_tipo NOT IN ('TRANSFERENCIA', 'COMISION') THEN
    RETURN jsonb_build_object('error', 'Tipo de codigo no valido.');
  END IF;
-- […]
  IF v_tipo = 'TRANSFERENCIA' THEN
    IF UPPER(COALESCE(v_banco.nombre_estado, '')) NOT IN ('PENDIENTE', 'SOLICITADO') THEN
      RETURN jsonb_build_object('error', 'El codigo de transferencia solo puede editarse antes de procesar la operacion.');
    END IF;
-- […]
      WHERE c.id_operacion_proceso = v_root.id
        AND c.tipo_origen = 'PAGO_DEUDA_COMISION'
    ) OR UPPER(COALESCE(v_root.nombre_estado, '')) = 'PAGADO' THEN
-- […]
  UPDATE public.tb_operacion_proceso
  SET codigo_operacion_deposito_cliente = v_codigo,
      id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
-- […]
  WHERE id = v_target_id;

  RETURN jsonb_build_object(
```

<a id="f-sync-tb-pago-deuda-comision-caja-1143"></a>

### f_sync_tb_pago_deuda_comision_caja — 1143

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:1143](../../../backend/backend_implementacion/04.pago_deuda.sql#L1143). **Objetivo:** Intención declarada en la fuente: Registrar/sincronizar el ingreso de comision de Pago Deuda como un movimiento INGRESO diferenciado por tipo_origen = PAGO_DEUDA_COMISION.

**Efectos:** escritura directa detectada en `tb_operacion_caja`; la cadena puede escribir en `tb_operacion_caja`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL,
  p_id_empresa_ingreso bigint DEFAULT NULL,
  p_id_empresa_cuenta_ingreso bigint DEFAULT NULL,
  p_monto_comision numeric DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_usuario`.

**Dependencias invocadas:** `f_apply_tb_operacion_caja_delta`, `f_get_tb_operacion_caja`, `f_get_tb_pago_deuda_tiene_cierre`, `f_post_tb_operacion_caja`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_patch_tb_pago_deuda_pagado`, `f_post_tb_pago_deuda_comision`.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_ingreso`, `p_id_empresa_cuenta_ingreso`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion
  LIMIT 1;

  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de Pago Deuda no encontrada.');
  END IF;
-- […]
  IF public.f_get_tb_pago_deuda_tiene_cierre(v_op.id) THEN
    RETURN jsonb_build_object('error', 'La solicitud de Pago Deuda ya pertenece a un cierre de caja.');
  END IF;
-- […]
  v_monto_comision := COALESCE(p_monto_comision, v_op.resultado_comision_servicio, 0);

  IF v_monto_comision <= 0 THEN
    RETURN jsonb_build_object('omitido', true, 'motivo', 'La comision de servicio no es mayor a cero.');
  END IF;
-- […]
  JOIN public.tb_empresa e ON e.id = c.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = c.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  WHERE c.id_empresa = COALESCE(p_id_empresa_ingreso, v_op.id_empresa_ingreso)
    AND c.id_empresa_cuenta_bancaria = COALESCE(p_id_empresa_cuenta_ingreso, v_op.id_empresa_cuenta_ingreso)
  LIMIT 1;
-- […]
  IF v_caja.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No existe caja inicial para registrar la comision de Pago Deuda.');
  END IF;
-- […]
  WHERE id = v_estado_id
-- […]
  IF v_mov.id_caja_cierre IS NOT NULL THEN
    IF v_mov.id_caja IS DISTINCT FROM v_caja.id THEN
      RETURN jsonb_build_object(
        'error',
-- […]
    p_monto_ingreso := v_mov.monto_ingreso,
    p_monto_gasto := v_mov.monto_gasto,
    p_monto_ganancia := v_mov.monto_ganancia,
    p_monto_salida := v_mov.monto_salida,
    p_flag_contabiliza_operacion := v_mov.flag_contabiliza_operacion,
    p_factor := -1,
-- […]
  WHERE id = v_caja.id
  LIMIT 1;

-- […]
    p_monto_ingreso := v_monto_comision,
    p_monto_gasto := 0,
    p_monto_ganancia := v_monto_comision,
    p_monto_salida := 0,
    p_flag_contabiliza_operacion := COALESCE(v_mov.flag_contabiliza_operacion, true),
-- […]
  UPDATE public.tb_operacion_caja
  SET id_caja = v_caja.id,
      id_codigo_servicio = v_op.id_codigo_servicio,
-- […]
  WHERE id = v_mov.id;

  SELECT x
```

<a id="f-post-tb-pago-deuda-solicitud-1378"></a>

### f_post_tb_pago_deuda_solicitud — 1378

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:1378](../../../backend/backend_implementacion/04.pago_deuda.sql#L1378). **Objetivo:** Intención declarada en la fuente: Crear una solicitud raiz para atencion al cliente y una operacion hija bancaria visible en el tab Pago Deuda de la ruta destino.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_cliente`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id_usuario bigint,
  p_dni_cliente character varying,
  p_nombre_cliente character varying,
  p_id_banco_cliente bigint,
  p_nombre_banco_cliente character varying,
  p_monto_deposito_cliente numeric,
  p_id_comunidad bigint DEFAULT NULL,
  p_celular_cliente character varying DEFAULT NULL,
  p_id_operacion bigint DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL,
  p_id_usuario_solicitud bigint DEFAULT NULL,
  p_nombre_usuario_solicitud character varying DEFAULT NULL,
  p_ruta_origen character varying DEFAULT NULL,
  p_ruta_destino character varying DEFAULT NULL,
  p_comision_servicio_manual numeric DEFAULT NULL,
  p_tipo_documento_cliente bigint DEFAULT NULL,
  p_id_empresa_destino bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_cliente`, `tb_codigo_servicio`, `tb_comunidad`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_proceso`, `tb_pago_deuda_empresa_comision`, `tb_reglas_efectivizacion`, `tb_ruta_operacion_caja`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_documento_tipo_codigo`, `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_calculo_comision_servicio`, `f_get_tb_pago_deuda`, `f_get_tb_pago_deuda_tiene_cierre`, `f_get_tb_parse_documento`, `f_patch_tb_cliente`, `f_post_tb_cliente`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:48](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L48).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta_origen`, `p_ruta_destino`, `p_id_empresa_destino`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  p_monto_deposito_cliente := ROUND(COALESCE(p_monto_deposito_cliente, 0)::numeric, 2);

  IF p_tipo_documento_cliente IS NOT NULL THEN
    IF p_tipo_documento_cliente NOT IN (1, 2) THEN
      RETURN jsonb_build_object('error', 'Tipo de documento invalido.');
    END IF;
-- […]
    IF v_tipo_documento = 1 AND LENGTH(v_dni_parseado) <> 8 THEN
      RETURN jsonb_build_object('error', 'El DNI debe tener exactamente 8 dígitos.');
    END IF;
-- […]
    IF v_tipo_documento = 2 AND LENGTH(v_dni_parseado) <> 9 THEN
      RETURN jsonb_build_object('error', 'El CE debe tener exactamente 9 dígitos.');
    END IF;
-- […]
  WHERE tipo_documento = v_tipo_documento
    AND numero_documento = v_dni_parseado
  LIMIT 1;
-- […]
  IF v_cliente_id IS NULL THEN
    SELECT x.id, x.nombre
    INTO v_cliente_id, v_cliente_nombre
-- […]
        p_id_estado := (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1),
        p_id_usuario := p_id_usuario
      )
-- […]
  WHERE UPPER(COALESCE(cs.nombre, '')) LIKE '%PAGO%DEUDA%'
  ORDER BY cs.id
  LIMIT 1;
-- […]
      WHERE h.id_operacion_padre = v_root_id
        AND UPPER(COALESCE(h.tipo_flujo_pago_deuda, '')) = 'BANCO'
        AND UPPER(COALESCE(h.nombre_estado, '')) <> 'PENDIENTE'
-- […]
    UPDATE public.tb_operacion_proceso
    SET id_comunidad = v_comunidad_id,
        nombre_comunidad = v_comunidad_nombre,
-- […]
    WHERE id = v_root_id;
  END IF;

-- […]
  WHERE id_operacion_padre = v_root_id
    AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
  ORDER BY id
  LIMIT 1;

  IF v_child_id IS NULL THEN
    INSERT INTO public.tb_operacion_proceso (
      codigo_operacion_deposito_cliente, id_codigo_servicio, nombre_codigo_servicio, tipo_servicio,
      id_comunidad, nombre_comunidad, nombre_tipo_deposito, id_cliente, dni_cliente, nombre_cliente,
-- […]
    UPDATE public.tb_operacion_proceso
    SET id_comunidad = v_comunidad_id,
        nombre_comunidad = v_comunidad_nombre,
-- […]
    WHERE id = v_child_id;
  END IF;

```

<a id="f-patch-tb-pago-deuda-comision-especial-1845"></a>

### f_patch_tb_pago_deuda_comision_especial — 1845

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:1845](../../../backend/backend_implementacion/04.pago_deuda.sql#L1845). **Objetivo:** Intención declarada en la fuente: Aplicar una comision porcentual manual a una solicitud de Pago Deuda antes de ejecutar la transferencia bancaria. La comision manual reemplaza la regla vigente y se replica en la operacion hija BANCO para mantener el flujo sincronizado.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_comision_servicio numeric,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_servicio`, `f_get_tb_pago_deuda`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:64](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L64).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_id_operacion IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion requerida.');
  END IF;
-- […]
  IF p_comision_servicio IS NULL OR p_comision_servicio < 0 THEN
    RETURN jsonb_build_object('error', 'La comision debe ser mayor o igual a 0.');
  END IF;
-- […]
  WHERE op.id = p_id_operacion
    AND op.id_operacion_padre IS NULL
    AND UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'SOLICITUD'
  FOR UPDATE;

  IF v_root.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Solicitud de Pago Deuda no encontrada.');
  END IF;
-- […]
  WHERE h.id_operacion_padre = v_root.id
    AND UPPER(COALESCE(h.tipo_flujo_pago_deuda, '')) = 'BANCO'
  ORDER BY h.id
  LIMIT 1
  FOR UPDATE;

  IF v_child.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro la operacion bancaria de la solicitud.');
  END IF;
-- […]
  IF UPPER(COALESCE(v_child.nombre_estado, '')) <> 'PENDIENTE' THEN
    RETURN jsonb_build_object('error', 'Solo se puede editar la comision en paso 1.');
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET comision_servicio = p_comision_servicio,
      monto_minimo_deposito_servicio = 0,
-- […]
  WHERE id IN (v_root.id, v_child.id);

  SELECT x
```

<a id="f-patch-tb-pago-deuda-comision-extra-1934"></a>

### f_patch_tb_pago_deuda_comision_extra — 1934

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:1934](../../../backend/backend_implementacion/04.pago_deuda.sql#L1934). **Objetivo:** Intención declarada en la fuente: Aplicar una comision extra en soles a una solicitud Pago Deuda antes de confirmar la comision final. El monto extra recalcula la comision total y se replica en la operacion hija BANCO.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_comision_monto_extra_servicio numeric,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_servicio`, `f_get_tb_pago_deuda`, `f_get_tb_pago_deuda_tiene_cierre`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:68](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L68).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_id_operacion IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion requerida.');
  END IF;
-- […]
  IF p_comision_monto_extra_servicio IS NULL OR p_comision_monto_extra_servicio < 0 THEN
    RETURN jsonb_build_object('error', 'La comision extra debe ser mayor o igual a 0.');
  END IF;
-- […]
  WHERE id = p_id_operacion
  FOR UPDATE;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Solicitud de Pago Deuda no encontrada.');
  END IF;
-- […]
    WHERE id = v_input.id_operacion_padre
    FOR UPDATE;
  ELSE
    v_root := v_input;
-- […]
  IF public.f_get_tb_pago_deuda_tiene_cierre(v_root.id) THEN
    RETURN jsonb_build_object('error', 'La solicitud de Pago Deuda ya pertenece a un cierre de caja.');
  END IF;
-- […]
    WHERE c.id_operacion_proceso = v_root.id
      AND c.tipo_origen = 'PAGO_DEUDA_COMISION'
  ) THEN
-- […]
  WHERE id_operacion_padre = v_root.id
    AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
  ORDER BY id
  LIMIT 1
  FOR UPDATE;

  v_calc := public.f_get_tb_operacion_calculo_comision_servicio(
-- […]
  UPDATE public.tb_operacion_proceso
  SET comision_monto_extra_servicio = p_comision_monto_extra_servicio,
      resultado_comision_servicio = (v_calc->>'resultado_comision_servicio')::numeric,
-- […]
  WHERE id = v_root.id
     OR id = v_child.id;

```

<a id="f-delete-tb-pago-deuda-solicitud-2039"></a>

### f_delete_tb_pago_deuda_solicitud — 2039

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:2039](../../../backend/backend_implementacion/04.pago_deuda.sql#L2039). **Objetivo:** Intención declarada en la fuente: Eliminar fisicamente una solicitud Pago Deuda y su operacion bancaria hija solo cuando permanece en paso 1, sin devoluciones, match ni movimientos.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_pago_deuda_tiene_cierre`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:84](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L84).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_id_operacion IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion requerida.');
  END IF;
-- […]
  WHERE id = p_id_operacion
  FOR UPDATE;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Solicitud de Pago Deuda no encontrada.');
  END IF;
-- […]
    WHERE id = v_input.id_operacion_padre
    FOR UPDATE;
  ELSE
    v_root := v_input;
-- […]
  IF public.f_get_tb_pago_deuda_tiene_cierre(v_root.id) THEN
    RETURN jsonb_build_object('error', 'La solicitud de Pago Deuda ya pertenece a un cierre de caja.');
  END IF;
-- […]
  WHERE id_operacion_padre = v_root.id
    AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
  ORDER BY id
  LIMIT 1
  FOR UPDATE;

  -- La solicitud puede quedar huerfana si su operacion BANCO fue eliminada
-- […]
  IF v_child.id IS NULL THEN
    IF UPPER(COALESCE(v_root.nombre_estado, '')) <> 'PENDIENTE' THEN
      RETURN jsonb_build_object('error', 'Solo se puede eliminar una solicitud en paso 1.');
    END IF;
-- […]
    WHERE op.id NOT IN (v_root.id, v_child.id)
      AND (
        op.id_operacion_padre IN (v_root.id, v_child.id)
-- […]
    WHERE oc.id_operacion_proceso IN (v_root.id, v_child.id)
  ) THEN
    RETURN jsonb_build_object('error', 'No se puede eliminar una solicitud con movimientos de caja.');
-- […]
  IF v_child.id IS NOT NULL THEN
    DELETE FROM public.tb_operacion_proceso
    WHERE id = v_child.id;
    GET DIAGNOSTICS v_deleted_child = ROW_COUNT;
  END IF;
-- […]
  DELETE FROM public.tb_operacion_proceso
  WHERE id = v_root.id;
  GET DIAGNOSTICS v_deleted_root = ROW_COUNT;

  IF v_ruta_destino IS NOT NULL THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_destino, p_id_usuario);
  END IF;
```

<a id="f-patch-tb-pago-deuda-salida-2168"></a>

### f_patch_tb_pago_deuda_salida — 2168

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:2168](../../../backend/backend_implementacion/04.pago_deuda.sql#L2168). **Objetivo:** Intención declarada en la fuente: Confirmar el deposito al cliente desde la operacion bancaria hija. Cambia a Procesado y crea/sincroniza la SALIDA de caja. La caja puede quedar con saldo negativo; no se bloquea el paso por falta de saldo disponible.

**Efectos:** escritura directa detectada en `tb_estado`, `tb_operacion_proceso`; la cadena puede escribir en `tb_estado`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_id_empresa_salida bigint DEFAULT NULL,
  p_id_empresa_cuenta_salida bigint DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL,
  p_ruta_destino character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_proceso`, `f_get_tb_pago_deuda_tiene_cierre`, `f_lock_tb_cajas_operativas`, `f_lock_tb_pago_deuda_familia`, `f_post_tb_operacion_caja_desde_proceso`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:369](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L369); [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:52](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L52).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_salida`, `p_id_empresa_cuenta_salida`, `p_ruta_destino`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion
  LIMIT 1
  FOR UPDATE;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion no encontrada.');
  END IF;
-- […]
  IF UPPER(COALESCE(v_input.tipo_flujo_pago_deuda, '')) = 'SOLICITUD' THEN
    SELECT *
    INTO v_op
-- […]
    WHERE id_operacion_padre = v_input.id
      AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
    ORDER BY id
    LIMIT 1
    FOR UPDATE;
  ELSE
    v_op := v_input;
-- […]
  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro la operacion bancaria de Pago Deuda.');
  END IF;
-- […]
  IF public.f_get_tb_pago_deuda_tiene_cierre(v_op.id) THEN
    RETURN jsonb_build_object('error', 'La solicitud de Pago Deuda ya pertenece a un cierre de caja.');
  END IF;
-- […]
  JOIN public.tb_empresa e ON ecb.id_empresa = e.id
-- […]
    INSERT INTO public.tb_estado (nombre, id_usuario)
    VALUES ('Procesado', p_id_usuario_gestor)
    RETURNING id, nombre INTO v_estado_procesado_id, v_estado_procesado_nombre;
-- […]
  UPDATE public.tb_operacion_proceso
  SET id_empresa_salida = v_id_empresa_salida_final,
      nombre_empresa_salida = v_cuenta.empresa_nombre,
-- […]
  WHERE id = v_op.id;

  IF v_op.id_operacion_padre IS NOT NULL THEN
    UPDATE public.tb_operacion_proceso
    SET id_estado = v_estado_procesado_id,
        nombre_estado = v_estado_procesado_nombre,
-- […]
    WHERE id = v_op.id_operacion_padre;
  END IF;

-- […]
  IF v_caja_result ? 'error' THEN
    RAISE EXCEPTION USING MESSAGE = v_caja_result->>'error';
  END IF;
-- […]
  IF v_ruta_kpi_actual IS NOT NULL THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_kpi_actual, COALESCE(p_id_usuario_gestor, v_op.id_usuario_gestor, v_op.id_usuario));
  END IF;
  IF v_ruta_kpi_final IS DISTINCT FROM v_ruta_kpi_actual THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_kpi_final, COALESCE(p_id_usuario_gestor, v_op.id_usuario_gestor, v_op.id_usuario));
  END IF;
```

<a id="f-patch-tb-pago-deuda-empresa-2363"></a>

### f_patch_tb_pago_deuda_empresa — 2363

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:2363](../../../backend/backend_implementacion/04.pago_deuda.sql#L2363). **Objetivo:** Intención declarada en la fuente: Cambiar la empresa/cuenta de salida de Pago Deuda sin confirmar la transferencia ni generar movimientos de caja.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`. 

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_id_empresa_salida bigint,
  p_id_empresa_cuenta_salida bigint,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL,
  p_ruta_destino character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_proceso`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:56](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L56).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_salida`, `p_id_empresa_cuenta_salida`, `p_ruta_destino`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion
  LIMIT 1;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion no encontrada.');
  END IF;
-- […]
  IF UPPER(COALESCE(v_input.tipo_flujo_pago_deuda, '')) = 'SOLICITUD' THEN
    SELECT *
    INTO v_op
-- […]
    WHERE id_operacion_padre = v_input.id
      AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
    ORDER BY id
    LIMIT 1;
  ELSE
-- […]
  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro la operacion bancaria de Pago Deuda.');
  END IF;
-- […]
  JOIN public.tb_empresa e ON ecb.id_empresa = e.id
  JOIN public.tb_banco b ON ecb.id_banco = b.id
  WHERE ecb.id = p_id_empresa_cuenta_salida
    AND ecb.id_empresa = p_id_empresa_salida
  LIMIT 1;
-- […]
  IF v_cuenta.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Cuenta de salida no encontrada.');
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET id_empresa_salida = p_id_empresa_salida,
      nombre_empresa_salida = v_cuenta.empresa_nombre,
-- […]
  WHERE id = v_op.id;

  SELECT x
```

<a id="f-patch-tb-pago-deuda-comision-cuenta-2471"></a>

### f_patch_tb_pago_deuda_comision_cuenta — 2471

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:2471](../../../backend/backend_implementacion/04.pago_deuda.sql#L2471). **Objetivo:** Intención declarada en la fuente: Guardar la empresa/cuenta donde atencion cobrara la comision separada de Pago Deuda, sin generar movimientos de caja.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`. 

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_id_empresa_ingreso bigint,
  p_id_empresa_cuenta_ingreso bigint,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_operacion_proceso`, `tb_pago_deuda_empresa_comision`.

**Dependencias invocadas:** `f_get_tb_pago_deuda`, `f_get_tb_pago_deuda_tiene_cierre`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:60](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L60).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_ingreso`, `p_id_empresa_cuenta_ingreso`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion
  LIMIT 1;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de Pago Deuda no encontrada.');
  END IF;
-- […]
    WHERE id = v_input.id_operacion_padre
    LIMIT 1;
  ELSE
-- […]
  IF v_root.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Solicitud raiz de Pago Deuda no encontrada.');
  END IF;
-- […]
  IF public.f_get_tb_pago_deuda_tiene_cierre(v_root.id) THEN
    RETURN jsonb_build_object('error', 'La solicitud de Pago Deuda ya pertenece a un cierre de caja.');
  END IF;
-- […]
  JOIN public.tb_empresa e ON e.id = ecb.id_empresa
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  JOIN public.tb_pago_deuda_empresa_comision cfg
    ON cfg.id_empresa_cuenta_bancaria = ecb.id
   AND cfg.flag_deposito_comision = true
-- […]
  WHERE ecb.id = p_id_empresa_cuenta_ingreso
    AND ecb.id_empresa = p_id_empresa_ingreso
    AND ecb.id_estado = 1
-- […]
  IF v_cuenta.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Cuenta de comision no habilitada para deposito.');
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET id_empresa_ingreso = p_id_empresa_ingreso,
      nombre_empresa_ingreso = v_cuenta.empresa_nombre,
-- […]
  WHERE id = v_root.id
     OR id_operacion_padre = v_root.id;

```

<a id="f-lock-tb-pago-deuda-familia-2574"></a>

### f_lock_tb_pago_deuda_familia — 2574

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:2574](../../../backend/backend_implementacion/04.pago_deuda.sql#L2574). **Objetivo:** Reservar registros relacionados de la familia de deuda antes de mutar sus hitos o enlaces.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_id_retorno bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
void
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_match`, `f_patch_tb_pago_deuda_pagado`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  FROM public.tb_operacion_proceso op WHERE op.id = p_id_operacion;
  PERFORM op.id FROM public.tb_operacion_proceso op
  WHERE op.id = v_root OR op.id_operacion_padre = v_root OR op.id = p_id_retorno
  ORDER BY op.id FOR UPDATE OF op;
END;

```

<a id="f-patch-tb-pago-deuda-match-2597"></a>

### f_patch_tb_pago_deuda_match — 2597

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:2597](../../../backend/backend_implementacion/04.pago_deuda.sql#L2597). **Objetivo:** Enlazar un retorno con una deuda, reclasificar/reutilizar ingreso existente y actualizar familia sin repetir el principal en caja.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`, `tb_operacion_caja`, `tb_caja_operativa`; la cadena puede escribir en `tb_operacion_proceso`, `tb_operacion_caja`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_pago_deuda bigint,
  p_id_operacion_efectivizacion bigint,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_lock_tb_cajas_operativas`, `f_lock_tb_pago_deuda_familia`, `f_post_tb_operacion_caja_desde_proceso`, `f_sync_tb_caja_operativa_despues_movimiento`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:88](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L88).

**Llamadores SQL:** `f_patch_tb_pago_deuda_match_multiple`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_pago_deuda
  LIMIT 1;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de Pago Deuda no encontrada.');
  END IF;
-- […]
  IF UPPER(COALESCE(v_input.tipo_flujo_pago_deuda, '')) = 'SOLICITUD' THEN
    SELECT *
    INTO v_op_deuda
-- […]
    WHERE id_operacion_padre = v_input.id
      AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
    ORDER BY id
    LIMIT 1;
  ELSE
-- […]
  IF v_op_deuda.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro la operacion bancaria de Pago Deuda.');
  END IF;
-- […]
  WHERE id = p_id_operacion_efectivizacion
  LIMIT 1
  FOR UPDATE;

  IF v_op_efect.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de efectivizacion no encontrada.');
  END IF;
-- […]
  END IF;

  UPDATE public.tb_operacion_proceso
  SET tipo_servicio = 'Pago Deuda',
      tipo_flujo_pago_deuda = 'RETORNO',
-- […]
  WHERE id = v_op_efect.id;

  IF v_movimiento_efect.id IS NOT NULL THEN
    -- El monto ingresado no cambia con el match. Solo se reemplaza la
    -- naturaleza del movimiento y se revierten los acumulados que ya no
-- […]
    UPDATE public.tb_operacion_caja
    SET tipo_origen = 'PAGO_DEUDA_DEVOLUCION',
        detalle = 'Retorno Pago Deuda',
-- […]
    WHERE id = v_movimiento_efect.id;

    UPDATE public.tb_caja_operativa
    SET gastos = GREATEST(COALESCE(gastos, 0) - COALESCE(v_movimiento_efect.monto_gasto, 0), 0),
        ganancia = CASE
-- […]
    WHERE id = v_movimiento_efect.id_caja;

    PERFORM public.f_sync_tb_caja_operativa_despues_movimiento(
-- […]
    IF v_ingreso_result ? 'error' THEN
      RAISE EXCEPTION USING MESSAGE = v_ingreso_result->>'error';
    END IF;
```

<a id="f-patch-tb-pago-deuda-match-multiple-2847"></a>

### f_patch_tb_pago_deuda_match_multiple — 2847

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:2847](../../../backend/backend_implementacion/04.pago_deuda.sql#L2847). **Objetivo:** Distribuir un retorno entre 2–20 deudas de familias distintas, mismo DNI/banco y plazo de 24 h, con igualdad exacta de suma pendiente.

**Efectos:** escritura directa detectada en `tb_pago_deuda_match_distribucion`, `tb_operacion_proceso`; la cadena puede escribir en `tb_pago_deuda_match_distribucion`, `tb_operacion_proceso`, `tb_operacion_caja`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_ids_pago_deuda bigint[],
  p_id_operacion_efectivizacion bigint,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`, `tb_pago_deuda_match_distribucion`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_get_tb_pago_deuda_tiene_cierre`, `f_patch_tb_pago_deuda_match`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:92](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L92).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  SELECT array_agg(DISTINCT x ORDER BY x) INTO v_ids FROM unnest(p_ids_pago_deuda) x;
  IF cardinality(v_ids) <> cardinality(p_ids_pago_deuda) THEN
    RAISE EXCEPTION 'No se permiten operaciones repetidas.';
  END IF;
-- […]
  WHERE op.id = p_id_operacion_efectivizacion OR op.id = ANY(v_ids)
     OR op.id IN (SELECT d.id_operacion_padre FROM public.tb_operacion_proceso d WHERE d.id = ANY(v_ids))
     OR op.id_operacion_padre IN (SELECT COALESCE(d.id_operacion_padre, d.id) FROM public.tb_operacion_proceso d WHERE d.id = ANY(v_ids))
  ORDER BY op.id FOR UPDATE;

  SELECT * INTO v_source FROM public.tb_operacion_proceso WHERE id = p_id_operacion_efectivizacion;
  IF v_source.id IS NULL THEN RAISE EXCEPTION 'Operacion de retorno no encontrada.'; END IF;
  SELECT array_agg(id_pago_deuda ORDER BY id_pago_deuda) INTO v_existing
  FROM public.tb_pago_deuda_match_distribucion WHERE id_operacion_retorno = v_source.id;
  IF v_existing IS NOT NULL THEN
    IF v_existing IS DISTINCT FROM v_ids THEN RAISE EXCEPTION 'El retorno ya esta conciliado con otras operaciones.'; END IF;
    RETURN (SELECT x FROM public.f_get_tb_operacion_proceso(p_id := v_source.id) x LIMIT 1);
  END IF;
-- […]
  IF (SELECT count(*) FROM public.tb_operacion_proceso WHERE id = ANY(v_ids)) <> cardinality(v_ids) THEN
    RAISE EXCEPTION 'Una de las operaciones seleccionadas no existe.';
  END IF;
  IF (SELECT count(DISTINCT COALESCE(id_operacion_padre,id)) FROM public.tb_operacion_proceso WHERE id=ANY(v_ids)) <> cardinality(v_ids) THEN
    RAISE EXCEPTION 'Selecciona operaciones de solicitudes distintas, sin repetir la misma familia.';
  END IF;
  IF v_source.monto_deposito_cliente <> round(v_source.monto_deposito_cliente,2) THEN
-- […]
    END IF;
-- […]
    IF COALESCE(v_debt.id_banco_empresa_cuenta_salida,v_debt.id_banco_cliente) IS DISTINCT FROM v_source.id_banco_empresa_cuenta_ingreso THEN
      RAISE EXCEPTION 'Todas las deudas deben corresponder al banco del retorno.';
    END IF;
-- […]
    v_total := v_total + v_debt.monto_deposito_cliente - COALESCE(v_debt.monto_devuelto,0);
  END LOOP;
  IF v_total <> v_source.monto_deposito_cliente THEN
    RAISE EXCEPTION 'La suma pendiente seleccionada (%) debe coincidir con el retorno (%).', v_total, v_source.monto_deposito_cliente;
  END IF;
-- […]
  SELECT * INTO v_first FROM public.tb_operacion_proceso WHERE id = v_ids[1];
  v_result := public.f_patch_tb_pago_deuda_match(v_first.id, v_source.id, p_id_usuario_gestor, p_nombre_usuario_gestor);
  IF v_result ? 'error' THEN RAISE EXCEPTION '%', v_result->>'error'; END IF;
  -- La atribución temporal del primer enlace se redistribuye dentro de la misma
  -- transacción. Nunca se publica un retorno completo en cada deuda.
  FOR v_debt IN SELECT * FROM public.tb_operacion_proceso WHERE id = ANY(v_ids) ORDER BY id LOOP
    INSERT INTO public.tb_pago_deuda_match_distribucion(id_operacion_retorno,id_pago_deuda,monto,id_usuario)
    VALUES(v_source.id,v_debt.id,
      CASE WHEN v_debt.id=v_first.id THEN v_first.monto_deposito_cliente-COALESCE(v_first.monto_devuelto,0)
-- […]
    UPDATE public.tb_operacion_proceso
    SET monto_devuelto = v_debt.monto_deposito_cliente,
        fecha_deposito_cliente = v_source.fecha_deposito_cliente,
-- […]
    WHERE id = v_debt.id OR id = v_debt.id_operacion_padre;
  END LOOP;
  RETURN (SELECT x FROM public.f_get_tb_operacion_proceso(p_id := v_source.id) x LIMIT 1);
```

<a id="f-patch-tb-pago-deuda-pagado-2961"></a>

### f_patch_tb_pago_deuda_pagado — 2961

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:2961](../../../backend/backend_implementacion/04.pago_deuda.sql#L2961). **Objetivo:** Finalizar una deuda conciliada aplicando guardas de familia y evitando duplicar salida, retorno o comisión.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_resultado_comision_servicio numeric DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_pago_deuda_empresa_comision`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_get_tb_pago_deuda_tiene_cierre`, `f_lock_tb_cajas_operativas`, `f_lock_tb_pago_deuda_familia`, `f_post_tb_operacion_caja_desde_proceso`, `f_sync_tb_pago_deuda_comision_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:104](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L104).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion
  LIMIT 1
  FOR UPDATE;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de Pago Deuda no encontrada.');
  END IF;
-- […]
  IF UPPER(COALESCE(v_input.tipo_flujo_pago_deuda, '')) = 'SOLICITUD' THEN
    SELECT *
    INTO v_op
-- […]
    WHERE id_operacion_padre = v_input.id
      AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
    ORDER BY id
    LIMIT 1
    FOR UPDATE;
  ELSE
    v_op := v_input;
-- […]
  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro la operacion bancaria de Pago Deuda.');
  END IF;
-- […]
  WHERE id = COALESCE(v_op.id_operacion_padre, v_op.id)
  FOR UPDATE;

  IF v_root.id IS NULL THEN
-- […]
  WHERE id = v_op.id;

  v_op.id_empresa_ingreso := v_root.id_empresa_ingreso;
-- […]
  WHERE UPPER(nombre) = 'PAGADO'
  LIMIT 1;

  UPDATE public.tb_operacion_proceso
  SET id_estado = v_estado_pagado_id,
      nombre_estado = v_estado_pagado_nombre,
-- […]
  WHERE id = v_op.id;

  IF v_op.id_operacion_padre IS NOT NULL THEN
    UPDATE public.tb_operacion_proceso
    SET id_estado = v_estado_pagado_id,
        nombre_estado = v_estado_pagado_nombre,
-- […]
    WHERE id = v_op.id_operacion_padre;
  END IF;

-- […]
  IF v_salida_result ? 'error' THEN
    RAISE EXCEPTION USING MESSAGE = v_salida_result->>'error';
  END IF;
-- […]
  IF v_comision_result ? 'error' THEN
    RAISE EXCEPTION USING MESSAGE = v_comision_result->>'error';
  END IF;
```

<a id="f-patch-tb-pago-deuda-directo-3218"></a>

### f_patch_tb_pago_deuda_directo — 3218

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:3218](../../../backend/backend_implementacion/04.pago_deuda.sql#L3218). **Objetivo:** Intención declarada en la fuente: Clasificar una efectivizacion como retorno directo de Pago Deuda sin enlazar una solicitud. Genera solo INGRESO de caja con gasto bancario de ingreso.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id_operacion_efectivizacion bigint,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_get_tb_pago_deuda_tiene_cierre`, `f_post_tb_operacion_caja_desde_proceso`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:96](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L96).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion_efectivizacion
  LIMIT 1;

  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de efectivizacion no encontrada.');
  END IF;
-- […]
  IF public.f_get_tb_pago_deuda_tiene_cierre(v_op.id) THEN
    RETURN jsonb_build_object('error', 'La operacion de retorno ya pertenece a un cierre de caja.');
  END IF;
-- […]
  WHERE UPPER(nombre) = 'PAGADO'
  LIMIT 1;

  UPDATE public.tb_operacion_proceso
  SET tipo_servicio = 'Pago Deuda',
      tipo_flujo_pago_deuda = 'RETORNO_DIRECTO',
-- […]
  WHERE id = v_op.id;

  v_caja_result := public.f_post_tb_operacion_caja_desde_proceso(
-- […]
  IF v_caja_result ? 'error' THEN
    RETURN v_caja_result;
  END IF;
```

<a id="f-post-tb-pago-deuda-comision-3293"></a>

### f_post_tb_pago_deuda_comision — 3293

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:3293](../../../backend/backend_implementacion/04.pago_deuda.sql#L3293). **Objetivo:** Registrar el cobro de comisión en la cuenta receptora configurada; su ganancia no es el principal del retorno.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; la cadena puede escribir en `tb_operacion_caja`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_id_empresa_ingreso bigint,
  p_id_empresa_cuenta_ingreso bigint,
  p_monto_comision numeric DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_pago_deuda_tiene_cierre`, `f_sync_tb_pago_deuda_comision_caja`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:100](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L100).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_ingreso`, `p_id_empresa_cuenta_ingreso`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion
  LIMIT 1;

  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de Pago Deuda no encontrada.');
  END IF;
-- […]
  IF public.f_get_tb_pago_deuda_tiene_cierre(v_op.id) THEN
    RETURN jsonb_build_object('error', 'La solicitud de Pago Deuda ya pertenece a un cierre de caja.');
  END IF;
-- […]
  WHERE UPPER(nombre) = 'PAGADO'
  LIMIT 1;

-- […]
    p_monto_comision := p_monto_comision
  );
END;
```

<a id="f-patch-tb-pago-deuda-reiniciar-transferencia-3353"></a>

### f_patch_tb_pago_deuda_reiniciar_transferencia — 3353

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:3353](../../../backend/backend_implementacion/04.pago_deuda.sql#L3353). **Objetivo:** Intención declarada en la fuente: Revertir una transferencia de Pago Deuda aun no cerrada, volviendo del paso 2 (Procesado) al paso 1 (Pendiente) para corregir empresa/cuenta de salida.

**Efectos:** escritura directa detectada en `tb_operacion_caja`, `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_caja`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`.

**Dependencias invocadas:** `f_apply_tb_operacion_caja_delta`, `f_get_tb_operacion_proceso`, `f_get_tb_pago_deuda_tiene_cierre`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/pago-deuda/services/pago-deuda.service.ts:108](../../../src/features/operaciones/pago-deuda/services/pago-deuda.service.ts#L108).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion
  LIMIT 1;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de Pago Deuda no encontrada.');
  END IF;
-- […]
  IF UPPER(COALESCE(v_input.tipo_flujo_pago_deuda, '')) = 'SOLICITUD' THEN
    SELECT *
    INTO v_op
-- […]
    WHERE id_operacion_padre = v_input.id
      AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
    ORDER BY id
    LIMIT 1;
  ELSE
-- […]
  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro la operacion bancaria de Pago Deuda.');
  END IF;
-- […]
  IF public.f_get_tb_pago_deuda_tiene_cierre(v_op.id) THEN
    RETURN jsonb_build_object('error', 'La solicitud de Pago Deuda ya pertenece a un cierre de caja.');
  END IF;
-- […]
  IF v_op.id_operacion_match IS NOT NULL THEN
    RETURN jsonb_build_object('error', 'No se puede reiniciar una Pago Deuda con devolucion enlazada.');
  END IF;
-- […]
  WHERE id_operacion_proceso = v_op.id
-- […]
    PERFORM public.f_apply_tb_operacion_caja_delta(
      p_id_caja := v_mov.id_caja,
-- […]
      p_monto_ingreso := v_mov.monto_ingreso,
      p_monto_gasto := v_mov.monto_gasto,
      p_monto_ganancia := v_mov.monto_ganancia,
      p_monto_salida := v_mov.monto_salida,
      p_flag_contabiliza_operacion := v_mov.flag_contabiliza_operacion,
      p_factor := -1,
-- […]
    DELETE FROM public.tb_operacion_caja
    WHERE id = v_mov.id;
  END IF;

  UPDATE public.tb_operacion_proceso
  SET id_estado = v_estado_pendiente_id,
      nombre_estado = v_estado_pendiente_nombre,
-- […]
  WHERE id = v_op.id;

  IF v_op.id_operacion_padre IS NOT NULL THEN
    UPDATE public.tb_operacion_proceso
    SET id_estado = v_estado_pendiente_id,
        nombre_estado = v_estado_pendiente_nombre,
-- […]
    WHERE id = v_op.id_operacion_padre;
  END IF;

```

<a id="f-patch-tb-pago-deuda-derivar-banco-3489"></a>

### f_patch_tb_pago_deuda_derivar_banco — 3489

**Fuente:** [backend/backend_implementacion/04.pago_deuda.sql:3489](../../../backend/backend_implementacion/04.pago_deuda.sql#L3489). **Objetivo:** Intención declarada en la fuente: Mover la operacion BANCO de Pago Deuda a otra ruta bancaria durante el primer paso, resolviendo la cuenta principal activa por banco.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_operacion bigint,
  p_id_banco_destino bigint,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL,
  p_id_ruta_operacion_caja_destino bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_proceso`, `f_get_tb_pago_deuda_tiene_cierre`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:373](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L373).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_ruta_operacion_caja_destino`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion
  LIMIT 1
  FOR UPDATE;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion no encontrada.');
  END IF;
-- […]
  IF UPPER(COALESCE(v_input.tipo_flujo_pago_deuda, '')) = 'SOLICITUD' THEN
    SELECT *
    INTO v_op
-- […]
    WHERE id_operacion_padre = v_input.id
      AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
    ORDER BY id
    LIMIT 1
    FOR UPDATE;
  ELSE
    v_op := v_input;
-- […]
  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro la operacion bancaria de Pago Deuda.');
  END IF;
-- […]
  IF public.f_get_tb_pago_deuda_tiene_cierre(v_op.id) THEN
    RETURN jsonb_build_object('error', 'La solicitud de Pago Deuda ya pertenece a un cierre de caja.');
  END IF;
-- […]
          WHERE c.id_operacion_proceso = COALESCE(v_op.id_operacion_padre, v_op.id)
-- […]
      AND ecb.id_estado = 1
-- […]
    ORDER BY rc.id
    LIMIT 1
    FOR UPDATE OF rc;
  END IF;

  IF v_destino.ruta IS NULL THEN
    RETURN jsonb_build_object('error', 'El banco destino no tiene una cuenta principal activa configurada.');
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET ruta_destino = v_destino.ruta,
      id_empresa_salida = v_destino.id_empresa,
-- […]
  WHERE id = v_op.id;

  IF v_op.id_operacion_padre IS NOT NULL THEN
    UPDATE public.tb_operacion_proceso
    SET ruta_destino = v_destino.ruta,
        id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
-- […]
    WHERE id = v_op.id_operacion_padre;
  END IF;

  IF v_ruta_actual <> LOWER(v_destino.ruta) THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_actual, COALESCE(p_id_usuario_gestor, v_op.id_usuario_gestor, v_op.id_usuario));
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_destino.ruta, COALESCE(p_id_usuario_gestor, v_op.id_usuario_gestor, v_op.id_usuario));
```

<a id="f-get-tb-ruta-operacion-caja-54"></a>

### f_get_tb_ruta_operacion_caja — 54

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:54](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L54). **Objetivo:** Intención declarada en la fuente: Consultar la configuracion operativa de empresas/cuentas habilitadas por ruta, indicando ademas si una de ellas es la caja primaria de ingreso.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_ruta character varying DEFAULT NULL,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_flag_caja_ingreso_principal boolean DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  id bigint,
  ruta character varying,
  id_empresa bigint,
  nombre_empresa character varying,
  id_empresa_cuenta_bancaria bigint,
  id_banco bigint,
  nombre_banco character varying,
  id_caja bigint,
  flag_caja_ingreso_principal boolean,
  id_estado bigint,
  nombre_estado character varying,
  id_usuario bigint,
  nombre_usuario character varying,
  fecha_registro timestamp with time zone,
  flag_retencion_cuenta boolean
)
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_ruta_operacion_caja`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_recaudacion_cuenta_flag_retenida`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:102](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L102); [src/services/caja-operativa.service.ts:35](../../../src/services/caja-operativa.service.ts#L35).

**Llamadores SQL:** `f_get_tb_ruta_operacion_caja_ingreso_principal`, `f_patch_tb_ruta_operacion_caja_principal`, `f_post_tb_ruta_operacion_caja`.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_flag_caja_ingreso_principal`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  JOIN public.tb_empresa e ON e.id = rc.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = rc.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  JOIN public.tb_estado est ON est.id = rc.id_estado
  LEFT JOIN public.tb_usuario u ON u.id = rc.id_usuario
  LEFT JOIN public.tb_caja_operativa c
    ON c.id_empresa = rc.id_empresa
   AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
  WHERE (p_id IS NULL OR rc.id = p_id)
    AND (p_ruta IS NULL OR rc.ruta = p_ruta)
    AND (p_id_empresa IS NULL OR rc.id_empresa = p_id_empresa)
-- […]
  ORDER BY rc.ruta, rc.flag_caja_ingreso_principal DESC, e.nombre, b.nombre, rc.id;
END;

```

<a id="f-get-tb-ruta-operacion-caja-ingreso-principal-129"></a>

### f_get_tb_ruta_operacion_caja_ingreso_principal — 129

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:129](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L129). **Objetivo:** Intención declarada en la fuente: Resolver la caja primaria de ingreso de una ruta bancaria. Esta funcion es la fuente de verdad para congelar el contexto de ingreso de una operacion.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** `f_get_tb_ruta_operacion_caja`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_operacion_proceso`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`.

**Dependencia temporal/contextual de entrada:** `p_ruta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
DECLARE
  v_result jsonb;
BEGIN
  SELECT to_jsonb(x)
  INTO v_result
  FROM public.f_get_tb_ruta_operacion_caja(
    p_ruta := p_ruta,
    p_flag_caja_ingreso_principal := true,
    p_id_estado := 1
  ) AS x
  LIMIT 1;
  RETURN v_result;
END;
```

<a id="f-sync-tb-ruta-operacion-caja-principal-158"></a>

### f_sync_tb_ruta_operacion_caja_principal — 158

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:158](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L158). **Objetivo:** Intención declarada en la fuente: Asegurar que cada ruta tenga una sola caja principal activa. Si no existe una principal activa, promueve la primera asociacion activa de la ruta.

**Efectos:** escritura directa detectada en `tb_ruta_operacion_caja`; la cadena puede escribir en `tb_ruta_operacion_caja`. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_ruta_operacion_caja`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_ruta_operacion_caja`, `f_patch_tb_caja_operativa`.

**Dependencia temporal/contextual de entrada:** `p_ruta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF COALESCE(p_ruta, '') = '' THEN
    RETURN jsonb_build_object('error', 'La ruta es obligatoria.');
  END IF;
-- […]
  WHERE rc.ruta = p_ruta
    AND rc.id_estado = 1
    AND rc.flag_caja_ingreso_principal = true
  ORDER BY rc.id
  LIMIT 1;

  IF v_principal_id IS NOT NULL THEN
    UPDATE public.tb_ruta_operacion_caja
    SET flag_caja_ingreso_principal = false,
        id_usuario = COALESCE(p_id_usuario, id_usuario)
    WHERE ruta = p_ruta
      AND id_estado = 1
      AND flag_caja_ingreso_principal = true
-- […]
  WHERE rc.ruta = p_ruta
    AND rc.id_estado = 1
  ORDER BY rc.id
  LIMIT 1;

  IF v_promoted_id IS NOT NULL THEN
    UPDATE public.tb_ruta_operacion_caja
    SET flag_caja_ingreso_principal = true,
        id_usuario = COALESCE(p_id_usuario, id_usuario)
    WHERE id = v_promoted_id;
  END IF;

```

<a id="f-patch-tb-ruta-operacion-caja-principal-220"></a>

### f_patch_tb_ruta_operacion_caja_principal — 220

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:220](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L220). **Objetivo:** Intención declarada en la fuente: Cambiar de forma atomica la empresa principal de una ruta, evitando que dos asociaciones activas queden marcadas como principales durante el cambio.

**Efectos:** escritura directa detectada en `tb_ruta_operacion_caja`; la cadena puede escribir en `tb_ruta_operacion_caja`, `tb_ruta_operacion_kpi`, `tb_caja_operativa`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_ruta_operacion_caja bigint,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_ruta_operacion_caja`, `f_sync_tb_ruta_operacion_kpi_caja`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:109](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L109).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_ruta_operacion_caja`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE rc.id = p_id_ruta_operacion_caja
  FOR UPDATE;

  IF v_target.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La asociacion de ruta no existe.');
  END IF;
-- […]
  IF v_target.id_estado <> 1 THEN
    RETURN jsonb_build_object('error', 'La asociacion de ruta no esta activa.');
  END IF;
-- […]
  WHERE rc.ruta = v_target.ruta
    AND rc.id_estado = 1
  ORDER BY rc.id
  FOR UPDATE;

  UPDATE public.tb_ruta_operacion_caja rc
  SET flag_caja_ingreso_principal = false
  WHERE rc.ruta = v_target.ruta
    AND rc.id_estado = 1;

  UPDATE public.tb_ruta_operacion_caja rc
  SET flag_caja_ingreso_principal = true,
      id_usuario = COALESCE(p_id_usuario, rc.id_usuario)
  WHERE rc.id = v_target.id;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(
```

<a id="f-post-tb-ruta-operacion-caja-286"></a>

### f_post_tb_ruta_operacion_caja — 286

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:286](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L286). **Objetivo:** Intención declarada en la fuente: Asociar una caja operativa base a una ruta de Operaciones para bootstrap tecnico-administrativo desde Sistema. La caja se resuelve por empresa + cuenta bancaria, y se protege que solo exista una caja principal activa por ruta.

**Efectos:** escritura directa detectada en `tb_ruta_operacion_caja`; la cadena puede escribir en `tb_ruta_operacion_caja`, `tb_ruta_operacion_kpi`, `tb_caja_operativa`. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa bigint,
  p_id_empresa_cuenta_bancaria bigint,
  p_flag_caja_ingreso_principal boolean DEFAULT false,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_empresa_cuenta_bancaria`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_ruta_operacion_caja`, `f_sync_tb_ruta_operacion_caja_principal`, `f_sync_tb_ruta_operacion_kpi_caja`.

**Consumidor declarado:** [src/services/caja-operativa.service.ts:39](../../../src/services/caja-operativa.service.ts#L39).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_flag_caja_ingreso_principal`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF COALESCE(p_ruta, '') = '' THEN
    RETURN jsonb_build_object('error', 'La ruta es obligatoria.');
  END IF;
-- […]
  WHERE ecb.id = p_id_empresa_cuenta_bancaria
  LIMIT 1;

  IF v_cuenta.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La cuenta bancaria no existe.');
  END IF;
-- […]
  IF v_cuenta.id_empresa <> p_id_empresa THEN
    RETURN jsonb_build_object('error', 'La cuenta bancaria no pertenece a la empresa seleccionada.');
  END IF;
-- […]
  WHERE c.id_empresa = p_id_empresa
    AND c.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria
  LIMIT 1;
-- […]
  IF v_caja.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Primero debe crear la caja operativa para esa empresa y cuenta bancaria.');
  END IF;
-- […]
    WHERE rc.ruta = p_ruta
      AND rc.id_empresa = p_id_empresa
      AND rc.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria
-- […]
       WHERE rc.ruta = p_ruta
         AND rc.flag_caja_ingreso_principal = true
         AND rc.id_estado = 1
-- […]
       WHERE rc.ruta = p_ruta
         AND rc.flag_caja_ingreso_principal = true
         AND rc.id_estado = 1
-- […]
  INSERT INTO public.tb_ruta_operacion_caja (
    ruta,
    id_empresa,
```

<a id="f-get-tb-ruta-operacion-kpi-592"></a>

### f_get_tb_ruta_operacion_kpi — 592

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:592](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L592). **Objetivo:** Intención declarada en la fuente: Calcular los KPI actuales por ruta. Los importes comerciales de Efectivizacion y Pago Deuda se leen desde tb_operacion_proceso; los movimientos no comerciales se leen desde tb_operacion_caja. Caja inicial y caja actual se mantienen en tb_caja_operativa.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_ruta character varying DEFAULT NULL,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  id bigint,
  ruta character varying,
  caja_inicial numeric,
  caja_actual numeric,
  total_recaudado numeric,
  ingresos numeric,
  salidas numeric,
  gastos_operacionales numeric,
  ganancias numeric,
  ingresos_retenidos numeric,
  fuera_horario numeric,
  pendiente_depositar numeric,
  total_efectivizacion integer,
  total_pago_deuda integer,
  id_estado bigint,
  nombre_estado character varying,
  id_usuario bigint,
  nombre_usuario character varying,
  fecha_registro timestamp with time zone
)
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`, `tb_ruta_operacion_kpi`, `tb_usuario`, `v_ruta_operacion_metadata`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso_flag_pendiente_kpi`, `f_get_tb_ruta_operacion_kpi_operaciones_v2`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:113](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L113).

**Llamadores SQL:** `f_sync_tb_ruta_operacion_kpi_operacion`, `f_sync_tb_ruta_operacion_kpi_caja`.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
     AND EXISTS (SELECT 1 FROM public.v_ruta_operacion_metadata m WHERE m.ruta = p_ruta AND m.id_estado = 1) THEN
    RETURN QUERY
    SELECT v.id, v.ruta, v.caja_inicial, v.caja_actual, v.total_recaudado,
-- […]
    WHERE (p_id IS NULL OR v.id = p_id)
      AND (p_id_estado IS NULL OR v.id_estado = p_id_estado);
    RETURN;
-- […]
    CROSS JOIN LATERAL public.f_get_tb_ruta_operacion_kpi(
      p_id := m.id, p_ruta := m.ruta, p_id_empresa := p_id_empresa,
      p_id_empresa_cuenta_bancaria := p_id_empresa_cuenta_bancaria,
-- […]
    WHERE (p_id IS NULL OR m.id = p_id)
    ORDER BY v.ruta, v.id;
    RETURN;
  END IF;
-- […]
  IF p_id_empresa IS NOT NULL OR p_id_empresa_cuenta_bancaria IS NOT NULL THEN
    RETURN QUERY
    WITH base AS (
-- […]
      JOIN public.tb_estado est ON est.id = k.id_estado
      LEFT JOIN public.tb_usuario u ON u.id = k.id_usuario
      WHERE (p_id IS NULL OR k.id = p_id)
        AND (p_ruta IS NULL OR k.ruta = p_ruta)
        AND (p_id_estado IS NULL OR k.id_estado = p_id_estado)
-- […]
      WHERE oc.id_operacion_proceso IS NOT NULL
        AND oc.id_caja_cierre IS NOT NULL
        AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
-- […]
    FROM public.tb_operacion_proceso op
    JOIN base b
      ON b.ruta = COALESCE(op.ruta_destino, op.ruta_origen)
    WHERE op.id_caja_cierre IS NULL
      AND op.id_caja_cierre_ingreso IS NULL
      AND op.id_caja_cierre_salida IS NULL
-- […]
        WHERE oc_hist.id_operacion_proceso = op.id
          AND oc_hist.id_caja_cierre IS NOT NULL
      )
    GROUP BY COALESCE(op.ruta_destino, op.ruta_origen)
  )
  SELECT
-- […]
  JOIN public.tb_estado est ON est.id = k.id_estado
  LEFT JOIN public.tb_usuario u ON u.id = k.id_usuario
  LEFT JOIN ganancias_modalidad gm ON gm.ruta = k.ruta
  LEFT JOIN operaciones_proceso_kpi pk ON pk.ruta = k.ruta
  LEFT JOIN movimientos_caja_kpi mk ON mk.ruta = k.ruta
  LEFT JOIN operacion_totales ot ON ot.ruta = k.ruta
  WHERE (p_id IS NULL OR k.id = p_id)
    AND (p_ruta IS NULL OR k.ruta = p_ruta)
    AND (p_id_estado IS NULL OR k.id_estado = p_id_estado)
  ORDER BY k.ruta, k.id;
END;

```

<a id="f-get-tb-ruta-operacion-ganancias-efectivizacion-1437"></a>

### f_get_tb_ruta_operacion_ganancias_efectivizacion — 1437

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:1437](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L1437). **Objetivo:** Intención declarada en la fuente: Calcular solo la ganancia informativa de Efectivizacion para Scotiabank y BanBif, usando la fecha operativa de Lima. No modifica cajas, movimientos ni KPI materializados.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_fecha_operativa date DEFAULT NULL,
  p_id_caja bigint DEFAULT NULL,
  p_historico boolean DEFAULT false
```

**Resultado declarado:**

```sql
numeric
```

**Tablas/vistas referenciadas:** `tb_caja_operativa_cierre`, `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:134](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L134).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_fecha_operativa`, `p_id_caja`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  CROSS JOIN parametros p
  WHERE p.ruta IN ('scotiabank', 'banbif')
    AND LOWER(BTRIM(COALESCE(op.ruta_destino, op.ruta_origen, ''))) = p.ruta
    AND UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) = 'EFECTIVIZACION'
-- […]
          CROSS JOIN parametros hp
          WHERE ch.id = op.id_caja_cierre
            AND (p_id_caja IS NULL OR ch.id_caja = p_id_caja)
            AND (ch.fecha_cierre AT TIME ZONE 'America/Lima')::date = hp.fecha_operativa
-- […]
  SUM(
    CASE
      WHEN UPPER(BTRIM(COALESCE(o.tipo_flujo_pago_deuda, ''))) IN (
```

<a id="f-get-tb-ruta-operacion-ganancias-efectivizacion-v2-1534"></a>

### f_get_tb_ruta_operacion_ganancias_efectivizacion_v2 — 1534

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:1534](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L1534). **Objetivo:** Calcular ganancias de cuentas especiales con modalidad Mismo Día/Día Siguiente y fecha de consulta; complementa comisión de deuda en vivo.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_id_caja bigint DEFAULT NULL,
  p_historico boolean DEFAULT false,
  p_fecha_consulta date DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  ganancias numeric,
  id_caja_cierre_referencia bigint,
  fecha_cierre_referencia timestamp with time zone
)
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:138](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L138); [src/features/reportes/services/reporte-cierre-caja.service.ts:355](../../../src/features/reportes/services/reporte-cierre-caja.service.ts#L355).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_id_caja`, `p_fecha_consulta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  JOIN cuentas_especiales e
    ON e.ruta = (SELECT ruta FROM parametros)
   AND e.id_empresa = op.id_empresa_ingreso
-- […]
  CROSS JOIN fechas_operativas f
  WHERE UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) = 'EFECTIVIZACION'
    AND UPPER(BTRIM(COALESCE(op.nombre_tipo_deposito, ''))) IN (
      'MISMO DIA', 'MISMO DÍA', 'DIA SIGUIENTE', 'DÍA SIGUIENTE'
-- […]
  WHERE UPPER(BTRIM(COALESCE(o.nombre_estado, ''))) = 'PAGADO'
    AND o.fecha_pagado IS NOT NULL
    AND o.fecha_deposito_lima = o.fecha_deposito
-- […]
    COALESCE(SUM(
      GREATEST(
        COALESCE(o.monto_deposito_cliente, 0)
-- […]
  SELECT COALESCE(SUM(COALESCE(oc.monto_ganancia, 0)), 0)::numeric AS ganancias
  FROM public.tb_ruta_operacion_caja rc
  JOIN public.tb_caja_operativa c
    ON c.id_empresa = rc.id_empresa
   AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
  JOIN public.tb_operacion_caja oc ON oc.id_caja = c.id
  WHERE NOT COALESCE(p_historico, false)
    AND rc.ruta = (SELECT ruta FROM parametros)
    AND rc.id_estado = 1 AND c.id_estado = 1
-- […]
CROSS JOIN comisiones_pago_deuda pd;

```

<a id="f-sync-tb-ruta-operacion-kpi-operacion-1730"></a>

### f_sync_tb_ruta_operacion_kpi_operacion — 1730

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:1730](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L1730). **Objetivo:** Sincronizar acumulados/metadatos operativos de ruta. La sobrecarga de dos argumentos delega a la de tres; revisar el parámetro de forzado y el cuerpo correspondiente.

**Efectos:** escritura directa detectada en `tb_ruta_operacion_kpi`; la cadena puede escribir en `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_usuario bigint,
  p_incluir_resultado boolean
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`, `tb_ruta_operacion_kpi`, `v_ruta_operacion_metadata`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso_flag_pendiente_kpi`, `f_get_tb_ruta_operacion_kpi`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_patch_tb_operacion_proceso_eliminar`, `f_patch_tb_operacion_proceso_restaurar`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_base`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_patch_tb_operacion_proceso_estado`, `f_patch_tb_operacion_proceso_comision_extra`, `f_patch_tb_operacion_proceso_derivacion`, `f_patch_tb_operacion_proceso_devolver_derivacion`, `f_patch_tb_operacion_proceso_retencion`, `f_patch_tb_operacion_proceso_empresa`, `f_patch_tb_operacion_proceso_pagado`, `f_patch_tb_operacion_proceso_pagado_lote`, `f_patch_tb_operacion_proceso_revertir_directo_caja`, `f_patch_tb_operacion_proceso_reanudar`, `f_patch_tb_operacion_proceso_reanudar_post_cierre`, `f_patch_tb_operacion_proceso_reanudar_lote`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_delete_tb_operacion_carga_excel_rollback`, `f_post_tb_pago_deuda_solicitud`, `f_delete_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_pagado`, `f_patch_tb_pago_deuda_reiniciar_transferencia`, `f_patch_tb_pago_deuda_derivar_banco`, `f_patch_tb_operacion_proceso_confirmar_retencion`, `f_patch_tb_operacion_proceso_retornar_retencion`.

**Dependencia temporal/contextual de entrada:** `p_ruta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF COALESCE(p_ruta, '') = '' THEN
    RETURN NULL;
  END IF;
-- […]
     AND EXISTS (SELECT 1 FROM public.v_ruta_operacion_metadata m WHERE m.ruta = p_ruta) THEN
    IF p_incluir_resultado THEN
      SELECT to_jsonb(x) INTO v_result
      FROM public.f_get_tb_ruta_operacion_kpi(p_ruta := p_ruta) x LIMIT 1;
-- […]
  WHERE UPPER(nombre) = 'ACTIVO'
  LIMIT 1;

-- […]
  INSERT INTO public.tb_ruta_operacion_kpi (
    ruta,
    id_estado,
-- […]
        SUM(
          CASE
            WHEN public.f_get_tb_operacion_proceso_flag_pendiente_kpi(op.nombre_estado, op.flag_retenido)
-- […]
                WHERE oc_hist.id_operacion_proceso = op.id
                  AND oc_hist.id_caja_cierre IS NOT NULL
                  AND UPPER(BTRIM(COALESCE(oc_hist.tipo_movimiento, ''))) = 'INGRESO'
-- […]
                JOIN public.tb_ruta_operacion_caja rc_live
                  ON rc_live.id_empresa = c_live.id_empresa
                 AND rc_live.id_empresa_cuenta_bancaria = c_live.id_empresa_cuenta_bancaria
-- […]
                WHERE c_live.id_estado = v_estado_activo_id
                  AND rc_live.ruta = p_ruta
                  AND op.fecha_registro < c_live.fecha_apertura
-- […]
        WHERE UPPER(COALESCE(op.tipo_servicio, '')) = 'EFECTIVIZACION'
          AND NOT (
            COALESCE(op.flag_retenido, false) = true
-- […]
        WHERE UPPER(COALESCE(op.tipo_servicio, '')) = 'PAGO DEUDA'
      )::integer AS total_pago_deuda
    FROM public.tb_operacion_proceso op
    WHERE COALESCE(op.ruta_destino, op.ruta_origen) = p_ruta
      AND op.id_caja_cierre IS NULL
      AND COALESCE(op.id_estado, 0) <> 10
-- […]
  UPDATE public.tb_ruta_operacion_kpi k
  SET pendiente_depositar = t.pendiente_depositar,
      total_efectivizacion = t.total_efectivizacion,
-- […]
  WHERE k.ruta = p_ruta;

  IF p_incluir_resultado THEN
    SELECT to_jsonb(x)
    INTO v_result
```

<a id="f-sync-tb-ruta-operacion-kpi-operacion-1862"></a>

### f_sync_tb_ruta_operacion_kpi_operacion — 1862

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:1862](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L1862). **Objetivo:** Sincronizar acumulados/metadatos operativos de ruta. La sobrecarga de dos argumentos delega a la de tres; revisar el parámetro de forzado y el cuerpo correspondiente.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** Ninguna detectada (puede delegar en helpers).

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_patch_tb_operacion_proceso_eliminar`, `f_patch_tb_operacion_proceso_restaurar`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_base`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_patch_tb_operacion_proceso_estado`, `f_patch_tb_operacion_proceso_comision_extra`, `f_patch_tb_operacion_proceso_derivacion`, `f_patch_tb_operacion_proceso_devolver_derivacion`, `f_patch_tb_operacion_proceso_retencion`, `f_patch_tb_operacion_proceso_empresa`, `f_patch_tb_operacion_proceso_pagado`, `f_patch_tb_operacion_proceso_pagado_lote`, `f_patch_tb_operacion_proceso_revertir_directo_caja`, `f_patch_tb_operacion_proceso_reanudar`, `f_patch_tb_operacion_proceso_reanudar_post_cierre`, `f_patch_tb_operacion_proceso_reanudar_lote`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_delete_tb_operacion_carga_excel_rollback`, `f_post_tb_pago_deuda_solicitud`, `f_delete_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_pagado`, `f_patch_tb_pago_deuda_reiniciar_transferencia`, `f_patch_tb_pago_deuda_derivar_banco`, `f_patch_tb_operacion_proceso_confirmar_retencion`, `f_patch_tb_operacion_proceso_retornar_retencion`.

**Dependencia temporal/contextual de entrada:** `p_ruta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
  SELECT public.f_sync_tb_ruta_operacion_kpi_operacion(p_ruta, p_id_usuario, true);
```

<a id="f-get-tb-operacion-bandeja-badges-1884"></a>

### f_get_tb_operacion_bandeja_badges — 1884

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:1884](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L1884). **Objetivo:** Intención declarada en la fuente: Devolver conteos pendientes por bandeja operativa para mostrar badges en tabs.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL,
  p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  tab character varying,
  cantidad integer
)
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:142](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L142).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_fecha_caja_cierre_desde`, `p_fecha_caja_cierre_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    WHERE COALESCE(op.ruta_destino, op.ruta_origen) = p_ruta
      AND COALESCE(op.id_estado, 0) <> 10
      AND (
-- […]
        WHERE UPPER(COALESCE(tipo_servicio, '')) = 'EFECTIVIZACION'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND COALESCE(flag_derivado, false) = false
-- […]
        WHERE UPPER(COALESCE(tipo_servicio, '')) = 'PAGO DEUDA'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND COALESCE(flag_retenido, false) = false
-- […]
        WHERE COALESCE(flag_derivado, false) = true
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND (
-- […]
        WHERE LOWER(COALESCE(ruta_origen, '')) = 'pos'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND COALESCE(flag_retenido, false) = false
-- […]
        WHERE false
      )::integer AS retenidos
    FROM base
```

<a id="f-get-tb-operacion-empresa-badges-1990"></a>

### f_get_tb_operacion_empresa_badges — 1990

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:1990](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L1990). **Objetivo:** Intención declarada en la fuente: Devolver conteos pendientes por bandeja y empresa para mostrar badges en la fila de empresas de la ruta bancaria.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL,
  p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  tab character varying,
  id_empresa bigint,
  cantidad integer
)
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_pago_deuda_bandeja`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:150](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L150).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa_cuenta_bancaria`, `p_fecha_caja_cierre_desde`, `p_fecha_caja_cierre_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    WHERE COALESCE(op.ruta_destino, op.ruta_origen) = p_ruta
      AND COALESCE(op.id_estado, 0) <> 10
      AND (
-- […]
      p_fecha_caja_cierre_desde := p_fecha_caja_cierre_desde,
      p_fecha_caja_cierre_hasta := p_fecha_caja_cierre_hasta
    ) AS pago(row_data)
    WHERE COALESCE(NULLIF(pago.row_data ->> 'id_estado', '')::bigint, 0) <> 10
      AND UPPER(BTRIM(COALESCE(pago.row_data ->> 'nombre_estado', ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND COALESCE((pago.row_data ->> 'flag_retenido')::boolean, false) = false
-- […]
    WHERE UPPER(COALESCE(tipo_servicio, '')) = 'EFECTIVIZACION'
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND COALESCE(flag_derivado, false) = false
-- […]
    WHERE COALESCE(flag_derivado, false) = true
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
-- […]
    WHERE LOWER(COALESCE(ruta_origen, '')) = 'pos'
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND COALESCE(flag_retenido, false) = false
-- […]
    WHERE false
  )
  SELECT
-- […]
  GROUP BY empresa_rows.tab, empresa_rows.id_empresa
  HAVING COUNT(*) > 0
  ORDER BY empresa_rows.tab, empresa_rows.id_empresa;

```

<a id="f-sync-tb-ruta-operacion-kpi-caja-2109"></a>

### f_sync_tb_ruta_operacion_kpi_caja — 2109

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2109](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2109). **Objetivo:** Intención declarada en la fuente: Recalcular y persistir los KPI contables agregados de una ruta a partir de las cajas efectivamente asociadas a esa ruta.

**Efectos:** escritura directa detectada en `tb_ruta_operacion_kpi`, `tb_caja_operativa`; la cadena puede escribir en `tb_ruta_operacion_kpi`, `tb_caja_operativa`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`, `tb_ruta_operacion_kpi`.

**Dependencias invocadas:** `f_get_tb_ruta_operacion_kpi`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:250](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L250).

**Llamadores SQL:** `f_patch_tb_operacion_proceso_eliminar`, `f_patch_tb_operacion_proceso_restaurar`, `f_patch_tb_operacion_proceso_pagado_lote`, `f_patch_tb_operacion_proceso_revertir_directo_caja`, `f_patch_tb_operacion_proceso_reanudar`, `f_patch_tb_operacion_proceso_reanudar_post_cierre`, `f_patch_tb_operacion_proceso_reanudar_lote`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_delete_tb_operacion_carga_excel_rollback`, `f_patch_tb_operacion_proceso_fuera_horario`, `f_patch_tb_ruta_operacion_caja_principal`, `f_post_tb_ruta_operacion_caja`, `f_post_tb_caja_operativa`, `f_patch_tb_caja_operativa`, `f_post_tb_caja_operativa_cierre`, `f_delete_tb_caja_operativa_cierre_ultimo_dia`, `f_sync_tb_caja_operativa_despues_movimiento`, `f_patch_tb_operacion_caja_confirmar_retencion`, `f_patch_tb_operacion_proceso_retornar_retencion`.

**Dependencia temporal/contextual de entrada:** `p_ruta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF COALESCE(p_ruta, '') = '' THEN
    RETURN NULL;
  END IF;
-- […]
  WHERE UPPER(nombre) = 'ACTIVO'
  LIMIT 1;

-- […]
  WHERE c.id_estado = v_estado_activo_id
    AND EXISTS (
      SELECT 1
-- […]
      WHERE rc.ruta = p_ruta
        AND rc.id_estado = v_estado_activo_id
        AND rc.id_empresa = c.id_empresa
-- […]
  ORDER BY c.id
  FOR UPDATE OF c NOWAIT;

  INSERT INTO public.tb_ruta_operacion_kpi (
    ruta,
    id_estado,
-- […]
  UPDATE public.tb_caja_operativa c
  SET ingresos_retenido = COALESCE((
    SELECT SUM(op.monto_deposito_cliente)
    FROM public.tb_operacion_proceso op
    WHERE op.flag_retenido = true
      AND COALESCE(op.flag_fuera_horario, false) = false
-- […]
      AND UPPER(BTRIM(COALESCE(oc.nombre_estado, ''))) <> 'RETENIDO'
-- […]
    GROUP BY cr.id
  ),
  totales AS (
-- […]
      COALESCE(SUM(cr.saldo_inicial), 0) AS caja_inicial,
      COALESCE(SUM(cr.saldo_actual), 0) AS caja_actual,
      COALESCE(SUM(COALESCE(rm.total_recaudado, 0)), 0) AS total_recaudado,
      COALESCE((SELECT im.ingresos FROM ingresos_movimientos im), 0) AS ingresos,
      COALESCE(SUM(cr.salida), 0) AS salidas,
      COALESCE(SUM(cr.gastos), 0) AS gastos_operacionales,
      -- La ganancia retenida sigue siendo ganancia generada y debe permanecer
      -- visible en el KPI mientras espera su liberacion.
      COALESCE(SUM(COALESCE(cr.ganancia, 0) + COALESCE(cr.ganancia_retenido, 0)), 0) AS ganancias,
      COALESCE(SUM(cr.ingresos_retenido), 0) AS ingresos_retenidos,
      COALESCE(SUM(cr.fuera_horario), 0) AS fuera_horario
    FROM cajas_ruta cr
    LEFT JOIN recaudacion_movimientos rm ON rm.id = cr.id
  )
  UPDATE public.tb_ruta_operacion_kpi k
  SET caja_inicial = t.caja_inicial,
      caja_actual = t.caja_actual,
-- […]
  WHERE k.ruta = p_ruta;

  SELECT to_jsonb(x)
```

<a id="f-get-tb-caja-operativa-2620"></a>

### f_get_tb_caja_operativa — 2620

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2620](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2620). **Objetivo:** Intención declarada en la fuente: Consultar cajas compactas con sus nombres enriquecidos de empresa, banco, estado y usuario. Se usa como funciÃ³n base para listar y tambiÃ©n para devolver el snapshot final despuÃ©s de crear o editar.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  id bigint,
  id_empresa bigint,
  nombre_empresa character varying,
  id_empresa_cuenta_bancaria bigint,
  id_banco bigint,
  nombre_banco character varying,
  saldo_inicial numeric,
  saldo_total numeric,
  saldo_actual numeric,
  total_recaudado numeric,
  ingresos numeric,
  ingresos_retenido numeric,
  gastos numeric,
  ganancia numeric,
  ganancia_retenido numeric,
  salida numeric,
  operaciones integer,
  id_estado bigint,
  nombre_estado character varying,
  id_usuario bigint,
  nombre_usuario character varying,
  fecha_apertura timestamp with time zone,
  fecha_registro timestamp with time zone
)
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:269](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L269); [src/services/caja-operativa.service.ts:15](../../../src/services/caja-operativa.service.ts#L15).

**Llamadores SQL:** `f_post_tb_caja_operativa`, `f_patch_tb_caja_operativa`, `f_patch_tb_caja_operativa_saldo_inicial`.

**Dependencia temporal/contextual de entrada:** `p_id_empresa`, `p_id_empresa_cuenta_bancaria`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  JOIN public.tb_empresa e ON e.id = c.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = c.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  JOIN public.tb_estado est ON est.id = c.id_estado
  LEFT JOIN public.tb_usuario u ON u.id = c.id_usuario
  WHERE (p_id IS NULL OR c.id = p_id)
    AND (p_id_empresa IS NULL OR c.id_empresa = p_id_empresa)
    AND (p_id_empresa_cuenta_bancaria IS NULL OR c.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
-- […]
  ORDER BY e.nombre, b.nombre, c.id;
END;

```

<a id="f-post-tb-caja-operativa-2701"></a>

### f_post_tb_caja_operativa — 2701

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2701](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2701). **Objetivo:** Intención declarada en la fuente: Crear una caja compacta validando que la cuenta bancaria pertenezca a la empresa elegida. No crea movimientos ni historial; solo registra el punto de partida operativo.

**Efectos:** escritura directa detectada en `tb_caja_operativa`; la cadena puede escribir en `tb_caja_operativa`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id_empresa bigint,
  p_id_empresa_cuenta_bancaria bigint,
  p_saldo_inicial numeric DEFAULT 0,
  p_saldo_actual numeric DEFAULT NULL,
  p_ingresos numeric DEFAULT 0,
  p_ingresos_retenido numeric DEFAULT 0,
  p_gastos numeric DEFAULT 0,
  p_ganancia numeric DEFAULT 0,
  p_ganancia_retenido numeric DEFAULT 0,
  p_salida numeric DEFAULT 0,
  p_operaciones integer DEFAULT 0,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_fecha_apertura timestamp with time zone DEFAULT now()
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_empresa_cuenta_bancaria`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_caja_operativa`, `f_sync_tb_ruta_operacion_kpi_caja`.

**Consumidor declarado:** [src/services/caja-operativa.service.ts:19](../../../src/services/caja-operativa.service.ts#L19).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_fecha_apertura`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE ecb.id = p_id_empresa_cuenta_bancaria
  LIMIT 1;

  IF v_cuenta.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La cuenta bancaria no existe.');
  END IF;
-- […]
  IF v_cuenta.id_empresa <> p_id_empresa THEN
    RETURN jsonb_build_object('error', 'La cuenta bancaria no pertenece a la empresa seleccionada.');
  END IF;
-- […]
    WHERE c.id_empresa = p_id_empresa
      AND c.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria
  ) THEN
-- […]
  INSERT INTO public.tb_caja_operativa (
    id_empresa,
    id_empresa_cuenta_bancaria,
-- […]
    WHERE rc.id_empresa = p_id_empresa
      AND rc.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria
  ) r;
```

<a id="f-patch-tb-caja-operativa-2813"></a>

### f_patch_tb_caja_operativa — 2813

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2813](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2813). **Objetivo:** Intención declarada en la fuente: Editar una caja compacta ya existente. Permite cambiar empresa, cuenta, saldos, estado y usuario, manteniendo la validaciÃ³n de coherencia entre empresa y cuenta bancaria.

**Efectos:** escritura directa detectada en `tb_caja_operativa`, `tb_ruta_operacion_caja`; la cadena puede escribir en `tb_caja_operativa`, `tb_ruta_operacion_caja`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_saldo_inicial numeric DEFAULT NULL,
  p_saldo_actual numeric DEFAULT NULL,
  p_ingresos numeric DEFAULT NULL,
  p_ingresos_retenido numeric DEFAULT NULL,
  p_gastos numeric DEFAULT NULL,
  p_ganancia numeric DEFAULT NULL,
  p_ganancia_retenido numeric DEFAULT NULL,
  p_salida numeric DEFAULT NULL,
  p_operaciones integer DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_fecha_apertura timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_empresa_cuenta_bancaria`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_caja_operativa`, `f_sync_tb_ruta_operacion_caja_principal`, `f_sync_tb_ruta_operacion_kpi_caja`.

**Consumidor declarado:** [src/services/caja-operativa.service.ts:23](../../../src/services/caja-operativa.service.ts#L23).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_fecha_apertura`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La caja no existe.');
  END IF;
-- […]
  IF p_saldo_inicial IS NOT NULL OR p_saldo_actual IS NOT NULL THEN
    RETURN jsonb_build_object(
      'error', 'Los saldos de la caja deben actualizarse mediante la edicion de saldo inicial.'
-- […]
  WHERE ecb.id = v_cuenta_final
  LIMIT 1;

  IF v_cuenta.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La cuenta bancaria no existe.');
  END IF;
-- […]
  IF v_cuenta.id_empresa <> v_empresa_final THEN
    RETURN jsonb_build_object('error', 'La cuenta bancaria no pertenece a la empresa seleccionada.');
  END IF;
-- […]
    WHERE c.id <> p_id
      AND c.id_empresa = v_empresa_final
      AND c.id_empresa_cuenta_bancaria = v_cuenta_final
-- […]
  UPDATE public.tb_caja_operativa
  SET id_empresa = v_empresa_final,
      id_empresa_cuenta_bancaria = v_cuenta_final,
-- […]
  WHERE id = p_id;

  IF v_estado_final <> 1 THEN
    UPDATE public.tb_ruta_operacion_caja
    SET id_estado = v_estado_final,
        flag_caja_ingreso_principal = false,
-- […]
    WHERE (id_empresa = v_actual.id_empresa AND id_empresa_cuenta_bancaria = v_actual.id_empresa_cuenta_bancaria)
       OR (id_empresa = v_empresa_final AND id_empresa_cuenta_bancaria = v_cuenta_final);
  END IF;
-- […]
    WHERE (rc.id_empresa = v_actual.id_empresa AND rc.id_empresa_cuenta_bancaria = v_actual.id_empresa_cuenta_bancaria)
       OR (rc.id_empresa = v_empresa_final AND rc.id_empresa_cuenta_bancaria = v_cuenta_final)
  ) r;
-- […]
    WHERE (rc.id_empresa = v_actual.id_empresa AND rc.id_empresa_cuenta_bancaria = v_actual.id_empresa_cuenta_bancaria)
       OR (rc.id_empresa = v_empresa_final AND rc.id_empresa_cuenta_bancaria = v_cuenta_final)
  ) r;
```

<a id="f-patch-tb-caja-operativa-saldo-inicial-2947"></a>

### f_patch_tb_caja_operativa_saldo_inicial — 2947

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2947](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2947). **Objetivo:** Intención declarada en la fuente: Ajustar exclusivamente el saldo inicial de una caja. No crea movimientos ni modifica el saldo actual, acumulados o KPI.

**Efectos:** escritura directa detectada en `tb_caja_operativa`; la cadena puede escribir en `tb_caja_operativa`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_caja bigint,
  p_saldo_inicial numeric,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`.

**Dependencias invocadas:** `f_get_tb_caja_operativa`.

**Consumidor declarado:** [src/services/caja-operativa.service.ts:27](../../../src/services/caja-operativa.service.ts#L27).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_caja`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_saldo_inicial IS NULL OR p_saldo_inicial < 0 THEN
    RETURN jsonb_build_object('error', 'El saldo inicial debe ser mayor o igual a cero.');
  END IF;
-- […]
  WHERE c.id = p_id_caja
  LIMIT 1
  FOR UPDATE;

  IF v_caja.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La caja no existe.');
  END IF;
-- […]
  v_saldo_anterior := COALESCE(v_caja.saldo_inicial, 0);

  UPDATE public.tb_caja_operativa
  SET saldo_inicial = p_saldo_inicial,
      id_usuario = COALESCE(p_id_usuario, id_usuario)
  WHERE id = p_id_caja;

  SELECT to_jsonb(x)
```

<a id="f-get-tb-caja-operativa-cierre-3205"></a>

### f_get_tb_caja_operativa_cierre — 3205

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3205](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L3205). **Objetivo:** Intención declarada en la fuente: Consultar cierres de caja ya congelados. Devuelve el snapshot con nombres enriquecidos de empresa, banco, estado y usuario.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_id_caja bigint DEFAULT NULL,
  p_id_empresa bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  id bigint,
  id_caja bigint,
  id_empresa bigint,
  nombre_empresa character varying,
  id_empresa_cuenta_bancaria bigint,
  id_banco bigint,
  nombre_banco character varying,
  saldo_inicial numeric,
  saldo_total numeric,
  saldo_actual numeric,
  total_recaudado numeric,
  ingresos numeric,
  ingresos_retenido numeric,
  gastos numeric,
  ganancia numeric,
  ganancia_retenido numeric,
  salida numeric,
  operaciones integer,
  id_estado bigint,
  nombre_estado character varying,
  id_usuario bigint,
  nombre_usuario character varying,
  fecha_apertura timestamp with time zone,
  fecha_cierre timestamp with time zone,
  kpi_snapshot jsonb,
  fecha_registro timestamp with time zone
)
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa_cierre`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:273](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L273).

**Llamadores SQL:** `f_post_tb_caja_operativa_cierre`.

**Dependencia temporal/contextual de entrada:** `p_id_caja`, `p_id_empresa`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  JOIN public.tb_empresa e ON e.id = ch.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = ch.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  JOIN public.tb_estado est ON est.id = ch.id_estado
  LEFT JOIN public.tb_usuario u ON u.id = ch.id_usuario
  LEFT JOIN LATERAL (
    SELECT COALESCE(SUM(COALESCE(oc.monto_ingreso, 0)), 0) AS ingresos
    FROM public.tb_operacion_caja oc
    LEFT JOIN public.tb_operacion_proceso op ON op.id = oc.id_operacion_proceso
    WHERE oc.id_caja_cierre = ch.id
      AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
      AND UPPER(BTRIM(COALESCE(oc.nombre_estado, ''))) <> 'RETENIDO'
-- […]
  LEFT JOIN LATERAL (
    SELECT
      COUNT(*)::integer AS movimientos,
      COALESCE(SUM(
        CASE
          WHEN UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
-- […]
    LEFT JOIN public.tb_operacion_proceso op ON op.id = oc.id_operacion_proceso
    WHERE oc.id_caja_cierre = ch.id
  ) recaudacion ON true
  WHERE (p_id IS NULL OR ch.id = p_id)
    AND (p_id_caja IS NULL OR ch.id_caja = p_id_caja)
    AND (p_id_empresa IS NULL OR ch.id_empresa = p_id_empresa)
  ORDER BY ch.fecha_cierre DESC, ch.id DESC;
END;

```

<a id="f-sync-tb-operacion-cierre-atribucion-v2-3351"></a>

### f_sync_tb_operacion_cierre_atribucion_v2 — 3351

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3351](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L3351). **Objetivo:** Asignar por separado el cierre de reconocimiento del ingreso y de la salida; permite arrastres entre ciclos.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`. 

**Contrato de entrada exacto:**

```sql
p_id_caja bigint,
  p_id_caja_cierre bigint,
  p_fecha_cierre timestamp with time zone DEFAULT now()
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_caja_operativa_cierre`.

**Dependencia temporal/contextual de entrada:** `p_id_caja`, `p_id_caja_cierre`, `p_fecha_cierre`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE c.id = p_id_caja
  LIMIT 1;

  IF v_caja.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La caja no existe.');
  END IF;
-- […]
  IF p_id_caja_cierre IS NULL THEN
    RETURN jsonb_build_object('error', 'El cierre es obligatorio.');
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso op
  SET id_caja_cierre_ingreso = p_id_caja_cierre,
      fecha_caja_cierre = COALESCE(fecha_caja_cierre, p_fecha_cierre)
  WHERE op.id_caja_cierre_ingreso IS NULL
    AND (
      op.id_caja_cierre IS NULL
-- […]
        WHERE c2.id = p_id_caja
      ),
      '-infinity'::timestamp with time zone
-- […]
  UPDATE public.tb_operacion_proceso op
  SET id_caja_cierre_salida = p_id_caja_cierre,
      fecha_caja_cierre = COALESCE(fecha_caja_cierre, p_fecha_cierre)
  WHERE op.id_caja_cierre_salida IS NULL
    AND (
      op.id_caja_cierre IS NULL
-- […]
            WHERE c2.id = p_id_caja
          ),
          '-infinity'::timestamp with time zone
-- […]
            WHERE c2.id = p_id_caja
          ),
          '-infinity'::timestamp with time zone
```

<a id="f-post-tb-caja-operativa-cierre-3453"></a>

### f_post_tb_caja_operativa_cierre — 3453

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3453](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L3453). **Objetivo:** Congelar el ciclo de una caja, atribuir operaciones y movimientos, persistir snapshot y reiniciar acumulados/apertura.

**Efectos:** escritura directa detectada en `tb_caja_operativa_cierre`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_caja_operativa`; la cadena puede escribir en `tb_caja_operativa_cierre`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_caja bigint,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_kpi_snapshot jsonb DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_caja_operativa_cierre`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_caja_operativa_cierre`, `f_get_tb_ruta_operacion_kpi_operaciones_v2`, `f_sync_tb_operacion_cierre_atribucion_v2`, `f_sync_tb_ruta_operacion_kpi_caja`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:257](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L257).

**Llamadores SQL:** `f_post_tb_caja_operativa_cierre_ruta`, `f_job_cerrar_cajas_operativas_2230`.

**Dependencia temporal/contextual de entrada:** `p_id_caja`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    WHERE id = p_id_caja
    LIMIT 1
    FOR UPDATE NOWAIT;
  EXCEPTION
    WHEN lock_not_available THEN
-- […]
  IF v_caja.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La caja no existe.');
  END IF;
-- […]
  WHERE cc.id_caja = p_id_caja
  ORDER BY cc.fecha_cierre DESC NULLS LAST, cc.id DESC
  LIMIT 1;

-- […]
    WHERE UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
      AND op.fecha_registro >= COALESCE(v_caja.fecha_apertura, '-infinity'::timestamp with time zone)
      AND (
-- […]
    WHERE oc.id_caja = p_id_caja
      AND oc.id_caja_cierre IS NULL
      AND oc.fecha_registro >= COALESCE(v_caja.fecha_apertura, '-infinity'::timestamp with time zone)
-- […]
  WHERE rc.id_empresa = v_caja.id_empresa
    AND rc.id_empresa_cuenta_bancaria = v_caja.id_empresa_cuenta_bancaria
    AND rc.id_estado = 1
  ORDER BY rc.id
  LIMIT 1;

-- […]
  SET id_caja_cierre = v_historial_id,
      fecha_caja_cierre = v_fecha_cierre
  WHERE oc.id_caja_cierre IS NULL
    AND oc.id_caja = p_id_caja
    AND NOT (
-- […]
      WHERE op.id = oc.id_operacion_proceso
        AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'RECHAZADO')
    );
-- […]
    COALESCE(SUM(COALESCE(oc.monto_ingreso, 0)), 0),
    COALESCE(SUM(COALESCE(oc.monto_ganancia, 0)), 0)
  INTO v_ingresos_retenidos_abiertos, v_ganancia_retenida_abierta
  FROM public.tb_operacion_caja oc
  WHERE oc.id_caja = p_id_caja
    AND oc.id_caja_cierre IS NULL
    AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
-- […]
  UPDATE public.tb_caja_operativa
  SET saldo_inicial = 0,
      saldo_actual = 0,
-- […]
  WHERE id = p_id_caja;

  SELECT to_jsonb(x)
-- […]
    WHERE rc.id_empresa = v_caja.id_empresa
      AND rc.id_empresa_cuenta_bancaria = v_caja.id_empresa_cuenta_bancaria
  ) r;
```

<a id="f-post-tb-caja-operativa-cierre-ruta-4098"></a>

### f_post_tb_caja_operativa_cierre_ruta — 4098

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:4098](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L4098). **Objetivo:** Intención declarada en la fuente: Cerrar en una sola transaccion todas las cajas operativas activas asociadas a una o mas rutas. La logica de cada cierre permanece en f_post_tb_caja_operativa_cierre.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; la cadena puede escribir en `tb_caja_operativa_cierre`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_rutas character varying[],
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_post_tb_caja_operativa_cierre`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:261](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L261).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_rutas`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF COALESCE(array_length(p_rutas, 1), 0) = 0 THEN
    RETURN jsonb_build_object('error', 'No se especificaron rutas para cerrar.');
  END IF;
-- […]
  SELECT ARRAY_AGG(ruta ORDER BY ruta)
  INTO v_rutas_cierre
  FROM (
-- […]
    WHERE NULLIF(BTRIM(ruta), '') IS NOT NULL

    UNION
-- […]
    WHERE EXISTS (
      SELECT 1
      FROM unnest(p_rutas) AS rutas(ruta)
      WHERE LOWER(BTRIM(ruta)) = 'interbank'
    )
  ) rutas_normalizadas;
-- […]
    JOIN public.tb_ruta_operacion_caja rc
      ON rc.id_empresa = c.id_empresa
     AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
    WHERE c.id_estado = 1
      AND rc.id_estado = 1
      AND LOWER(BTRIM(rc.ruta)) IN (
-- […]
    GROUP BY c.id
    ORDER BY c.id
  LOOP
    v_cierre := public.f_post_tb_caja_operativa_cierre(
-- […]
    IF v_cierre ? 'error' THEN
      RAISE EXCEPTION 'No se pudo cerrar la caja %: %', v_caja.id_caja, v_cierre->>'error';
    END IF;
-- […]
    IF COALESCE((v_cierre->>'idempotente')::boolean, false) THEN
      v_cajas_idempotentes := v_cajas_idempotentes + 1;
    END IF;
-- […]
  IF v_cajas_cerradas = 0 THEN
    RETURN jsonb_build_object(
      'error', 'No existen cajas operativas activas para las rutas indicadas.'
```

<a id="f-delete-tb-caja-operativa-cierre-ultimo-dia-4190"></a>

### f_delete_tb_caja_operativa_cierre_ultimo_dia — 4190

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:4190](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L4190). **Objetivo:** Intención declarada en la fuente: Reabrir el ultimo cierre del dia de una caja, devolviendo operaciones y movimientos al ciclo actual y restaurando la caja viva desde el snapshot.

**Efectos:** escritura directa detectada en `tb_operacion_caja`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_caja_operativa_cierre`; la cadena puede escribir en `tb_operacion_caja`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_caja_operativa_cierre`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_caja bigint,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_caja_operativa_cierre`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_sync_tb_ruta_operacion_kpi_caja`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:265](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L265).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_caja`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE ch.id_caja = p_id_caja
  ORDER BY ch.fecha_cierre DESC, ch.id DESC
  LIMIT 1
  FOR UPDATE;

  IF v_cierre.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No existe un cierre para reabrir.');
  END IF;
-- […]
  WHERE id = p_id_caja
  LIMIT 1
  FOR UPDATE;

  IF v_caja.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La caja no existe.');
  END IF;
-- […]
    WHERE oc.id_caja = p_id_caja
      AND oc.id_caja_cierre IS NULL
      AND oc.fecha_registro > v_cierre.fecha_cierre
-- […]
  DELETE FROM public.tb_operacion_caja
  WHERE id_caja = p_id_caja
    AND id_caja_cierre IS NULL
    AND UPPER(BTRIM(COALESCE(tipo_origen, ''))) = 'GASTO OPERACIONAL CIERRE'
-- […]
  UPDATE public.tb_operacion_proceso
  SET id_caja_cierre = NULL,
      fecha_caja_cierre = NULL,
-- […]
  WHERE id_caja_cierre = v_cierre.id
     OR id_caja_cierre_ingreso = v_cierre.id
     OR id_caja_cierre_salida = v_cierre.id;
-- […]
  UPDATE public.tb_operacion_caja
  SET id_caja_cierre = NULL,
      fecha_caja_cierre = NULL
  WHERE id_caja_cierre = v_cierre.id;

  GET DIAGNOSTICS v_movimientos_reabiertos = ROW_COUNT;
-- […]
  UPDATE public.tb_caja_operativa
  SET saldo_inicial = v_cierre.saldo_inicial,
      saldo_total = v_cierre.saldo_total,
-- […]
  WHERE id = p_id_caja;

  DELETE FROM public.tb_caja_operativa_cierre
  WHERE id = v_cierre.id;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(r.ruta, COALESCE(p_id_usuario, v_cierre.id_usuario))
-- […]
    WHERE rc.id_empresa = v_cierre.id_empresa
      AND rc.id_empresa_cuenta_bancaria = v_cierre.id_empresa_cuenta_bancaria
  ) r;
```

<a id="f-get-tb-ruta-operacion-kpi-safetypay-4317"></a>

### f_get_tb_ruta_operacion_kpi_safetypay — 4317

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:4317](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L4317). **Objetivo:** Calcular recaudación, ganancias, salidas, gastos, pendiente y cantidad de transferencias SafetyPay con períodos de ingreso/salida separados.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id_caja bigint,
  p_id_caja_cierre bigint DEFAULT NULL,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_caja_operativa_cierre`, `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:389](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L389); [src/features/reportes/services/reporte-cierre-caja.service.ts:365](../../../src/features/reportes/services/reporte-cierre-caja.service.ts#L365).

**Llamadores SQL:** `f_get_reporte_cierre`.

**Dependencia temporal/contextual de entrada:** `p_id_caja`, `p_id_caja_cierre`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE c.id = p_id_caja
    AND (p_id_empresa IS NULL OR c.id_empresa = p_id_empresa)
    AND (
-- […]
  JOIN caja c
    ON c.id_empresa = op.id_empresa_ingreso
   AND c.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
  WHERE COALESCE(op.id_estado, 0) <> 10
    AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
    AND UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'EFECTIVIZACION'
-- […]
            WHERE ch.id = p_id_caja_cierre
              AND ch.id_caja = p_id_caja
              AND op.fecha_caja_cierre IS NOT NULL
-- […]
    COALESCE(SUM(CASE
      WHEN op.ingreso_periodo AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
      THEN COALESCE(op.monto_deposito_cliente, 0)
-- […]
    COALESCE(SUM(CASE
      WHEN op.ingreso_periodo AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
      THEN COALESCE(op.monto_deposito_cliente, 0)
-- […]
    COALESCE(SUM(CASE
      WHEN op.salida_periodo AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
       AND COALESCE(op.monto_transferencia_cliente, 0) > 0
-- […]
      COALESCE(SUM(CASE
        WHEN op.ingreso_periodo AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
        THEN COALESCE(op.resultado_comision_banco_ingreso, 0)
-- […]
      + COALESCE(SUM(CASE
        WHEN op.salida_periodo AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
        THEN COALESCE(op.resultado_comision_banco_salida, 0)
-- […]
    COALESCE(SUM(CASE
      WHEN op.pendiente_actual AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN (
        'ELIMINADO', 'PAGADO', 'PROCESADO', 'DEVUELTO', 'RECHAZADO'
-- […]
      WHERE op.salida_periodo AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
        AND COALESCE(op.monto_transferencia_cliente, 0) > 0
    )::integer AS total_transferencia
-- […]
      ORDER BY empresa, cuenta
    ),
    '[]'::jsonb
-- […]
      SUM(COALESCE(op.monto_transferencia_cliente, 0))::numeric AS monto
    FROM operaciones op
    WHERE op.salida_periodo AND op.flag_derivado = true
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
      AND COALESCE(op.monto_transferencia_cliente, 0) > 0
    GROUP BY
      COALESCE(NULLIF(BTRIM(op.nombre_empresa_salida), ''), '-'),
      COALESCE(NULLIF(BTRIM(op.nombre_banco_empresa_cuenta_salida), ''), '-')
-- […]
CROSS JOIN empresas;

```

<a id="f-get-reporte-cierre-4498"></a>

### f_get_reporte_cierre — 4498

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:4498](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L4498). **Objetivo:** Producir JSON de reporte actual/histórico y secciones de operaciones; no confundir con el ensamblador histórico del frontend.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id_caja bigint,
  p_id_empresa bigint DEFAULT NULL,
  p_ruta character varying DEFAULT NULL,
  p_id_caja_cierre bigint DEFAULT NULL,
  p_fecha_cierre date DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa`, `tb_caja_operativa_cierre`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_recaudacion_lote`, `tb_recaudacion_lote_operacion`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_operacion_bandeja_unificada`, `f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2`, `f_get_tb_ruta_operacion_kpi_operaciones_v2`, `f_get_tb_ruta_operacion_kpi_safetypay`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:385](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L385).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_caja`, `p_id_empresa`, `p_ruta`, `p_id_caja_cierre`, `p_fecha_cierre`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_caja
  LIMIT 1;

  IF v_caja.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La caja no existe.');
  END IF;
-- […]
  JOIN public.tb_empresa e ON e.id = v_caja.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = v_caja.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  WHERE rc.id_empresa = v_caja.id_empresa
    AND rc.id_empresa_cuenta_bancaria = v_caja.id_empresa_cuenta_bancaria
  LIMIT 1;
-- […]
  WHERE (p_id_caja_cierre IS NOT NULL AND id = p_id_caja_cierre)
     OR (
       p_id_caja_cierre IS NULL
-- […]
  ORDER BY fecha_cierre DESC
  LIMIT 1;

  IF v_cierre_id IS NOT NULL THEN
    v_reporte_desde := (
      COALESCE(p_fecha_cierre, (v_fecha_cierre_ts AT TIME ZONE 'America/Lima')::date)::timestamp
-- […]
  SELECT COALESCE(jsonb_agg(x ORDER BY operacion), '[]'::jsonb)
  INTO v_efectivizacion_todas
  FROM (
-- […]
      AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
-- […]
          WHERE id_caja = p_id_caja
            AND (fecha_cierre AT TIME ZONE 'America/Lima')::date = p_fecha_cierre
          )
-- […]
  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'codigo_operacion_deposito_cliente'), '[]'::jsonb)
  INTO v_retenciones_pagadas
  FROM jsonb_array_elements(v_retenciones) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) = 'PAGADO';

  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'codigo_operacion_deposito_cliente'), '[]'::jsonb)
  INTO v_retenciones_pendientes
  FROM jsonb_array_elements(v_retenciones) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) <> 'PAGADO';

  -- KPI: la descarga debe usar la misma via V2 que la pantalla bancaria.
  IF v_cierre_id IS NOT NULL THEN
    SELECT to_jsonb(k)
    INTO v_kpi
-- […]
  IF LOWER(COALESCE(p_ruta, v_ruta, '')) = 'safetypay' THEN
    SELECT public.f_get_tb_ruta_operacion_kpi_safetypay(
      p_id_caja := p_id_caja,
-- […]
      (SELECT fecha_cierre FROM public.tb_caja_operativa_cierre WHERE id = p_id_caja_cierre LIMIT 1),
      v_caja.fecha_apertura
    ),
```

<a id="f-get-tb-operacion-caja-5443"></a>

### f_get_tb_operacion_caja — 5443

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5443](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5443). **Objetivo:** Recuperar movimientos de caja por caja/empresa y filtros; el frontend puede agruparlos por proceso.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_id_caja bigint DEFAULT NULL,
  p_id_empresa bigint DEFAULT NULL,
  p_id_operacion_proceso bigint DEFAULT NULL,
  p_tipo_origen character varying DEFAULT NULL,
  p_tipo_movimiento character varying DEFAULT NULL,
  p_id_categoria_movimiento bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_codigo_operacion character varying DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_fecha_desde timestamp with time zone DEFAULT NULL,
  p_fecha_hasta timestamp with time zone DEFAULT NULL,
  p_id_caja_cierre bigint DEFAULT NULL,
  p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL,
  p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL,
  p_incluir_cerradas boolean DEFAULT false
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_operacion_caja`, `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:190](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L190); [src/features/reportes/services/reporte-cierre-caja.service.ts:336](../../../src/features/reportes/services/reporte-cierre-caja.service.ts#L336).

**Llamadores SQL:** `f_sync_tb_pago_deuda_comision_caja`, `f_post_tb_operacion_caja`, `f_post_tb_operacion_caja_contraparte`, `f_post_tb_operacion_caja_desde_proceso`, `f_patch_tb_operacion_caja`, `f_post_tb_operacion_caja_transferencia`, `f_patch_tb_operacion_caja_confirmar_retencion`.

**Dependencia temporal/contextual de entrada:** `p_id_caja`, `p_id_empresa`, `p_fecha_desde`, `p_fecha_hasta`, `p_id_caja_cierre`, `p_fecha_caja_cierre_desde`, `p_fecha_caja_cierre_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    LEFT JOIN public.tb_operacion_caja related ON related.id = t.id_operacion_caja_relacionada
    LEFT JOIN public.tb_operacion_proceso op ON op.id = t.id_operacion_proceso
    WHERE (p_id IS NULL OR t.id = p_id)
      AND (p_id_caja IS NULL OR t.id_caja = p_id_caja)
      AND (p_id_empresa IS NULL OR t.id_empresa = p_id_empresa)
-- […]
    JOIN public.tb_caja_operativa c
      ON c.id_empresa = op.id_empresa_ingreso
     AND c.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
    JOIN public.tb_empresa e ON e.id = c.id_empresa
    JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = c.id_empresa_cuenta_bancaria
    JOIN public.tb_banco b ON b.id = ecb.id_banco
    WHERE UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) = 'DIRECTO_CAJA'
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
      AND NOT EXISTS (
-- […]
        WHERE legacy.id_operacion_proceso = op.id
      )
      AND (p_id IS NULL OR p_id = -op.id)
-- […]
  ORDER BY fecha_orden ASC, fecha_registro ASC, orden_id ASC;

```

<a id="f-lock-tb-cajas-operativas-5688"></a>

### f_lock_tb_cajas_operativas — 5688

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5688](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5688). **Objetivo:** Bloquear sólo cajas involucradas en orden de ID para estabilizar concurrencia; timeout de 1500 ms.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_ids bigint[]
```

**Resultado declarado:**

```sql
void
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_match`, `f_patch_tb_pago_deuda_pagado`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE c.id = ANY(p_ids) ORDER BY c.id FOR UPDATE OF c;
END;

```

<a id="f-sync-tb-caja-operativa-despues-movimiento-5703"></a>

### f_sync_tb_caja_operativa_despues_movimiento — 5703

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5703](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5703). **Objetivo:** Intención declarada en la fuente: Registrar una operacion de caja individual y actualizar el saldo_actual de la caja afectada. Reglas compactas: - INGRESO confirmado: suma monto_ingreso; el gasto se acumula para el cierre; - INGRESO retenido: no suma monto_ingreso ni descuenta el gasto; - SALIDA: descuenta monto_salida; el gasto se acumula para el cierre; - monto_ganancia queda congelado como dato de reporte, sin alterar por si solo el saldo porque ya esta implÃ­cito en la combinacion ingreso/gasto.

**Efectos:** escritura directa detectada en `tb_caja_operativa`; la cadena puede escribir en `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_caja bigint,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
void
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_sync_tb_ruta_operacion_kpi_caja`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_patch_tb_operacion_proceso_pagado_lote`, `f_patch_tb_pago_deuda_match`, `f_post_tb_operacion_caja`, `f_apply_tb_operacion_caja_delta`, `f_post_tb_operacion_caja_desde_proceso`.

**Dependencia temporal/contextual de entrada:** `p_id_caja`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE c.id = p_id_caja FOR UPDATE OF c NOWAIT;
  IF NOT FOUND THEN RAISE EXCEPTION 'La caja no existe.'; END IF;

  FOR v_ruta IN
-- […]
    WHERE rc.id_empresa = v_caja.id_empresa
      AND rc.id_empresa_cuenta_bancaria = v_caja.id_empresa_cuenta_bancaria
      AND rc.id_estado = 1 ORDER BY rc.ruta
  LOOP
    IF v_ruta IN ('bcp', 'interbank', 'scotiabank', 'bbva', 'banbif') THEN
      UPDATE public.tb_caja_operativa c
      SET ingresos_retenido = COALESCE((
        SELECT SUM(op.monto_deposito_cliente)
        FROM public.tb_operacion_proceso op
        WHERE op.flag_retenido = true
          AND COALESCE(op.flag_fuera_horario, false) = false
          AND op.id_empresa_ingreso = c.id_empresa
-- […]
            WHERE oc.id_operacion_proceso = op.id
              AND oc.id_caja_cierre IS NOT NULL
              AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
-- […]
            WHERE rc.ruta = v_ruta AND rc.id_estado = 1
              AND rc.id_empresa = c.id_empresa
              AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
-- […]
      WHERE c.id = p_id_caja AND c.id_estado = 1;
    ELSE
      PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(v_ruta, p_id_usuario);
```

<a id="f-post-tb-operacion-caja-5762"></a>

### f_post_tb_operacion_caja — 5762

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5762](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5762). **Objetivo:** Registrar un movimiento de caja y aplicar la contabilidad/actualización asociada según tipo, origen, caja y vínculo de proceso.

**Efectos:** escritura directa detectada en `tb_operacion_caja`, `tb_caja_operativa`; la cadena puede escribir en `tb_operacion_caja`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_caja bigint,
  p_tipo_origen character varying,
  p_tipo_movimiento character varying,
  p_id_operacion_caja_relacionada bigint DEFAULT NULL,
  p_id_operacion_proceso bigint DEFAULT NULL,
  p_id_codigo_servicio bigint DEFAULT NULL,
  p_nombre_codigo_servicio character varying DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_nombre_cliente character varying DEFAULT NULL,
  p_codigo_operacion character varying DEFAULT NULL,
  p_id_categoria_movimiento bigint DEFAULT NULL,
  p_nombre_categoria_movimiento character varying DEFAULT NULL,
  p_detalle character varying DEFAULT NULL,
  p_id_banco_tercero bigint DEFAULT NULL,
  p_nombre_banco_tercero character varying DEFAULT NULL,
  p_monto_ingreso numeric DEFAULT 0,
  p_monto_gasto numeric DEFAULT 0,
  p_monto_ganancia numeric DEFAULT 0,
  p_monto_salida numeric DEFAULT 0,
  p_flag_contabiliza_operacion boolean DEFAULT true,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL,
  p_tipo_facturacion character varying DEFAULT 'Boleta'
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_caja`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_operacion_caja`, `f_sync_tb_caja_operativa_despues_movimiento`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:194](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L194).

**Llamadores SQL:** `f_sync_tb_pago_deuda_comision_caja`, `f_post_tb_operacion_caja_contraparte`, `f_post_tb_operacion_caja_desde_proceso`, `f_post_tb_operacion_caja_transferencia`.

**Dependencia temporal/contextual de entrada:** `p_id_caja`, `p_id_operacion_caja_relacionada`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  JOIN public.tb_empresa e ON e.id = c.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = c.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  WHERE c.id = p_id_caja
  LIMIT 1
  FOR UPDATE OF c NOWAIT;

  IF v_caja.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La caja no existe.');
  END IF;
-- […]
  IF p_id_estado IS NOT NULL THEN
    SELECT id, nombre INTO v_estado_id, v_estado_nombre
    FROM public.tb_estado
    WHERE id = p_id_estado
    LIMIT 1;
  ELSE
-- […]
    WHERE UPPER(BTRIM(nombre)) IN ('CONFIRMADO', 'PAGADO', 'PROCESADO', 'ACTIVO')
    ORDER BY CASE UPPER(BTRIM(nombre))
      WHEN 'CONFIRMADO' THEN 1
      WHEN 'PAGADO' THEN 2
-- […]
  IF v_estado_id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro un estado valido para registrar el movimiento de caja.');
  END IF;
-- […]
  WHERE UPPER(nombre) = 'RETENIDO'
-- […]
    END IF;
  ELSIF UPPER(p_tipo_movimiento) = 'SALIDA' THEN
    v_monto_requerido := COALESCE(p_monto_salida, 0);
    v_saldo_nuevo := v_saldo_anterior - v_monto_requerido;
    IF UPPER(BTRIM(COALESCE(p_tipo_origen, ''))) NOT IN ('GASTO OPERACIONAL CIERRE', 'EDICION SALDO INICIAL CAJA') THEN
      v_delta_gastos := COALESCE(p_monto_gasto, 0);
      v_delta_salida := COALESCE(p_monto_salida, 0);
    END IF;
  ELSE
-- […]
  IF COALESCE(p_flag_contabiliza_operacion, true) THEN
    v_delta_operaciones := 1;
  END IF;
-- […]
  INSERT INTO public.tb_operacion_caja (
    id_caja,
    id_operacion_caja_relacionada,
-- […]
  UPDATE public.tb_caja_operativa
  SET saldo_actual = v_saldo_nuevo,
      saldo_total = v_saldo_nuevo,
-- […]
  WHERE id = p_id_caja;

  -- Las cargas Excel difieren esta sincronizacion y la ejecutan una vez al final.
  IF current_setting('app.defer_kpi_sync', true) IS DISTINCT FROM 'on' THEN
    PERFORM public.f_sync_tb_caja_operativa_despues_movimiento(v_caja.id, p_id_usuario);
  END IF;
```

<a id="f-post-tb-operacion-caja-contraparte-6027"></a>

### f_post_tb_operacion_caja_contraparte — 6027

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:6027](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L6027). **Objetivo:** Intención declarada en la fuente: Registrar un unico movimiento manual y guardar la empresa/cuenta bancaria contraparte para trazabilidad. La caja que recibe el movimiento sigue siendo la indicada por p_id_caja.

**Efectos:** escritura directa detectada en `tb_operacion_caja`; la cadena puede escribir en `tb_operacion_caja`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id_caja bigint,
  p_tipo_origen character varying,
  p_tipo_movimiento character varying,
  p_detalle character varying DEFAULT NULL,
  p_id_empresa_contraparte bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria_contraparte bigint DEFAULT NULL,
  p_monto_ingreso numeric DEFAULT 0,
  p_monto_salida numeric DEFAULT 0,
  p_flag_contabiliza_operacion boolean DEFAULT false,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL,
  p_tipo_facturacion character varying DEFAULT 'Boleta'
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_operacion_caja`, `f_post_tb_operacion_caja`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:198](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L198).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_caja`, `p_id_empresa_contraparte`, `p_id_empresa_cuenta_bancaria_contraparte`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF (p_id_empresa_contraparte IS NULL) <> (p_id_empresa_cuenta_bancaria_contraparte IS NULL) THEN
    RETURN jsonb_build_object('error', 'La empresa y la cuenta contraparte deben seleccionarse juntas.');
  END IF;
-- […]
  IF p_id_empresa_cuenta_bancaria_contraparte IS NOT NULL THEN
    SELECT
      ecb.id,
-- […]
    JOIN public.tb_empresa e ON e.id = ecb.id_empresa
    JOIN public.tb_banco b ON b.id = ecb.id_banco
    WHERE ecb.id = p_id_empresa_cuenta_bancaria_contraparte
      AND ecb.id_empresa = p_id_empresa_contraparte
      AND ecb.id_estado = 1
-- […]
    IF NOT FOUND THEN
      RETURN jsonb_build_object('error', 'La cuenta contraparte no existe o no esta activa para la empresa seleccionada.');
    END IF;
-- […]
    p_monto_ingreso := p_monto_ingreso,
    p_monto_salida := p_monto_salida,
    p_flag_contabiliza_operacion := p_flag_contabiliza_operacion,
    p_id_usuario := p_id_usuario,
-- […]
  IF v_movimiento ? 'error' THEN
    RETURN v_movimiento;
  END IF;
-- […]
  IF v_tiene_contraparte THEN
    UPDATE public.tb_operacion_caja
    SET id_empresa_contraparte = v_contraparte_empresa_id,
        nombre_empresa_contraparte = v_contraparte_nombre_empresa,
-- […]
    WHERE id = v_id_movimiento;
  END IF;

```

<a id="f-apply-tb-operacion-caja-delta-6135"></a>

### f_apply_tb_operacion_caja_delta — 6135

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:6135](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L6135). **Objetivo:** Intención declarada en la fuente: Aplicar o revertir en tb_caja_operativa el impacto financiero de un movimiento de caja, usando la misma semantica de f_post_tb_operacion_caja.

**Efectos:** escritura directa detectada en `tb_caja_operativa`; la cadena puede escribir en `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_caja bigint,
  p_tipo_movimiento character varying,
  p_nombre_estado character varying DEFAULT NULL,
  p_monto_ingreso numeric DEFAULT 0,
  p_monto_gasto numeric DEFAULT 0,
  p_monto_ganancia numeric DEFAULT 0,
  p_monto_salida numeric DEFAULT 0,
  p_flag_contabiliza_operacion boolean DEFAULT true,
  p_factor integer DEFAULT 1,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
numeric
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`.

**Dependencias invocadas:** `f_sync_tb_caja_operativa_despues_movimiento`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_patch_tb_operacion_proceso_eliminar`, `f_patch_tb_operacion_proceso_reanudar`, `f_delete_tb_operacion_carga_excel_rollback`, `f_sync_tb_pago_deuda_comision_caja`, `f_patch_tb_pago_deuda_reiniciar_transferencia`, `f_patch_tb_operacion_caja_revertir_informativa`, `f_post_tb_operacion_caja_desde_proceso`, `f_delete_tb_operacion_caja_manual`.

**Dependencia temporal/contextual de entrada:** `p_id_caja`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE c.id = p_id_caja
  LIMIT 1
  FOR UPDATE OF c NOWAIT;

  IF v_caja.id IS NULL THEN
    RAISE EXCEPTION 'La caja no existe.';
  END IF;
-- […]
  IF v_tipo_movimiento = 'INGRESO' THEN
    IF v_nombre_estado = 'RETENIDO' THEN
      v_saldo_delta := 0;
      v_delta_ingresos_retenido := COALESCE(p_monto_ingreso, 0);
      v_delta_ganancia_retenido := COALESCE(p_monto_ganancia, 0);
    ELSE
      v_saldo_delta := COALESCE(p_monto_ingreso, 0);
      v_delta_ingresos := COALESCE(p_monto_ingreso, 0);
      v_delta_total_recaudado := COALESCE(p_monto_ingreso, 0);
      v_delta_ganancia := COALESCE(p_monto_ganancia, 0);
    END IF;
    v_delta_gastos := COALESCE(p_monto_gasto, 0);
  ELSIF v_tipo_movimiento = 'SALIDA' THEN
    v_saldo_delta := -COALESCE(p_monto_salida, 0);
    v_delta_gastos := COALESCE(p_monto_gasto, 0);
    v_delta_salida := COALESCE(p_monto_salida, 0);
  ELSE
    RAISE EXCEPTION 'tipo_movimiento debe ser INGRESO o SALIDA.';
-- […]
  IF COALESCE(p_flag_contabiliza_operacion, true) THEN
    v_delta_operaciones := 1;
  END IF;
-- […]
  v_saldo_nuevo := COALESCE(v_caja.saldo_actual, 0) + (v_factor * v_saldo_delta);

  UPDATE public.tb_caja_operativa
  SET saldo_actual = v_saldo_nuevo,
      saldo_total = v_saldo_nuevo,
-- […]
  WHERE id = p_id_caja;

  -- Los lotes de pago sincronizan el KPI una sola vez al finalizar.
  IF current_setting('app.defer_kpi_sync', true) IS DISTINCT FROM 'on' THEN
    PERFORM public.f_sync_tb_caja_operativa_despues_movimiento(v_caja.id, p_id_usuario);
  END IF;
```

<a id="f-patch-tb-operacion-caja-revertir-informativa-6238"></a>

### f_patch_tb_operacion_caja_revertir_informativa — 6238

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:6238](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L6238). **Objetivo:** Intención declarada en la fuente: Retirar el impacto de caja de una operacion que fue reclasificada como Fuera de Horario. Solo procesa movimientos abiertos; los movimientos asociados a un cierre historico permanecen intactos.

**Efectos:** escritura directa detectada en `tb_operacion_caja`; la cadena puede escribir en `tb_operacion_caja`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_operacion_proceso bigint,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`.

**Dependencias invocadas:** `f_apply_tb_operacion_caja_delta`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_patch_tb_operacion_proceso_fuera_horario`, `f_post_tb_operacion_caja_desde_proceso`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    WHERE id_operacion_proceso = p_id_operacion_proceso
      AND id_caja_cierre IS NULL
      AND UPPER(BTRIM(COALESCE(tipo_movimiento, ''))) = 'INGRESO'
-- […]
    ORDER BY id
    FOR UPDATE
  LOOP
    PERFORM public.f_apply_tb_operacion_caja_delta(
-- […]
      p_monto_ingreso := v_mov.monto_ingreso,
      p_monto_gasto := v_mov.monto_gasto,
      p_monto_ganancia := v_mov.monto_ganancia,
      p_monto_salida := v_mov.monto_salida,
      p_flag_contabiliza_operacion := v_mov.flag_contabiliza_operacion,
      p_factor := -1,
-- […]
    UPDATE public.tb_operacion_caja
    SET id_operacion_caja_relacionada = NULL
    WHERE id_operacion_caja_relacionada = v_mov.id;

    DELETE FROM public.tb_operacion_caja
    WHERE id = v_mov.id;

    v_cantidad := v_cantidad + 1;
```

<a id="f-post-tb-operacion-caja-desde-proceso-6334"></a>

### f_post_tb_operacion_caja_desde_proceso — 6334

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:6334](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L6334). **Objetivo:** Intención declarada en la fuente: Exponer el saldo operativo calculado desde tb_operacion_proceso para las rutas bancarias que ya no generan movimientos comerciales enlazados. La caja se mantiene como lock de coordinacion para pagos concurrentes, pero el importe disponible deja de depender de acumulados legacy.

**Efectos:** escritura directa detectada en `tb_caja_operativa`, `tb_operacion_caja`; la cadena puede escribir en `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id_operacion_proceso bigint,
  p_tipo_origen character varying DEFAULT 'EFECTIVIZACION',
  p_tipo_movimiento character varying DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_usuario`.

**Dependencias invocadas:** `f_apply_tb_operacion_caja_delta`, `f_get_tb_operacion_caja`, `f_patch_tb_operacion_caja`, `f_patch_tb_operacion_caja_revertir_informativa`, `f_post_tb_operacion_caja`, `f_sync_tb_caja_operativa_despues_movimiento`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_patch_tb_operacion_proceso_restaurar`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_base`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_patch_tb_operacion_proceso_pagado`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_match`, `f_patch_tb_pago_deuda_pagado`, `f_patch_tb_pago_deuda_directo`, `f_patch_tb_operacion_proceso_confirmar_retencion`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion_proceso
  LIMIT 1
  FOR UPDATE;

  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion comercial no existe.');
  END IF;
-- […]
  WHERE e.id = COALESCE(p_id_estado, v_op.id_estado)
  LIMIT 1;

-- […]
  IF COALESCE(v_op.flag_fuera_horario, false) AND NOT v_es_pagado THEN
    v_result := public.f_patch_tb_operacion_caja_revertir_informativa(
      p_id_operacion_proceso := p_id_operacion_proceso,
-- […]
       WHERE c.id_operacion_proceso = p_id_operacion_proceso
     ) THEN
    RETURN jsonb_build_object(
-- […]
      WHERE c.id_operacion_proceso = p_id_operacion_proceso
        AND UPPER(BTRIM(COALESCE(c.tipo_movimiento, ''))) = 'SALIDA'
        AND c.id_caja_cierre IS NOT NULL
-- […]
  WHERE c.id_operacion_proceso = p_id_operacion_proceso
    AND c.tipo_movimiento = v_tipo_movimiento
    AND c.tipo_origen <> 'PAGO_DEUDA_COMISION'
-- […]
  ORDER BY c.id
  LIMIT 1;
-- […]
        p_monto_salida := v_monto_salida,
        p_flag_contabiliza_operacion := COALESCE(v_mov.flag_contabiliza_operacion, true),
        p_factor := 1,
-- […]
    UPDATE public.tb_operacion_caja
    SET id_caja = v_id_caja,
        id_operacion_caja_relacionada = v_id_relacionada,
-- […]
    WHERE id = v_id_movimiento;

    IF v_id_relacionada IS NOT NULL
-- […]
         WHERE c.id = v_id_relacionada
           AND c.id_caja_cierre IS NOT NULL
       ) THEN
-- […]
    p_monto_ingreso := v_monto_ingreso,
    p_monto_gasto := v_monto_gasto,
    p_monto_ganancia := v_monto_ganancia,
    p_monto_salida := v_monto_salida,
    p_flag_contabiliza_operacion := true,
    p_id_estado := COALESCE(v_estado_id, p_id_estado, v_op.id_estado),
-- […]
  IF v_result ? 'error' THEN
    RETURN v_result;
  END IF;
-- […]
       WHERE c.id = v_id_relacionada
         AND c.id_caja_cierre IS NOT NULL
     ) THEN
```

<a id="f-patch-tb-operacion-caja-6955"></a>

### f_patch_tb_operacion_caja — 6955

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:6955](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L6955). **Objetivo:** Intención declarada en la fuente: Editar solo metadatos de una operaciÃ³n de caja ya registrada.

**Efectos:** escritura directa detectada en `tb_operacion_caja`; la cadena puede escribir en `tb_operacion_caja`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_operacion_caja_relacionada bigint DEFAULT NULL,
  p_id_operacion_proceso bigint DEFAULT NULL,
  p_codigo_operacion character varying DEFAULT NULL,
  p_id_categoria_movimiento bigint DEFAULT NULL,
  p_nombre_categoria_movimiento character varying DEFAULT NULL,
  p_detalle character varying DEFAULT NULL,
  p_flag_contabiliza_operacion boolean DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL,
  p_tipo_facturacion character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_operacion_caja`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_operacion_caja`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_operacion_caja_desde_proceso`.

**Dependencia temporal/contextual de entrada:** `p_id_operacion_caja_relacionada`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_id_estado IS NOT NULL THEN
    SELECT nombre INTO v_estado_nombre
    FROM public.tb_estado
    WHERE id = p_id_estado
    LIMIT 1;
  END IF;
-- […]
  IF p_nombre_usuario IS NOT NULL THEN
    v_nombre_usuario := p_nombre_usuario;
  ELSIF p_id_usuario IS NOT NULL THEN
-- […]
    WHERE id = p_id_usuario
    LIMIT 1;
  END IF;
-- […]
  UPDATE public.tb_operacion_caja
  SET id_operacion_caja_relacionada = COALESCE(p_id_operacion_caja_relacionada, id_operacion_caja_relacionada),
      id_operacion_proceso = COALESCE(p_id_operacion_proceso, id_operacion_proceso),
-- […]
  WHERE id = p_id;

  RETURN (
```

<a id="f-post-tb-operacion-caja-transferencia-7028"></a>

### f_post_tb_operacion_caja_transferencia — 7028

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:7028](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L7028). **Objetivo:** Intención declarada en la fuente: Registrar una transferencia interna entre dos cajas generando: - una fila SALIDA en la caja origen - una fila INGRESO en la caja destino y enlazando ambos registros entre si.

**Efectos:** escritura directa detectada en `tb_operacion_caja`; la cadena puede escribir en `tb_operacion_caja`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id_caja_origen bigint,
  p_id_caja_destino bigint,
  p_monto numeric,
  p_detalle character varying DEFAULT NULL,
  p_id_categoria_movimiento bigint DEFAULT NULL,
  p_nombre_categoria_movimiento character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_operacion_caja`, `f_post_tb_operacion_caja`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:202](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L202).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_caja_origen`, `p_id_caja_destino`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_id_caja_origen = p_id_caja_destino THEN
    RETURN jsonb_build_object('error', 'La caja origen y destino no pueden ser la misma.');
  END IF;
-- […]
  JOIN public.tb_empresa e ON e.id = c.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = c.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  WHERE c.id = p_id_caja_origen
  LIMIT 1;

-- […]
  JOIN public.tb_empresa e ON e.id = c.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = c.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  WHERE c.id = p_id_caja_destino
  LIMIT 1;

  IF v_origen.id IS NULL OR v_destino.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontraron las cajas de origen y destino.');
  END IF;
-- […]
  IF p_id_estado IS NOT NULL THEN
    SELECT id
    INTO v_estado_id
-- […]
    WHERE id = p_id_estado
    LIMIT 1;
  ELSE
-- […]
    WHERE UPPER(BTRIM(nombre)) IN ('CONFIRMADO', 'PAGADO', 'PROCESADO', 'ACTIVO')
    ORDER BY CASE UPPER(BTRIM(nombre))
      WHEN 'CONFIRMADO' THEN 1
      WHEN 'PAGADO' THEN 2
-- […]
  IF v_estado_id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro un estado valido para registrar la transferencia interna.');
  END IF;
-- […]
    p_monto_salida := p_monto,
    p_flag_contabiliza_operacion := true,
    p_id_estado := v_estado_id,
-- […]
  IF v_salida ? 'error' THEN
    RETURN v_salida;
  END IF;
-- […]
    p_monto_ingreso := p_monto,
    p_flag_contabiliza_operacion := true,
    p_id_estado := v_estado_id,
-- […]
  IF v_ingreso ? 'error' THEN
    RETURN v_ingreso;
  END IF;
-- […]
  UPDATE public.tb_operacion_caja
  SET id_operacion_caja_relacionada = v_id_ingreso
  WHERE id = v_id_salida;

  v_salida := (
```

<a id="f-delete-tb-operacion-caja-manual-7171"></a>

### f_delete_tb_operacion_caja_manual — 7171

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:7171](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L7171). **Objetivo:** Intención declarada en la fuente: Eliminar un movimiento manual abierto y revertir su impacto financiero. Para transferencias internas elimina y revierte ambas puntas enlazadas.

**Efectos:** escritura directa detectada en `tb_operacion_caja`; la cadena puede escribir en `tb_operacion_caja`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_operacion_caja`.

**Dependencias invocadas:** `f_apply_tb_operacion_caja_delta`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:206](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L206).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1
  FOR UPDATE;

  IF v_mov.id IS NULL THEN
    RETURN jsonb_build_object('error', 'El movimiento no existe.');
  END IF;
-- […]
  IF v_mov.id_caja_cierre IS NOT NULL THEN
    RETURN jsonb_build_object('error', 'No se puede eliminar un movimiento cerrado en caja.');
  END IF;
-- […]
  IF v_mov.id_operacion_proceso IS NOT NULL THEN
    RETURN jsonb_build_object('error', 'Solo se pueden eliminar movimientos manuales. Usa Reiniciar para operaciones comerciales.');
  END IF;
-- […]
  IF UPPER(BTRIM(COALESCE(v_mov.tipo_origen, ''))) NOT IN ('OTROS', 'TRANSFERENCIA INTERNA', 'TRANSFERENCIA_INTERNA') THEN
    RETURN jsonb_build_object('error', 'Solo se pueden eliminar movimientos de Otros o Mover Saldo.');
  END IF;
-- […]
  IF UPPER(BTRIM(COALESCE(v_mov.tipo_origen, ''))) IN ('TRANSFERENCIA INTERNA', 'TRANSFERENCIA_INTERNA') THEN
    SELECT ARRAY_AGG(DISTINCT x.id ORDER BY x.id)
    INTO v_ids
    FROM (
-- […]
      WHERE oc.id = v_mov.id
         OR oc.id = v_mov.id_operacion_caja_relacionada
         OR oc.id_operacion_caja_relacionada = v_mov.id
-- […]
  IF COALESCE(ARRAY_LENGTH(v_ids, 1), 0) = 0 THEN
-- […]
      RETURN jsonb_build_object('error', 'La transferencia tiene movimientos asociados a operaciones comerciales.');
    END IF;
-- […]
    IF UPPER(BTRIM(COALESCE(v_row.tipo_origen, ''))) NOT IN ('OTROS', 'TRANSFERENCIA INTERNA', 'TRANSFERENCIA_INTERNA') THEN
      RETURN jsonb_build_object('error', 'La transferencia contiene movimientos no manuales.');
    END IF;
-- […]
    WHERE id = ANY(v_ids)
    ORDER BY CASE UPPER(BTRIM(COALESCE(tipo_movimiento, ''))) WHEN 'INGRESO' THEN 1 ELSE 2 END
  LOOP
    PERFORM public.f_apply_tb_operacion_caja_delta(
-- […]
      p_monto_ingreso := v_row.monto_ingreso,
      p_monto_gasto := v_row.monto_gasto,
      p_monto_ganancia := v_row.monto_ganancia,
      p_monto_salida := v_row.monto_salida,
      p_flag_contabiliza_operacion := v_row.flag_contabiliza_operacion,
      p_factor := -1,
-- […]
  UPDATE public.tb_operacion_caja
  SET id_operacion_caja_relacionada = NULL
  WHERE id = ANY(v_ids)
     OR id_operacion_caja_relacionada = ANY(v_ids);

  DELETE FROM public.tb_operacion_caja
  WHERE id = ANY(v_ids);

  GET DIAGNOSTICS v_deleted_count = ROW_COUNT;
```

<a id="f-patch-tb-operacion-caja-confirmar-retencion-7291"></a>

### f_patch_tb_operacion_caja_confirmar_retencion — 7291

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:7291](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L7291). **Objetivo:** Intención declarada en la fuente: Confirmar una retenciÃ³n previamente registrada como INGRESO RETENIDO. Al confirmarse, reciÃ©n se suma el monto_ingreso a la caja porque el gasto ya fue descontado al momento de retener.

**Efectos:** escritura directa detectada en `tb_caja_operativa`, `tb_operacion_caja`; la cadena puede escribir en `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_estado`, `tb_operacion_caja`, `tb_ruta_operacion_caja`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_operacion_caja`, `f_sync_tb_ruta_operacion_kpi_caja`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_patch_tb_operacion_proceso_confirmar_retencion`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  IF v_mov.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operaciÃ³n de caja no existe.');
  END IF;
-- […]
  IF UPPER(v_mov.tipo_movimiento) <> 'INGRESO' THEN
    RETURN jsonb_build_object('error', 'Solo se pueden confirmar retenciones de tipo INGRESO.');
  END IF;
-- […]
  IF v_mov.id_caja_cierre IS NOT NULL THEN
    RETURN jsonb_build_object('error', 'No se puede confirmar una retencion con caja cerrada.');
  END IF;
-- […]
  IF UPPER(COALESCE(v_mov.nombre_estado, '')) <> 'RETENIDO' THEN
    RETURN (
      SELECT x
-- […]
  WHERE UPPER(BTRIM(nombre)) IN ('CONFIRMADO', 'PAGADO', 'PROCESADO', 'ACTIVO')
  ORDER BY CASE UPPER(BTRIM(nombre))
    WHEN 'CONFIRMADO' THEN 1
    WHEN 'PAGADO' THEN 2
-- […]
  IF v_estado_confirmado_id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro un estado valido para confirmar la retencion.');
  END IF;
-- […]
  IF p_nombre_usuario IS NOT NULL THEN
    v_nombre_usuario := p_nombre_usuario;
  ELSIF p_id_usuario IS NOT NULL THEN
-- […]
    WHERE id = p_id_usuario
    LIMIT 1;
  END IF;
-- […]
  WHERE id = v_mov.id_caja
  LIMIT 1;

  UPDATE public.tb_caja_operativa
  SET saldo_actual = v_nuevo_saldo,
      saldo_total = v_nuevo_saldo,
-- […]
  WHERE id = v_mov.id_caja;

  UPDATE public.tb_operacion_caja
  SET id_estado = v_estado_confirmado_id,
      nombre_estado = v_estado_confirmado_nombre,
-- […]
  WHERE id = p_id;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(rc.ruta, p_id_usuario)
-- […]
  WHERE rc.id_empresa = v_mov.id_empresa
    AND rc.id_empresa_cuenta_bancaria = v_mov.id_empresa_cuenta_bancaria
    AND rc.id_estado = 1;
```

<a id="f-patch-tb-operacion-proceso-confirmar-retencion-7412"></a>

### f_patch_tb_operacion_proceso_confirmar_retencion — 7412

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:7412](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L7412). **Objetivo:** Intención declarada en la fuente: Confirmar una operacion retenida liberando su movimiento de INGRESO retenido hacia caja y apagando la bandera operativa de retencion.

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_proceso`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_patch_tb_operacion_caja_confirmar_retencion`, `f_post_tb_operacion_caja_desde_proceso`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:345](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L345).

**Llamadores SQL:** `f_run_tb_recaudacion_liberar_retenciones`, `f_patch_tb_recaudacion_confirmar_si_vencida`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion no encontrada.');
  END IF;
-- […]
  IF p_nombre_usuario_gestor IS NOT NULL THEN
    v_nombre_usuario := p_nombre_usuario_gestor;
  ELSIF p_id_usuario_gestor IS NOT NULL THEN
-- […]
    WHERE id = p_id_usuario_gestor
    LIMIT 1;
  ELSE
-- […]
  WHERE c.id_operacion_proceso = p_id
    AND c.tipo_movimiento = 'INGRESO'
    AND c.tipo_origen <> 'PAGO_DEUDA_COMISION'
  ORDER BY c.id
  LIMIT 1;

  IF v_mov.id IS NULL THEN
    v_sync_result := public.f_post_tb_operacion_caja_desde_proceso(
      p_id_operacion_proceso := p_id,
-- […]
    IF v_sync_result ? 'error' THEN
      RETURN v_sync_result;
    END IF;
-- […]
    WHERE c.id_operacion_proceso = p_id
      AND c.tipo_movimiento = 'INGRESO'
      AND c.tipo_origen <> 'PAGO_DEUDA_COMISION'
    ORDER BY c.id
    LIMIT 1;
  END IF;
-- […]
  IF v_mov.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro el movimiento de ingreso retenido.');
  END IF;
-- […]
  IF v_caja_result ? 'error' THEN
    RETURN v_caja_result;
  END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET flag_retenido = false,
      id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
-- […]
  WHERE id = p_id;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(
```

<a id="f-patch-tb-operacion-proceso-retornar-retencion-7529"></a>

### f_patch_tb_operacion_proceso_retornar_retencion — 7529

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:7529](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L7529). **Objetivo:** Intención declarada en la fuente: Devolver una operacion ya liberada hacia la retencion: revierte el impacto en caja del abono confirmado, reetiqueta el movimiento INGRESO como RETENIDO y vuelve a marcar la operacion como retenida. Solo aplica a retenciones liberadas (fecha_retencion no nula) con caja abierta y saldo suficiente.

**Efectos:** escritura directa detectada en `tb_caja_operativa`, `tb_operacion_caja`, `tb_operacion_proceso`; la cadena puede escribir en `tb_caja_operativa`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_recaudacion_lote`, `tb_recaudacion_lote_operacion`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`, `f_sync_tb_recaudacion_lotes`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_sync_tb_ruta_operacion_kpi_operacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:349](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L349).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  LIMIT 1;

  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion no encontrada.');
  END IF;
-- […]
  IF v_op.fecha_retencion IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no paso por retencion.');
  END IF;
-- […]
  IF p_nombre_usuario_gestor IS NOT NULL THEN
    v_nombre_usuario := p_nombre_usuario_gestor;
  ELSIF p_id_usuario_gestor IS NOT NULL THEN
-- […]
    WHERE id = p_id_usuario_gestor
    LIMIT 1;
  ELSE
-- […]
  WHERE c.id_operacion_proceso = p_id
    AND c.tipo_movimiento = 'INGRESO'
    AND c.tipo_origen <> 'PAGO_DEUDA_COMISION'
  ORDER BY c.id
  LIMIT 1;

  IF v_mov.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro el movimiento de ingreso de la operacion.');
  END IF;
-- […]
  IF v_saldo_nuevo < 0 THEN
    RETURN jsonb_build_object('error', 'Saldo insuficiente en caja para retornar la retencion.');
  END IF;
-- […]
  UPDATE public.tb_caja_operativa
  SET saldo_actual = v_saldo_nuevo,
      saldo_total = v_saldo_nuevo,
-- […]
  WHERE id = v_mov.id_caja;

  UPDATE public.tb_operacion_caja
  SET id_estado = v_estado_retenido_id,
      nombre_estado = v_estado_retenido_nombre,
-- […]
  WHERE id = v_mov.id;

  UPDATE public.tb_operacion_proceso
  SET flag_retenido = true,
      id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
-- […]
  WHERE id = p_id;

  IF to_regprocedure('public.f_sync_tb_recaudacion_lotes(character varying,bigint,bigint)') IS NOT NULL THEN
    PERFORM public.f_sync_tb_recaudacion_lotes(
      COALESCE(v_op.ruta_destino, v_op.ruta_origen),
-- […]
  WHERE rc.id_empresa = v_mov.id_empresa
    AND rc.id_empresa_cuenta_bancaria = v_mov.id_empresa_cuenta_bancaria
    AND rc.id_estado = 1;
```

<a id="f-get-tb-ruta-operacion-kpi-operaciones-v2-7893"></a>

### f_get_tb_ruta_operacion_kpi_operaciones_v2 — 7893

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:7893](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L7893). **Objetivo:** Calcular indicadores del ciclo abierto con atribución independiente de ingreso/salida, ganancias comerciales y comisión cobrada de Pago Deuda.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_id_caja bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  id bigint,
  ruta character varying,
  caja_inicial numeric,
  caja_actual numeric,
  total_recaudado numeric,
  ingresos numeric,
  salidas numeric,
  gastos_operacionales numeric,
  ganancias numeric,
  ingresos_retenidos numeric,
  fuera_horario numeric,
  pendiente_depositar numeric,
  total_efectivizacion integer,
  total_pago_deuda integer,
  id_estado bigint,
  nombre_estado character varying,
  id_usuario bigint,
  nombre_usuario character varying,
  fecha_registro timestamp with time zone,
  caja_recaudacion numeric,
  pendiente_transferencia numeric
)
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`, `tb_usuario`, `v_ruta_operacion_metadata`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:122](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L122).

**Llamadores SQL:** `f_get_tb_ruta_operacion_kpi`, `f_post_tb_caja_operativa_cierre`, `f_get_reporte_cierre`.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_id_caja`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  JOIN public.tb_caja_operativa c
    ON c.id_empresa = rc.id_empresa
   AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
  WHERE rc.ruta = p_ruta
    AND rc.id_estado = 1
    AND c.id_estado = 1
-- […]
  LEFT JOIN LATERAL (
    SELECT
      SUM(CASE
         WHEN op.id_caja_cierre_ingreso IS NULL
          AND (
-- […]
      SUM(CASE
         WHEN op.id_caja_cierre_ingreso IS NULL
          AND (
-- […]
      SUM(CASE
         WHEN UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) = 'DIRECTO_CAJA'
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
-- […]
      SUM(CASE
         WHEN op.id_caja_cierre_salida IS NULL
          AND (
-- […]
               WHERE oc_salida.id_operacion_proceso = op.id
                 AND oc_salida.id_caja = c.id_caja
                 AND oc_salida.id_caja_cierre IS NULL
-- […]
              WHERE cfg.id_empresa = c.id_empresa
-- […]
  LIMIT 1
)
-- […]
  COALESCE(SUM(pc.saldo_inicial), 0) AS caja_inicial,
  COALESCE(SUM(
    -- La Caja Inicial es informativa y no forma parte del saldo operativo.
    -- Los depositos retenidos quedan fuera de pc.ingresos; los directos
-- […]
  COALESCE(SUM(pc.recaudacion), 0) AS total_recaudado,
  COALESCE(SUM(pc.manual_ingresos + pc.directos), 0) AS ingresos,
  COALESCE(SUM(pc.salidas + pc.pago_deuda_salidas + pc.manual_salidas), 0) AS salidas,
  COALESCE(SUM(pc.gastos + pc.manual_gastos), 0) AS gastos_operacionales,
  COALESCE(SUM(pc.ganancias), 0) AS ganancias,
  COALESCE(SUM(pc.retenidos), 0) AS ingresos_retenidos,
  0::numeric AS fuera_horario,
  COALESCE(SUM(pc.pendiente_transferencia), 0) AS pendiente_depositar,
  COALESCE(SUM(pc.total_efectivizacion), 0)::integer AS total_efectivizacion,
  COALESCE(SUM(pc.total_pago_deuda), 0)::integer AS total_pago_deuda,
  rk.id_estado,
  rk.nombre_estado,
-- […]
  COALESCE(SUM(pc.recaudacion), 0) AS caja_recaudacion,
  COALESCE(SUM(pc.pendiente_transferencia), 0) AS pendiente_transferencia
FROM por_caja pc
FULL JOIN ruta_kpi rk ON true
GROUP BY rk.id, rk.ruta, rk.id_estado, rk.nombre_estado, rk.id_usuario, rk.nombre_usuario, rk.fecha_registro;

```

<a id="f-get-tb-ruta-operacion-kpi-cierre-operaciones-v2-8367"></a>

### f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2 — 8367

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:8367](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L8367). **Objetivo:** Reconstruir indicadores para un cierre concreto usando atribución histórica; no equivale a filtrar depósitos por día.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id_caja_cierre bigint,
  p_ruta character varying DEFAULT NULL,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  id bigint,
  ruta character varying,
  caja_inicial numeric,
  caja_actual numeric,
  total_recaudado numeric,
  ingresos numeric,
  salidas numeric,
  gastos_operacionales numeric,
  ganancias numeric,
  ingresos_retenidos numeric,
  fuera_horario numeric,
  pendiente_depositar numeric,
  total_efectivizacion integer,
  total_pago_deuda integer,
  id_estado bigint,
  nombre_estado character varying,
  id_usuario bigint,
  nombre_usuario character varying,
  fecha_registro timestamp with time zone,
  caja_recaudacion numeric,
  pendiente_transferencia numeric
)
```

**Tablas/vistas referenciadas:** `tb_caja_operativa_cierre`, `tb_estado`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:126](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L126); [src/features/reportes/services/reporte-cierre-caja.service.ts:341](../../../src/features/reportes/services/reporte-cierre-caja.service.ts#L341).

**Llamadores SQL:** `f_get_reporte_cierre`.

**Dependencia temporal/contextual de entrada:** `p_id_caja_cierre`, `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_ruta_operacion_caja rc
    ON rc.id_empresa = cc.id_empresa
   AND rc.id_empresa_cuenta_bancaria = cc.id_empresa_cuenta_bancaria
  WHERE cc.id = p_id_caja_cierre
    AND (p_ruta IS NULL OR rc.ruta = p_ruta OR p_ruta = 'safetypay' AND rc.ruta = 'interbank')
    AND (p_id_empresa IS NULL OR cc.id_empresa = p_id_empresa)
-- […]
  JOIN public.tb_operacion_proceso op
    ON UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
   AND (
-- […]
    COALESCE(SUM(CASE
      WHEN UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
      THEN COALESCE(oc.monto_ingreso, 0)
-- […]
    COALESCE(SUM(CASE
      WHEN UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'SALIDA'
      THEN COALESCE(oc.monto_salida, 0)
-- […]
    COALESCE(SUM(COALESCE(oc.monto_gasto, 0)), 0)::numeric AS manual_gastos
  FROM cierre c
  LEFT JOIN public.tb_operacion_caja oc
    ON oc.id_caja = c.id_caja
   AND oc.id_caja_cierre = c.id
-- […]
  GROUP BY c.id
),
pago_deuda_salidas AS (
-- […]
    COALESCE(SUM(COALESCE(oc.monto_salida, 0)), 0)::numeric AS salidas
-- […]
         WHERE cfg.id_empresa = c.id_empresa
           AND cfg.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
       )
-- […]
          WHERE oc_salida.id_operacion_proceso = o.id
            AND oc_salida.id_caja_cierre = c.id
            AND UPPER(BTRIM(COALESCE(oc_salida.tipo_origen, ''))) = 'PAGO_DEUDA'
-- […]
    COALESCE(SUM(CASE WHEN o.atribucion_ingreso AND o.id_empresa_ingreso = c.id_empresa AND o.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria AND UPPER(BTRIM(COALESCE(o.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA' AND UPPER(BTRIM(COALESCE(o.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO') THEN COALESCE(o.resultado_comision_banco_ingreso, 0) ELSE 0 END), 0)
      + COALESCE(SUM(CASE WHEN o.atribucion_salida AND o.id_empresa_salida = c.id_empresa AND o.id_empresa_cuenta_salida = c.id_empresa_cuenta_bancaria AND UPPER(BTRIM(COALESCE(o.tipo_flujo_pago_deuda, ''))) NOT IN ('DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO') AND (UPPER(BTRIM(COALESCE(o.nombre_estado, ''))) = 'PAGADO' OR (UPPER(BTRIM(COALESCE(o.tipo_servicio, ''))) = 'PAGO DEUDA' AND UPPER(BTRIM(COALESCE(o.nombre_estado, ''))) = 'PROCESADO')) THEN COALESCE(o.resultado_comision_banco_salida, 0) ELSE 0 END), 0) AS gastos,
    COALESCE(SUM(
      CASE
        WHEN (
-- […]
    COALESCE(SUM(CASE WHEN o.atribucion_ingreso AND o.id_empresa_ingreso = c.id_empresa AND o.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria AND UPPER(BTRIM(COALESCE(o.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA' AND o.retencion_hardcodeada THEN COALESCE(o.monto_deposito_cliente, 0) ELSE 0 END), 0) AS retenidos,
    COUNT(*) FILTER (WHERE UPPER(BTRIM(COALESCE(o.tipo_servicio, ''))) IN ('EFECTIVIZACION', 'POS') OR COALESCE(o.flag_derivado, false) = true)::integer AS total_efectivizacion,
    COUNT(*) FILTER (WHERE UPPER(BTRIM(COALESCE(o.tipo_servicio, ''))) = 'PAGO DEUDA')::integer AS total_pago_deuda
  FROM cierre c
  LEFT JOIN operaciones o ON o.closure_id = c.id
  LEFT JOIN manuales m ON m.closure_id = c.id
  LEFT JOIN pago_deuda_salidas pd ON pd.closure_id = c.id
  GROUP BY c.id, c.ruta, c.saldo_inicial, c.saldo_actual, c.id_estado, c.id_usuario, c.fecha_registro,
           m.manual_ingresos, m.manual_salidas, m.manual_gastos, pd.salidas
)
-- […]
LEFT JOIN public.tb_estado est ON est.id = a.id_estado
LEFT JOIN public.tb_usuario u ON u.id = a.id_usuario;

```

<a id="f-get-tb-ruta-operacion-gastos-salida-v2-8700"></a>

### f_get_tb_ruta_operacion_gastos_salida_v2 — 8700

**Fuente:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:8700](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L8700). **Objetivo:** Separar gastos de banco de salida para la presentación; evita confundir gastos totales con componente de salida.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_id_caja bigint DEFAULT NULL,
  p_id_caja_cierre bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
numeric
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:130](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L130); [src/features/reportes/services/reporte-cierre-caja.service.ts:347](../../../src/features/reportes/services/reporte-cierre-caja.service.ts#L347).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_id_caja`, `p_id_caja_cierre`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    JOIN public.tb_ruta_operacion_caja rc
      ON rc.id_empresa = c.id_empresa
     AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
-- […]
    WHERE LOWER(BTRIM(rc.ruta)) = LOWER(BTRIM(p_ruta))
      AND (p_id_caja IS NULL OR c.id = p_id_caja)
      AND (p_id_empresa IS NULL OR c.id_empresa = p_id_empresa)
-- […]
  SELECT COALESCE(SUM(COALESCE(op.resultado_comision_banco_salida, 0)), 0)
  FROM public.tb_operacion_proceso op
  -- Efectivizacion: 3 Pendiente / 4 Pagado; no altera estados de Pago Deuda.
  WHERE op.id_estado <> 10
    AND (
      UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) <> 'EFECTIVIZACION'
-- […]
          WHERE c.id = COALESCE(p_id_caja, c.id)
            AND (
              (
-- […]
                  WHERE oc.id_operacion_proceso = op.id
                    AND oc.id_caja = c.id
                    AND oc.id_caja_cierre IS NULL
```

<a id="f-get-tb-operacion-retencion-bandeja-17"></a>

### f_get_tb_operacion_retencion_bandeja — 17

**Fuente:** [backend/backend_implementacion/10.retenciones_scotiabank_banbif.sql:17](../../../backend/backend_implementacion/10.retenciones_scotiabank_banbif.sql#L17). **Objetivo:** Consultar bandejas con clasificación temporal de retención, fuera de horario y ciclo de cuenta.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_tab character varying,
  p_ruta character varying,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_filtro_estado character varying DEFAULT NULL,
  p_codigo_operacion character varying DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_fecha_deposito_desde timestamp with time zone DEFAULT NULL,
  p_fecha_deposito_hasta timestamp with time zone DEFAULT NULL,
  p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL,
  p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa_cierre`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:174](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L174).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_fecha_deposito_desde`, `p_fecha_deposito_hasta`, `p_fecha_caja_cierre_desde`, `p_fecha_caja_cierre_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    CROSS JOIN args a
    WHERE a.ruta IN ('bcp', 'scotiabank', 'banbif', 'safetypay')
      AND (a.tab = 'ELIMINADOS' OR COALESCE(op.id_estado, 0) <> 10)
      AND (
-- […]
                  JOIN public.tb_ruta_operacion_caja rc
                    ON rc.id_empresa = ch.id_empresa
                   AND rc.id_empresa_cuenta_bancaria = ch.id_empresa_cuenta_bancaria
-- […]
                  WHERE (
                    (
                      ch.id_empresa = op.id_empresa_salida
-- […]
                JOIN public.tb_ruta_operacion_caja rc
                  ON rc.id_empresa = ch.id_empresa
                 AND rc.id_empresa_cuenta_bancaria = ch.id_empresa_cuenta_bancaria
-- […]
                WHERE (p_fecha_caja_cierre_desde IS NULL OR ch.fecha_cierre >= p_fecha_caja_cierre_desde)
                  AND (p_fecha_caja_cierre_hasta IS NULL OR ch.fecha_cierre <= p_fecha_caja_cierre_hasta)
                  AND (
-- […]
  CROSS JOIN args a
  WHERE (
      a.tab = 'EFECTIVIZACION'
      AND UPPER(COALESCE(b.tipo_servicio, '')) = 'EFECTIVIZACION'
-- […]
  ORDER BY
    COALESCE(b.fecha_deposito_cliente, b.fecha_registro) ASC,
    b.fecha_registro ASC,
```

<a id="f-get-tb-operacion-bandeja-unificada-270"></a>

### f_get_tb_operacion_bandeja_unificada — 270

**Fuente:** [backend/backend_implementacion/10.retenciones_scotiabank_banbif.sql:270](../../../backend/backend_implementacion/10.retenciones_scotiabank_banbif.sql#L270). **Objetivo:** Consolidar la bandeja bancaria que combina efectivizaciones, derivados y POS; su unidad es el proceso, no el asiento bancario.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_tab character varying,
  p_ruta character varying,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_filtro_estado character varying DEFAULT NULL,
  p_codigo_operacion character varying DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_fecha_deposito_desde timestamp with time zone DEFAULT NULL,
  p_fecha_deposito_hasta timestamp with time zone DEFAULT NULL,
  p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL,
  p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa_cierre`, `tb_operacion_proceso`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:162](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L162); [src/features/reportes/services/reporte-cierre-caja.service.ts:320](../../../src/features/reportes/services/reporte-cierre-caja.service.ts#L320).

**Llamadores SQL:** `f_get_reporte_cierre`.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_fecha_deposito_desde`, `p_fecha_deposito_hasta`, `p_fecha_caja_cierre_desde`, `p_fecha_caja_cierre_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  CROSS JOIN args a
  WHERE
    (
      (
-- […]
            WHERE ch.id = COALESCE(op.id_caja_cierre_salida, op.id_caja_cierre)
              AND (p_fecha_caja_cierre_desde IS NULL OR ch.fecha_cierre >= p_fecha_caja_cierre_desde)
              AND (p_fecha_caja_cierre_hasta IS NULL OR ch.fecha_cierre <= p_fecha_caja_cierre_hasta)
-- […]
  ORDER BY
    COALESCE(op.fecha_deposito_cliente, op.fecha_registro) ASC,
    op.fecha_registro ASC,
```

<a id="f-get-tb-operacion-retencion-bandeja-badges-387"></a>

### f_get_tb_operacion_retencion_bandeja_badges — 387

**Fuente:** [backend/backend_implementacion/10.retenciones_scotiabank_banbif.sql:387](../../../backend/backend_implementacion/10.retenciones_scotiabank_banbif.sql#L387). **Objetivo:** Intención declarada en la fuente: Contar tabs operativos para rutas con retencion, manteniendo retenidos como flujo paralelo al estado comercial.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL,
  p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  tab character varying,
  cantidad integer
)
```

**Tablas/vistas referenciadas:** `tb_caja_operativa_cierre`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:146](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L146).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_fecha_caja_cierre_desde`, `p_fecha_caja_cierre_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    CROSS JOIN args a
    WHERE a.ruta IN ('bcp', 'scotiabank', 'banbif', 'safetypay')
      AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
      AND op.id_estado <> 10
-- […]
                JOIN public.tb_ruta_operacion_caja rc
                  ON rc.id_empresa = ch.id_empresa
                 AND rc.id_empresa_cuenta_bancaria = ch.id_empresa_cuenta_bancaria
-- […]
                WHERE (p_fecha_caja_cierre_desde IS NULL OR ch.fecha_cierre >= p_fecha_caja_cierre_desde)
                  AND (p_fecha_caja_cierre_hasta IS NULL OR ch.fecha_cierre <= p_fecha_caja_cierre_hasta)
                  AND (
-- […]
        WHERE UPPER(COALESCE(tipo_servicio, '')) = 'EFECTIVIZACION'
          AND COALESCE(flag_derivado, false) = false
          AND id_estado = 3
-- […]
        WHERE UPPER(COALESCE(tipo_servicio, '')) = 'PAGO DEUDA'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND (p_id_empresa IS NULL OR id_empresa_salida = p_id_empresa)
-- […]
        WHERE COALESCE(flag_derivado, false) = true
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND (p_id_empresa IS NULL OR id_empresa_salida = p_id_empresa)
-- […]
        WHERE LOWER(COALESCE(ruta_origen, '')) = 'pos'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND (p_id_empresa IS NULL OR COALESCE(id_empresa_salida, id_empresa_ingreso) = p_id_empresa)
-- […]
        WHERE COALESCE(flag_retenido, false) = true
          AND COALESCE(flag_fuera_horario, false) = false
          AND (
```

<a id="f-get-tb-operacion-retencion-empresa-badges-549"></a>

### f_get_tb_operacion_retencion_empresa_badges — 549

**Fuente:** [backend/backend_implementacion/10.retenciones_scotiabank_banbif.sql:549](../../../backend/backend_implementacion/10.retenciones_scotiabank_banbif.sql#L549). **Objetivo:** Intención declarada en la fuente: Distribuir conteos de la bandeja activa por empresa para rutas con retencion. Pago Deuda reutiliza la fila BANCO de f_get_tb_pago_deuda_bandeja para mantener el mismo universo que la bandeja operativa.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL,
  p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  tab character varying,
  id_empresa bigint,
  cantidad integer
)
```

**Tablas/vistas referenciadas:** `tb_caja_operativa_cierre`, `tb_operacion_proceso`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_pago_deuda_bandeja`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:154](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L154).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa_cuenta_bancaria`, `p_fecha_caja_cierre_desde`, `p_fecha_caja_cierre_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    CROSS JOIN args a
    WHERE a.ruta IN ('bcp', 'scotiabank', 'banbif', 'safetypay')
      AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
      AND COALESCE(op.id_estado, 0) <> 10
-- […]
                JOIN public.tb_ruta_operacion_caja rc
                  ON rc.id_empresa = ch.id_empresa
                 AND rc.id_empresa_cuenta_bancaria = ch.id_empresa_cuenta_bancaria
-- […]
                WHERE (p_fecha_caja_cierre_desde IS NULL OR ch.fecha_cierre >= p_fecha_caja_cierre_desde)
                  AND (p_fecha_caja_cierre_hasta IS NULL OR ch.fecha_cierre <= p_fecha_caja_cierre_hasta)
                  AND (
-- […]
      p_fecha_caja_cierre_desde := p_fecha_caja_cierre_desde,
      p_fecha_caja_cierre_hasta := p_fecha_caja_cierre_hasta
    ) AS pago(row_data)
    WHERE COALESCE(NULLIF(pago.row_data ->> 'id_estado', '')::bigint, 0) <> 10
      AND UPPER(BTRIM(COALESCE(pago.row_data ->> 'nombre_estado', ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND COALESCE((pago.row_data ->> 'flag_retenido')::boolean, false) = false
-- […]
    WHERE UPPER(COALESCE(tipo_servicio, '')) = 'EFECTIVIZACION'
      AND COALESCE(flag_derivado, false) = false
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO', 'RECHAZADO')
-- […]
    WHERE COALESCE(flag_derivado, false) = true
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
-- […]
    WHERE LOWER(COALESCE(ruta_origen, '')) = 'pos'
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
-- […]
    WHERE COALESCE(flag_retenido, false) = true
      AND COALESCE(flag_fuera_horario, false) = false
      AND (
-- […]
  GROUP BY empresa_rows.tab, empresa_rows.id_empresa
  HAVING COUNT(*) > 0
  ORDER BY empresa_rows.tab, empresa_rows.id_empresa;

```

<a id="f-get-tb-operacion-asistida-kpi-22"></a>

### f_get_tb_operacion_asistida_kpi — 22

**Fuente:** [backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql:22](../../../backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql#L22). **Objetivo:** Intención declarada en la fuente: Consultar KPIs informativos para rutas asistidas sin caja operativa propia.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL,
  p_id_usuario_solicitud bigint DEFAULT NULL,
  p_id_usuario_consulta bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  ruta character varying,
  comisiones numeric,
  gastos numeric,
  ganancia numeric,
  salidas numeric,
  total_operaciones integer,
  total_pagadas integer
)
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`, `tb_rol`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:166](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L166).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    LEFT JOIN public.tb_rol r ON r.id = u.id_rol
    WHERE u.id = p_id_usuario_consulta
  ), base AS (
    SELECT *
-- […]
    LEFT JOIN consulta c ON true
    WHERE LOWER(COALESCE(p_ruta, '')) IN ('pos', 'linkpago')
      AND LOWER(COALESCE(op.ruta_origen, '')) = LOWER(p_ruta)
      AND (
-- […]
    COALESCE(SUM(
      CASE
        WHEN UPPER(BTRIM(COALESCE(nombre_estado, ''))) = 'PAGADO'
-- […]
    COALESCE(SUM(
      CASE
        WHEN UPPER(BTRIM(COALESCE(nombre_estado, ''))) = 'PAGADO'
-- […]
    COALESCE(SUM(
      CASE
        WHEN UPPER(BTRIM(COALESCE(nombre_estado, ''))) = 'PAGADO'
-- […]
    COALESCE(SUM(
      CASE
        WHEN UPPER(BTRIM(COALESCE(nombre_estado, ''))) = 'PAGADO'
-- […]
    COUNT(*) FILTER (WHERE UPPER(BTRIM(COALESCE(nombre_estado, ''))) = 'PAGADO')::integer AS total_pagadas
  FROM base
  HAVING LOWER(COALESCE(p_ruta, '')) IN ('pos', 'linkpago');

```

<a id="f-get-tb-operacion-asistida-bandeja-138"></a>

### f_get_tb_operacion_asistida_bandeja — 138

**Fuente:** [backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql:138](../../../backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql#L138). **Objetivo:** Listar solicitudes asistidas por ruta, registro, actor, identidad y estado; ámbito ampliado según rol consultado.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL,
  p_nombre_estado character varying DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_codigo_operacion character varying DEFAULT NULL,
  p_id_banco_cliente bigint DEFAULT NULL,
  p_id_usuario_solicitud bigint DEFAULT NULL,
  p_id_usuario_consulta bigint DEFAULT NULL,
  p_numero_tarjeta character varying DEFAULT NULL,
  p_monto_deposito_cliente numeric DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`, `tb_rol`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:170](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L170).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_usuario consulta_usuario ON consulta_usuario.id = p_id_usuario_consulta
  LEFT JOIN public.tb_rol consulta_rol ON consulta_rol.id = consulta_usuario.id_rol
  WHERE LOWER(COALESCE(p_ruta, '')) IN ('pos', 'linkpago')
    AND LOWER(COALESCE(op.ruta_origen, '')) = LOWER(p_ruta)
    AND (
-- […]
  ORDER BY op.fecha_registro DESC, op.id DESC;

```

<a id="f-post-tb-operacion-asistida-270"></a>

### f_post_tb_operacion_asistida — 270

**Fuente:** [backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql:270](../../../backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql#L270). **Objetivo:** Registrar solicitud POS/LinkPago y sus reglas/destino; no representa por sí sola la transferencia pagada.

**Efectos:** escritura directa detectada en `tb_cliente`, `tb_operacion_proceso`; la cadena puede escribir en `tb_cliente`, `tb_operacion_proceso`. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_codigo_servicio bigint,
  p_nombre_codigo_servicio character varying,
  p_tipo_servicio character varying,
  p_id_comunidad bigint,
  p_nombre_comunidad character varying,
  p_dni_cliente character varying,
  p_monto_deposito_cliente numeric,
  p_codigo_operacion_deposito_cliente character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_nombre_estado character varying DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL,
  p_id_usuario_solicitud bigint DEFAULT NULL,
  p_nombre_usuario_solicitud character varying DEFAULT NULL,
  p_id_banco_destino bigint DEFAULT NULL,
  p_id_banco_cliente bigint DEFAULT NULL,
  p_fecha_registro timestamp with time zone DEFAULT NULL,
  p_tipo_documento_cliente bigint DEFAULT NULL,
  p_nombre_cliente character varying DEFAULT NULL,
  p_celular_cliente character varying DEFAULT NULL,
  p_email_cliente character varying DEFAULT NULL,
  p_id_empresa_destino bigint DEFAULT NULL,
  p_fecha_deposito_cliente timestamp with time zone DEFAULT NULL,
  p_numero_tarjeta character varying DEFAULT NULL,
  p_id_empresa_pos bigint DEFAULT NULL,
  p_nombre_empresa_pos character varying DEFAULT NULL,
  p_id_pos bigint DEFAULT NULL,
  p_nombre_pos character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_cliente`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_proceso`, `tb_pos`, `tb_reglas_efectivizacion`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_get_tb_documento_tipo_codigo`, `f_get_tb_operacion_calculo_comision_banco_ingreso`, `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_calculo_comision_servicio`, `f_get_tb_operacion_proceso`, `f_patch_tb_cliente`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:214](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L214).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_fecha_registro`, `p_id_empresa_destino`, `p_fecha_deposito_cliente`, `p_id_empresa_pos`, `p_nombre_empresa_pos`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF v_ruta NOT IN ('pos', 'linkpago') THEN
    RETURN jsonb_build_object('error', 'La ruta asistida no es valida.');
  END IF;
-- […]
  IF v_ruta = 'pos' THEN
    SELECT e.id, e.nombre
    INTO v_id_empresa_pos, v_nombre_empresa_pos
-- […]
    WHERE e.id = p_id_empresa_pos
      AND e.id_estado = 1
    LIMIT 1;
-- […]
    IF v_id_empresa_pos IS NULL THEN
      RETURN jsonb_build_object('error', 'La Empresa POS seleccionada no esta activa.');
    END IF;
-- […]
    WHERE p.id = p_id_pos
      AND p.id_estado = 1
    LIMIT 1;
-- […]
    IF v_id_pos IS NULL THEN
      RETURN jsonb_build_object('error', 'El POS seleccionado no esta activo.');
    END IF;
-- […]
  IF p_numero_tarjeta IS NOT NULL AND p_numero_tarjeta !~ '^[0-9]{4}$' THEN
    RETURN jsonb_build_object('error', 'El numero de tarjeta debe contener exactamente 4 digitos.');
  END IF;
-- […]
  IF v_ruta = 'pos' AND p_id_banco_destino IS NULL THEN
    RETURN jsonb_build_object('error', 'Selecciona el banco destino para la solicitud POS.');
  END IF;
-- […]
    IF LENGTH(p_dni_cliente) = 11 THEN
      v_tipo_documento := public.f_get_tb_documento_tipo_codigo('RUC');
    END IF;
-- […]
  WHERE tipo_documento = v_tipo_documento
    AND numero_documento = p_dni_cliente
  LIMIT 1;
-- […]
  IF v_cliente_id IS NULL AND COALESCE(p_dni_cliente, '') <> '' THEN
    INSERT INTO public.tb_cliente (
      tipo_documento,
      numero_documento,
-- […]
      (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1),
      p_id_usuario
    )
-- […]
  WHERE r.id_codigo_servicio = p_id_codigo_servicio
    AND r.id_comunidad = p_id_comunidad
    AND r.id_estado = (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1)
  LIMIT 1;

  IF v_regla.id IS NULL THEN
    RETURN jsonb_build_object(
      'error', 'No se encontro una regla activa de efectivizacion para el servicio y comunidad seleccionados.'
-- […]
  INSERT INTO public.tb_operacion_proceso (
    id_codigo_servicio,
    nombre_codigo_servicio,
```

<a id="f-post-tb-operacion-asistida-pos-sin-envio-798"></a>

### f_post_tb_operacion_asistida_pos_sin_envio — 798

**Fuente:** [backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql:798](../../../backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql#L798). **Objetivo:** Registrar un POS pagado sin envío de solicitud bancaria, con proveedor/comercio y validación de documento, tarjeta y monto. No equivale al POS solicitado a una cuenta de atención.

**Efectos:** escritura directa detectada en `tb_cliente`, `tb_operacion_proceso`; la cadena puede escribir en `tb_cliente`, `tb_operacion_proceso`. 

**Contrato de entrada exacto:**

```sql
p_id_codigo_servicio bigint,
  p_nombre_codigo_servicio character varying,
  p_tipo_servicio character varying,
  p_id_comunidad bigint,
  p_nombre_comunidad character varying,
  p_dni_cliente character varying,
  p_monto_deposito_cliente numeric,
  p_id_banco_cliente bigint,
  p_codigo_operacion_deposito_cliente character varying DEFAULT NULL,
  p_tipo_documento_cliente bigint DEFAULT NULL,
  p_nombre_cliente character varying DEFAULT NULL,
  p_celular_cliente character varying DEFAULT NULL,
  p_email_cliente character varying DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL,
  p_id_usuario_gestor bigint DEFAULT NULL,
  p_nombre_usuario_gestor character varying DEFAULT NULL,
  p_id_usuario_solicitud bigint DEFAULT NULL,
  p_nombre_usuario_solicitud character varying DEFAULT NULL,
  p_fecha_registro timestamp with time zone DEFAULT NULL,
  p_numero_tarjeta character varying DEFAULT NULL,
  p_id_empresa_pos bigint DEFAULT NULL,
  p_nombre_empresa_pos character varying DEFAULT NULL,
  p_id_pos bigint DEFAULT NULL,
  p_nombre_pos character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_cliente`, `tb_empresa`, `tb_estado`, `tb_operacion_proceso`, `tb_pos`.

**Dependencias invocadas:** `f_get_tb_documento_tipo_codigo`, `f_get_tb_operacion_proceso`, `f_patch_tb_cliente`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:218](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L218).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_registro`, `p_id_empresa_pos`, `p_nombre_empresa_pos`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  v_fecha_registro timestamp with time zone := COALESCE(p_fecha_registro, now());
  v_monto numeric := ROUND(COALESCE(p_monto_deposito_cliente, 0)::numeric, 2);
BEGIN
  IF v_monto <= 0 THEN
    RETURN jsonb_build_object('error', 'El monto debe ser mayor a cero.');
  END IF;
-- […]
  IF p_numero_tarjeta IS NOT NULL AND p_numero_tarjeta !~ '^[0-9]{4}$' THEN
    RETURN jsonb_build_object('error', 'El numero de tarjeta debe contener exactamente 4 digitos.');
  END IF;
-- […]
  WHERE e.id = p_id_empresa_pos
    AND e.id_estado = 1
  LIMIT 1;
-- […]
  IF v_id_empresa_pos IS NULL THEN
    RETURN jsonb_build_object('error', 'La Empresa POS seleccionada no esta activa.');
  END IF;
-- […]
  WHERE p.id = p_id_pos
    AND p.id_estado = 1
  LIMIT 1;
-- […]
  IF v_id_pos IS NULL THEN
    RETURN jsonb_build_object('error', 'El POS seleccionado no esta activo.');
  END IF;
-- […]
  WHERE b.id = p_id_banco_cliente
    AND b.id_estado = 1;

-- […]
      RETURN jsonb_build_object('error', 'Tipo de documento invalido.');
    END IF;
-- […]
    IF v_tipo_documento = 1 AND LENGTH(p_dni_cliente) <> 8 THEN
      RETURN jsonb_build_object('error', 'El DNI debe tener exactamente 8 digitos.');
    END IF;
-- […]
    IF v_tipo_documento = 2 AND LENGTH(p_dni_cliente) <> 9 THEN
      RETURN jsonb_build_object('error', 'El CE debe tener exactamente 9 digitos.');
    END IF;
-- […]
    IF LENGTH(p_dni_cliente) = 11 THEN
      v_tipo_documento := public.f_get_tb_documento_tipo_codigo('RUC');
    END IF;
-- […]
  WHERE tipo_documento = v_tipo_documento
    AND numero_documento = p_dni_cliente
  LIMIT 1;
-- […]
  IF v_cliente_id IS NULL AND COALESCE(p_dni_cliente, '') <> '' THEN
    INSERT INTO public.tb_cliente (
      tipo_documento,
      numero_documento,
-- […]
      (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1),
      p_id_usuario
    )
-- […]
  INSERT INTO public.tb_operacion_proceso (
    id_codigo_servicio,
    nombre_codigo_servicio,
```

<a id="f-patch-tb-operacion-asistida-fecha-deposito-1098"></a>

### f_patch_tb_operacion_asistida_fecha_deposito — 1098

**Fuente:** [backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql:1098](../../../backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql#L1098). **Objetivo:** Intención declarada en la fuente: -- Actualizar solo la fecha de registro de una operacion Link Pago. -- La hora se toma del momento actual en hora de Lima. -- -- Reglas: -- - no recalcula comisiones; -- - no modifica estados, caja ni movimientos; -- - en pendientes respeta el permiso del usuario de la operacion; -- - en pagadas permite la correccion de fecha a cualquier usuario habilitado. -- ============================================================================ DROP FUNCTION IF EXISTS public.f_patch_tb_operacion_asistida_fecha_deposito( bigint, date, bigint );

**Efectos:** escritura directa detectada en `tb_operacion_proceso`; la cadena puede escribir en `tb_operacion_proceso`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_fecha_deposito_cliente date,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`, `tb_rol`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_operacion_proceso`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:226](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L226).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_deposito_cliente`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion no encontrada.');
  END IF;
-- […]
  IF LOWER(COALESCE(v_actual.ruta_origen, '')) NOT IN ('linkpago', 'pos') THEN
    RETURN jsonb_build_object('error', 'La operacion no pertenece a Link Pago o POS.');
  END IF;
-- […]
  IF p_fecha_deposito_cliente IS NULL THEN
    RETURN jsonb_build_object('error', 'La fecha de registro es obligatoria.');
  END IF;
-- […]
    LEFT JOIN public.tb_rol r ON r.id = u.id_rol
    WHERE u.id = p_id_usuario
      AND (
        u.id_rol = 3
-- […]
  UPDATE public.tb_operacion_proceso
  SET fecha_registro = v_fecha_registro
  WHERE id = p_id;

  RETURN (
```

<a id="f-patch-tb-operacion-asistida-1208"></a>

### f_patch_tb_operacion_asistida — 1208

**Fuente:** [backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql:1208](../../../backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql#L1208). **Objetivo:** Editar una operación POS/LinkPago y recalcular condiciones permitidas; en POS pagado impide cambiar monto, banco/destino de transferencia o modo de envío.

**Efectos:** escritura directa detectada en `tb_cliente`, `tb_operacion_proceso`; la cadena puede escribir en `tb_cliente`, `tb_operacion_proceso`. Contiene bloqueo explícito; no tratarla como lectura inocua.

**Contrato de entrada exacto:**

```sql
p_id bigint,
  p_id_banco_cliente bigint DEFAULT NULL,
  p_dni_cliente character varying DEFAULT NULL,
  p_nombre_cliente character varying DEFAULT NULL,
  p_id_comunidad bigint DEFAULT NULL,
  p_nombre_comunidad character varying DEFAULT NULL,
  p_monto_deposito_cliente numeric DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL,
  p_tipo_documento_cliente bigint DEFAULT NULL,
  p_id_banco_destino bigint DEFAULT NULL,
  p_email_cliente character varying DEFAULT NULL,
  p_id_ruta_operacion_caja_destino bigint DEFAULT NULL,
  p_numero_tarjeta character varying DEFAULT NULL,
  p_sin_envio_solicitud boolean DEFAULT NULL,
  p_id_empresa_pos bigint DEFAULT NULL,
  p_nombre_empresa_pos character varying DEFAULT NULL,
  p_id_pos bigint DEFAULT NULL,
  p_nombre_pos character varying DEFAULT NULL,
  p_codigo_operacion_deposito_cliente character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_cliente`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_operacion_proceso`, `tb_pos`, `tb_reglas_efectivizacion`, `tb_rol`, `tb_ruta_operacion_caja`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_documento_tipo_codigo`, `f_get_tb_operacion_calculo_comision_banco_ingreso`, `f_get_tb_operacion_calculo_comision_banco_salida`, `f_get_tb_operacion_calculo_comision_servicio`, `f_get_tb_operacion_proceso`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:222](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L222).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_ruta_operacion_caja_destino`, `p_id_empresa_pos`, `p_nombre_empresa_pos`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_numero_tarjeta IS NOT NULL AND p_numero_tarjeta !~ '^[0-9]{4}$' THEN
    RETURN jsonb_build_object('error', 'El numero de tarjeta debe contener exactamente 4 digitos.');
  END IF;
-- […]
  WHERE id = p_id
  LIMIT 1;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion no encontrada.');
  END IF;
-- […]
    IF p_id_ruta_operacion_caja_destino IS NOT NULL THEN
      RETURN jsonb_build_object('error', 'No se puede modificar el destino de una operacion POS pagada.');
    END IF;
-- […]
  IF LOWER(COALESCE(v_actual.ruta_origen, '')) = 'pos' THEN
    IF p_codigo_operacion_deposito_cliente IS NOT NULL
       AND LENGTH(p_codigo_operacion_deposito_cliente) > 30 THEN
-- […]
      WHERE e.id = p_id_empresa_pos
        AND e.id_estado = 1
      LIMIT 1;
-- […]
      IF v_id_empresa_pos IS NULL THEN
        RETURN jsonb_build_object('error', 'La Empresa POS seleccionada no esta activa.');
      END IF;
-- […]
      WHERE p.id = p_id_pos
        AND p.id_estado = 1
      LIMIT 1;
-- […]
  WHERE r.id_codigo_servicio = v_actual.id_codigo_servicio
    AND r.id_comunidad = p_id_comunidad
    AND r.id_estado = (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1)
  LIMIT 1;

  IF v_regla.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro una regla activa de efectivizacion para el servicio y comunidad.');
  END IF;
-- […]
  IF v_reactivar_solicitud THEN
    SELECT id, nombre
    INTO v_id_estado_solicitado, v_nombre_estado_solicitado
-- […]
    WHERE UPPER(BTRIM(COALESCE(nombre, ''))) IN ('SOLICITADO', 'PENDIENTE')
    ORDER BY CASE WHEN UPPER(BTRIM(COALESCE(nombre, ''))) = 'SOLICITADO' THEN 0 ELSE 1 END
    LIMIT 1;

    IF v_id_estado_solicitado IS NULL THEN
      RETURN jsonb_build_object('error', 'No se encontro el estado Solicitud.');
    END IF;
-- […]
  UPDATE public.tb_operacion_proceso
  SET id_cliente = COALESCE(v_cliente_id, id_cliente),
      dni_cliente = p_dni_cliente,
-- […]
  WHERE id = p_id;

  RETURN (
```

<a id="f-get-tb-recaudacion-cuenta-flag-retenida-131"></a>

### f_get_tb_recaudacion_cuenta_flag_retenida — 131

**Fuente:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:131](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L131). **Objetivo:** Intención declarada en la fuente: Indicar si la cuenta pertenece a una de las combinaciones hardcodeadas de retencion. La firma se conserva para compatibilidad con los consumidores.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa_cuenta_bancaria bigint
```

**Resultado declarado:**

```sql
boolean
```

**Tablas/vistas referenciadas:** `tb_empresa_cuenta_bancaria`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_get_tb_ruta_operacion_caja`.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa_cuenta_bancaria`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_id_empresa_cuenta_bancaria IS NULL THEN
    RETURN false;
  END IF;
-- […]
    WHERE ecb.id = p_id_empresa_cuenta_bancaria
      AND ecb.id_estado = 1
      AND (
```

<a id="f-get-tb-calendario-habil-sumar-202"></a>

### f_get_tb_calendario_habil_sumar — 202

**Fuente:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:202](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L202). **Objetivo:** Sumar días hábiles del calendario administrado, con fallback lunes a viernes.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_fecha_base date,
  p_dias_habiles integer,
  p_ruta character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
date
```

**Tablas/vistas referenciadas:** `tb_calendario_habil`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_base`, `p_ruta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  v_fecha date := p_fecha_base;
  v_restantes integer := GREATEST(COALESCE(p_dias_habiles, 0), 0);
  v_flag_habil boolean;
  v_tipo_dia character varying;
-- […]
  IF p_fecha_base IS NULL THEN
    RETURN NULL;
  END IF;
-- […]
  IF v_restantes = 0 THEN
    RETURN v_fecha;
  END IF;
-- […]
    v_fecha := v_fecha + 1;

    SELECT ch.flag_habil, ch.tipo_dia
-- […]
    WHERE ch.fecha = v_fecha
      AND COALESCE(ch.id_estado, 1) = 1;

```

<a id="f-get-tb-calendario-es-habil-264"></a>

### f_get_tb_calendario_es_habil — 264

**Fuente:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:264](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L264). **Objetivo:** Intención declarada en la fuente: Indicar si una fecha es dia habil usando calendario administrado y fallback lunes-viernes. Reutilizada para efectivizar la base de abono y desplazar cortes de fin de semana/feriado.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_fecha date,
  p_ruta character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
boolean
```

**Tablas/vistas referenciadas:** `tb_calendario_habil`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha`, `p_ruta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_fecha IS NULL THEN
    RETURN false;
  END IF;
-- […]
  WHERE ch.fecha = p_fecha
    AND COALESCE(ch.id_estado, 1) = 1;

```

<a id="f-get-tb-recaudacion-fecha-liberacion-317"></a>

### f_get_tb_recaudacion_fecha_liberacion — 317

**Fuente:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:317](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L317). **Objetivo:** Intención declarada en la fuente: Calcular informacion compatible de corte para las cuentas hardcodeadas.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id_empresa_cuenta_bancaria bigint,
  p_fecha_deposito timestamp with time zone,
  p_ruta character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_empresa_cuenta_bancaria`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_sync_tb_recaudacion_lotes`, `f_run_tb_recaudacion_liberar_retenciones`, `f_patch_tb_recaudacion_confirmar_si_vencida`, `f_get_tb_recaudacion_operacion_info`.

**Dependencia temporal/contextual de entrada:** `p_id_empresa_cuenta_bancaria`, `p_fecha_deposito`, `p_ruta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_id_empresa_cuenta_bancaria IS NULL OR p_fecha_deposito IS NULL THEN
    RETURN jsonb_build_object('error', 'Cuenta y fecha de deposito son requeridas.');
  END IF;
-- […]
  WHERE ecb.id = p_id_empresa_cuenta_bancaria
    AND ecb.id_estado = 1
  LIMIT 1;
-- […]
  v_deposito_local := p_fecha_deposito AT TIME ZONE 'America/Lima';

  IF v_deposito_local::time < v_hora_corte THEN
    v_fecha_corte_local := v_deposito_local::date + v_hora_corte;
  ELSE
-- […]
  v_base_abono := v_fecha_corte_local::date;
  v_fecha_estimada := v_base_abono;
  v_fecha_liberacion := (v_fecha_corte_local AT TIME ZONE 'America/Lima');

  RETURN jsonb_build_object(
```

<a id="f-sync-tb-recaudacion-lotes-412"></a>

### f_sync_tb_recaudacion_lotes — 412

**Fuente:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:412](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L412). **Objetivo:** Intención declarada en la fuente: Agrupar operaciones retenidas abiertas en lotes de corte/abono.

**Efectos:** escritura directa detectada en `tb_recaudacion_lote`, `tb_recaudacion_lote_operacion`; la cadena puede escribir en `tb_recaudacion_lote`, `tb_recaudacion_lote_operacion`. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_caja`, `tb_operacion_proceso`, `tb_recaudacion_lote`, `tb_recaudacion_lote_operacion`, `tb_recaudacion_regla_abono`.

**Dependencias invocadas:** `f_get_tb_recaudacion_fecha_liberacion`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_patch_tb_operacion_proceso_retornar_retencion`, `f_run_tb_recaudacion_liberar_retenciones`, `f_patch_tb_recaudacion_confirmar_si_vencida`, `f_patch_tb_recaudacion_regla_abono`.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa_cuenta_bancaria`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
    JOIN public.tb_recaudacion_regla_abono r
      ON r.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
     AND LOWER(r.ruta) = LOWER(COALESCE(op.ruta_destino, op.ruta_origen))
-- […]
    WHERE COALESCE(op.flag_retenido, false) = true
      AND op.id_caja_cierre IS NULL
      AND op.fecha_deposito_cliente IS NOT NULL
-- […]
    v_info := public.f_get_tb_recaudacion_fecha_liberacion(
      v_op.id_empresa_cuenta_ingreso,
      v_op.fecha_deposito_cliente,
-- […]
    IF v_info ? 'error' THEN
      CONTINUE;
    END IF;
-- […]
    WHERE LOWER(l.ruta) = LOWER(COALESCE(v_op.ruta_destino, v_op.ruta_origen))
      AND l.id_empresa_cuenta_bancaria = v_op.id_empresa_cuenta_ingreso
      AND (
-- […]
    INSERT INTO public.tb_recaudacion_lote (
      ruta,
      id_empresa,
-- […]
    IF v_lote_insertado THEN
      v_creados := v_creados + 1;
    END IF;
-- […]
    INSERT INTO public.tb_recaudacion_lote_operacion (
      id_lote,
      id_operacion_proceso,
-- […]
  WHERE x.id_lote = l.id
    AND (p_ruta IS NULL OR LOWER(l.ruta) = LOWER(p_ruta))
    AND (p_id_empresa_cuenta_bancaria IS NULL OR l.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria);
-- […]
  UPDATE public.tb_recaudacion_lote l
  SET fecha_estimada_abono = COALESCE((
        SELECT (cal.info->>'fecha_estimada_abono')::date
-- […]
        CROSS JOIN LATERAL (
          SELECT public.f_get_tb_recaudacion_fecha_liberacion(
            r.id_empresa_cuenta_bancaria,
-- […]
        WHERE l.id_empresa_cuenta_bancaria = r.id_empresa_cuenta_bancaria
          AND LOWER(l.ruta) = LOWER(r.ruta)
          AND COALESCE(r.id_estado, 1) = 1
-- […]
        CROSS JOIN LATERAL (
          SELECT public.f_get_tb_recaudacion_fecha_liberacion(
            r.id_empresa_cuenta_bancaria,
-- […]
        WHERE l.id_empresa_cuenta_bancaria = r.id_empresa_cuenta_bancaria
          AND LOWER(l.ruta) = LOWER(r.ruta)
          AND COALESCE(r.id_estado, 1) = 1
-- […]
  WHERE l.fecha_abono_real IS NULL
    AND (p_ruta IS NULL OR LOWER(l.ruta) = LOWER(p_ruta))
    AND (p_id_empresa_cuenta_bancaria IS NULL OR l.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
-- […]
      WHERE l.id_empresa_cuenta_bancaria = r.id_empresa_cuenta_bancaria
        AND LOWER(l.ruta) = LOWER(r.ruta)
        AND COALESCE(r.id_estado, 1) = 1
```

<a id="f-run-tb-recaudacion-liberar-retenciones-623"></a>

### f_run_tb_recaudacion_liberar_retenciones — 623

**Fuente:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:623](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L623). **Objetivo:** Intención declarada en la fuente: Mantener una respuesta segura sin liberar retenciones. La funcion se conserva para compatibilidad con los jobs existentes.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; la cadena puede escribir en `tb_operacion_proceso`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`, `tb_recaudacion_lote`, `tb_recaudacion_lote_operacion`. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying DEFAULT NULL,
  p_id_usuario bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`, `tb_recaudacion_regla_abono`, `tb_usuario`.

**Dependencias invocadas:** `f_get_tb_recaudacion_fecha_liberacion`, `f_patch_tb_operacion_proceso_confirmar_retencion`, `f_sync_tb_recaudacion_lotes`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:361](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L361).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa_cuenta_bancaria`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_id_usuario IS NOT NULL THEN
    SELECT COALESCE(u.nombre, 'Sistema')
    INTO v_usuario
-- […]
    WHERE u.id = p_id_usuario
    LIMIT 1;
  END IF;
-- […]
    JOIN public.tb_recaudacion_regla_abono r
      ON r.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
     AND LOWER(r.ruta) = LOWER(COALESCE(op.ruta_destino, op.ruta_origen))
-- […]
    WHERE COALESCE(op.flag_retenido, false) = true
      AND op.id_caja_cierre IS NULL
      AND COALESCE(r.flag_liberacion_automatica, false) = true
-- […]
    v_info := public.f_get_tb_recaudacion_fecha_liberacion(
      v_op.id_empresa_cuenta_ingreso,
      v_op.fecha_deposito_cliente,
-- […]
    IF v_info ? 'error' OR COALESCE((v_info->>'liberable')::boolean, false) = false THEN
      v_omitidas := v_omitidas + 1;
      CONTINUE;
-- […]
    IF v_result ? 'error' THEN
      v_errores := v_errores + 1;
      v_detalle := v_detalle || jsonb_build_object('id_operacion', v_op.id, 'estado', 'ERROR', 'motivo', v_result->>'error');
```

<a id="f-patch-tb-recaudacion-confirmar-si-vencida-713"></a>

### f_patch_tb_recaudacion_confirmar_si_vencida — 713

**Fuente:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:713](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L713). **Objetivo:** Intención declarada en la fuente: Conservar la compatibilidad de la carga tardia sin liberar retenciones.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; la cadena puede escribir en `tb_operacion_proceso`, `tb_caja_operativa`, `tb_operacion_caja`, `tb_ruta_operacion_kpi`, `tb_recaudacion_lote`, `tb_recaudacion_lote_operacion`. 

**Contrato de entrada exacto:**

```sql
p_id_operacion_proceso bigint,
  p_id_usuario bigint DEFAULT NULL,
  p_nombre_usuario character varying DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`.

**Dependencias invocadas:** `f_get_tb_recaudacion_fecha_liberacion`, `f_patch_tb_operacion_proceso_confirmar_retencion`, `f_sync_tb_recaudacion_lotes`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_post_tb_operacion_proceso`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  WHERE id = p_id_operacion_proceso;

  IF v_op.id IS NULL OR COALESCE(v_op.flag_retenido, false) = false THEN
    RETURN jsonb_build_object('confirmado', false);
  END IF;
-- […]
  v_info := public.f_get_tb_recaudacion_fecha_liberacion(
    v_op.id_empresa_cuenta_ingreso,
    v_op.fecha_deposito_cliente,
-- […]
  IF v_info ? 'error' THEN
    RETURN jsonb_build_object('confirmado', false, 'motivo', v_info->>'error');
  END IF;
-- […]
  IF COALESCE((v_info->>'liberable')::boolean, false) = false THEN
    RETURN jsonb_build_object('confirmado', false);
  END IF;
-- […]
  IF v_result ? 'error' THEN
    RETURN jsonb_build_object('confirmado', false, 'motivo', v_result->>'error');
  END IF;
```

<a id="f-get-tb-recaudacion-regla-abono-778"></a>

### f_get_tb_recaudacion_regla_abono — 778

**Fuente:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:778](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L778). **Objetivo:** Intención declarada en la fuente: Listar reglas de abono para configuracion operativa.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_estado`, `tb_recaudacion_regla_abono`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:353](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L353).

**Llamadores SQL:** `f_patch_tb_recaudacion_regla_abono`.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa_cuenta_bancaria`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_empresa e ON e.id = r.id_empresa
  LEFT JOIN public.tb_empresa_cuenta_bancaria cb ON cb.id = r.id_empresa_cuenta_bancaria
  LEFT JOIN public.tb_banco b ON b.id = cb.id_banco
  LEFT JOIN public.tb_estado es ON es.id = r.id_estado
  WHERE (p_ruta IS NULL OR LOWER(r.ruta) = LOWER(p_ruta))
    AND (p_id_empresa_cuenta_bancaria IS NULL OR r.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
    AND (p_id_estado IS NULL OR r.id_estado = p_id_estado)
  ORDER BY r.ruta, e.nombre, b.nombre;

```

<a id="f-patch-tb-recaudacion-regla-abono-809"></a>

### f_patch_tb_recaudacion_regla_abono — 809

**Fuente:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:809](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L809). **Objetivo:** Intención declarada en la fuente: Crear o actualizar regla de abono por ruta/cuenta.

**Efectos:** escritura directa detectada en `tb_recaudacion_regla_abono`; la cadena puede escribir en `tb_recaudacion_regla_abono`, `tb_recaudacion_lote`, `tb_recaudacion_lote_operacion`. 

**Contrato de entrada exacto:**

```sql
p_ruta character varying,
  p_id_empresa bigint,
  p_id_empresa_cuenta_bancaria bigint,
  p_hora_corte time without time zone,
  p_dias_habiles_abono integer,
  p_hora_liberacion time without time zone DEFAULT '00:00',
  p_base_calculo_abono character varying DEFAULT 'DEPOSITO',
  p_flag_liberacion_automatica boolean DEFAULT false,
  p_id_estado bigint DEFAULT 1,
  p_id_usuario bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_recaudacion_regla_abono`.

**Dependencias invocadas:** `f_get_tb_recaudacion_regla_abono`, `f_sync_tb_recaudacion_lotes`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:357](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L357).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_hora_corte`, `p_hora_liberacion`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_ruta IS NULL OR BTRIM(p_ruta) = '' THEN
    RETURN jsonb_build_object('error', 'La ruta es requerida.');
  END IF;
-- […]
  IF p_id_empresa IS NULL OR p_id_empresa_cuenta_bancaria IS NULL THEN
    RETURN jsonb_build_object('error', 'La empresa y cuenta son requeridas.');
  END IF;
-- […]
  IF p_hora_corte IS NULL OR p_hora_liberacion IS NULL THEN
    RETURN jsonb_build_object('error', 'La hora de corte y la hora de liberacion son obligatorias.');
  END IF;
-- […]
  IF p_dias_habiles_abono IS NULL OR p_dias_habiles_abono < 0 THEN
    RETURN jsonb_build_object('error', 'Los dias habiles de abono deben ser cero o mayores.');
  END IF;
-- […]
  IF v_base_calculo = '' THEN
    RETURN jsonb_build_object('error', 'La base de calculo del abono es obligatoria.');
  END IF;
-- […]
  IF v_base_calculo NOT IN ('DEPOSITO', 'CORTE') THEN
    RETURN jsonb_build_object('error', 'base_calculo_abono debe ser DEPOSITO o CORTE.');
  END IF;
-- […]
  IF COALESCE(p_id_estado, 0) NOT IN (1, 2) THEN
    RETURN jsonb_build_object('error', 'El estado de la regla no es valido.');
  END IF;
-- […]
  INSERT INTO public.tb_recaudacion_regla_abono (
    ruta,
    id_empresa,
```

<a id="f-get-tb-recaudacion-operacion-info-917"></a>

### f_get_tb_recaudacion_operacion_info — 917

**Fuente:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:917](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L917). **Objetivo:** Intención declarada en la fuente: Consultar informacion de corte/abono para operaciones retenidas visibles.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_ids_operacion bigint[],
  p_ruta character varying,
  p_id_empresa_cuenta_bancaria bigint
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_operacion_proceso`, `tb_recaudacion_lote`, `tb_recaudacion_lote_operacion`.

**Dependencias invocadas:** `f_get_tb_recaudacion_fecha_liberacion`.

**Consumidor declarado:** [src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts:365](../../../src/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service.ts#L365).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_ruta`, `p_id_empresa_cuenta_bancaria`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  IF p_ids_operacion IS NULL OR array_length(p_ids_operacion, 1) IS NULL THEN
    RETURN;
  END IF;
-- […]
  IF array_length(p_ids_operacion, 1) > 200 THEN
    RAISE EXCEPTION 'Solo se pueden consultar hasta 200 operaciones por llamada.';
  END IF;
-- […]
  IF p_ruta IS NULL OR p_id_empresa_cuenta_bancaria IS NULL THEN
    RAISE EXCEPTION 'Ruta y cuenta son requeridas.';
  END IF;
-- […]
  LEFT JOIN public.tb_recaudacion_lote_operacion rlo ON rlo.id_operacion_proceso = op.id
  LEFT JOIN public.tb_recaudacion_lote rl ON rl.id = rlo.id_lote
  CROSS JOIN LATERAL (
    SELECT public.f_get_tb_recaudacion_fecha_liberacion(
      op.id_empresa_cuenta_ingreso,
-- […]
  WHERE op.id = ANY(p_ids_operacion)
    AND LOWER(COALESCE(op.ruta_destino, op.ruta_origen)) = LOWER(p_ruta)
    AND op.id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria
-- […]
  ORDER BY op.id DESC;
END;

```

<a id="f-job-cerrar-cajas-operativas-2230-978"></a>

### f_job_cerrar_cajas_operativas_2230 — 978

**Fuente:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:978](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L978). **Objetivo:** Intención declarada en la fuente: Ejecutar el cierre nocturno de las cajas operativas configuradas para el job diario de las 22:30 en America/Lima. El cron usa 03:30 UTC porque pg_cron opera por defecto en UTC y Peru no aplica horario de verano. Las cajas se obtienen dinamicamente desde la configuracion activa de rutas, empresas y cuentas bancarias.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; la cadena puede escribir en `tb_caja_operativa_cierre`, `tb_operacion_caja`, `tb_operacion_proceso`, `tb_caja_operativa`, `tb_ruta_operacion_kpi`. 

**Contrato de entrada exacto:**

```sql
-- Sin parámetros
```

**Resultado declarado:**

```sql
jsonb
```

**Tablas/vistas referenciadas:** `tb_caja_operativa`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** `f_post_tb_caja_operativa_cierre`.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
      JOIN public.tb_empresa e
        ON e.id = c.id_empresa
       AND e.id_estado = 1
      JOIN public.tb_empresa_cuenta_bancaria ecb
        ON ecb.id = c.id_empresa_cuenta_bancaria
       AND ecb.id_empresa = c.id_empresa
-- […]
      JOIN public.tb_ruta_operacion_caja rc
        ON rc.id_empresa = c.id_empresa
       AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
-- […]
      WHERE c.id_estado = 1
        AND LOWER(BTRIM(rc.ruta)) IN (
          'bcp',
-- […]
    ORDER BY id_caja
  LOOP
    IF NOT EXISTS (
-- […]
      WHERE c.id = v_item.id_caja
        AND c.id_empresa = v_item.id_empresa
        AND c.id_estado = 1
-- […]
    IF v_cierre ? 'error' THEN
      v_errores := v_errores + 1;
      v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
-- […]
    IF COALESCE((v_cierre->>'idempotente')::boolean, false) THEN
      v_idempotentes := v_idempotentes + 1;
    END IF;
```

<a id="f-get-tb-reporte-cierre-caja-fechas-8"></a>

### f_get_tb_reporte_cierre_caja_fechas — 8

**Fuente:** [backend/backend_implementacion/14.reportes_cierre_caja.sql:8](../../../backend/backend_implementacion/14.reportes_cierre_caja.sql#L8). **Objetivo:** Enumerar días Lima con cierres elegibles para el selector de Reportes.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
-- Sin parámetros
```

**Resultado declarado:**

```sql
TABLE (
  fecha_cierre date
)
```

**Tablas/vistas referenciadas:** `tb_caja_operativa_cierre`, `tb_empresa`, `tb_empresa_cuenta_bancaria`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/reportes/services/reporte-cierre-caja.service.ts:444](../../../src/features/reportes/services/reporte-cierre-caja.service.ts#L444).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  JOIN public.tb_empresa e
    ON e.id = ch.id_empresa
   AND e.id_estado = 1
  JOIN public.tb_empresa_cuenta_bancaria ecb
    ON ecb.id = ch.id_empresa_cuenta_bancaria
   AND ecb.id_estado = 1
  WHERE ch.fecha_cierre IS NOT NULL
  ORDER BY fecha_cierre DESC;

```

<a id="f-get-tb-reporte-cierre-caja-bandeja-32"></a>

### f_get_tb_reporte_cierre_caja_bandeja — 32

**Fuente:** [backend/backend_implementacion/14.reportes_cierre_caja.sql:32](../../../backend/backend_implementacion/14.reportes_cierre_caja.sql#L32). **Objetivo:** Listar empresa/cuenta/caja y cierres del día seleccionado; puede devolver varios cierres en un mismo día.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id_empresa bigint DEFAULT NULL,
  p_id_empresa_cuenta_bancaria bigint DEFAULT NULL,
  p_fecha_cierre date DEFAULT NULL
```

**Resultado declarado:**

```sql
TABLE (
  id bigint,
  id_empresa bigint,
  nombre_empresa character varying,
  id_empresa_cuenta_bancaria bigint,
  id_banco bigint,
  nombre_banco character varying,
  ruta character varying,
  id_caja bigint,
  id_caja_cierre bigint,
  fecha_cierre timestamp with time zone,
  tiene_cierre boolean
)
```

**Tablas/vistas referenciadas:** `tb_banco`, `tb_caja_operativa`, `tb_caja_operativa_cierre`, `tb_empresa`, `tb_empresa_cuenta_bancaria`, `tb_ruta_operacion_caja`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** [src/features/reportes/services/reporte-cierre-caja.service.ts:448](../../../src/features/reportes/services/reporte-cierre-caja.service.ts#L448).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_id_empresa`, `p_id_empresa_cuenta_bancaria`, `p_fecha_cierre`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  JOIN public.tb_empresa e
    ON e.id = ecb.id_empresa
   AND e.id_estado = 1
  JOIN public.tb_banco b
    ON b.id = ecb.id_banco
  LEFT JOIN LATERAL (
    SELECT rc.ruta
    FROM public.tb_ruta_operacion_caja rc
    WHERE rc.id_empresa = ecb.id_empresa
      AND rc.id_empresa_cuenta_bancaria = ecb.id
    ORDER BY rc.id DESC
    LIMIT 1
  ) ruta ON true
  LEFT JOIN LATERAL (
    SELECT c.id
    FROM public.tb_caja_operativa c
    WHERE c.id_empresa = ecb.id_empresa
      AND c.id_empresa_cuenta_bancaria = ecb.id
      AND c.id_estado = 1
    ORDER BY c.id DESC
    LIMIT 1
  ) caja ON true
  LEFT JOIN LATERAL (
    SELECT ch.id, ch.id_caja, ch.fecha_cierre
    FROM public.tb_caja_operativa_cierre ch
    WHERE ch.id_empresa = ecb.id_empresa
      AND ch.id_empresa_cuenta_bancaria = ecb.id
      AND p_fecha_cierre IS NOT NULL
-- […]
    ORDER BY ch.fecha_cierre DESC, ch.id DESC
  ) cierre ON true
  WHERE ecb.id_estado = 1
    AND (p_id_empresa IS NULL OR ecb.id_empresa = p_id_empresa)
    AND (p_id_empresa_cuenta_bancaria IS NULL OR ecb.id = p_id_empresa_cuenta_bancaria)
  ORDER BY e.nombre, b.nombre, ecb.id;

```

<a id="f-private-sistema-es-admin-actual-4"></a>

### f_private_sistema_es_admin_actual — 4

**Fuente:** [backend/backend_implementacion/51.seguridad_catalogos_usuario_admin.sql:4](../../../backend/backend_implementacion/51.seguridad_catalogos_usuario_admin.sql#L4). **Objetivo:** Validar service_role o usuario activo vinculado a auth.uid con rol administrador/superadmin; helper de autorización del catálogo.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
-- Sin parámetros
```

**Resultado declarado:**

```sql
boolean
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_usuario`.

**Dependencias invocadas:** Ninguna función f_/fn_ detectada.

**Consumidor declarado:** Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta.

**Llamadores SQL:** `f_get_tb_usuario`.

**Dependencia temporal/contextual de entrada:** No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
      JOIN public.tb_estado e ON e.id = u.id_estado
      WHERE u.auth_user_id = auth.uid()
        AND upper(btrim(e.nombre)) = 'ACTIVO'
        AND (u.id_rol = 1 OR coalesce(u.flag_super_admin, false))
```

<a id="f-get-tb-usuario-24"></a>

### f_get_tb_usuario — 24

**Fuente:** [backend/backend_implementacion/51.seguridad_catalogos_usuario_admin.sql:24](../../../backend/backend_implementacion/51.seguridad_catalogos_usuario_admin.sql#L24). **Objetivo:** Consultar usuarios y datos relacionados con filtros del contrato; hay más de una definición/sobrecarga en el material alcanzado y debe comprobarse la aplicada.

**Efectos:** sin INSERT/UPDATE/DELETE directos detectados por el rastreo; sin escrituras transitivas detectadas dentro de las definiciones alcanzadas. 

**Contrato de entrada exacto:**

```sql
p_id bigint DEFAULT NULL,
  p_username character varying DEFAULT NULL,
  p_password character varying DEFAULT NULL,
  p_email character varying DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_flag_super_admin boolean DEFAULT NULL,
  p_id_rol bigint DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_fecha_registro_desde timestamp with time zone DEFAULT NULL,
  p_fecha_registro_hasta timestamp with time zone DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL
```

**Resultado declarado:**

```sql
SETOF jsonb
```

**Tablas/vistas referenciadas:** `tb_estado`, `tb_rol`, `tb_sucursal`, `tb_usuario`.

**Dependencias invocadas:** `f_private_sistema_es_admin_actual`.

**Consumidor declarado:** [src/services/usuario.service.ts:22](../../../src/services/usuario.service.ts#L22).

**Llamadores SQL:** Sin llamador alcanzado; puede ser entrada RPC/job.

**Dependencia temporal/contextual de entrada:** `p_fecha_registro_desde`, `p_fecha_registro_hasta`. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.

**Relaciones, filtros, guardas y cálculos — extracto literal:**

```sql
-- […]
  LEFT JOIN public.tb_rol r ON r.id = t.id_rol
  LEFT JOIN public.tb_estado e ON e.id = t.id_estado
  LEFT JOIN public.tb_sucursal s ON s.id = t.id_sucursal
  WHERE (public.f_private_sistema_es_admin_actual()
         OR auth.role() = 'service_role'
         OR t.auth_user_id = auth.uid()
-- […]
  ORDER BY t.id;

```

## Fuentes y límites del inventario

- [backend/backend_implementacion/01.core_catalogos_permisos.sql](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql)
- [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql)
- [backend/backend_implementacion/03.operacion_proceso_y_excel.sql](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql)
- [backend/backend_implementacion/04.pago_deuda.sql](../../../backend/backend_implementacion/04.pago_deuda.sql)
- [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql)
- [backend/backend_implementacion/10.retenciones_scotiabank_banbif.sql](../../../backend/backend_implementacion/10.retenciones_scotiabank_banbif.sql)
- [backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql](../../../backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql)
- [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql)
- [backend/backend_implementacion/13.dashboard_metricas_bancarias.sql](../../../backend/backend_implementacion/13.dashboard_metricas_bancarias.sql)
- [backend/backend_implementacion/13.seguimientos.sql](../../../backend/backend_implementacion/13.seguimientos.sql)
- [backend/backend_implementacion/14.reportes_cierre_caja.sql](../../../backend/backend_implementacion/14.reportes_cierre_caja.sql)
- [backend/backend_implementacion/15.dashboard_metricas_servicios_operativos.sql](../../../backend/backend_implementacion/15.dashboard_metricas_servicios_operativos.sql)
- [backend/backend_implementacion/36.recordatorios_operaciones_pendientes.sql](../../../backend/backend_implementacion/36.recordatorios_operaciones_pendientes.sql)
- [backend/backend_implementacion/51.seguridad_catalogos_usuario_admin.sql](../../../backend/backend_implementacion/51.seguridad_catalogos_usuario_admin.sql)

No faltan definiciones para los nombres alcanzados en este corte; esto no prueba que toda función existente en Supabase esté versionada. No se ejecutó ninguna RPC, DROP, ALTER, job ni script de instalación. Las funciones f_sync_tb_ruta_operacion_kpi_operacion incluyen sobrecargas: la versión de dos argumentos delega en la de tres, no es un no-op. El instalador real y el catálogo remoto deben resolver qué cuerpo/ACL están vigentes.
