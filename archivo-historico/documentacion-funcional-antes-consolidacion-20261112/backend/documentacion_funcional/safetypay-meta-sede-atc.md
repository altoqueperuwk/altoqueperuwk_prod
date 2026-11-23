# Meta de Area = SafetyPay (ATC)

La ruta `/compensaciones/otros-bonos/meta_sede_safetypay` usa `SafetyPayMetaPage` para ATC. La sede se resuelve en PostgreSQL desde la asignacion del colaborador al cierre del mes, nunca desde un id enviado por el navegador. No se exponen totales globales ni otras sedes.

## Paridad visual y fuentes

Se contrasto el DOM visible de `https://registros-atk.vercel.app/`: meta por sede; codigos visibles; riesgo; sede en detalle; umbral 80%; formulario; bancos/codigos por monto; ranking; tabla Cliente, Codigo cliente, Tarjeta, Banco, Codigo, Monto, Operacion, Colaborador, Fecha, Acciones.

- El avance economico reutiliza `f_private_compensacion_meta_evaluar`: operaciones pagadas, deduplicadas, mes de pago y sede del creador. No se modifica esta formula.
- Ledger, distribuciones y ranking: operaciones raiz SafetyPay del mes de deposito, atribuidas a la sede de su creador en esa fecha. Incluyen pendientes. Se diferencian de monto pagado para no anticipar bonos.
- Los indicadores y distribuciones representan la sede y mes completos. Los filtros de busqueda, banco, codigo, riesgo y fechas Desde/Hasta afectan tabla y exportacion. Los limites de fecha son inclusivos, opcionales y se evaluan en America/Lima sobre la fecha de deposito (registro como respaldo), dentro del mes seleccionado. Se rechazan rangos invertidos. Cambiar el mes o pulsar Limpiar reinicia las fechas. La tabla muestra el total filtrado.
- Riesgo implementado y explicitado en pantalla: repeticion de codigo cliente para el mismo banco en la sede y mes. Es una alerta, no una anulación ni un descuento. El legacy con cero riesgos no mostro una regla adicional verificable en DOM; no se afirma equivalencia de algoritmos ocultos.
- Codigo cliente historico ausente: `Sin registrar` / guion; no se deduce del numero de operacion. El indicador informa cuantos registros carecen de ese dato.
- El formulario permanece en Meta de Area. Crea una sola operacion pendiente de ruta `safetypay` mediante la RPC existente de 48; Interbank incluye esa ruta en su pestaña SafetyPay. No se conceden permisos bancarios al ATC, no se paga ni se duplica una operacion.
- Ultimos cuatro digitos: columna existente `tb_operacion_proceso.numero_tarjeta`. Codigo cliente y banco declarado: metadata `operacion_snapshot.safetypay` del vinculo ya existente `tb_compensacion_atencion`. No se agrega tabla ni columna.
- La tabla muestra estado, codigo con pill y monto destacado; permite exportacion Excel del conjunto filtrado paginado en servidor. El ATC puede editar o eliminar recuperablemente solo operaciones propias PENDIENTES, sin derivados, pagos ni cierres asociados. No se habilitan auditorias ni bono de jefe al ATC.
- Los tres resúmenes usan el Pie chart example de Untitled UI, con Recharts, `ChartLegendContent`, `ChartTooltipContent`, colores semánticos y leyendas desplazables.
- Campos con anchos proporcionales: operación 24ch, documento 12rem, código cliente/comunidad 8rem, tarjeta/monto 9rem, banco 7rem y fecha 11rem; se distribuyen en filas responsivas.
- El monto debe ser positivo, menor a S/ 100,000.00 y tener hasta dos decimales. Se valida en cliente y RPC, incluida la RPC anterior de registro para evitar bypass.
- La edición reutiliza `f_patch_tb_operacion_proceso_base`, recalcula en servidor, valida duplicados y conserva ID, creador e historial. La eliminación reutiliza `f_patch_tb_operacion_proceso_eliminar`; no borra físicamente la operación ni libera permanentemente su atención. La restauración administrativa conserva el vínculo original.

## Instalacion y pruebas

Aplicar solo `f_post_compensacion_safetypay_operacion` actualizado de 48, después 53 y 54. Revocan acceso anónimo y ejecución directa de helpers; RPC autenticadas validan rol, permiso, propietario y estado bajo bloqueo de fila. No se cambian las funciones core de Operaciones, las reglas de pago ni el cálculo de metas.

La actualizacion de filtros en 53 elimina la firma anterior de siete argumentos de `f_get_compensacion_atc_safetypay_panel` y la reemplaza por nueve, agregando `p_desde` y `p_hasta` opcionales. Reaplica los permisos y recarga el esquema PostgREST. No hay cambios de tablas.

`node refactorizacion_compensaciones/scripts/safetypay-panel-development.cjs`: instala transaccionalmente, valida y revierte. `--apply-development` conserva solo funciones nuevas despues de revertir los fixtures. El helper de conexion exige `DATABASE_ENVIRONMENT=development`. Incluye aislamiento de dos sedes, registro unico operativo, metadata, riesgo, permisos de ejecucion, sesion, paginacion e integridad de funciones previas.

Aplicado exclusivamente en desarrollo el 25/10/2026. Produccion no modificada. Las pruebas revierten registros, permisos temporales y datos de clientes de prueba.
