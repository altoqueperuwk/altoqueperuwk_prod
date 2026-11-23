# 05 · Pantalla Bonos del mes por colaborador

Es la única pieza nueva. Reemplaza Sueldos y Cierre Mensual: ya no se paga un sueldo, se **confirma un reporte de bonos y penalidades** que el administrador cruza con la asistencia del legacy.

## Qué resuelve

| Necesidad | Cómo |
| --- | --- |
| Ver todo lo que acumuló un trabajador en el mes | Tabla por colaborador con bonos, comisiones, penalidades y total |
| Error en cuadro de comisiones (30/60/90%) | El administrador aplica un bloque de % sobre los bonos acumulados |
| Tolerancia Cero Digital (100%) | El administrador aplica el descuento total |
| Puntualidad de Colaborador del mes, Uniforme e Indisciplina | El administrador confirma la condición mirando la asistencia del legacy |
| Entregar el resultado al legacy | Reporte confirmado y exportable |

## Quién la usa

Solo **Administración**. Los demás perfiles ven su propio resultado en Dashboard y Mis Bonos y Penalidades, que muestran el descuento ya aplicado.

## Flujo

1. El administrador elige el **periodo** (mes) y opcionalmente sede o perfil.
2. Ve la lista de colaboradores con: bonos y comisiones del mes, penalidades, descuentos aplicados y total a reportar.
3. Abre un colaborador y ve el detalle por concepto, con enlace a su registro de origen (operación, evidencia, incidencia).
4. Aplica un **descuento**: bloque 30%, 60%, 90% o total (100%), con el concepto origen (Error en cuadro de comisiones o Tolerancia Cero Digital) y un motivo obligatorio.
5. Marca la **condición de puntualidad** de los conceptos que la piden (Colaborador del mes, Uniforme, Indisciplina), con una nota.
6. **Confirma el reporte** del periodo. Desde ese momento queda fijo y se exporta.

## Reglas propuestas (por validar con las preguntas abiertas del [documento 01](01-alcance-y-decisiones.md))

- El % se calcula sobre el total de **bonos y comisiones** del colaborador en el periodo. Las penalidades fijas no entran en la base.
- El descuento total (100%) prevalece sobre los bloques; no se acumulan.
- Un colaborador tiene como máximo un descuento por bloque y concepto origen en el periodo; corregir exige anular y registrar otro, con historial.
- Un reporte confirmado no se edita. Reabrirlo lo hace solo el administrador, con motivo y registro de auditoría.
- Todo cambio queda en historial (`_his`) con usuario y fecha.

## Datos nuevos

| Tabla | Campos principales |
| --- | --- |
| `tb_compensacion_descuento_mes` | `id`, `id_periodo`, `id_colaborador`, `id_concepto_origen`, `tipo` (`BLOQUE_30`, `BLOQUE_60`, `BLOQUE_90`, `TOTAL`), `porcentaje`, `importe_base`, `importe_descuento`, `motivo`, `estado` (`ACTIVO`, `ANULADO`), auditoría |
| `tb_compensacion_condicion_mes` | `id`, `id_periodo`, `id_colaborador`, `codigo_condicion` (`PUNTUALIDAD`), `cumple`, `nota`, auditoría |
| `tb_compensacion_reporte_mes` | `id`, `id_periodo`, `estado` (`BORRADOR`, `CONFIRMADO`), `confirmado_por`, `confirmado_en`, `hash_contenido`, `reabierto_por`, `motivo_reapertura` |
| `*_his` de las tres | Historial, siguiendo el patrón del proyecto |

El detalle de nombres y tipos se fija al escribir el SQL (siguiente número libre: 152+), siguiendo el patrón CRUD del proyecto y la regla de `AGENTS.md` de poner `ALTER TABLE` debajo de la creación de la tabla.

## Funciones nuevas

| Función | Tipo | Uso |
| --- | --- | --- |
| `f_get_compensacion_bonos_mes` | Lectura | Lista paginada por colaborador, con totales y filtros |
| `f_get_compensacion_bonos_mes_detalle` | Lectura | Detalle por concepto de un colaborador |
| `f_set_compensacion_descuento_mes` | Escritura | Aplica un descuento (bloque o total) |
| `f_set_compensacion_descuento_mes_anular` | Escritura | Anula un descuento |
| `f_set_compensacion_condicion_mes` | Escritura | Marca la condición de puntualidad |
| `f_set_compensacion_reporte_mes_confirmar` | Escritura | Confirma y fija el reporte |
| `f_set_compensacion_reporte_mes_reabrir` | Escritura | Reabre con motivo |
| `f_get_compensacion_reporte_mes_exportar` | Lectura | Datos del reporte confirmado |

Todas validan que quien llama sea Administración desde el servidor; el frontend no es la barrera. Conservan contexto/ACL como el resto.

## Cómo se integra con lo existente

- Los importes salen del **motor actual** de bonos y penalidades. Antes de construir se confirma que ese motor no dependa de las tablas de liquidación (riesgo 1 del [documento 03](03-base-de-datos-plan.md)); si depende, se separa primero.
- Dashboard y Mis Bonos restan el descuento activo del colaborador para que el resultado propio coincida con el reporte.
- El concepto `JEFE_ERROR_CUADRO` deja de apuntar a *Cierres* y apunta a esta pantalla. Los cinco cargos con Error en cuadro de comisiones y Tolerancia Cero Digital usan la misma opción.

## Frontend

`src/features/compensaciones/bonos-mes/` con la página, la tabla de colaboradores, el panel de detalle, el diálogo de descuento y el servicio. Ruta `/compensaciones/bonos-mes`, grupo *Gestión de Bonos*. Respeta las reglas del proyecto: React Aria con prefijo `Aria`, archivos en kebab-case, colores semánticos de tokens, `Button` y componentes base de Untitled UI, y la identidad visual vigente de Compensaciones.

## Pruebas

- SQL con ROLLBACK: descuento por bloque, total, anulación, prevalencia del total, reporte confirmado inmutable, reapertura con motivo, perfil no administrador rechazado, anónimo denegado.
- Paridad: el total de la pantalla coincide con la suma de Dashboard de ese colaborador, antes y después del descuento.
- Frontend: pruebas de componentes de la tabla, el diálogo y los estados vacío, cargando y error; recorrido en el navegador con un administrador.
