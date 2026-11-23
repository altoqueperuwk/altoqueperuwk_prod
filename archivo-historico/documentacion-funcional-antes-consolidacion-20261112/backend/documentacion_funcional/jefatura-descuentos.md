# Descuentos monetarios de Jefatura

Nuevo SQL65, cambios en `f_post_tb_compensacion_incidencia_resolver` de SQL29 e integración en el simulador SQL30. Se conserva la configuración de SQL17. Las pruebas PostgreSQL de `jefatura-development.cjs` verifican estos cálculos con fixtures revertidos y permiten instalar únicamente funciones/permisos en desarrollo. No se publican matrices ni se modifica producción.

## Contratos para main

```sql
public.f_private_compensacion_jefatura_descuento_incidente(p_id_evento bigint)
RETURNS numeric

public.f_private_compensacion_jefatura_cuadro(
  p_id_periodo bigint, p_colaborador bigint, p_base_comisiones numeric
) RETURNS SETOF jsonb
```

Ambos helpers son privados, `STABLE SECURITY DEFINER`, con `search_path=pg_catalog,public` y sin EXECUTE para PUBLIC, anon ni authenticated. SQL65 depende de las tablas de SQL17/18/19 y de `f_private_compensacion_incidencia_penalidad_registrada` de SQL29. Instalar los helpers antes de invocar el resolver actualizado o el simulador que los utiliza. No crea tablas ni altera estructuras.

El helper cronológico se invoca en el resolver y, por integración de main, en el importe y tarifa de las líneas de uniforme/indisciplina de SQL30. El resolver mantiene la misma firma pública y retorna el importe realmente congelado. El resto de penalidades conserva su monto registrado y la recompensa del reportante conserva su comportamiento previo.

## Uniforme e indisciplina

El importe sale de la penalidad registrada por evento: SQL17 configura JEFE_UNIFORME en S/20 por día y JEFE_INDISCIPLINA en S/15 por hecho. SQL65 no fija esas tarifas. El primer hecho confirmado queda APROBADO con importe cero y hace perder el bono mensual; no se aprueba ningún hecho automáticamente ni se elimina la revisión humana, el descargo o la prohibición de autorresolver.

Los antecedentes pertenecen al mismo responsable y mes, tienen estado APROBADO/LIQUIDADO y código JEFE_UNIFORME/JEFE_INDISCIPLINA. Se excluye el propio ID. El orden reproducible es `(fecha_evento,id)`, independiente de cuándo se aprobó. El ID desempata hechos con el mismo instante. Los pendientes, rechazados y hechos posteriores no habilitan un cobro anterior.

También habilita descuento una tardanza estrictamente mayor a cinco minutos en una fecha de Lima anterior al hecho y del mismo mes. La jornada debe estar consolidada desde una carga CONFIRMADA o ser manual sin carga; se excluyen estados PENDIENTE, DATOS_INCONSISTENTES y SIN_MARCACION. La tardanza del mismo día no se presume anterior porque esta regla usa fecha, no hora. No depende del campo acumulado `minutos_tardanza` ni de una tardanza futura.

En uniforme sólo la primera ocurrencia cronológica confirmada de cada persona/día puede cobrar. Un duplicado del día vale cero incluso si usa otra versión de penalidad. Si el primer hecho que retira el bono es uniforme, los demás uniformes de ese día también valen cero; los días siguientes pueden cobrar. Indisciplina cobra por hecho posterior, incluso el mismo día, después de perder el bono.

Ejemplo de aprobación fuera de orden: se aprueba el uniforme del día 5 sin antecedentes y se congela cero. Después se aprueba el del día 3 y también se congela cero. Al simular con ambos confirmados, el helper devuelve día 3 = cero y día 5 = tarifa registrada. SQL30 debe usar ese resultado en preliquidación y conservar el snapshot de decisión original para auditoría. SQL65 nunca actualiza eventos, snapshots ni liquidaciones oficiales. Los importes ya liquidados permanecen congelados; corregirlos requiere el flujo existente de ajustes, no reescribir el historial.

El candidato puede estar PENDIENTE, APROBADO o LIQUIDADO; otros estados devuelven cero. Un ID inexistente, código ajeno o periodo de imputación distinto del mes del hecho produce excepción para evitar uso incorrecto del helper.

## Concurrencia del resolver

Antes de consultar duplicados o calcular el importe se toman dos advisory locks transaccionales, en orden fijo: tipo de penalidad y después persona/mes. El primero serializa la evidencia compartida del mismo tipo incluso entre responsables diferentes; el segundo coordina uniforme e indisciplina de una persona aunque cambien el tipo o versión. Se mantiene además el bloqueo de fila y la validación de alcance originales.

La comprobación de referencias duplicadas sigue rechazando evidencia ya confirmada del mismo tipo. Los uniformes independientes del mismo día pueden aprobarse como hechos, pero el cálculo cronológico sólo asigna dinero a una ocurrencia. La serialización presupone que todas las aprobaciones pasan por este resolver y el aislamiento READ COMMITTED habitual; escrituras directas y lectores con snapshots anteriores requieren coordinación externa. El lock por tipo puede provocar espera entre aprobaciones no relacionadas del mismo tipo; se elige esa amplitud para cubrir el contrato existente de referencias.

## Error en cuadro: una escala mensual

El resolver exige administrador (`id_rol=1` o superadministrador) y comentario no vacío para aprobar JEFE_ERROR_CUADRO. Confirma el hecho con importe cero, dejando `revision_admin_confirmada` e identidad del revisor en el snapshot. `requiere_ajuste_manual=true` de SQL17 se respeta como revisión administrativa explícita: no se cambia la matriz ni se crean ajustes automáticamente.

El helper cuenta exclusivamente hechos confirmados APROBADO/LIQUIDADO del responsable y mes, con fecha real dentro del mes de Lima, y revisión administrativa acreditada. Para históricos acepta una revisión APROBADO/DECISION_SEDE vinculada a un administrador; si no hay marcador congelado, esa comprobación depende del rol actual del revisor. Sin ninguna evidencia administrativa el hecho no integra la escala. Un administrador que dejó de serlo necesita evidencia histórica adicional; no se presume su autorización.

Se selecciona como evento representativo el último `(fecha_evento,id)`. Su configuración congelada al aprobar prevalece sobre la registrada; para históricos sin snapshot se usa la penalidad registrada y finalmente el catálogo, conforme al helper existente. Si hubo distintas versiones dentro del mes, la configuración del último hecho confirmado gobierna la única escala sobre el conteo mensual completo. No se suman porcentajes por evento ni se prorratean versiones.

El porcentaje proviene de `configuracion_penalidad.tramos` con `errores_desde`, `errores_hasta` opcional y `porcentaje`. SQL17 configura 30/60/90%; cambiar sólo un fixture a 42% debe producir 42% sin editar SQL65. La base es la suma de INGRESO/COMISION proporcionada por SQL30 después de construir `detalles_base`. Se normaliza una base nula/negativa a cero, se redondea el importe bruto a dos decimales y se exige exactamente un tramo válido entre 0 y 100. Una configuración ausente, hueco o solapamiento bloquea el cálculo con excepción.

La salida es cero o una línea por persona/mes, con clave `JEFE_CUADRO:YYYY-MM-01:persona`, `cantidad` igual al conteo confirmado, `base_calculo` igual a comisiones, `tarifa` igual al porcentaje e `id_evento` representativo. Incluye `datos_origen.id_penalidad_tipo` para la clasificación de SQL59, además de conteo, base, porcentaje, bruto, ajustes identificados y configuración aplicada. El código del concepto sigue siendo el concepto real del catálogo; el código de penalidad permanece en los snapshots.

## Deduplicación de ajustes manuales

Sólo se resta un ajuste del mismo periodo/persona/concepto, naturaleza DESCUENTO y estado APROBADO, porque SQL30 sólo incorpora ajustes APROBADO. Los APLICADO no se restan: una preliquidación que no los incorpora no debe disminuirse por ellos. Los estados PENDIENTE, RECHAZADO y ANULADO tampoco se restan.

Además debe existir al menos una identificación explícita:

- Objeto de `evidencia` con `id_penalidad_tipo` numérico exacto de la configuración aplicada.
- Objeto de `evidencia` con `codigo_penalidad=JEFE_ERROR_CUADRO` e `id_plan_version` numérico exacto.
- Detalle de origen del mismo concepto con ese ID en `datos_origen_snapshot`, o código de penalidad y versión exactos en `regla_snapshot`.
- Motivo completo, sensible a mayúsculas tras quitar espacios exteriores: `JEFE_ERROR_CUADRO`, `JEFE_ERROR_CUADRO:<id_penalidad_tipo>` o la clave mensual completa.

No se busca por subcadenas ni se identifica cuadro por el concepto genérico compartido. Un motivo como «Corrección de JEFE_ERROR_CUADRO» no es un marcador exacto y no se resta. Un objeto JSON con IDs como cadenas tampoco satisface los marcadores numéricos de evidencia.

El residual automático es `max(bruto - suma_manual_identificada, 0)`. Ejemplo: base 1000, dos errores y 60% producen bruto 600; ajuste APROBADO explícito de 100 deja una línea automática de 500, más la línea manual existente de 100. Un ajuste genérico de 100 deja el automático en 600. Un APLICADO explícito de 100 también deja 600, porque SQL30 no lo agrega. Si lo manual alcanza o supera el bruto no se emite línea automática; no se revierte un exceso aprobado.

Limitación cuantificada: el posible cobro duplicado no detectado equivale al importe de los ajustes APROBADO de cuadro sin identificador explícito, hasta el bruto automático que permanezca. Los ajustes de una versión distinta no se deduplican por coincidencia de concepto. Si hay 100 de cuadro no identificados y bruto 600, se pueden sumar 700; requiere revisión administrativa y etiquetado, no conjetura. No existe una columna estructurada de penalidad/configuración en ajustes y no se añade una en esta entrega. Si hay sobreajuste explícito, el exceso sigue en las líneas manuales y necesita revisión; no se emite línea negativa para compensarlo.

## Integración y verificación

Main controla SQL30: invoca el helper cronológico para uniforme/indisciplina, conserva snapshot original y excluye JEFE_ERROR_CUADRO de la antigua línea por incidencia. Después de `detalles_base` añade el helper mensual con la suma de comisiones de ingreso, evitando recursión y doble cargo. La consulta de LIQUIDADO usa exclusivamente detalles oficiales congelados. No se derivan sanciones solidarias de hechos ATC: todo descuento propio requiere una incidencia explícita con responsable auditado.

Pruebas locales de fuente y especificación:

```powershell
node --test backend/backend_pruebas/jefatura-descuentos.test.mjs
```

El test de hash normaliza sólo CRLF y comprueba que las otras funciones y permisos de SQL29 permanecen idénticos a lo recibido. Las pruebas de modelo expresan el contrato temporal y porcentual; no sustituyen la ejecución del SQL. La compilación y las fixtures reales en rollback quedan a cargo del harness de main, que anunció su integración. Esta entrega no afirma haber ejecutado SQL ni haber comprobado concurrencia contra PostgreSQL.

Casos que debe cubrir el harness sobre funciones reales: posterior aprobado primero/anterior después; exclusión de self; primer uniforme y primer indisciplinado; cruce uniforme/indisciplina; duplicado uniforme por día, incluidos cambios de versión; empate por instante/ID; pendiente/rechazado y otra persona/mes; tardanza confirmada mayor a cinco anterior y fronteras de cinco minutos, mismo día y fecha posterior; conteos cuadro 1/2/3/4 con APROBADO/LIQUIDADO; ausencia de revisión admin; configuración 42%, hueco y solapamiento; una sola línea con evento representativo y `id_penalidad_tipo`; ajustes explícitos parciales/totales, genéricos, de otra versión y APLICADO; regresión de montos ATC y premio al reportante. En dos sesiones, comprobar referencias iguales y uniformes concurrentes para la misma persona/día. Con una liquidación oficial existente, comprobar que el recálculo de preliquidación no modifica sus detalles.

Los generadores DROP finales de esta entrega enumeran únicamente los dos helpers en SQL65 y el resolver en SQL29. Los inventarios previos de otras entregas en SQL29 se conservan. Son consultas que generan sentencias, sin ejecutar DROP. No se añadieron ALTER TABLE ni DROP COLUMN.
