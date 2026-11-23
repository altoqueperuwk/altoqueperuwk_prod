// Documentación estática. No conecta a Supabase ni ejecuta SQL.
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const inv = JSON.parse(fs.readFileSync('outputs/auditoria-operaciones-20261119/survey.json', 'utf8'));
const dir = 'backend/documentacion_funcional/auditoria_operaciones_20261119';
fs.mkdirSync(dir, { recursive: true });
const files = [...new Set([...inv.frontFiles, ...inv.serviceFiles, ...inv.sqlFiles, 'src/main.tsx', 'src/lib/rpc-lock-retry.ts'])];
const hashes = Object.fromEntries(files.map(f => [f, crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex')]));
const link = (f, line) => `[${f}${line ? ':' + line : ''}](../../../${f}${line ? '#L' + line : ''})`;
const src = suffix => {
  const f = files.find(f => f.endsWith(suffix));
  if (!f) throw new Error('Referencia inexistente: ' + suffix);
  return link(f);
};
const defs = inv.defs;
// Evitar falsos objetivos de escritura: FOR UPDATE, DO UPDATE SET y LOOP.
for (const d of defs) d.writes = d.writes.filter(t => /^tb_/i.test(t));
// v_* también es el prefijo de variables PL/pgSQL; sólo conservar vistas declaradas.
const knownViews = new Set(inv.sqlFiles.flatMap(f => [...fs.readFileSync(f, 'utf8').matchAll(/CREATE\s+(?:OR\s+REPLACE\s+)?VIEW\s+(?:public\.)?([a-z0-9_]+)/ig)].map(m => m[1])));
for (const d of defs) d.tables = d.tables.filter(t => t.startsWith('tb_') || knownViews.has(t));
const fn = name => { const d = defs.find(d => d.name === name); if (!d) throw new Error(name); return link(d.file, d.line); };
const write = (name, text) => fs.writeFileSync(dir + '/' + name, text.trim() + '\n');
const banner = '> Corte: 19/11/2026. **Verificado** significa comprobado en el código local, no ejecutado en desarrollo o producción. **Inferido**, **Propuesto** y **Pendiente** señalan expresamente otros niveles de evidencia.\n\n';

write('README.md', `# Operaciones y Cierre de Caja — levantamiento al 19/11/2026

${banner}
Este corte documenta el árbol de trabajo local de Al Toque. No se modificó React, SQL, componentes, Edge Functions ni datos; no se instalaron dependencias ni se eligió proveedor o arquitectura para IA. Tampoco se ejecutaron consultas contra una base de datos. Las consultas se analizaron como definiciones SQL y contratos RPC.

## Orden de lectura

1. [Mapa funcional](01-mapa-funcional.md): rutas, bandejas, parámetros, transformaciones, acciones y estados.
2. [Inventario de consultas y funciones](02-inventario-consultas-funciones.md): contratos exactos, consumidores, lecturas, escrituras y evidencia por función.
3. [Modelo de datos](03-modelo-datos.md): entidades, campos, claves declaradas, relaciones lógicas y evolución DDL.
4. [Reglas financieras y cierre](04-reglas-financieras-cierre.md): fórmulas, atribución temporal, retenciones y reportes.
5. [Ciclo de vida](05-ciclo-vida.md): registro, pago, derivación, retorno, eliminación y cierre.
6. [Visión conceptual del agente](06-vision-agente.md): objetivos, escenarios y límites; no es un diseño aprobado.
7. [Vacíos y preguntas](07-vacios-preguntas.md): límites de evidencia y decisiones necesarias antes de implementar.

## Cobertura y método

Se rastrearon ${inv.frontFiles.length} archivos TS/TSX de Operaciones y Reportes, ${inv.serviceFiles.length} servicios de catálogo utilizados y ${inv.sqlFiles.length} archivos SQL activos. Se detectaron ${Object.keys(inv.consumers).length} nombres RPC referenciados; siguiendo dependencias y funciones de abono/corte se alcanzaron ${new Set(defs.map(d => d.name)).size} nombres con ${defs.length} definiciones, incluidas sobrecargas. No quedaron nombres sin definición dentro de ese rastreo. Un método declarado en un servicio puede no ejecutarse en todas las pantallas: el inventario distingue la referencia del consumo efectivo descrito en el mapa.

El rastreo es estático, no un registro de llamadas. No certifica funciones compiladas, ACL/RLS efectivas, configuración, jobs instalados ni importes de producción. El árbol puede contener cambios locales respecto a Git. [El manifiesto](fuentes-verificadas.json) conserva rutas y SHA-256 del material analizado. No se exploró \`archivo-historico/\`.

Se tomó la navegación de \`src/main.tsx\`, se siguieron componentes → hooks → servicios → RPC → helpers → tablas, y se contrastaron transformaciones y exportaciones. Las fichas SQL ofrecen firma y resultado exactos, relaciones léxicas y extractos; el enlace al archivo completo conserva el contexto que no cabe en cada ficha. Los extractos nunca sustituyen el predicado completo.

## Hallazgos que condicionan cualquier conciliación

- Una fila visible no equivale necesariamente a un asiento: Movimientos agrupa por operación, y Pago Deuda conserva una familia de registros.
- «Pagado» es un estado del sistema; por sí solo no acredita una transferencia bancaria externa.
- «Pendiente» bancario incluye POS almacenados como Solicitado. «Eliminado» es una condición distinta.
- El día de depósito, el día de registro y el ciclo de caja pueden diferir. Ingreso y salida tienen atribuciones de cierre independientes.
- Saldo Banco de la interfaz tiene una fórmula distinta de \`saldo_actual\` persistido y de \`caja_actual\` del KPI v2.
- Coexisten reglas configurables de abono y condiciones de retención hardcodeadas. No se comprobó que todas las rutas usen una única autoridad de reglas.
- Ganancias de Pago Deuda se atribuyen a comisiones cobradas en la cuenta receptora, no al principal devuelto.
- En históricos hay consultas de filas por fecha de cierre y consultas KPI por ID de cierre. Más de un cierre en el día exige verificación adicional.
- El cálculo histórico de ganancias no replica el complemento de comisiones cobradas del KPI vivo; sus contadores tampoco usan los mismos filtros de atribución que los importes. Se registró como diferencia de código pendiente de contraste con datos.

## Continuar en otro chat

Leer este README y el documento del área solicitada. Para una función concreta, buscar su nombre en el documento 02 y abrir la fuente enlazada; contrastar cambios posteriores al manifiesto. No ejecutar SQL ni corregir hallazgos automáticamente a partir de esta auditoría. La visión del documento 06 no autoriza desarrollo, tablas nuevas, proveedores, pagos ni cambios de estado.

La auditoría anterior \`backend/documentacion_funcional/auditoria_operaciones_20261107/\` permanece intacta. Este corte evita tratar su JSON de inventario anterior como reflejo actualizado del código.
`);

write('01-mapa-funcional.md', `# 01. Mapa funcional de Operaciones

${banner}
## 1. Navegación y contexto

${src('src/main.tsx')} registra las rutas bancarias \`bcp\`, \`bbva\`, \`scotiabank\`, \`banbif\`, \`interbank\` y \`safetypay\` con \`BancariaPage\`; \`pos\` y \`linkpago\` con \`AsistidaPage\`; \`deuda\`, \`pago-deuda\` y \`pagodeuda\` con \`PagoDeudaPage\`. \`/operaciones/\` identifica aquí una familia de rutas, no se ha supuesto una pantalla índice adicional.

La ruta \`/reportes/cierre-caja\` monta **ReporteCierreCajaOperationalPage**. El archivo anterior \`reporte-cierre-caja-page.tsx\` también existe, pero no es el componente conectado a esa ruta en este corte.

En ${src('bancaria-page.tsx')}, el contexto se resuelve con ${src('use-route-companies.ts')} y ${src('use-active-company.ts')}: ruta → empresas habilitadas → empresa/cuenta activa → caja. **Empresa de ingreso, empresa de salida y empresa del POS no son sinónimos**. Interbank puede reunir el workspace \`interbank+safetypay\`; al escoger SafetyPay cambia la ruta operativa activa aunque la URL continúe siendo Interbank. Auditar únicamente la URL omitiría esa diferencia.

## 2. Cadena de recuperación

\`\`\`mermaid
flowchart LR
  R[Ruta + empresa + cuenta + caja] --> H[Hooks de bandeja / KPI]
  H --> S[Servicios RPC]
  S --> F[Funciones PostgreSQL]
  F --> T[Procesos + movimientos + cajas + catálogos]
  T --> X[JSON / registros]
  X --> U[Filtros y transformación frontend]
  U --> D[DataTable / KPI / PDF / Excel]
\`\`\`

Las lecturas financieras trazadas pasan por \`supabase.rpc(fn, params)\` en ${src('operaciones-rpc.service.ts')} y ${src('pago-deuda.service.ts')}. No se identificaron SELECT directos \`.from('tabla')\` ni invocaciones Edge en estas raíces. El SELECT real está dentro del cuerpo de cada RPC, documentado en [02](02-inventario-consultas-funciones.md). Esto no afirma que todo el proyecto prescinda de Edge Functions.

## 3. Pestañas bancarias: existencia y visibilidad

${src('bancaria-operational-tabs.tsx')} declara ocho claves: \`Unificado\`, \`Pago Deuda\`, \`Movimientos\`, \`Eliminados\`, \`Efectivizacion\`, \`Derivados\`, \`POS\`, \`Retenidos\`.

Las cuatro primarias son Unificado, Pago Deuda, Movimientos y Eliminados. Sus rótulos principales son **Efectivización TC**, **Pago Deuda TC**, **Movimientos** y **Eliminados**. En modo compacto otras vistas se ofrecen según la configuración de navegación. \`requestedTabs\` puede restringirlas; un contexto de billetera digital devuelve una lista diferente (sin estas pestañas). SafetyPay admite Unificado, Movimientos, Eliminados, Efectivizacion y Retenidos, sin Pago Deuda TC. En las otras rutas, Retenidos depende de la ruta o de empresas con retención. No hay ocho pestañas visibles permanentemente.

## 4. Matriz de bandejas y DataTables

Todas las filas bancarias se coordinan en ${src('use-bancaria-bandeja.ts')}; las celdas usan ${src('bancaria-efectivizacion-table.tsx')} y ${src('operation-table.tsx')}, con configuración y acciones del componente de pestañas.

| Vista | Finalidad / lectura | Contexto y aparición | Transformaciones / salida |
|---|---|---|---|
| Efectivización TC (\`Unificado\`) | \`f_get_tb_operacion_bandeja_unificada\`, \`p_tab=UNIFICADO\` | Ruta, empresa y cuenta; estado, documento, código y fechas. Reúne efectivizaciones, derivados atendidos/enviados y POS destinados a esa cuenta. Excluye eliminados. | Etiqueta de flujo por origen/destino; filtro de flujo Todos/Efectivizacion/Derivados Atendidos/Derivados Enviados/POS. POS Solicitado se presenta como Pendiente. |
| Pago Deuda TC | \`f_get_tb_pago_deuda_bandeja\` | Ruta y empresa/cuenta **de salida**; DNI/código, fecha de cierre en histórico. Excluye retenidos y flujo RETORNO en el tratamiento de esta vista. | Sólo servicio Pago Deuda, ruta de destino compatible; selección, estado y distribución de devoluciones. No representa toda la familia del módulo global. |
| Movimientos | \`f_get_tb_operacion_caja\` | Caja activa, o empresa si no hay caja; DNI y rango de fecha de cierre histórico. | Se excluye RETENIDO y luego se agrupa por proceso. Hay registros independientes sin proceso. No equivale a un listado bruto de asientos. |
| Eliminados | Lector de procesos o lector de retención según ruta | Estado ID 10, servicio/flujo y empresa/cuenta del contexto. No aparece en la bandeja activa ordinaria. | Etiqueta Eliminado; no debe interpretarse como Pendiente aunque la presentación de otros estados tenga fallback. |
| Efectivizacion (vista específica) | \`f_get_tb_operacion_proceso\` o \`f_get_tb_operacion_retencion_bandeja\` | Ruta/contexto; no equivale al agregado Unificado. El lector no-retención puede recuperar orígenes adicionales. | Unión y deduplicación por ID cuando se agregan orígenes. |
| Derivados | Lector de procesos o retención según ruta | Transferencia de atención entre rutas/cuentas, con banderas/origen/destino; no copiar el criterio POS. | Clasificación atendido/enviado por empresa/cuenta y ruta; conserva origen. |
| POS (vista específica) | Mismo mecanismo de lector de procesos | Operación originada en POS y destinada al banco/cuenta; depende de filtros y contexto. | Empresa POS y empresa bancaria son campos distintos. |
| Retenidos | \`f_get_tb_operacion_retencion_bandeja\` cuando aplica | \`flag_retenido=true\`, no fuera de horario, cuenta de ingreso. Visibilidad condicionada por reglas/ruta. | Disponibilidad comercial distinta de estado Pagado; liberación no acredita pago al cliente. |

### Parámetros y filtros compartidos

El hook construye parámetros del contrato, no SELECTs del navegador: \`p_ruta\`, empresa/cuenta de ingreso/salida según vista, \`p_nombre_estado\`, \`p_dni_cliente\`, \`p_codigo_operacion\`, fechas de depósito o cierre y \`p_tab\` cuando procede. Los nombres y tipos completos por RPC están en 02; no todos se envían a todas las vistas.

Las fechas de día del navegador se expanden a \`T00:00:00-05:00\` y \`T23:59:59-05:00\`. Este límite con segundos debe comprobarse frente a registros con fracciones de segundo al final del día. Un filtro de depósito no equivale al filtro de registro o de cierre.

Los badges usan consultas independientes (${src('use-bancaria-tab-badges.ts')}); no se debe exigir igualdad automática entre badge, número de asientos, filas agrupadas y filas filtradas por el usuario. El hook reconcilia objetos de filas para evitar cambios visuales innecesarios: esa reconciliación de UI no es conciliación bancaria.

### Estados almacenados y presentados

${src('bancaria-estado-label.ts')} devuelve Eliminado para ID 10/nombre Eliminado, Pagado para nombre Pagado y Pendiente como fallback para las otras filas que usan esa utilidad. El filtro añade específicamente POS Solicitado (ID 7) a Pendiente. **No generalizar esa equivalencia a Pago Deuda**.

| Dato del sistema | Lectura funcional comprobada |
|---|---|
| Pendiente (habitualmente ID 3) | Operación aún no finalizada como pagada; puede haber ingreso reconocido y/o retención. |
| Pagado (habitualmente ID 4) | Paso de pago registrado internamente. Requiere evidencia externa para conciliación bancaria. |
| Solicitado (ID 7 en POS) | Solicitud asistida; en banco puede visualizarse Pendiente. |
| Procesado en Pago Deuda | Transferencia inicial registrada; no equivale al cobro final de comisión. |
| Retenido / Fuera de horario | Banderas/clasificación temporal además del estado; no deben reducirse a una única etiqueta. |
| Eliminado (ID 10) | Exclusión operativa con tratamiento y evidencia de eliminación. No implica devolución bancaria. |
| Devuelto / Rechazado | Estados incluidos en exclusiones de determinados KPI. Validar por función, no por una traducción global. |

## 5. Acciones, permisos y efectos

${src('action-rules.ts')} habilita acciones por pestaña, selección y contexto; el servidor vuelve a validar estados, cierres y relaciones. Los botones no constituyen una ACL por sí mismos.

| Acción | Vistas / alcance de UI | Efecto y validación que debe conservarse |
|---|---|---|
| Pagar / derivar / reiniciar | Vistas de proceso: Efectivizacion, Unificado, Pago Deuda, Derivados, POS | Cambia estado/atención o revierte una fase; puede crear o revertir movimientos y actualizar caja. Guardas particulares en cada RPC. |
| Directo | Efectivizacion y Unificado | Clasifica atención directa a caja; no sumar otra vez como transferencia ordinaria. |
| Modalidad | Efectivizacion y Unificado | Modifica modalidad de depósito/reglas aplicadas según contrato. |
| Empresa ingreso / reasignar | Vista Efectivizacion | Cambia atribución; exige contexto y selección. |
| Empresa salida | Vistas de proceso | Cambia cuenta de atención; no confundir con comercio POS. |
| Transferencia / Match | Pago Deuda en reglas de toolbar; también modal de match desde retorno elegible | Enlace de familia/devolución, con validación de importe, DNI, banco, plazo y cierre. |
| Eliminar operación / Excel | Efectivizacion y Unificado, con guardas específicas | Soft-delete/rollback de carga elegible; no borrar historial sin condiciones. |
| Eliminar movimiento | Movimientos | Sólo filas sin proceso, de origen OTROS o TRANSFERENCIA INTERNA bajo condiciones del componente. Directo Caja tiene reversión propia. |
| Reabrir postcierre | Casos específicos | La UI limita a efectivizaciones pagadas con cierre en BanBif/Scotiabank/Interbank; RPC valida el alcance. No es una edición libre del pasado. |
| Descargar / consultar histórico | Página bancaria y Reportes | Lectura/exportación; no ejecuta un cierre ni acredita un movimiento bancario. |

En contexto histórico se pasa \`readOnly\` y se bloquean acciones operativas del renderer. Los controles de configuración incluyen empresas/cuentas de ruta, caja/saldo inicial, reglas de efectivización y abono; algunas acciones de configuración **escriben**, aunque se llamen reconciliación o sincronización.

## 6. POS y Link Pago globales

${src('asistida-operational-board.tsx')} consume \`f_get_tb_operacion_asistida_bandeja\` y KPI asistidos. Filtros: ruta, fecha **de registro**, estado, código, DNI, entidad de tarjeta/banco cliente, cuatro dígitos de tarjeta, monto y usuario solicitante/consulta.

Administrador y jefe de tienda pueden consultar un ámbito más amplio en UI; otros perfiles envían usuario solicitante. La función usa el usuario de consulta para evaluar el rol. **Pendiente:** demostrar que todas las rutas de acceso vinculan ese parámetro a \`auth.uid()\`; no asumir que un control frontend evita suplantar un ID.

El lector admite estados 3, 4 y 7; 10 sólo al pedir Eliminado. Solicitar POS/LinkPago no debe confundirse con pagar: \`f_post_tb_operacion_asistida\` crea solicitud y calcula reglas, sin generar por sí misma el movimiento de caja de pago. Existe un flujo POS «sin envío» separado.

La tabla muestra POS, Empresa del POS, entidad/tarjeta, depósito/comisión, empresa/cuenta de atención, transferencia, estado, hora y acciones. ${src('asistida-delete-permission.ts')} permite eliminar POS Pagado a administrador/jefe; LinkPago tiene regla propia. La confirmación muestra datos relevantes y advierte irreversibilidad. La RPC verifica actor y cierres, conserva evidencia y revierte movimientos abiertos elegibles: no cancela un pago externo del proveedor POS.

## 7. Pago Deuda global

${src('pago-deuda-board.tsx')} recupera solicitudes y familias con ${src('pago-deuda.service.ts')}. La empresa/banco solicitado, la cuenta que transfiere al cliente, la cuenta que recibe el retorno y la cuenta de comisión pueden ser distintas.

Presentación de estado: comisión registrada → Pagado; devolución confirmada → Devuelto; Procesado/Pagado sin esos hitos → Transferido; de lo contrario → Solicitado. La secuencia visual de pasos no es otra tabla independiente de estados.

Acciones: registrar solicitud, seleccionar cuenta de salida, transferir, editar datos/condiciones permitidas, localizar retornos, match individual/múltiple, directo, registrar comisión, finalizar, reiniciar transferencia o eliminar bajo guardas. La selección múltiple concilia un retorno contra 2–20 deudas compatibles; la pill de conciliación no convierte cada deuda en un ingreso completo del retorno. Ver [ciclo de vida](05-ciclo-vida.md).

## 8. Reporte de cierre y descargas

${src('reporte-cierre-caja-operational-page.tsx')} selecciona banco/fecha y consume bandeja de cajas/cierres; reutiliza pestañas bancarias en lectura con Unificado/Pago Deuda y clasificación Efectivizacion/Deuda/Derivados/POS. ${src('reporte-cierre-caja.service.ts')} arma el histórico y ${src('reporte-cierre-caja-download.tsx')} descarga archivos; si hay varios cierres seleccionados puede generar ZIP.

El PDF oficial compartido es ${src('bancaria-reporte-cierre-pdf-oficial.tsx')}. La sección POS conserva: Cod. Op. → POS → Empresa POS → DNI → Depósito → % Comisión → S/ Comisión → Empresa → Cuenta → Transferencia → Estado → Fecha. Empresa POS es comercio, Empresa es cuenta bancaria de atención; ausentes antiguos se muestran como «—». El total de Transferencia usa índice 9. Otros exportadores de solicitudes tienen sus propios contratos; no confundir cualquier reporte con el cierre oficial.

No se descargaron archivos ni se comprobó DOM en esta etapa; se verificaron rutas de código y transformaciones. Las reglas de inclusión actual/histórica y la cobertura temporal están en 04.
`);

// Fichas de contratos: datos literales + objetivos y comportamiento contextual.
const purpose = {
  f_get_tb_operacion_proceso: 'Consultar procesos operativos con filtros de identidad, ruta, contexto, estado y fechas; base de vistas específicas y consulta por ID.',
  f_get_tb_operacion_bandeja_unificada: 'Consolidar la bandeja bancaria que combina efectivizaciones, derivados y POS; su unidad es el proceso, no el asiento bancario.',
  f_get_tb_operacion_retencion_bandeja: 'Consultar bandejas con clasificación temporal de retención, fuera de horario y ciclo de cuenta.',
  f_get_tb_operacion_caja: 'Recuperar movimientos de caja por caja/empresa y filtros; el frontend puede agruparlos por proceso.',
  f_get_tb_ruta_operacion_kpi_operaciones_v2: 'Calcular indicadores del ciclo abierto con atribución independiente de ingreso/salida, ganancias comerciales y comisión cobrada de Pago Deuda.',
  f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2: 'Reconstruir indicadores para un cierre concreto usando atribución histórica; no equivale a filtrar depósitos por día.',
  f_get_tb_ruta_operacion_gastos_salida_v2: 'Separar gastos de banco de salida para la presentación; evita confundir gastos totales con componente de salida.',
  f_get_tb_ruta_operacion_ganancias_efectivizacion_v2: 'Calcular ganancias de cuentas especiales con modalidad Mismo Día/Día Siguiente y fecha de consulta; complementa comisión de deuda en vivo.',
  f_get_tb_ruta_operacion_kpi_safetypay: 'Calcular recaudación, ganancias, salidas, gastos, pendiente y cantidad de transferencias SafetyPay con períodos de ingreso/salida separados.',
  f_get_reporte_cierre: 'Producir JSON de reporte actual/histórico y secciones de operaciones; no confundir con el ensamblador histórico del frontend.',
  f_post_tb_caja_operativa_cierre: 'Congelar el ciclo de una caja, atribuir operaciones y movimientos, persistir snapshot y reiniciar acumulados/apertura.',
  f_sync_tb_operacion_cierre_atribucion_v2: 'Asignar por separado el cierre de reconocimiento del ingreso y de la salida; permite arrastres entre ciclos.',
  f_get_tb_reporte_cierre_caja_fechas: 'Enumerar días Lima con cierres elegibles para el selector de Reportes.',
  f_get_tb_reporte_cierre_caja_bandeja: 'Listar empresa/cuenta/caja y cierres del día seleccionado; puede devolver varios cierres en un mismo día.',
  f_get_tb_operacion_calculo_comision_servicio: 'Calcular comisión mínima o porcentual más extra; redondear a centavos y evitar transferencia negativa.',
  f_get_tb_operacion_calculo_comision_banco_ingreso: 'Calcular ITF por bloques completos, comisión fija o porcentual/mínima e IGV según la rama aplicable.',
  f_get_tb_operacion_calculo_comision_banco_salida: 'Calcular ITF y comisión de transferencia propia/interbancaria según cuenta de salida y banco del cliente.',
  f_get_tb_operacion_retencion_hardcodeada: 'Clasificar retención con ocho tuplas fijas de empresa/cuenta/banco; no lee la configuración general de abonos.',
  f_get_tb_operacion_clasificacion_horaria: 'Clasificación temporal general con hora de corte; no es idéntica a todas las variantes por ruta.',
  f_get_tb_operacion_clasificacion_horaria_ruta: 'Clasificación por ruta que conserva una ventana 21:00 diferente de la variante hardcodeada; requiere contrastar el consumidor.',
  f_patch_tb_pago_deuda_match: 'Enlazar un retorno con una deuda, reclasificar/reutilizar ingreso existente y actualizar familia sin repetir el principal en caja.',
  f_patch_tb_pago_deuda_match_multiple: 'Distribuir un retorno entre 2–20 deudas de familias distintas, mismo DNI/banco y plazo de 24 h, con igualdad exacta de suma pendiente.',
  f_patch_tb_pago_deuda_pagado: 'Finalizar una deuda conciliada aplicando guardas de familia y evitando duplicar salida, retorno o comisión.',
  f_post_tb_pago_deuda_comision: 'Registrar el cobro de comisión en la cuenta receptora configurada; su ganancia no es el principal del retorno.',
  f_post_tb_operacion_asistida: 'Registrar solicitud POS/LinkPago y sus reglas/destino; no representa por sí sola la transferencia pagada.',
  f_get_tb_operacion_asistida_bandeja: 'Listar solicitudes asistidas por ruta, registro, actor, identidad y estado; ámbito ampliado según rol consultado.',
  f_lock_tb_cajas_operativas: 'Bloquear sólo cajas involucradas en orden de ID para estabilizar concurrencia; timeout de 1500 ms.',
  f_lock_tb_pago_deuda_familia: 'Reservar registros relacionados de la familia de deuda antes de mutar sus hitos o enlaces.',
  f_get_tb_calendario_habil_sumar: 'Sumar días hábiles del calendario administrado, con fallback lunes a viernes.',
};
Object.assign(purpose, {
  f_get_tb_pos_his: 'Consultar el historial del catálogo de proveedores POS; no es el historial de pagos de una operación.',
  f_post_tb_pos: 'Crear un proveedor en el catálogo POS con datos y estado; no registra una transacción de tarjeta.',
  f_patch_tb_pos: 'Actualizar datos/estado del proveedor POS; no altera por sí misma el pago de sus operaciones.',
  f_patch_tb_operacion_proceso_comision_recurrente: 'Guardar o limpiar la comisión especial/extra recurrente del cliente y recalcular la efectivización elegible. Rechaza pagada, eliminada, retenida o derivada congelada; selecciona regla activa del banco y comunidad.',
  f_sync_tb_ruta_operacion_kpi_operacion: 'Sincronizar acumulados/metadatos operativos de ruta. La sobrecarga de dos argumentos delega a la de tres; revisar el parámetro de forzado y el cuerpo correspondiente.',
  f_post_tb_operacion_caja: 'Registrar un movimiento de caja y aplicar la contabilidad/actualización asociada según tipo, origen, caja y vínculo de proceso.',
  f_post_tb_operacion_asistida_pos_sin_envio: 'Registrar un POS pagado sin envío de solicitud bancaria, con proveedor/comercio y validación de documento, tarjeta y monto. No equivale al POS solicitado a una cuenta de atención.',
  f_patch_tb_operacion_asistida: 'Editar una operación POS/LinkPago y recalcular condiciones permitidas; en POS pagado impide cambiar monto, banco/destino de transferencia o modo de envío.',
  f_private_sistema_es_admin_actual: 'Validar service_role o usuario activo vinculado a auth.uid con rol administrador/superadmin; helper de autorización del catálogo.',
  f_get_tb_usuario: 'Consultar usuarios y datos relacionados con filtros del contrato; hay más de una definición/sobrecarga en el material alcanzado y debe comprobarse la aplicada.',
});
function objective(d) {
  if (purpose[d.name]) return purpose[d.name];
  const text = fs.readFileSync(d.file, 'utf8'), lines = text.split('\n');
  const prior = lines.slice(Math.max(0, d.line - 30), d.line - 1).join('\n');
  const at = prior.lastIndexOf('Objetivo:');
  if (at >= 0) {
    const comment = prior.slice(at + 9).split(/\*\/|\n\s*(?:Reglas?|Regla de|Funcion|Notas?|IMPORTANTE):/)[0].trim().replace(/\s+/g, ' ');
    if (comment.length > 10 && comment.length < 600) return 'Intención declarada en la fuente: ' + comment;
  }
  return 'Objetivo específico descrito por el contrato y los extractos siguientes. El nombre identifica ' + d.name.replace(/^f_/, '').replaceAll('_', ' ') + '; no se atribuye una regla de negocio adicional sin evidencia.';
}
const byName = Object.groupBy(defs, d => d.name);
function writeClosure(d, seen = new Set()) {
  if (seen.has(d.name)) return []; seen.add(d.name);
  return [...new Set([...d.writes, ...d.calls.flatMap(c => (byName[c] || []).flatMap(x => writeClosure(x, seen)))])];
}
function excerpts(d) {
  const lines = d.body.split('\n'), wanted = new Set();
  for (let i = 0; i < lines.length; i++) {
    if (/\b(?:WHERE|JOIN|HAVING|GROUP BY|ORDER BY|FOR UPDATE|lock_timeout|pg_advisory|INSERT INTO|UPDATE public|DELETE FROM|IF .*THEN)|:=.*(?:ROUND|SUM|FLOOR|GREATEST|monto|fecha|saldo)|SUM\(/i.test(lines[i]) && !/^\s*--/.test(lines[i])) {
      for (let j = i; j < Math.min(i + 3, lines.length); j++) wanted.add(j);
    }
  }
  const sorted = [...wanted].sort((a,b) => a-b);
  const chosen = sorted.length <= 48 ? sorted : [...sorted.slice(0,24), ...sorted.slice(-24)];
  let prev = -2;
  return chosen.map(i => { const s = (i > prev + 1 ? '-- […]\n' : '') + lines[i].trimEnd(); prev=i; return s; }).join('\n') || lines.filter(l=>l.trim()&&!/^\s*--/.test(l)).slice(0,15).join('\n');
}
let inventory = `# 02. Inventario de consultas y funciones\n\n${banner}
## Método y lectura de las fichas

Las firmas, RETURNS y fragmentos se extraen de los archivos activos listados al final. Se distinguen **escrituras directas**, **posibles escrituras transitivas** y bloqueos: un prefijo \`f_get\` no prueba ausencia de efectos. Las relaciones de tablas son referencias léxicas del cuerpo, no un esquema de claves foráneas. Los fragmentos de JOIN/WHERE/cálculo son **extractos no exhaustivos**; la firma y enlace permiten revisar el cuerpo íntegro. Los comentarios de intención se atribuyen a la fuente y no sustituyen la implementación.

Las referencias de consumidor incluyen wrappers declarados: no prueban que cada método esté activo en cada ruta. Los consumidores efectivos de bandeja, KPI y cierre se describen en 01/04. Si una función se llama desde otra, se registra el llamador. Las sobrecargas se conservan separadas; no seleccionar la última declaración sólo por su posición.

## Transporte, errores y concurrencia

${src('operaciones-rpc.service.ts')} y ${src('pago-deuda.service.ts')} envían \`supabase.rpc(fn, params)\`. Un error SDK se convierte en excepción; también se rechazan resultados JSON con \`error\`. No se observó una consulta directa \`.from('tabla')\` o Edge en las raíces financieras rastreadas. La definición de SELECT y filtros está dentro de las RPC; no hay que inventar una segunda consulta del navegador.

${src('src/lib/rpc-lock-retry.ts')} reintenta únicamente código 55P03 para seis RPC: pago bancario individual/lote, pago de deuda pagado, match individual/múltiple y salida de deuda. Un intento inicial y hasta tres reintentos (750/1500/3000 ms más jitter 0–250 ms). No es un reintento general de red, importación o errores JSON.

Hay \`SECURITY DEFINER\`, GRANT/REVOKE y algunas guardas JWT en el SQL. Esos textos no certifican ACL/RLS instaladas ni autorización integral por actor. El documento 07 separa las comprobaciones pendientes.

## Índice de funciones por fuente
`;
for (const f of inv.sqlFiles) {
  const group = defs.filter(d=>d.file===f); if (!group.length) continue;
  inventory += `\n### ${path.basename(f)}\n\n` + group.map(d=>`- [${d.name} (${d.line})](#${d.name.toLowerCase().replaceAll('_','-')}-${d.line})`).join('\n') + '\n';
}
for (const d of defs) {
  const consumers = inv.consumers[d.name] || [];
  const callers = [...new Set(defs.filter(x=>x.calls.includes(d.name)).map(x=>x.name))];
  const trans = writeClosure(d);
  const params = [...d.params.matchAll(/\b(p_[a-z0-9_]+)\b/g)].map(m=>m[1]);
  const temporal = params.filter(p=>/fecha|hora|cierre|ruta|empresa|cuenta|caja/.test(p));
  inventory += `\n<a id="${d.name.replaceAll('_','-')}-${d.line}"></a>\n\n### ${d.name} — ${d.line}\n\n`;
  inventory += `**Fuente:** ${link(d.file,d.line)}. **Objetivo:** ${objective(d)}\n\n`;
  inventory += `**Efectos:** ${d.writes.length?'escritura directa detectada en '+d.writes.map(x=>'`'+x+'`').join(', '):'sin INSERT/UPDATE/DELETE directos detectados por el rastreo'}; ${trans.length?'la cadena puede escribir en '+trans.map(x=>'`'+x+'`').join(', '):'sin escrituras transitivas detectadas dentro de las definiciones alcanzadas'}. ${/FOR UPDATE|pg_advisory|LOCK TABLE/i.test(d.clean)?'Contiene bloqueo explícito; no tratarla como lectura inocua.':''}\n\n`;
  inventory += '**Contrato de entrada exacto:**\n\n```sql\n' + (d.params || '-- Sin parámetros') + '\n```\n\n**Resultado declarado:**\n\n```sql\n' + d.result + '\n```\n\n';
  inventory += `**Tablas/vistas referenciadas:** ${d.tables.map(t=>'`'+t+'`').join(', ')||'Ninguna detectada (puede delegar en helpers)'}.\n\n`;
  inventory += `**Dependencias invocadas:** ${d.calls.map(n=>'`'+n+'`').join(', ')||'Ninguna función f_/fn_ detectada'}.\n\n`;
  inventory += `**Consumidor declarado:** ${consumers.map(c=>link(c.file,c.line)).join('; ')||'Sin literal RPC frontend en el ámbito; helper/job o dependencia indirecta'}.\n\n**Llamadores SQL:** ${callers.map(n=>'`'+n+'`').join(', ')||'Sin llamador alcanzado; puede ser entrada RPC/job'}.\n\n`;
  inventory += `**Dependencia temporal/contextual de entrada:** ${temporal.map(p=>'`'+p+'`').join(', ')||'No hay parámetros explícitos de ese grupo; revisar now(), campos de las tablas y helpers en el cuerpo'}. El uso efectivo se prueba en los predicados, no sólo por el nombre del parámetro.\n\n`;
  inventory += '**Relaciones, filtros, guardas y cálculos — extracto literal:**\n\n```sql\n' + excerpts(d) + '\n```\n';
}
inventory += '\n## Fuentes y límites del inventario\n\n' + inv.sqlFiles.map(f=>'- '+link(f)).join('\n') + `\n\nNo faltan definiciones para los nombres alcanzados en este corte; esto no prueba que toda función existente en Supabase esté versionada. No se ejecutó ninguna RPC, DROP, ALTER, job ni script de instalación. Las funciones f_sync_tb_ruta_operacion_kpi_operacion incluyen sobrecargas: la versión de dos argumentos delega en la de tres, no es un no-op. El instalador real y el catálogo remoto deben resolver qué cuerpo/ACL están vigentes.\n`;
write('02-inventario-consultas-funciones.md', inventory);

const tablePurpose = {
  tb_operacion_proceso:'Proceso comercial central y snapshots de reglas, importes, cliente, ingreso/salida, usuario, ruta, familia, retención y atribución de cierre. No equivale a un asiento bancario externo.',
  tb_operacion_caja:'Asiento de caja con proceso opcional, origen, dirección, importes y cierre. Una operación puede tener varios movimientos.',
  tb_caja_operativa:'Acumulados mutables de una empresa/cuenta y apertura del ciclo; UNIQUE empresa/cuenta. No es el extracto del banco.',
  tb_caja_operativa_cierre:'Snapshot de cierre de una caja/ciclo; guarda límites, acumulados y KPI. Es el nombre real, no tb_caja_cierre.',
  tb_ruta_operacion_caja:'Habilitación y organización de empresas/cuentas/cajas por ruta.',
  tb_ruta_operacion_kpi:'Metadatos/acumulados de ruta heredados; no asumir que toda tarjeta actual lee esta tabla como fuente numérica.',
  v_ruta_operacion_metadata:'Vista de metadatos de ruta utilizada junto a cálculos v2; no representa un extracto bancario.',
  tb_operacion_carga_excel:'Identidad y metadatos de una carga para trazabilidad y rollback elegible.',
  tb_operacion_proceso_eliminada:'Evidencia/snapshot de eliminación de proceso, distinta del estado de la operación activa.',
  tb_reglas_efectivizacion:'Reglas de servicio/comunidad/modalidad, mínimos y tasas; revisar contexto efectivo de selección y overrides.',
  tb_empresa_cuenta_bancaria:'Cuenta perteneciente a empresa y banco; comisiones, indicadores de retención y configuración relacionados.',
  tb_empresa:'Catálogo de empresas; no inferir comercio POS o cuenta de salida sólo por nombre.',
  tb_banco:'Catálogo de entidades bancarias.',
  tb_pago_deuda_empresa_comision:'Configuración de cuentas habilitadas para cobrar comisión de deuda; separada de cuenta que paga o recibe principal.',
  tb_pago_deuda_match_distribucion:'Puente de distribución monetaria de un retorno a varias deudas. Evita replicar el principal completo en cada relación.',
  tb_recaudacion_regla_abono:'Configuración de corte, base, días hábiles, liberación y automatización por ruta/empresa/cuenta.',
  tb_recaudacion_lote:'Agrupación de recaudación con inicio/corte, estimación, liberación y abono real.',
  tb_recaudacion_lote_operacion:'Membresía de operación en lote; UNIQUE por operación y referencias explícitas al lote/proceso.',
  tb_calendario_habil:'Calendario administrado para el cálculo de días hábiles.',
};
let model = `# 03. Modelo de datos de Operaciones\n\n${banner}
## Entidades y relaciones principales

\`\`\`mermaid
flowchart LR
  E[tb_empresa] --> C[tb_empresa_cuenta_bancaria]
  B[tb_banco] --> C
  C --> CA[tb_caja_operativa]
  CA --> CI[tb_caja_operativa_cierre]
  R[tb_ruta_operacion_caja] --> CA
  X[tb_operacion_carga_excel] --> OP[tb_operacion_proceso]
  OP --> OC[tb_operacion_caja]
  CA --> OC
  OP --> F[Familia padre / match]
  OP --> D[tb_pago_deuda_match_distribucion]
  OP --> A[tb_recaudacion_lote_operacion]
  A --> L[tb_recaudacion_lote]
  OP --> CI
  OC --> CI
\`\`\`

Las flechas muestran vínculos funcionales. **No todas son FK declaradas**: el DDL literal por entidad abajo permite comprobar cuáles están impuestas en PostgreSQL. Un campo \`id_*\` no implica una FK. Por ejemplo, el CREATE inicial de \`tb_operacion_proceso\` sólo declara explícitamente la FK de carga Excel; muchos vínculos se resuelven por funciones y campos desnormalizados.

## Granos y campos que no deben confundirse

| Entidad / campo | Grano y uso |
|---|---|
| Proceso, \`id\` | Identidad interna estable; código bancario no sustituye la PK. |
| \`id_codigo_servicio\`, \`tipo_servicio\`, \`ruta_origen/destino\` | Catálogo, tipo comercial y contexto de atención. Son dimensiones distintas. |
| \`dni_cliente\`, \`id_cliente\`, nombres copiados | Documento y snapshot; no atribuir duplicidad bancaria sólo por DNI. |
| \`codigo_operacion_deposito_cliente\` | Texto del origen; ceros significativos excepto normalización comparativa específica de SafetyPay. No convertir a Number. |
| \`monto_deposito_cliente\`, transferencia, resultados de comisión | Importes económicos separados; los ALTER activos preservan centavos numeric(18,2) en campos principales. |
| Empresa/cuenta/banco de ingreso y salida | Propietario del dinero recibido y responsable de atención; pueden diferir. |
| \`id_empresa_salida_origen\` y relacionados | Conservan contexto previo al derivar; no reemplazarlo por destino actual al auditar. |
| \`id_empresa_pos/nombre_empresa_pos\`, \`id_pos/nombre_pos\` | Comercio y proveedor POS; diferentes de la empresa bancaria. |
| \`id_operacion_padre\`, \`id_operacion_match\`, tipo de flujo | Familia comercial y enlaces; un match múltiple además requiere el puente de distribución. |
| \`id_caja_cierre\` | Asociación global heredada. |
| \`id_caja_cierre_ingreso/salida\` | Reconocimiento independiente de ambas piernas; se añaden en evolución DDL. |
| \`fecha_deposito_cliente\` | Momento del depósito del banco; filtros importación/retención. |
| \`fecha_registro\` | Momento de registro interno; varias consultas de ciclo y asistidas lo usan. |
| \`fecha_pendiente\`, \`fecha_pagado\`, \`fecha_caja_cierre\` | Hitos internos de atención y congelación; no son intercambiables. |
| \`flag_retenido/flag_fuera_horario\` | Clasificación temporal separada del estado. |
| Movimiento de caja | Proceso opcional, tipo/origen, ingreso/salida, gasto/ganancia, caja y cierre propios. |
| Caja | Una empresa/cuenta con apertura y acumulados; el cierre abre otro ciclo sobre la misma caja. |

No se encontró en este modelo una entidad implementada que certifique la conciliación con **dos extractos bancarios externos**. Los importadores operativos no equivalen al futuro expediente de auditoría descrito en 06.

## Diccionario trazable de estructuras referenciadas

Se incluyen estructuras referenciadas por funciones alcanzadas y las principales de recaudación. El bloque CREATE conserva restricciones; debajo se listan ALTER encontrados en los mismos archivos analizados. Es una lectura de evolución de scripts, no un volcado del catálogo remoto ni una migración para ejecutar.
`;
const tables = [...new Set([...defs.flatMap(d=>d.tables), ...Object.keys(tablePurpose)])].sort();
for (const t of tables) {
  const found=[]; const changes=[];
  for (const f of inv.sqlFiles) {
    const text=fs.readFileSync(f,'utf8');
    const re = new RegExp('CREATE\\s+(?:OR\\s+REPLACE\\s+)?(?:TABLE\\s+(?:IF\\s+NOT\\s+EXISTS\\s+)?|VIEW\\s+)(?:public\\.)?'+t+'\\b','ig');
    for(const m of text.matchAll(re)) {
      const end=text.indexOf(';',m.index);
      found.push({f,line:text.slice(0,m.index).split('\n').length,text:text.slice(m.index,end+1)});
    }
    const alter = new RegExp('ALTER\\s+TABLE\\s+(?:IF\\s+EXISTS\\s+)?(?:public\\.)?'+t+'\\b[\\s\\S]*?;','ig');
    for(const m of text.matchAll(alter)) changes.push({f,line:text.slice(0,m.index).split('\n').length,text:m[0]});
  }
  model += `\n### ${t}\n\n${tablePurpose[t]||'Estructura auxiliar/catálogo referenciado por las funciones inventariadas. Su papel concreto se obtiene de los consumidores de la lista siguiente.'}\n\n`;
  model += '**Funciones que la referencian:** '+[...new Set(defs.filter(d=>d.tables.includes(t)).map(d=>d.name))].map(n=>'`'+n+'`').join(', ')+'.\n\n';
  if(!found.length) model += '**Pendiente:** no se identificó CREATE en el conjunto activo rastreado. Puede ser estructura externa, referencia heredada o nombre dinámico; no se inventa un esquema.\n';
  for(const x of found) model += `**Definición:** ${link(x.f,x.line)}\n\n\x60\x60\x60sql\n${x.text}\n\x60\x60\x60\n\n`;
  if(changes.length) model += '**Evolución declarada (no ejecutada):**\n\n'+changes.map(x=>`${link(x.f,x.line)}\n\n\x60\x60\x60sql\n${x.text}\n\x60\x60\x60`).join('\n\n')+'\n';
}
model += '\n## Integridad y límites\n\nLos nombres y tasas desnormalizados preservan datos aplicados, pero pueden diferir del catálogo actual; una auditoría histórica no debe recalcular indiscriminadamente con la tarifa vigente. Revisar índices UNIQUE y condiciones de las RPC junto a las FK. El esquema tiene guardas en funciones además de restricciones. No se verificó presencia, validación o estado real de índices/RLS en Supabase. Ver 07 para comprobaciones pendientes.\n';
write('03-modelo-datos.md',model);

write('04-reglas-financieras-cierre.md', `# 04. Reglas financieras y cierre de caja

${banner}
## 1. Dimensiones para interpretar un importe

Toda comparación debe fijar servicio, empresa, cuenta, banco, ruta activa, dirección, estado, período y fuente. Recaudación, transferencia, gasto y ganancia tienen granos distintos. No comparar automáticamente el total de depósitos de un Excel con Ganancias, ni una tabla filtrada por depósito con un KPI del ciclo de registro/pago.

| Fecha / límite | Uso observado | Consecuencia |
|---|---|---|
| Depósito cliente | Archivo bancario, retención, duplicidad, reglas especiales de ganancias | Puede ser de ayer aunque se registre hoy. |
| Registro interno | Ingresos del ciclo, filtros asistidos | Atribuye actividad ingresada después de la apertura. |
| Pagado | Reconocimiento de salida en varias ramas | Puede ocurrir en otro ciclo que el depósito. |
| Pendiente / registro de deuda | Ventana de compatibilidad de match (±24 h) | No equivale a ventana de duplicados. |
| Apertura de caja | Inicio del ciclo operativo mutable | No tiene por qué ser 00:00. |
| Cierre y sus IDs por pierna | Congelación/atribución histórica | Una operación puede aportar ingreso a un cierre y salida a otro. |
| Día Lima seleccionado | Rango usado por bandejas/reportes | Puede incluir más de un ID de cierre del mismo día. |

## 2. Cálculo de efectivización

Las funciones de cálculo se encuentran en ${fn('f_get_tb_operacion_calculo_comision_servicio')}, ${fn('f_get_tb_operacion_calculo_comision_banco_ingreso')} y ${fn('f_get_tb_operacion_calculo_comision_banco_salida')}.

### Servicio

- Si depósito < mínimo de depósito, comisión = comisión mínima.
- En caso contrario, comisión = tasa de servicio / 100 × depósito.
- Si extra > 0, se suma al resultado.
- Transferencia = máximo(depósito − comisión calculada, 0).
- El resultado y la transferencia se redondean a dos decimales. En el umbral exacto se usa la rama porcentual, no la rama «menor que».

No asumir que comisión del servicio es ganancia neta: faltan gastos bancarios. Tampoco asumir que transferencia resta otra vez las comisiones de banco; éstas se registran en resultados separados.

### Banco de ingreso

ITF implementado = floor(max(depósito,0)/1000) × 0.05. Se cobra por bloques completos de S/1,000. El parámetro de ITF permanece en la firma, pero esta fórmula usa el valor fijo del cuerpo.

Si \`flag_por_sol\` es verdadero: resultado = ITF + comisión fija. En la otra rama: comisión porcentual con mínimo, se suma ITF y se aplica IGV porcentual a ese subtotal si corresponde. El IGV no se aplica de la misma forma en ambas ramas. Se redondea a dos decimales.

### Banco de salida

ITF usa el monto de transferencia y los mismos bloques completos. Si existe cuenta de salida, se recuperan sus tasas: banco destino del cliente igual al banco de salida → comisión propia, interbancaria cero; distinto → propia cero, interbancaria de la cuenta. Resultado = ITF + las comisiones efectivas, redondeado a centavos. No sumar simultáneamente ambas tasas cuando la selección de cuenta ya eligió una rama.

Las reglas aplicadas se copian al proceso; cambiar una regla actual no demuestra que deban cambiar operaciones pasadas. Los parámetros exactos y sus consumidores constan en 02.

## 3. KPI bancario vivo: lectura y presentación

${src('use-bancaria-kpis.ts')} tiene habilitado el lector v2 y complementa gastos de salida y, para cuentas específicas, ganancias especiales. SafetyPay usa otro hook/función. El antiguo lector y funciones de sincronización siguen en el repositorio; no confundir existencia con tarjeta activa.

${fn('f_get_tb_ruta_operacion_kpi_operaciones_v2')} construye agregados por empresa/cuenta y apertura de caja:

| Magnitud | Criterio económico del v2 vivo |
|---|---|
| Caja Inicial | Suma separada de saldos iniciales de cajas del contexto; no se incorpora a toda fórmula SQL de caja actual. |
| Caja Recaudación / total_recaudado | Depósitos del ingreso, registro desde apertura, cierre de ingreso abierto y estado elegible; evita Directo Caja. Las reglas por derivación permiten atribución aunque haya otro cierre global. |
| Ingresos visibles | Movimientos manuales OTROS sin proceso + directos a caja. No equivale a toda la recaudación comercial. |
| Salidas | Transferencias elegibles por contexto de salida y fecha de pago desde apertura; incluye salida de Pago Deuda Procesado cuando existe movimiento; incorpora manuales OTROS. Hay ramas que evitan duplicar principal de deuda entre proceso y movimiento. |
| Gastos | Comisión bancaria de ingreso reconocida en el ingreso + salida reconocida en su período + gastos manuales aplicables. |
| Ganancias | Depósito − transferencia − gasto de ingreso − gasto de salida de procesos elegibles; excluye Directo/Retorno/Retorno Directo y todo Pago Deuda de esa fórmula. Añade ganancia del movimiento PAGO_DEUDA_COMISION Pagado, de ingreso, del ciclo abierto. |
| Pendiente Transferencia | Importes positivos por contexto de salida excluyendo Eliminado, Pagado, Procesado, Devuelto y Rechazado. |
| Retenido | Cálculo por cuenta/ventana/banderas y estados; no equivale a sumar cualquier fila visible como Pendiente. |

En efectivización se restringe a estados ID 3/4; otras familias tienen sus condiciones propias. No reemplazar la expresión SQL por una regla universal «todos menos eliminados». La ganancia comercial del ciclo puede incluir operación Pendiente elegible; no se define globalmente como sólo pagadas.

La fórmula **SQL** de \`caja_actual\` usa ingresos comerciales elegibles + directos + ingresos manuales − salidas comerciales − salidas de deuda − salidas manuales. Caja Inicial queda separada en ese retorno. La tabla de caja persistida mantiene acumulados mediante movimientos/deltas. Ninguno debe asumirse idéntico al Saldo Banco mostrado sin comparar fórmulas y período.

### Saldo Banco del frontend

${src('saldo-banco.ts')} aplica:

\`\`\`text
recaudación disponible = 0 si la tupla empresa:banco:cuenta está en el conjunto fijo
                        caja_recaudacion (o total_recaudado) en los demás casos
Saldo Banco = Caja Inicial + Ingresos + recaudación disponible − Salidas
\`\`\`

El conjunto fijo contiene \`5:3:33, 8:3:7, 7:4:16, 5:2:4, 6:2:5, 4:2:3, 11:2:12, 12:2:14\`. **Su orden es empresa:banco:cuenta**. Esta exclusión es por cuenta completa; no evalúa fila por fila la disponibilidad actual. No cambia la tarjeta Caja Recaudación. Un saldo negativo con caja inicial cero puede ser resultado de esta fórmula y no prueba por sí mismo un error de suma o falta de dinero real.

### Gastos y ganancias complementarios

${fn('f_get_tb_ruta_operacion_gastos_salida_v2')} separa comisión bancaria de salida, excluye flujos Directo/Retorno/Retorno Directo, conserva contexto de salida y cambia atribución entre vivo e histórico. No añadirlo ciegamente otra vez si Gastos ya incluye esa pierna.

${fn('f_get_tb_ruta_operacion_ganancias_efectivizacion_v2')} aplica a Scotiabank empresa/cuenta 5/33 y 8/7, y BanBif 7/16. Trabaja con depósito del día anterior a consulta (lunes resta dos días, domingo resta uno: ambos apuntan a sábado). Modalidad Mismo Día exige pago en fecha del depósito; Día Siguiente, en fecha consultada; sólo pagadas y ganancia no negativa. En vivo agrega comisión de deuda cobrada, en histórico no agrega ese complemento. No usa aquí un calendario general de feriados. No convertir esta excepción en fórmula de todos los bancos.

## 4. SafetyPay

${src('use-bancaria-safetypay-kpi.ts')} consume ${fn('f_get_tb_ruta_operacion_kpi_safetypay')}. La ruta activa puede ser SafetyPay bajo URL Interbank.

La función separa \`ingreso_periodo\`, \`salida_periodo\` y \`pendiente_actual\`. Para vivo, ingreso sin cierre de ingreso, registrado desde apertura, y global abierto o derivado; salida pagada desde apertura con sus condiciones de cierre/derivación; pendiente conserva cierre global abierto. Excluye retenidas, eliminadas y flujos directos/retornos indicados en el cuerpo.

Recaudación y ganancia se reconocen en el período de ingreso; salidas y gasto de salida, en el período de pago. Esto evita arrastrar como nueva recaudación cualquier operación que aún deba salir. Histórico admite IDs de cierre global/ingreso/salida y un fallback por día Lima del cierre. **Total Transferencia cuenta transferencias, no soles.** Empresas Derivadas agrupa importes de salidas pagadas por destinatario.

Si no hay nuevos ingresos después de la apertura, no se justifica que el KPI vuelva a sumar todo el histórico por el simple hecho de existir operaciones pasadas. Confirmar con filas, fechas y cuerpo remoto antes de diagnosticar una incidencia de producción.

## 5. Retención y abono: autoridades que coexisten

${fn('f_get_tb_operacion_retencion_hardcodeada')} clasifica ocho tuplas. **Su orden conceptual es empresa:cuenta:banco**, distinto del conjunto frontend. BCP usa ventana del día calendario en Lima desde 00:00, sin calendario hábil en ese helper. Scotiabank/BanBif usan ciclo móvil con límite 21:00 según la hora actual. Ese helper devuelve fuera de horario falso y no consulta reglas de abono. Lo usan registro/importación en las ramas trazadas.

${fn('f_get_tb_operacion_clasificacion_horaria')} y ${fn('f_get_tb_operacion_clasificacion_horaria_ruta')} siguen coexistiendo. La variante por ruta conserva una ventana ayer 21:00 → hoy 21:00 diferente de la ventana móvil del helper hardcodeado. Identificar el consumidor antes de explicar por qué una fila está retenida.

${src('12.recaudacion_cortes_abonos.sql')} introduce calendario, reglas de abono, lotes y operaciones de lote. Las reglas contienen ruta/empresa/cuenta, hora de corte, base DEPOSITO/CORTE, días hábiles, hora de liberación, automatización y estado. El cálculo de días hábiles usa calendario administrado y fallback lunes-viernes.

La migración declara valores iniciales: SafetyPay dos días hábiles a las 14:00; Scotiabank/BCP cero días; BanBif uno; corte/liberación 21:00 y base CORTE para Scotia/BanBif; BCP 00:00 y base CORTE. **Son valores del script, no lectura de la configuración instalada de todas las cuentas.** No afirmar que «BCP siempre libera al día siguiente» o que «BanBif siempre usa exactamente la misma ventana» sin contrastar el camino activo, lote y configuración.

El archivo contiene programación de cierre a las 22:30 Lima (\`30 3 * * *\` UTC), y funciones de corte/liberación. No se verificó instalación, estado o ejecuciones de cron. Que exista configuración de abono no demuestra que todos los KPI y el Saldo Banco dejen de usar listas fijas.

## 6. Pago Deuda: principal, retorno y comisión

Transferido crea salida del principal; devolución/match registra o reclasifica ingreso de retorno; cobro de comisión crea su movimiento específico en la cuenta habilitada receptora. La ganancia de comisión se atribuye a **esa cuenta**, que puede diferir del banco solicitado por el cliente y del banco que recibió su devolución.

No sumar el principal devuelto como ganancia. La corrección transversal del KPI v2 excluye Pago Deuda de depósito−transferencia y usa \`monto_ganancia\` de PAGO_DEUDA_COMISION Pagado. La suma de comisiones de solicitudes todavía no cobradas o cobradas en otra cuenta no tiene por qué igualar Ganancias de Habita–BBVA.

El match individual reserva familia/retorno, valida DNI y ±24 h, y reutiliza el ingreso de efectivización si ya existe. Al reclasificarlo como PAGO_DEUDA_DEVOLUCION se eliminan gastos/ganancia comerciales previos que no correspondan, sin insertar de nuevo el ingreso completo. Match múltiple distribuye el único retorno en tabla puente. Detalle y guardas en 05 y contratos en 02.

## 7. Cierre de caja y atribución

${fn('f_post_tb_caja_operativa_cierre')}:

1. Reserva la caja con FOR UPDATE NOWAIT; contención puede retornar \`CIERRE_EN_PROCESO\`. No confundir con todos los errores 55P03.
2. Determina fecha de cierre del servidor y lee KPI v2 antes de congelar; combina snapshot con datos económicos calculados por servidor.
3. Persiste \`tb_caja_operativa_cierre\` con apertura/cierre, importes, conteos y snapshot.
4. Ejecuta ${fn('f_sync_tb_operacion_cierre_atribucion_v2')} para distinguir ingreso y salida; trata familias de deuda, derivados y retenciones.
5. Asocia movimientos elegibles; no cierra indiscriminadamente ingresos retenidos ni movimientos de procesos pendientes/rechazados excluidos por las guardas.
6. Pone acumulados **incluido saldo inicial** a cero y mueve \`fecha_apertura\` a ahora. No se verificó un arrastre automático universal de caja actual a caja inicial; esta función no debe describirse así.
7. Sincroniza metadatos de ruta/histórico y devuelve resultado. Tiene una rama idempotente cuando no hay nueva actividad desde el último cierre.

La asociación de Pago Deuda distingue SOLICITUD por ingreso, BANCO por salida y RETORNO por ingreso. Las ramas de BANCO contemplan devolución o estados Procesado/Pagado con enlaces/importe devuelto suficientes. No deducir elegibilidad únicamente del nombre Pagado.

Una operación con ingreso ya cerrado puede seguir pendiente de pago; su salida pertenece a otro ciclo. Un depósito de ayer registrado hoy puede formar parte de la recaudación/ganancia actual. El histórico no debe reconstruirse sumando sólo depósitos del día.

Hay funciones de cierre por ruta y reapertura con guardas, inventariadas en 02. Su presencia no autoriza al futuro agente a usarlas ni garantiza cierre uniforme por calendario para todas las cuentas.

## 8. Histórico y exportación

### Diferencias del lector histórico que requieren contraste

${fn('f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2')} **no es una copia congelada del lector vivo**. Devuelve Caja Inicial y Caja Actual desde el cierre persistido, reconstruye importes con atribución y fallback global para registros antiguos, y fija Pendiente Transferencia/Pendiente Depositar en cero en su proyección.

En el cuerpo revisado, Ganancias histórico conserva la expresión comercial por proceso; no aparece la misma exclusión general de Pago Deuda ni el agregado de movimientos PAGO_DEUDA_COMISION del v2 vivo. Las cuentas especiales pueden recibir además un reemplazo frontend de ganancias por fecha. **No está verificada la paridad entre vivo, snapshot y reconstrucción histórica de comisiones de deuda.** Se necesita un caso controlado con comisión cobrada en ese cierre; no afirmar que la corrección viva ya se aplica idénticamente al histórico.

Los contadores históricos de Total Efectivizacion y Total Pago Deuda se calculan con COUNT/FILTER de servicio sobre el conjunto de procesos por ruta/cuenta; esos filtros no exigen las banderas de atribución del cierre que sí condicionan importes. **Riesgo inferido:** el conteo puede abarcar un ámbito mayor al cierre seleccionado. Debe contrastarse con datos; no es evidencia de movimientos de dinero duplicados.

En la página bancaria actual se usa \`f_get_reporte_cierre\`; para histórico, ${src('reporte-cierre-caja.service.ts')} ensambla datos con varias RPC. En Reportes, el componente operacional también toma ese ensamblador histórico. No documentar el servicio histórico como simple llamada única a \`f_get_reporte_cierre\`.

La construcción histórica combina:

- Bandeja unificada y Pago Deuda con límites **por fecha de cierre** en Lima.
- Movimientos por caja y fecha de cierre; excluye retenidos y aplica agrupación de UI.
- KPI v2 de cierre y gastos por **ID de cierre**.
- Ganancias especiales por fecha/contexto cuando aplica; SafetyPay por ID con sus propias reglas.
- Deduplicación por ID de proceso, clasificación de flujo y separación de secciones/pagados/pendientes. Conserva nombres POS y Empresa POS.

\`f_get_tb_reporte_cierre_caja_bandeja\` puede devolver todos los cierres del día, no sólo uno. **Riesgo a comprobar:** con dos cierres de una cuenta el mismo día, filas filtradas por día pueden abarcar ambos mientras KPI consulta uno. No se ha demostrado un error de datos, pero una comparación financiera debe resolver ese ámbito antes de declarar conciliación.

El reporte contiene secciones de efectivización, derivados, POS, deuda y movimientos; las estructuras históricas también conservan pendientes. No asumir que todos los exportadores incluyen únicamente Pagado: revisar sección y consumidor. Las columnas de comercio POS son descriptivas y no cambian importes o reglas de inclusión.

## 9. Agrupación de Movimientos y evidencia

${src('bancaria-bandeja-data.ts')} agrupa por \`id_operacion_proceso\` y toma con \`find\` el primer INGRESO y la primera SALIDA del grupo, no la suma de todos los asientos del mismo signo. Los manuales sin proceso permanecen separados. **Inferencia de riesgo:** si un proceso tiene más de un ingreso/salida del mismo signo, el monto mostrado podría no representar su total bruto. No se comprobó si ocurre en datos reales; la conciliación debe conservar el detalle antes de agrupar.

«Pendiente Transferencia» es un pasivo operativo estimado por reglas de procesos; no existe evidencia aquí para equipararlo sin más a «depósitos pendientes de ingresar al banco». Definir ese segundo término con el negocio antes de crear otro indicador.
`);

write('05-ciclo-vida.md', `# 05. Ciclo de vida de una operación

${banner}
## 1. Efectivización bancaria

\`\`\`mermaid
flowchart TD
  A[Archivo / registro manual] --> B[Mapeo + validación + duplicidad]
  B --> C[Proceso y reglas aplicadas]
  C --> R[Retenido / fuera de horario según ruta]
  C --> P[Pendiente elegible]
  R --> P
  P --> D[Derivar atención]
  P --> S[Registrar pago]
  D --> S
  P --> Q[Match Pago Deuda / Directo según condiciones]
  S --> M[Movimientos + deltas de caja]
  Q --> M
  M --> H[Atribución y cierre por pierna]
  H --> E[Histórico + PDF / Excel]
\`\`\`

Las flechas resumen rutas posibles, no un autómata que permita cualquier transición. Cada RPC impone condiciones, cierres, estado y actor. El diagrama no implica que toda fila importada genere exactamente el mismo asiento en todos los servicios.

### Captura y normalización

${src('bancaria-excel-upload.tsx')} utiliza ${src('excel-parser.ts')}; convierte cabeceras/formatos a campos y entrega payload al backend por el servicio. Un contador de filas detectadas es resultado de precarga, no prueba de registros insertados; procesados, omitidos y errores son etapas distintas.

El parser admite rutas/formatos específicos, incluido TXT BCP, XLS/XLSX y formatos HTML bancarios. BCP histórico tiene mapeo por Descripción operación con filtro EFECTIVO y número/hora de operación; el TXT tiene tratamiento dirigido de documento/trama. No extender reglas BCP a otros bancos.

En SafetyPay el mapeo actual toma **Referencia** para código de operación. Mantiene alias de documento e importe y fecha Fecha/Pagado; Pagado es encabezado de fecha/hora, no el campo Estado. El formato nuevo con fecha localizada y AM/PM tiene tratamiento distinto del legado. Se preserva texto/cero inicial en las ramas específicas; el backend filtra estados bancarios admitidos (Pagado/Compra Completada) en vez de considerar cualquier fila válida por tener cabeceras.

### Duplicidad

La clave no incorpora empresa/cuenta bancaria en el predicado revisado: además del DNI, esas dimensiones quedan fuera de esa comprobación concreta. Revisar con negocio el alcance de unicidad del identificador antes de reutilizar esta validación como regla de conciliación externa. El cast de fecha directo a date depende de la zona horaria de la sesión si el valor es timestamptz; no fija explícitamente Lima en ese predicado.

En ${src('03.operacion_proceso_y_excel.sql')} se compara servicio + código de operación + monto a dos decimales. **No incluye DNI**. La ventana es fecha de depósito candidata ±7 días inclusivos: hasta 15 fechas calendario, no «los últimos siete días desde ahora».

Para servicio SafetyPay, códigos enteramente decimales se comparan quitando ceros iniciales; todo ceros normaliza a 0. Se mantiene cadena, no conversión a Number; alfanuméricos conservan su semántica. Se normaliza tanto entrada como comparación almacenada y se usa bloqueo advisory transaccional con clave compatible. Los demás servicios no heredan esta regla de ceros. Se conserva el código original almacenado.

**Pendiente crítico:** cambiar el origen de Operación/Id. de operación a Referencia puede cambiar el identificador semántico, no sólo su formato. Quitar ceros no iguala dos identificadores diferentes del mismo movimiento. Antes de una auditoría con histórico mixto hacen falta archivos pareados y política de equivalencias; no se modificaron registros en este análisis.

### Registro y reglas

El proceso conserva cliente/documento, código y fecha de banco, carga, servicio, comunidad/modalidad, tasas, resultados, ingreso/salida y ruta. La selección de reglas y cuentas puede ocurrir en distintos helpers; no recalcular pasado con el catálogo actual. Los movimientos enlazados alimentan caja y KPI con las exclusiones de 04.

### Atención, derivación y pago

La atención puede seguir en la cuenta inicial o derivarse; quedan origen y destino. El pago actualiza estado/fecha, crea o ajusta movimiento de salida y recalcula/delta caja según rama. El banco que recibió recaudación y el que pagó no tienen por qué ser iguales.

POS Solicitado aparece como Pendiente en el banco que lo atenderá. Ese rótulo no modifica el estado almacenado. Reiniciar, Directo y rollback son operaciones diferentes con guardas; no deben interpretarse como «deshacer cualquier transferencia bancaria».

## 2. POS y Link Pago

En ${src('asistida-solicitud-form.tsx')} y ${src('asistida-operational-board.tsx')}, la solicitud contiene proveedor/comercio, datos de cliente/tarjeta, depósito, comisión y cuenta de atención. \`f_post_tb_operacion_asistida\` registra la solicitud; no equivale a pago ni añade por sí misma el asiento de pago a caja. La opción POS sin envío usa una función separada.

Al ser atendida desde el banco sigue las guardas de pago y posterior cierre. Los reportes deben conservar proveedor/Empresa POS y empresa/cuenta bancaria separadamente. Eliminar POS Pagado requiere administrador/jefe y validaciones backend de actor y cierres: revierte movimientos abiertos elegibles y conserva evidencia; no cancela pago en proveedor ni devuelve dinero al cliente.

## 3. Pago Deuda: familia y fases

${src('04.pago_deuda.sql')} y ${src('pago-deuda-board.tsx')} modelan varias filas relacionadas:

| Fase | Evidencia interna / efecto | Qué no demuestra |
|---|---|---|
| SOLICITUD | Pedido del cliente, importe, condiciones, cuenta de comisión y actor. | Que ya se transfirió dinero. |
| BANCO / transferido | Fila de atención de la deuda y salida del principal; estado Procesado en el flujo. | Que el cliente devolvió o pagó comisión. |
| RETORNO | Efectivización enlazada y reclasificada; ingreso de devolución. | Que todo el principal es ganancia. |
| Comisión cobrada | Movimiento PAGO_DEUDA_COMISION en cuenta configurada y flag de registro. | Que toda solicitud del día se cobró en ese banco. |
| Finalización | Estado/pasos internos de operación completada bajo guardas. | Prueba independiente del extracto bancario. |
| DIRECTO_CAJA / RETORNO_DIRECTO | Alternativas explícitas con reglas de movimientos y exclusiones propias. | Equivalencia con una transferencia ordinaria o con otro retorno adicional. |

El helper de familia ordena bloqueos; el de cajas reserva únicamente las cajas implicadas con orden estable y timeout. La concurrencia entre empresas no desaparece si comparten una caja involucrada. Los reintentos acotados atienden 55P03 en funciones permitidas, no errores arbitrarios ni una transferencia externa.

### Match individual

${fn('f_patch_tb_pago_deuda_match')} resuelve solicitud a hijo bancario cuando corresponde; reserva retorno/familia; exige efectivización pendiente sin otro match ni salida incompatible, documento coincidente y depósito dentro de ±24 h del hito de deuda. Si el retorno ya estaba enlazado al mismo destino, contempla idempotencia.

Actualiza importes/enlaces de deuda y padre; convierte el retorno en Pago Deuda/RETORNO/Pagado con transferencia equivalente a depósito y comisión comercial cero. Si existía ingreso de efectivización lo reclasifica/reutiliza y corrige gasto/ganancia previos; si no, crea el ingreso mediante helper. El efecto esperado es un único principal entrante. Excepciones dentro de la transacción evitan publicar pasos parciales.

### Match múltiple

${fn('f_patch_tb_pago_deuda_match_multiple')}:

1. Exige entre 2 y 20 IDs sin nulos ni repetidos; ordena y bloquea retorno, deudas y familias.
2. Reintento con la misma distribución ya existente devuelve resultado; con otros IDs, rechaza.
3. Retorno: Efectivizacion Pendiente, positivo, fecha de depósito, sin match/cierre y máximo dos decimales.
4. Deudas: Pago Deuda, flujo BANCO, Procesado, abiertas, saldo pendiente positivo, familias distintas y mismo DNI del retorno.
5. Banco de cada deuda compatible con banco de ingreso del retorno y plazo ±24 h; suma exacta de pendientes = depósito del retorno.
6. Reutiliza una vez el flujo contable individual; inserta distribuciones por saldo y actualiza deudas/padres en la misma transacción.

Ejemplo funcional: pendientes S/1,000 y S/2,000 + retorno S/3,000 → un ingreso de S/3,000 y atribuciones S/1,000/S/2,000. La marca de conciliación describe el enlace; no sumar S/3,000 en ambas deudas ni tratarlo como ganancia. No es un matcher libre de pagos parciales arbitrarios: la suma seleccionada debe coincidir.

## 4. Movimientos manuales y directos

Ingreso/salida manual permite registrar otros conceptos y transferencias internas según configuración. Su proceso puede ser nulo; los KPI v2 sólo toman determinadas categorías manuales (OTROS), mientras el listado puede mostrar otras. Por ello, sumar toda la tabla Movimientos sin filtrar no reproduce necesariamente un KPI.

Directo Caja y sus reversiones tienen funciones propias. Eliminar movimiento sin proceso, eliminar operación asistida y rollback Excel recorren guardas distintas. Mantener motivo, usuario, carga y cierres para explicar el origen de un cambio; no inferir que una eliminación de UI es DELETE físico de toda evidencia.

## 5. Cierre y consulta posterior

Se fija snapshot, se asignan cierres por ingreso/salida y se abre un ciclo nuevo con acumulados reiniciados. Retenidos o fases no elegibles pueden continuar; una salida posterior no vuelve a crear recaudación del ciclo anterior. Reportes construye histórico por caja, fecha y/o ID de cierre según lector.

La operación que desaparece de la bandeja abierta puede seguir existiendo en histórico, otro contexto de cuenta, Retenidos, Eliminados o una familia enlazada. Investigar identidad y todos los vínculos antes de concluir que se perdió. Las exclusiones y excepciones se describen en 04; falta probarlas con fixtures/consultas de un entorno autorizado en una fase posterior.
`);

write('06-vision-agente.md', `# 06. Visión conceptual de conciliación bancaria y auditoría

${banner}
**Todo este documento es Propuesto**, salvo las referencias a limitaciones actuales descritas en 01–05. No hay un agente implementado, proveedor elegido, arquitectura final, tablas nuevas aprobadas ni autorización de cambios económicos automáticos.

## Objetivo y usuario

Dar al administrador una revisión explicable de recaudaciones, pagos y caja antes del cierre definitivo, para reducir omisiones y localizar diferencias. Complementa al sistema operativo; no reemplaza banco, cajero, aprobación ni contabilidad. La condición de acceso sólo administrador es el alcance conceptual solicitado; permisos concretos y datos visibles siguen pendientes de definición.

## Dos evidencias independientes

Se contemplan **archivo de recaudaciones** y **archivo de transferencias/salidas**, cargables en momentos diferentes. Cada uno tiene cobertura de cuentas, fechas, horarios, estados y filtros propios. Un archivo no recibido, parcial o fuera de período debe producir «evidencia insuficiente», no una acusación de ausencia de dinero.

Los formatos finales aún no se conocen. Antes de comparar hay que documentar columna de identificador, referencia, documento, importe, moneda, fecha/hora/zona, estado y eventuales anulaciones/agrupaciones. No se aprueba aquí reutilizar indiscriminadamente el importador que crea operaciones: analizar un extracto no debe registrar pagos o duplicar recaudaciones.

## Resultado de negocio esperado

| Recaudación | Resultado conceptual | Evidencia mínima para sostenerlo |
|---|---|---|
| Encontrada y atendida | Coincidencia de ingreso, atención y contexto | Identidad, cuenta/moneda, importe y tiempo compatibles; salida se evalúa por separado. |
| Encontrada pendiente | Pendiente de atención o revisión | Estado real, retención/disponibilidad y cobertura; no toda espera es incidencia. |
| Sin operación identificada | Observación investigable | Archivo válido y búsqueda trazada; no afirmar que se perdió dinero. |
| Importe diferente | Diferencia cuantificada | Valores de ambas fuentes y regla de comparación; no confirmar por parecido. |
| Posible duplicado | Alerta de ambigüedad | Repetición de identidad/contexto o vínculos incompatibles; mismo monto no basta. |

| Salida | Resultado conceptual | Precaución |
|---|---|---|
| Coincidente | Pago compatible con evidencia bancaria | Distinguir principal, comisión, gasto y transferencia interna. |
| Diferente | Importe y diferencia explicados | Revisar pago parcial, agrupado, cargo bancario o formato. |
| Pagado sin salida identificada | Falta de evidencia dentro de cobertura | No equivale a pago inexistente si extracto incompleto o fuera de corte. |
| Salida sin operación | Movimiento pendiente de atribución | Puede ser otro concepto, cuenta, proveedor, reversión o traslado. |
| Pendiente con salida bancaria | Desfase de estado o asignación por revisar | No cambiar automáticamente estado ni confirmar otro pago. |

Una recaudación puede estar conciliada como ingreso y seguir sin evidencia suficiente de su salida. También puede haber una salida real con estado interno desfasado. Esas dimensiones deben poder explicarse por separado.

## Casos que el dominio exige contemplar

- Un proceso en dos ciclos: ingreso ya cerrado y salida posterior.
- Depósito de ayer registrado hoy; corte 21:00, feriados/configuración y abono futuro.
- Derivado entre empresas/cuentas/bancos: reconocer recaudación y atención donde corresponde.
- POS solicitado en una pantalla y pendiente en otra; proveedor/comercio frente a cuenta bancaria.
- Pago Deuda: una solicitud/familia, principal transferido, retorno único o distribuido, comisión cobrada en otra cuenta.
- Un retorno contra varias deudas; pagos/transferencias agrupados o parciales. Las reglas de matching futuras no están definidas aún por esta propuesta.
- Operaciones eliminadas, rollback, reapertura e historial de cambios.
- Movimientos manuales, directos, internos y gastos que no corresponden a una transferencia de cliente.
- Códigos con ceros, campos vacíos, formatos de fecha y cambio de identificador SafetyPay a Referencia.
- Varias cajas/cierres de la misma cuenta/día, sin equiparar día bancario y ciclo interno.

## Responsabilidad determinista y papel de IA

La comparación de identidad, importes, moneda, períodos, reglas y vínculos debe ser trazable y reproducible. Una coincidencia exacta exige criterios aprobados; coincidencias múltiples requieren revisión y no una elección silenciosa por el modelo. No se define aquí el algoritmo, puntaje ni tolerancia.

La IA podría explicar resultados ya sustentados, resumir observaciones, relacionar contexto de retención/cierre, priorizar revisión y responder preguntas con referencias a evidencia. **No es fuente de verdad de que una transferencia ocurrió**, no decide pagos, no cambia estados, no elimina, no cierra cajas ni aprueba una incidencia por su cuenta.

## Explicación mínima de una observación

Un administrador debería poder ver qué archivo/fila y qué operación/movimiento/cierre se compararon, valores de ambas fuentes, cuenta/banco, período, criterio aplicado, diferencia, alternativas ambiguas y motivo del resultado. Si falta algo, debe verse explícito. La precisión monetaria no debería depender de una interpretación lingüística.

Se propone distinguir coincidencia sustentada, pendiente operativa justificada, diferencia, ambigüedad y evidencia insuficiente; son categorías conceptuales, **no nuevos estados de \`tb_operacion_proceso\` aprobados**. La severidad necesita criterios del negocio; el importe alto por sí solo no demuestra fraude.

## Preguntas futuras del administrador

- ¿Qué recaudaciones están pendientes y cuáles continúan retenidas de forma esperada?
- ¿Qué depósitos bancarios no tienen operación identificada dentro de esta cobertura?
- ¿Qué pagos internos carecen de salida identificada y qué evidencia falta?
- ¿Qué transferencias difieren y por cuánto, separando principal de gastos?
- ¿Qué operaciones pueden estar duplicadas y qué identificadores lo sugieren?
- ¿Por qué una operación de Scotiabank permanece retenida según su regla y ciclo?
- ¿Cómo se distribuyó este retorno entre varias deudas y dónde se cobró su comisión?
- ¿Qué diferencias deben revisarse antes del cierre y cuáles corresponden a otro período?

Las respuestas deben mostrar alcance temporal y fuentes; «no encontrado en este archivo» es diferente de «no existe».

## Confidencialidad y revisión humana

Los documentos, cuentas y movimientos son información sensible. La futura solución necesita definir minimización, enmascaramiento, acceso por rol, retención de archivos y trazas, así como qué información puede salir del entorno. No se decide proveedor ni política definitiva ahora. Una revisión por usuario autorizado conserva responsabilidad sobre decisiones financieras y tratamiento de incidencias.

## Condiciones para una siguiente etapa

Conseguir formatos bancarios representativos y cobertura documentada; acordar identificadores y reglas de ambigüedad; contrastar funciones instaladas y períodos; reproducir casos señalados en 07; definir roles, trazabilidad y confidencialidad. Sólo después evaluar alternativas técnicas y proveedor, mediante otra solicitud. Este documento no convierte esas decisiones pendientes en tareas de desarrollo ya autorizadas.
`);

write('07-vacios-preguntas.md', `# 07. Vacíos de información y preguntas pendientes

${banner}
## Límites de esta investigación

Se inspeccionó código local y definiciones SQL activas; no se consultó Supabase, DOM, extractos nuevos ni datos de producción. No se ejecutaron pruebas de negocio, descarga de PDF/Excel, escrituras o compilación. Los antecedentes conversacionales no certifican el estado instalado. Las referencias de funciones del inventario fueron resueltas en el conjunto rastreado, pero esto no equivale a inventario completo del catálogo remoto.

Los riesgos siguientes son **comportamientos de código que requieren contraste** o **preguntas de negocio**, no errores financieros demostrados. No se corrigió ninguno en esta etapa.

## Comprobaciones prioritarias

Dos contrastes adicionales importantes: el lector histórico no reproduce el agregado de comisiones cobradas del KPI vivo y sus contadores no aplican la misma atribución que los importes. Comparar vivo antes del cierre, snapshot, RPC histórica y descarga antes de concluir que son equivalentes. Además, la duplicidad compara fechas con cast directo a date: verificar zona horaria de sesión/función, ya que ese cast no fija explícitamente Lima.

| Prioridad | Hallazgo / pregunta | Evidencia actual | Qué permitiría cerrarlo |
|---|---|---|---|
| Alta | ¿Qué cuerpo SQL y ACL están instalados en desarrollo/producción? | Hay funciones sobrecargadas, scripts con evolución y código local. | Lectura autorizada de catálogo \`pg_proc\`, \`pg_get_functiondef\`, ACL/RLS y versiones; comparar firma/hash, sin ejecutar instaladores. |
| Alta | ¿Movimientos puede tener varios ingresos o salidas por proceso? | El frontend toma primero de cada signo, no suma todos. | SELECT detallado por proceso/dirección y caso representativo; comparar bruto vs UI. |
| Alta | ¿Hay varios cierres de una cuenta el mismo día? | Históricos de filas por día; KPI por ID; listado admite varios cierres. | Fixture o SELECT por caja/día y descargas por cada cierre; comprobar duplicación o ámbito correcto. |
| Alta | ¿Qué representa exactamente Saldo Banco para el negocio? | Fórmula UI distinta del SQL v2 y del saldo persistido; retención de cuenta completa en lista fija. | Definición aprobada con ejemplo de apertura, recaudación retenida/liberada, salida y cierre. |
| Alta | ¿Todas las RPC validan actor y ámbito con JWT? | Controles UI y algunas guardas; lector asistido usa ID de usuario de consulta. | Revisión puntual de SECURITY DEFINER/search_path/GRANT/RLS y pruebas negativas por rol sin ampliar permisos. |
| Alta | ¿Cómo relacionar códigos anteriores de SafetyPay con Referencia? | Mapeo actual Referencia; normalización quita ceros, no transforma otro identificador. | Archivos pareados del mismo movimiento, diccionario y decisión de transición/histórico. |
| Alta | ¿Qué reglas de abono, retención y cron están vigentes? | Configuración nueva coexiste con helpers/listas fijas y variantes 21:00. | Configuración y jobs activos, consumidores reales y ejemplos límite antes/después de corte y abono. |
| Media | ¿La atribución de comisión de deuda coincide con cobro bancario real? | KPI usa movimiento PAGO_DEUDA_COMISION en cuenta receptora. | Extracto de cuenta de comisión, vínculo de familia y fecha de cobro; casos comisión parcial/extra/anulada. |
| Media | ¿Qué significa «pendiente de depositar»? | Pendiente Transferencia calcula atención de salida, no depósitos por ingresar al banco. | Definición de negocio diferenciada y evidencia de origen. |
| Media | ¿Fin del día incluye fracciones de segundo? | Filtros frontend hasta 23:59:59-05:00. | Casos 23:59:59.xxx y definición de intervalo inclusivo/exclusivo por RPC. |
| Media | ¿Todas las tarifas históricas están preservadas? | Proceso copia tasas/resultados; catálogos pueden cambiar. | Operaciones antes/después de edición; verificar campos nulos heredados y políticas de recálculo. |
| Media | ¿La reapertura altera reportes ya emitidos de forma trazable? | Hay funciones de reapertura y guardas UI por banco. | Caso controlado de cierre/reapertura/nuevo cierre y evidencia histórica autorizada. |

## Archivos bancarios y cobertura

Se conocen alias y parseadores operativos del repositorio, pero **no un contrato validado de dos extractos de auditoría por cada banco**. Para BCP, BBVA, Scotiabank, BanBif, Interbank y SafetyPay se necesita documentar:

1. Formato real, versión y procedencia de recaudaciones y transferencias/salidas; hoja, cabeceras, filas de título/total y codificación.
2. Cuenta y moneda a que corresponde; fechas de inicio/fin, zona horaria, filtros de descarga y estado bancario incluido.
3. Identificador único estable: operación, referencia, autorización o correlativo; preservación de ceros y alcance de unicidad por banco/cuenta/día.
4. Fecha de operación frente a fecha valor/abono; hora ausente, redondeos, reversos, anulados y cargos separados.
5. Si una transferencia agrupa clientes, varios pagos cubren una operación o un retorno cubre varias deudas; cómo se identifican las partes.
6. Archivos completos, parciales, recargados o solapados y evidencias de integridad/cobertura.

No asumir que dos filas iguales son doble movimiento, ni que dos archivos con columnas distintas representan la misma clave. Un archivo ausente no es una salida ausente.

## Criterios de coincidencia todavía no aprobados

- Clave exacta por banco/cuenta/moneda y evidencia para enlazar ingreso con proceso y salida con atención.
- Papel del DNI: la duplicidad de importación actual no lo usa, mientras el match de deuda sí; no unificar esas reglas sin decisión.
- Tolerancia monetaria: céntimos, tasas, gasto separado y diferencias por tipo de cambio. No hay tolerancia de conciliación externa aprobada.
- Ventana temporal: depósito, registro, fecha valor, corte y ciclo. La ventana de duplicidad ±7 días y match ±24 h no son políticas de conciliación bancaria general.
- Ambigüedad: varios candidatos, mismo monto, códigos vacíos, IDs reutilizados, cruce de cuentas y retornos distribuidos.
- Tratamiento de anulados, reversos bancarios y eliminados internos: cuándo mantienen evidencia y qué se considera pendiente de revisión.
- Qué significa conciliar sólo ingreso, sólo salida o la atención completa; quién confirma y con qué sustento.

## Permisos, auditoría y confidencialidad

¿Administrador global o ámbito por empresa/sede/cuenta? ¿Qué acceso conserva jefe de tienda? ¿Quién puede cargar, ver datos completos, revisar, resolver y exportar observaciones? ¿Cómo se prueba una negativa de permisos sin utilizar credenciales de otro usuario no autorizadas?

¿Qué documento/fila original se conserva, por cuánto tiempo y con qué inmutabilidad? ¿Qué cambios deben dejar usuario, fecha, criterio, versión de regla y explicación? ¿Qué datos se enmascaran? ¿Dónde se pueden procesar y qué podría enviarse a un proveedor externo? ¿Cómo se corrige una conclusión manteniendo trazabilidad? Estas decisiones siguen abiertas; no se crearon tablas o políticas.

## Matriz de validación para una futura fase autorizada

| Caso | Comparaciones mínimas |
|---|---|
| Depósito de ayer registrado hoy | Importe, ambas fechas, apertura, cierre de ingreso, ganancia y salida posterior. |
| Pago después del cierre de ingreso | Un solo ingreso histórico y salida en ciclo correspondiente. |
| Retención BCP / corte Scotia-BanBif | Antes/en/después de 00:00/21:00; fin de semana/feriado; helper activo y lote/configuración. |
| SafetyPay sin nuevas filas tras cierre | Recaudación nueva cero cuando corresponda; salida/pendiente antiguos tratados separadamente. |
| Ganancia especial Mismo Día/Día Siguiente | Sábado/domingo/lunes, fecha de depósito/pago y cuentas especiales exactas. |
| POS Solicitado/Pagado/Eliminado | Estado real vs visual, ámbito de usuario, movimiento y exportación con ambas empresas. |
| Deuda individual / retorno repartido | Principal único, puente de distribución, comisión en cuenta receptora, cierre y reintento. |
| Dos cierres en un día | Filas de cada ID frente a rango del día y totales de cada archivo. |
| Varios movimientos por proceso | Detalle bruto frente a agrupación visual y KPI. |
| Duplicidad SafetyPay | Ceros, alfanuméricos, monto centavos, ±7 días y cambio a Referencia; otros bancos conservados. |
| Exportes | PDF/Excel actual e histórico, ausencia de nombres POS, totales, secciones pendientes y alineación. |
| Concurrencia y permisos | Mismo/diferente recurso de caja, timeout/idempotencia, rollback y actor no autorizado. |

Esta matriz es documentación de comprobaciones futuras, no una batería ejecutada ni autorización para alterar datos. Priorizar los casos que afecten la conclusión financiera antes de elegir una solución de IA.
`);

const manifest = { fecha_corte: '2026-11-19', metodo: 'Análisis estático; sin consultas ni escrituras en DB; sin exploración de archivo-historico', archivos: hashes,
  estadisticas:{ archivos_frontend:inv.frontFiles.length, servicios_catalogo:inv.serviceFiles.length, archivos_sql:inv.sqlFiles.length, nombres_rpc:Object.keys(inv.consumers).length, nombres_alcanzados:new Set(defs.map(d=>d.name)).size, definiciones:defs.length, sin_definicion:inv.missing } };
fs.writeFileSync(dir+'/fuentes-verificadas.json', JSON.stringify(manifest,null,2)+'\n');
const mutated = files.filter(f=>crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex')!==hashes[f]);
if(mutated.length) throw new Error('Fuentes cambiadas durante documentación: '+mutated.join(', '));
console.log(JSON.stringify({directorio:dir,documentos:fs.readdirSync(dir).map(f=>({archivo:f,bytes:fs.statSync(dir+'/'+f).size})),fuentesSinCambios:files.length}));
