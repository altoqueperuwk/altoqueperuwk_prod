# Modelo de Datos Operativo — Fuentes Actuales

Corte Markdown:12/11/2026. Revisión estática de las fuentes locales, sin DB/RPC/DOM ni instalación. La carpeta conserva el nombre de su corte original.

## Grano y relaciones funcionales

| Entidad | Grano | Relación funcional |
| --- | --- | --- |
| tb_operacion_proceso | Proceso o etapa comercial | Padre/match, rutas, cliente, estado y fuentes de ingreso/salida. |
| tb_operacion_caja | Movimiento financiero interno | Proceso/caja/cierre/origen; no prueba transferencia bancaria externa. |
| tb_caja_operativa | Caja viva por contexto de empresa/cuenta | Saldo y ciclo actual; recurso concurrente compartido. |
| tb_caja_operativa_cierre | Snapshot histórico | Conserva saldos/KPI/vínculos por cierre; no sustituir por lectura viva. |
| tb_ruta_operacion_caja | Habilitación de cuenta/ruta | Alimenta la selección operativa; no equivale a movimiento. |
| tb_ruta_operacion_kpi | Resumen/metadatos de ruta | Convive con lectores V2; no borrar por migración parcial. |
| tb_cliente | Maestro compartido por identidad documental | Registro/contacto/comunidad; no es colaborador ni premio laboral. |
| tb_empresa_cuenta_bancaria y reglas | Configuración comercial | Banco/cuenta, comisiones, mínimos y contexto; no reemplaza reglas hardcodeadas actuales. |
| Recaudación/lotes y retornos | Agrupación y distribución del dominio | Conservar cantidades/vínculos; no duplicar por varias vistas. |

Una referencia por ID o un JOIN no demuestra que exista una FOREIGN KEY. Consultar DDL/evolución en su archivo y comprobar la base instalada si la tarea lo requiere.

## Declaraciones localizadas en SQL operativo01–15

Se listan ubicaciones textuales de CREATE TABLE, incluidas tablas espejo. No se infieren columnas ni restricciones desde el nombre.

| Tabla | Fuente de creación candidata |
| --- | --- |
| tb_asignacion_caja_operativa | [05.ruta_operacion_y_cajas.sql:3103](../../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| tb_banco | [02.core_clientes_servicios_empresas_reglas.sql:808](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_banco_his | [02.core_clientes_servicios_empresas_reglas.sql:835](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_caja_operativa | [05.ruta_operacion_y_cajas.sql:2514](../../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| tb_caja_operativa_cierre | [05.ruta_operacion_y_cajas.sql:3128](../../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| tb_calendario_habil | [12.recaudacion_cortes_abonos.sql:9](../../backend_implementacion/12.recaudacion_cortes_abonos.sql) |
| tb_categoria_operacion_caja | [05.ruta_operacion_y_cajas.sql:5170](../../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| tb_cliente | [02.core_clientes_servicios_empresas_reglas.sql:13](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_cliente_his | [02.core_clientes_servicios_empresas_reglas.sql:145](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_codigo_servicio | [02.core_clientes_servicios_empresas_reglas.sql:646](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_codigo_servicio_his | [02.core_clientes_servicios_empresas_reglas.sql:656](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_comunidad | [01.core_catalogos_permisos.sql:534](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_comunidad_his | [01.core_catalogos_permisos.sql:543](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_empresa | [02.core_clientes_servicios_empresas_reglas.sql:1025](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_empresa_cuenta_bancaria | [02.core_clientes_servicios_empresas_reglas.sql:1227](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_empresa_cuenta_bancaria_his | [02.core_clientes_servicios_empresas_reglas.sql:1280](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_empresa_his | [02.core_clientes_servicios_empresas_reglas.sql:1061](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_estado | [01.core_catalogos_permisos.sql:74](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_estado_his | [01.core_catalogos_permisos.sql:82](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_operacion_caja | [05.ruta_operacion_y_cajas.sql:5305](../../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| tb_operacion_carga_excel | [03.operacion_proceso_y_excel.sql:16](../../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| tb_operacion_proceso | [03.operacion_proceso_y_excel.sql:74](../../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| tb_operacion_proceso_eliminada | [03.operacion_proceso_y_excel.sql:848](../../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| tb_pago_deuda_empresa_comision | [04.pago_deuda.sql:11](../../backend_implementacion/04.pago_deuda.sql) |
| tb_pago_deuda_match_distribucion | [04.pago_deuda.sql:29](../../backend_implementacion/04.pago_deuda.sql) |
| tb_permiso_menu | [01.core_catalogos_permisos.sql:1254](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_permiso_menu_his | [01.core_catalogos_permisos.sql:1267](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_permiso_usuario | [01.core_catalogos_permisos.sql:1464](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_permiso_usuario_his | [01.core_catalogos_permisos.sql:1475](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_pos | [02.core_clientes_servicios_empresas_reglas.sql:1852](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_pos_his | [02.core_clientes_servicios_empresas_reglas.sql:1864](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_recaudacion_lote | [12.recaudacion_cortes_abonos.sql:163](../../backend_implementacion/12.recaudacion_cortes_abonos.sql) |
| tb_recaudacion_lote_operacion | [12.recaudacion_cortes_abonos.sql:185](../../backend_implementacion/12.recaudacion_cortes_abonos.sql) |
| tb_recaudacion_regla_abono | [12.recaudacion_cortes_abonos.sql:19](../../backend_implementacion/12.recaudacion_cortes_abonos.sql) |
| tb_reglas_efectivizacion | [06.scripts_insert_functions.sql:575](../../backend_implementacion/06.scripts_insert_functions.sql) |
| tb_reglas_efectivizacion_his | [02.core_clientes_servicios_empresas_reglas.sql:1586](../../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| tb_rol | [01.core_catalogos_permisos.sql:211](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_rol_his | [01.core_catalogos_permisos.sql:220](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_ruta_operacion_caja | [05.ruta_operacion_y_cajas.sql:12](../../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| tb_ruta_operacion_kpi | [05.ruta_operacion_y_cajas.sql:550](../../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| tb_sucursal | [01.core_catalogos_permisos.sql:359](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_sucursal_his | [01.core_catalogos_permisos.sql:371](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_usuario | [01.core_catalogos_permisos.sql:685](../../backend_implementacion/01.core_catalogos_permisos.sql) |
| tb_usuario_his | [01.core_catalogos_permisos.sql:699](../../backend_implementacion/01.core_catalogos_permisos.sql) |

Compensaciones usa su propio modelo/evolución17–19 y tablas posteriores, con conceptos/eventos/liquidación. No convertir tb_usuario en una ficha de sueldo ni replicar el maestro cliente. Ver [Compensaciones vigente](../compensaciones-estado-vigente.md).
