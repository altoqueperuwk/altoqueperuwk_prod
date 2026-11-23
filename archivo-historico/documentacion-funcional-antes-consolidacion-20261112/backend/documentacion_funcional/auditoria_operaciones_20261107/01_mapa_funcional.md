# 1. Mapa funcional de Operaciones

## Entradas y navegación verificadas

`src/main.tsx` monta BancariaPage para BCP, BBVA, Scotiabank, BanBif, Interbank y
SafetyPay; AsistidaPage para POS y Link Pago; PagoDeudaPage para las rutas
`/operaciones/deuda`, `/operaciones/pago-deuda` y `/operaciones/pagodeuda`.
No debe asumirse que `/operaciones/` sea una página agregada de todas las tablas.
El cierre vigente se monta con ReporteCierreCajaOperationalPage en
`/reportes/cierre-caja`; existe otra página de nombre similar que no es ese entrypoint.

## Tablas bancarias

Responsables: `bancaria/pages/bancaria-page.tsx`,
`bancaria/components/bancaria-operational-tabs.tsx`,
`bancaria/hooks/use-bancaria-bandeja.ts`, bajo
`src/features/operaciones/efectivizacion/`.

| Tab real / etiqueta | Fuente y finalidad | Inclusión y transformaciones | Acciones relacionadas |
|---|---|---|---|
| Unificado / Efectivización TC | f_get_tb_operacion_bandeja_unificada; centraliza efectivización, derivados y POS | p_tab UNIFICADO, ruta, empresa, cuenta, DNI, código, depósito y/o fecha de cierre; filtros visuales locales adicionales | Pagar, derivar, reiniciar, directo, eliminar; edición de documento/comunidad/facturación/comisiones y match según tipo y elegibilidad |
| Pago Deuda / Pago Deuda TC | f_get_tb_pago_deuda_bandeja; filas bancarias de la familia de deuda | empresa/cuenta de salida, ruta y fechas de cierre; filtro visual distingue pasos de la deuda | Transferir, derivar, reiniciar y acciones individuales de la fila; devolución se relaciona con la efectivización |
| Movimientos | f_get_tb_operacion_caja; entradas y salidas de caja | caja activa o empresa; fecha de cierre cuando corresponde; mergeMovimientos y filtro por origen | Registro manual ingreso/salida, contraparte/transferencia; eliminación manual condicionada |
| Eliminados | consultas de operación con id_estado 10 | eliminación lógica; mantiene identificadores y respaldo; no confundir con pendiente por el color del pill | Inspección y restauración donde el componente la habilita |
| Efectivizacion | vista separada del flujo bancario | servicio EFECTIVIZACION, destino de ruta, flag_derivado false; fechas de depósito | Acciones de efectivización condicionadas por estado/cierre |
| Derivados | operaciones trasladadas | flag_derivado true; origen y destino pueden representar el mismo proceso económico | Atender/devolver derivación según la fila; no sumar enviado y atendido como dos depósitos independientes |
| POS | solicitudes originadas en POS y destinadas al banco | ruta_origen pos, ruta_destino bancaria; empresa/cuenta de salida | Gestión bancaria de solicitud; distinta de la pantalla originadora POS |
| Retenidos | f_get_tb_operacion_retencion_bandeja | flag retenido, ruta, cuenta de ingreso, fecha de depósito; enriquecimiento con f_get_tb_recaudacion_operacion_info | Clasificación, confirmación/retorno y liberación según reglas y permisos |

El hook selecciona entre consulta unificada, movimientos, deuda, retención y
consulta genérica. No todas las vistas ejecutan la misma RPC. Los parámetros
exactos y SELECT se encuentran en el inventario y sus definiciones enlazadas.

Las cuatro pestañas principales son Unificado, Pago Deuda, Movimientos y
Eliminados. El componente también ofrece vistas secundarias y filtros de flujo:
Todos, Efectivizacion, Derivados Atendidos, Derivados Enviados y POS. No confundir
un filtro del unificado con una pestaña o una tabla persistida nueva.

Retenidos depende de ruta/cuentas; SafetyPay usa una selección propia de tabs;
una billetera digital activa puede ocultarlos. `visibleTabs` permite al reporte
reutilizar el componente con un subconjunto. El código define disponibilidad,
no asegura que todos los tabs estén simultáneamente visibles en toda sesión.

## POS y Link Pago

`asistida/pages/asistida-page.tsx` y
`asistida/components/asistida-operational-board.tsx`: consulta
f_get_tb_operacion_asistida_bandeja, KPI f_get_tb_operacion_asistida_kpi.
La consulta usa p_ruta, fechas de registro y usuario de consulta; los permisos
varían por perfil. Filtros Todos, Solicitado y Pagados; búsqueda por documento,
código, tarjeta, monto y entidad. POS añade empresa y terminal.

Guardar crea solicitud mediante f_post_tb_operacion_asistida; POS sin envío usa
f_post_tb_operacion_asistida_pos_sin_envio. Editar y cambiar fecha tienen RPC
específicas. Eliminar usa f_patch_tb_operacion_proceso_eliminar. POS pagado se
habilita para administrador/jefe de tienda; el servidor exige sesión, actor
activo y no permite cierres ni reversión sin saldo. El popup identifica la fila.
El texto de irreversibilidad de la UI no prueba ausencia de mecanismo técnico:
existe f_patch_tb_operacion_proceso_restaurar y snapshot de eliminación.

Una solicitud con estado Solicitado puede verse como Pendiente en una bandeja
bancaria. El filtro contempla esa traducción; auditar por ID de operación y estado
real, nunca por el texto del pill o por igualdad de importes solamente.

## Pago Deuda global

`pago-deuda/pages/pago-deuda-page.tsx`, `components/pago-deuda-board.tsx`,
`services/pago-deuda.service.ts`. f_get_tb_pago_deuda recupera familias para el
solicitante/usuario de consulta y fechas desde/hasta; f_get_tb_pago_deuda_kpi
recupera indicadores. La visibilidad contempla administrador, jefe y sucursal;
requiere revisar autorización de servidor, no deducirla de botones ocultos.

La tabla representa solicitud, transferencia, devolución y cobro de comisión;
los filtros globales reales son Todos, Pendiente Transferencia, Pendiente
Devolución y Pendiente Comisión (`pago-deuda-board.tsx`). Estos representan
etapas visuales: Procesado/Pagado pueden interpretarse como Transferido y un
match confirmado como Devuelto. No son necesariamente nuevos IDs de tb_estado.
sus pasos no son cuatro ingresos. Permite registrar, modificar empresa/cuenta
de comisión, comisión especial/extra, código, derivar, transferir, match simple o
múltiple, directo, cobrar, finalizar/reiniciar y eliminar bajo sus guardas.

El match múltiple distribuye una devolución entre deudas. `pd_match_multiple`
produce el pill Conciliado y los montos por deuda deben sumar el retorno, sin
duplicar el ingreso bancario. El estado final de cada familia no es la identidad
del movimiento de banco: se conservan IDs y relación de distribución.

## Presentación, consultas y exclusiones

Las rutas bancarias recuperan empresas/cuentas activas con
f_get_tb_ruta_operacion_caja. Cambiar empresa/cuenta modifica el contexto de la
tabla, KPI y registro. La virtualización limita filas montadas, no representa
necesariamente paginación de servidor. El conteo visible no certifica el total
de movimientos bancarios ni su conciliación.

Revisión de fuentes complementarias: `bancaria-bandeja-data.ts`,
`bancaria-estado-label.ts`, `use-bancaria-tab-badges.ts`,
`use-virtual-table-rows.ts`, `rpc-payloads.ts`, `date.ts`, `money.ts`.
El listado exacto de llamadas, consumidores y SQL está en el documento 2.
