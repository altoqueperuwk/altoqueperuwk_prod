# 07 · Fase 0: resultados

Corte: 22/11/2026. Solo lectura sobre la base de **desarrollo**, con la guarda de entorno del proyecto, en transacción `READ ONLY` con ROLLBACK. No se escribió nada y no se tocó producción. Evidencia completa en [evidencia/fase0-dependencias.md](evidencia/fase0-dependencias.md).

## Hallazgo principal: el motor de bonos es el motor de liquidación

`f_private_compensacion_liquidacion_simular` tiene **1,022 líneas** y mezcla sueldo, jornada/asistencia, bonos y penalidades. Lo llaman 7 funciones, entre ellas `f_private_compensacion_mis_bonos_datos` (Dashboard y Mis Bonos), `f_private_compensacion_seguimiento_consultar` y `_procesar` (el seguimiento automático) y `f_post_tb_compensacion_liquidacion_calcular`.

Consecuencia: **no se puede borrar la liquidación sin reemplazar antes ese motor**. La Fase 1 crece: además de la pantalla Bonos del mes, hay que extraer de la simulación solo la parte de bonos, comisiones y penalidades en una función nueva (por ejemplo `f_private_compensacion_bonos_mes_calcular`) y hacer que Dashboard, Mis Bonos y el seguimiento automático la usen.

## Números

| Qué | Cantidad |
| --- | ---: |
| Funciones `f_*` en la base | 670 |
| Funciones que leen tablas retiradas | 106 |
| Se retiran completas (solo sirven a lo retirado) | 59 (+17 de nombre retirado que no leen esas tablas) = 76 |
| **Se quedan pero hay que reescribirlas** | 43 |
| A revisar caso por caso (vouchers de Pagos) | 4 |
| Vistas que dependen de lo retirado | 0 |

Funciones que se quedan y se reescriben, entre otras: `f_private_compensacion_mis_bonos_datos`, `f_get_compensacion_pagos_control`, `f_private_compensacion_meta_area_calcular`, `f_private_compensacion_{atc,facturacion,pagos,jefatura,marketing}_descuento_incidente`, `f_private_compensacion_pancake_abierto`, `f_post_compensacion_mes_adjudicar`, `f_get_compensacion_expediente`, `f_get_compensacion_colaborador_mes_admin`, `f_post_compensacion_referido_revertir`, `f_patch_compensacion_calificacion_administrar`, `f_get_tb_compensacion_periodo`.

La mayoría usa la liquidación solo para una pregunta: "¿este evento ya fue liquidado, así que no se puede editar?". Esa guarda se sustituye por "¿el reporte del mes está confirmado?". Es un cambio pequeño y repetible.

## Datos en desarrollo

| Tabla | Filas | Nota |
| --- | ---: | --- |
| `tb_asistencia_jornada` / `_marcacion` / `_carga` | 113 / 132 / 2 | Datos de prueba que se pierden |
| `tb_compensacion_jornada` | 4 | |
| `tb_compensacion_cuenta_pago` | 7 | Cuentas de depósito de prueba |
| `tb_compensacion_liquidacion*`, `cierre*`, `pago`, `aprobacion`, `ajuste` | 0 | Vacías: no hay nada que perder |
| `tb_compensacion_seguimiento_invalidacion` | 4,530 | Cola del seguimiento automático, que hoy dispara la simulación |

## Dependencias que atan lo que se queda

- `tb_compensacion_asignacion.id_jornada`: clave foránea a `tb_compensacion_jornada`. **13 asignaciones** tienen valor; hay que quitar la columna.
- `tb_compensacion_exportacion` tiene clave foránea a `tb_compensacion_cierre`; la columna se reemplaza por el reporte del mes.
- `tb_compensacion_colaborador_importe.sueldo_mensual` y `.bono_puntualidad`: se quitan columnas.
- Los descuentos del "cuadro" (Jefe, Pagos) y Tolerancia Cero hoy se registran como filas de `tb_compensacion_ajuste` (`f_private_compensacion_{pagos,jefatura}_cuadro` y `f_private_compensacion_atc_fraude_digital`). La tabla nueva de descuentos del mes los reemplaza, lo que confirma el diseño del documento 05.

## Menús y catálogo

- `tb_permiso_menu` tiene 30 rutas de Compensaciones. Se retiran: `/compensaciones/asistencia`, `/liquidaciones`, `/cierres`, `/otros-bonos/bono_puntualidad`, `/otros-bonos/liderazgo_subordinado`. Se agrega `/compensaciones/bonos-mes`. Los alias `mal-flujo-safetypay`, `conversacion-al-aire` y `error-registro-codigo` son redirecciones antiguas (pregunta 3 abajo).
- Conceptos que salen del catálogo y sus reglas: `SUELDO_BASE` (8), `BONO_HORAS_EXTRA` (7), `BONO_PUNTUALIDAD` (7), `PENALIDAD_TARDANZA` (6), `BONO_LIDERAZGO` (1): **29 reglas**. `BONO_OPERACION_EXTRA` es de Facturación y **se queda**.
- Tipos de evento que salen: `BONO_PUNTUALIDAD`, `LIDERAZGO_SUBORDINADO`.
- Penalidades que se mantienen y pasan a descontarse desde Bonos del mes: `JEFE_ERROR_CUADRO`, `PAG_*_ERROR_CUADRO` (4 cargos de Pagos) y `ATC_FRAUDE_DIGITAL`.

## No se pudo comprobar

- **Producción:** no tengo acceso ni lo debo usar. El preflight de solo lectura lo hace quien administra producción (consulta abajo).
- **Estado de los periodos:** la consulta falló por un nombre de columna; no afecta al plan y se resuelve al diseñar la Fase 1.
- **Las 4 funciones de vouchers de Pagos** (`f_post_compensacion_pagos_voucher`, `_revisar`, `f_private_compensacion_pagos_fuentes`, `f_private_compensacion_pagos_periodo_editable`): leen `tb_compensacion_pago`. Hay que ver si esa tabla guarda el pago del sueldo o también el voucher de Control de Pagos.

## Cambios al plan por estos resultados

1. **Fase 1 se parte en dos:** 1A extraer el motor de bonos y penalidades; 1B crear Bonos del mes sobre ese motor.
2. **La guarda "liquidado" se reemplaza por "reporte confirmado"** en 43 funciones.
3. **El seguimiento automático** se mantiene, pero su cola recalcula con el motor nuevo.
4. El riesgo 1 del documento 06 pasa de probable a **confirmado**.

## Consulta para producción (solo lectura)

Para quien administre el proyecto de producción, que me pase el resultado:

```sql
select count(*) filter (where table_name like 'tb\_compensacion%') as tablas_compensacion,
       count(*) filter (where table_name like 'tb\_asistencia%') as tablas_asistencia
from information_schema.tables where table_schema = 'public';
```
