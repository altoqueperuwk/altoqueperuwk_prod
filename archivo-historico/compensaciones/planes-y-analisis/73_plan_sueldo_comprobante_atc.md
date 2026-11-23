# Plan de implementación y pruebas: sueldo y comprobante ATC

Fecha: 21/10/2026. Estado: ejecución parcial en desarrollo; **recorrido económico por DOM pendiente**.

## 1. Objetivo

Conciliar un bono aprobado de Atención al Cliente desde su fuente hasta el sueldo calculado, la aprobación, el pago, la reversa y el comprobante consultado por el colaborador. El resultado debe poder repetirse con dos actores administrativos autorizados y una cuenta ATC, con evidencias de base de datos, RPC y DOM que apunten a la misma liquidación y versión de cálculo.

Este documento especifica trabajo; no acredita pagos, premios ni comprobantes reales. No autoriza despliegue en producción ni decisiones económicas sobre personal real. El escenario de escritura por DOM debe usar una ficha, un período y movimientos **ficticios y aislados** en desarrollo. La asistencia que el usuario cargó para Ivonne se puede observar, pero no se debe convertir en una liquidación pagada de prueba.

## 2. Línea base comprobada en el repositorio

| Eslabón | Implementación actual | Hueco a cerrar |
|---|---|---|
| Fuente del bono | `30.compensaciones_preliquidacion_funciones.sql` consume eventos `APROBADO` por beneficiario y `periodo_imputacion`; genera detalle `EVENTO:<id>`. También calcula bonos automáticos, como puntualidad y Meta, por otras ramas. | Elegir un bono aprobado de prueba y verificar su clave de origen, importe, período y ausencia de duplicado. Para cada bono automático, verificar su rama propia; no buscarlo obligatoriamente como evento. |
| Cálculo y consulta | `f_get_tb_compensacion_liquidacion_simular`, `f_post_tb_compensacion_liquidacion_calcular` y `f_get_tb_compensacion_liquidacion`; la página `/compensaciones/liquidaciones` permite abrir mes y calcular. | Contrastar simulación, detalle persistido y totales con una cuenta independiente en centavos. Distinguir bloqueos reales de asistencia/configuración de defectos del motor. |
| Aprobación | `f_patch_tb_compensacion_liquidacion_aprobar` exige revisión por un actor distinto de quien calculó. | Probar la separación de actores y la negativa de autoaprobación en el backend y el DOM. |
| Pago | `f_post_tb_compensacion_pago` admite pago total o por componentes, saldo y referencias únicas; el detalle UI permite registrar pagos. | Probar parcial y final, persistencia, actualización de estado, desglose y límites de saldo. |
| Reversa | Existe `f_post_tb_compensacion_pago_reversar`; la consulta muestra movimientos de reversa. `liquidaciones.service.ts` y `liquidacion-detail-modal.tsx` no ofrecen acción para iniciarla. | Incorporar una acción autorizada de reversa para cada pago reversible, con referencia, motivo y confirmación; refrescar saldo, estado e historial. |
| Comprobante | `comprobante-sueldo.ts` genera un **HTML descargable**, comprueba cabecera, detalles y movimientos netos en centavos. El detalle lo ofrece en estados `APROBADA`, `PAGO_PARCIAL` y `PAGADA`. | Verificar el archivo descargado con datos persistidos y sesión propia; aclarar que es comprobante informativo, no boleta legal. No describirlo como PDF nativo. |
| Pruebas actuales | `comprobante-sueldo.test.ts` usa objetos simulados; `conciliacion-motor-backend.test.ts` prueba cálculo con rollback, sin aprobación ni pago. El plan 72 documenta ausencia de un período salarial de aceptación. | Ejecutar una secuencia integrada en desarrollo. Los tests existentes sirven de regresión, no de aceptación DOM completa. |

Archivos de trabajo: `src/features/compensaciones/liquidaciones/{liquidaciones-page,liquidacion-detail-modal,liquidaciones.service,comprobante-sueldo}.ts*`, `backend/backend_implementacion/{19,30,31}.compensaciones_*.sql`, `backend/backend_pruebas/17.validar_modelo_compensaciones.sql` y las pruebas de Liquidaciones. No modificar SQL ni tablas si el contrato instalado ya cumple; verificar primero la versión desplegada, las firmas y los permisos. Si se modifica una función, cumplir `AGENTS.md`: actualización en el archivo correspondiente, consulta `DROP FUNCTION IF EXISTS ...` al final y resumen de funciones afectadas. Los `ALTER TABLE` van junto a la creación de la tabla en el archivo 19.

## 3. Preparación y escenario de aceptación

1. Registrar commit, archivos modificados y hashes de las funciones instaladas. Confirmar por host/proyecto que la base es desarrollo y que `localhost:5173` apunta a ella. No imprimir credenciales ni reutilizar ejecutores históricos sin revisar sus efectos.
2. Inventariar períodos existentes, estados, cuentas de prueba y permisos efectivos. Registrar un manifiesto de IDs antes de la prueba. Si no hay período apto, crear uno **ficticio** en un espacio de datos aislado. No usar ni completar asistencia real de Ivonne/Nicolle para desbloquearlo.
3. Preparar una ficha ATC ficticia, asignación, reglas publicadas, asistencia y **un bono de prueba aprobado con trazabilidad**. El tipo, tarifa y período deben proceder de una configuración válida; calcular el importe esperado fuera del motor. Si se prueban Colaborador del mes o Meta SafetyPay, primero satisfacer sus reglas reales y aprobaciones; no insertar directamente un evento monetario fingiendo una decisión de negocio.
4. Disponer de actor A para preparar/calcular, actor B administrador distinto para `APROBAR`, actor autorizado para `PAGAR`, y una sesión ATC ligada únicamente a la ficha ficticia. La línea base actual niega `APROBAR LIQUIDACIONES` a Jefe de sede; comprobar permisos efectivos en vez de asumir que puede aprobar por su alcance de sede. Comprobar identidades activas y grants/RLS. Nunca colocar `service_role` en el navegador.
5. Separar dos capas de datos: pruebas SQL con `BEGIN`/`ROLLBACK` por defecto; para pasos DOM que necesitan persistencia entre sesiones, sembrar solo fixtures sintéticos en desarrollo con etiqueta, manifiesto de filas y mecanismo de retirada verificable. No reutilizar el antiguo fixture `fixtures-finanzas-dom.cjs` como cierre: explícitamente deja tres cálculos sin aprobar ni pagar.

**Puerta de entrada:** fuente aprobada, período y actores listos; importe esperado y tabla de referencias por ID definidos. Si falta una decisión de elegibilidad o el entorno está compartido sin aislamiento, documentar `BLOCKED` para las escrituras DOM y avanzar con las pruebas de solo lectura.

## 4. Implementación secuenciada

### I1. Conciliación de fuente y cálculo

- Obtener fuente aprobada y su ID, beneficiario, período, concepto, cantidad/tarifa/importe y estado. Comprobar que pendientes, rechazados, reversados o de otro mes no ingresan.
- Consultar simulación por RPC con la misma identidad de cálculo. Exigir `puede_calcular=true`, `bloqueos=[]` y una sola línea del bono esperado; cotejar clave de origen e importe en centavos. Verificar que descuentos no sumen como ingreso.
- Calcular y leer la liquidación persistida. La versión, el detalle y `total_bonos`, `total_sueldo`, `total_comisiones`, `total_descuentos`, `total_pagar` deben coincidir con simulación y suma independiente. Repetir lectura para detectar duplicados. Si cambia una fuente antes de aprobar, recalcular con nueva versión y mostrar la anterior como reemplazada sin alterar un cálculo ya aprobado/pagado.

### I2. Aprobación con separación de responsabilidades

- Actor A calcula; actor A intenta aprobar y el servidor lo rechaza. Actor B inspecciona detalle, aprueba por la UI y la RPC registra decisión, usuario y fecha.
- Confirmar que un cambio de fuente entre cálculo y aprobación causa rechazo por desactualización, no aprobación silenciosa. Probar rechazo/observación con motivo y recálculo en un caso separado.
- Impedir aprobación doble y conservar historial. Probar que ATC no ve controles de cálculo/aprobación y que la RPC le niega la operación aunque conozca el ID.

### I3. Pago y reversa

- Registrar un pago parcial con referencia única y fecha válida. Verificar movimiento `PAGO`, estado `PAGO_PARCIAL`, acumulado y saldo tanto en lista como en detalle y RPC. Registrar pago del saldo y verificar `PAGADA`, sin excedentes ni mezcla de modalidad `TOTAL` con `SUELDO`/`COMISIONES`.
- Exponer en el detalle administrativo la reversa de un movimiento `PAGO` elegible. Pedir referencia nueva, motivo obligatorio y confirmación; enviar el ID del pago original a `f_post_tb_compensacion_pago_reversar`. Mostrar el resultado del servidor y refrescar liquidación, pagos e historial. La acción no debe aparecer para ATC ni para una reversa ya registrada.
- Probar reversa completa del pago seleccionado: el pago original permanece, aparece `REVERSA` ligada a él, baja el neto pagado y vuelve el saldo. Una segunda reversa o una fecha anterior al pago debe fallar. Respetar la política del período cerrado; nunca modificar el snapshot de cierre desde esta pantalla. Si el rol Pagos carece de permiso de nómina, mantener esta acción en el rol administrativo autorizado: efectivizar operaciones no equivale a pagar sueldos.

### I4. Comprobante personal

- Desde la sesión ATC consultar `/compensaciones/liquidaciones`, abrir su propio sueldo y descargar el comprobante después de cada estado aprobado, parcial, pagado y reversado. Confirmar que el nombre, período, versión, conceptos, total, neto pagado, saldo y movimientos corresponden al mismo ID leído del backend. La descarga debe reflejar la reversa tras actualizar datos, sin reutilizar un objeto anterior.
- Confirmar que no se emite antes de aprobar, cuando falla la consulta de pagos o cuando no concilian cabecera, detalle y movimientos. Verificar escape de texto HTML. La etiqueta/archivo deben seguir indicando que es un comprobante informativo HTML; cambiar a PDF solo si se implementa y verifica una exportación real.
- ATC ajena no debe ver la fila ni consultar el detalle/pagos por ID ni descargar un comprobante ajeno. Verificar tanto la UI como las RPC bajo su sesión. El administrador conserva su consulta global autorizada.

## 5. Matriz de pruebas y evidencias

| ID | Capa/actor | Pasos observables | Criterio de aprobación |
|---|---|---|---|
| SC-01 | SQL/RPC, fuente | Leer bono aprobado de fixture y fuentes excluidas | Beneficiario, período, concepto e importe correctos; 0 duplicados. |
| SC-02 | RPC, A | Simular y calcular | Línea del bono una vez; suma en centavos = totales; versión persistida. |
| SC-03 | DOM, A/B | A calcula, A intenta aprobar, B aprueba | Autoaprobación denegada por backend; B ve y deja decisión auditada. |
| SC-04 | DOM/RPC, admin autorizado | Pago parcial y pago final | Movimientos, estado, acumulado y saldo coinciden en pantalla y BD. |
| SC-05 | DOM/RPC, admin autorizado | Reversar un pago con motivo | Movimiento original y reversa vinculados; saldo/estado actualizados; segundo intento rechazado. |
| SC-06 | DOM/archivo, ATC | Abrir sueldo propio y descargar tras pago/reversa | HTML descargado con versión, conceptos y neto/saldo vigentes; sumas exactas. |
| SC-07 | DOM/RPC, otra ATC | Lista, URL/ID directo, pagos y descarga ajenos | Sin exposición de liquidación, detalle, movimientos o comprobante ajeno. |
| SC-08 | DOM/RPC, ATC | Intentar cálculo, aprobación, pago y reversa | Controles ausentes y llamadas directas denegadas por servidor. |
| SC-09 | Unitarias/contrato | Ejecutar `comprobante-sueldo`, `finanzas-visuales`, `liquidaciones-page` y pruebas del motor | Regresiones aprobadas; caso nuevo de reversa UI/servicio y refresco; no sustituye SC-03…SC-08. |
| SC-10 | SQL/solo lectura | Ejecutar consultas de integridad de 17 y conciliación financiera acotada al fixture | 0 diferencias de totales, duplicados, reversas huérfanas o saldos inválidos. |

Para cada caso guardar: hora y entorno, actor/rol seudonimizado, período, ID de fuente, ID de liquidación y versión, IDs de pago/reversa, estado previo/posterior, importes esperados/observados en centavos, respuesta RPC (sin token), captura o árbol DOM, nombre y hash SHA-256 del HTML descargado, y estado `PASS`, `FAIL`, `BLOCKED` o `NOT_RUN`. Las capturas deben ocultar DNI, cuentas y referencias reales. Usar una carpeta nueva `archivo-historico/outputs/sueldo-comprobante-atc-<fecha>/` con `README.md`, `matriz.md` y subcarpetas `rpc`, `dom`, `descargas`.

La prueba DOM debe hacerse en `http://localhost:5173/compensaciones/liquidaciones` con las sesiones de A, B y ATC, refrescando la página entre cambios de actor. No dar por probado el flujo a partir de renderizados con mocks. Registrar el archivo realmente descargado y compararlo con la liquidación persistida mediante un verificador independiente en centavos. Si el navegador no permite capturar la descarga, dejar SC-06 `BLOCKED`, no inferirlo por el texto del botón.

## 6. Orden de ejecución, propiedad y salida

1. **Orquestador:** línea base, aislamiento, actores, período y manifiesto; único responsable de sembrar/retirar fixtures persistidos y aplicar migraciones en desarrollo.
2. **Backend/conciliación:** validar fuente, cálculo, aprobación/pago/reversa instalados e integridad; corregir solo defectos reproducidos. Entregar firmas, ACL, SQL acotado, pruebas con rollback y diferencias en centavos.
3. **Frontend:** integrar reversa autorizada y refresco del comprobante en Liquidaciones; mantener diseño Untitled UI y vista ATC de solo lectura. Entregar tests focalizados y build.
4. **QA DOM:** recorrer SC-03…SC-08 en secuencia, conservar capturas y descarga verificable; consultar SC-10 tras cada cambio económico.
5. **Orquestador:** revisar matriz, residuos y manifiesto de limpieza; preparar el paquete de migración de producción por separado, sin ejecutarlo.

**Cierre:** SC-01…SC-10 obligatorios en `PASS`, evidencia de los mismos IDs a lo largo del recorrido y cero diferencias de un centavo. El fixture debe quedar retirado o explícitamente inventariado para reproducibilidad, sin afectar fichas ni asistencia reales. Si faltan actores/período o no se puede aislar el escenario DOM, cerrar como parcial con los casos bloqueados identificados; no llamarlo sueldo conciliado.

### Instrucción de arranque para el orquestador

> Ejecuta `refactorizacion_compensaciones/73_plan_sueldo_comprobante_atc.md` en desarrollo. Empieza por la línea base y el fixture sintético aislado; conserva los cambios actuales del workspace. Implementa la reversa de pago en el detalle administrativo reutilizando la RPC instalada, verifica fuente → cálculo → aprobación por otro actor → pago parcial/final → reversa → HTML personal mediante RPC y DOM, y entrega la matriz SC-01…SC-10 con IDs e importes conciliados en centavos. No apruebes ni pagues una liquidación de Ivonne u otra persona real para probar el flujo; no despliegues en producción.

## 7. Bitácora de ejecución — 22/10/2026

### Implementación completada en frontend

- `liquidacionesService.getPayments` conserva `id_pago_origen` para relacionar cada reversa con su pago original.
- Se agregó `liquidacionesService.reversePayment`, que invoca la RPC instalada `f_post_tb_compensacion_pago_reversar` con ID del pago, referencia y motivo.
- El detalle de sueldo presenta “Reversar pago” solo a perfiles no personales, en movimientos `PAGO` sin reversa ya relacionada. Pide referencia y motivo, informa que el original se conserva y confirma antes de enviar. Los movimientos ya reversados no vuelven a ofrecer la acción; la autorización final y la política de cierres siguen en el backend.
- Se agregaron pruebas de servicio para el mapeo de `id_pago_origen` y parámetros de la RPC, y pruebas de UI para el envío confirmado y la ocultación de la segunda reversa.

### Verificación ejecutada

- Pruebas: suite focalizada de las cinco pruebas Liquidaciones (incluida `conciliacion-motor-backend.test.ts` con `COMPENSACIONES_TEST_PG` apuntando al módulo `pg` de desarrollo) — 5 archivos, 22 pruebas aprobadas. La integración corre en transacción revertida: recalculó sueldo sintético de S/ 1,250, rechazó autoaprobación, aprobó con otro administrador, registró pago y reversa, verificó vínculo/saldo y rechazó segunda reversa. No insertó un evento de bono en esta prueba.
- Control de permisos en integración: Jefe de sede con autorización de lectura es rechazado al intentar `APROBAR LIQUIDACIONES`; el caso exitoso maker-checker usa dos administradores diferentes. El plan conserva esa política instalada y no aumenta permisos de jefatura.
- Build: `npm.cmd run build` — PASS; permanece el aviso existente de bundle grande de Vite.
- Consulta financiera de solo lectura en development: 0 períodos, 0 liquidaciones que conciliar. Evidencia: `refactorizacion_compensaciones/ejecuciones/FINANZAS-CONCILIACION-2026-10-22T03-31-58-180Z/resultado.json`.
- DOM real en `/compensaciones/liquidaciones`: la sesión vigente muestra “Mi sueldo”, “Sin período disponible” y “No hay liquidaciones calculadas”. No hay movimiento para validar ni descargar; no se hizo ninguna escritura financiera.

### Estado tras esta iteración

| Grupo | Estado | Evidencia/pendiente |
|---|---|---|
| I1 Cálculo | PARCIAL | Unit test del motor disponible; falta fuente aprobada y sueldo persistido de un fixture DOM. |
| I2 Aprobación | PARCIAL | Maker-checker aprobado dentro de una transacción de desarrollo con dos administradores; DOM pendiente. |
| I3 Pago/reversa | PARCIAL | Pago y reversa de sueldo sintético aprobados con rollback; servicio/UI de reversa y pruebas unitarias PASS. Flujo persistido por DOM pendiente. |
| I4 Comprobante | PARCIAL | Conciliador/comprobante y pruebas unitarias existentes; sin sueldo pagado disponible para descarga DOM. |
| SC-01…SC-10 | BLOCKED/PARTIAL | No marcar aceptación integrada hasta disponer de período, ficha ficticia y actores autenticables de desarrollo. |

La suite y el build no equivalen a aceptación del recorrido. La prueba backend no incorpora un bono aprobado y no descarga el comprobante. Para reanudar, preparar una cuenta de prueba ATC aislada y un período/bono persistido ficticio sin vincularlo a personal real, y completar SC-01…SC-10 con captura DOM y archivo HTML verificado.

## 8. Diagnóstico de bloqueo integral — 21/10/2026

Se repitió una consulta de desarrollo en una transacción `READ ONLY`. El período de octubre de 2026 existe como `ABIERTO` (ID 30), con **0 liquidaciones**, S/ 0.00 calculados y S/ 0.00 pagados. La conciliación de saldos actuales pasó 7 verificaciones. Evidencia: `refactorizacion_compensaciones/ejecuciones/FINANZAS-CONCILIACION-2026-10-22T04-22-20-858Z/resultado.json`.

El inventario de solo lectura encontró dos cuentas de administrador activas vinculadas a Auth y tres cuentas ATC vinculadas a Auth. Dos ATC están ligadas a fichas de personas reales; la tercera carece de ficha. No existe una ficha ficticia en el rango reservado `-96999…-96000`, ni un período identificado como ficticio. La existencia de otra cuenta ATC sin ficha **no autoriza** a modificarla o emplearla como fixture.

El DOM administrativo mostró 13 pendientes (1 solicitud de asistencia y 12 eventos), pero ese número **no bloquea por sí mismo todo el cálculo**: la RPC de cálculo por lote usa `p_detener_si_error=false` desde la interfaz y devuelve los errores por colaborador. No se debe resolver asistencia ni aprobar eventos de personal real para fabricar una prueba de nómina.

Las 64 pruebas unitarias focalizadas de perfil, guardia de rutas, Liquidaciones y comprobante pasaron. Esto acredita SC-09 en su alcance unitario; SC-01…SC-08 y SC-10 requieren el mismo caso ficticio persistido y evidencia real de RPC, DOM y archivo descargado. La suite global no concluyó y reportó además fallos fuera de este flujo.

La preparación siguiente debe reservar un mes de prueba distinto del período real de octubre, verificar su calendario/reglas, crear una ficha y una identidad ATC **dedicadas** con manifiesto de retirada, y agregar un bono aprobado de prueba conforme a la configuración vigente. Luego se ejecuta SC-01…SC-10 con dos administradores autenticables, sin pagar ni aprobar liquidaciones de Ivonne, Nicolle u otra persona real. El script histórico `fixtures-finanzas-dom.cjs` no sirve como ejecución final: exige que no exista ningún período y solo crea cálculos sin aprobación ni pago.

## 9. Reanudación autorizada con `atc_ivonne` — 21/10/2026

El usuario autorizó expresamente usar `atc_ivonne` **en desarrollo** para las pruebas integrales. Esto reemplaza, solo para esta ejecución, la restricción de no usar su cuenta como actor de prueba. No implica autorización para falsificar asistencias reales, decidir eventos pendientes como decisiones de negocio ni dejar un pago de sueldo ficticio persistido.

### Hallazgo y corrección

- El DOM de `atc_ivonne` en `/compensaciones/liquidaciones` muestra “Mi sueldo”, octubre de 2026 abierto y ninguna liquidación; no expone controles administrativos. La identidad se verificó en el menú lateral.
- La fuente aprobada existente es el evento de referido ID 343 por S/ 12.00, asignado al período de octubre. La simulación inicial para colaboradora ID 15 estaba bloqueada por 17 jornadas no consolidadas y 6 eventos pendientes.
- En una transacción reversible se completó únicamente el contexto de prueba. La simulación pasó, pero el cálculo falló porque la línea automática `PUNTUALIDAD:2026-10-01:15` llevaba `id_asignacion` sin `id_plan_version` ni fechas del tramo. Se corrigió `f_private_compensacion_liquidacion_simular` para asociarla al tramo que contiene la fecha de la jornada usada como referencia.
- La corrección se aplicó **solo a development**, con hashes anterior/posterior y manifiesto en `refactorizacion_compensaciones/ejecuciones/ATC-PUNTUALIDAD-TRAMO-2026-10-22T04-32-07-625Z/resultado.json`. No se desplegó a producción.

### Resultado comprobado

`probar-sueldo-ivonne-rollback.cjs --use-installed` pasó 25 controles usando la función instalada: bono aprobado una vez también en el detalle persistido dentro de la transacción, bono de puntualidad ligado a un tramo, suma independiente en centavos, autoaprobación rechazada, segundo administrador aprobó, ATC vio el sueldo y pago propios pero no pudo aprobar ni pagar, otra ATC no pudo consultar la liquidación ni pagos ajenos, pago completo y reversa ligados y saldo reabierto. Total calculado de ese escenario **sintético y revertido**: S/ 978.59. El ID de liquidación de la transacción no existe después del rollback.

La conciliación posterior, `refactorizacion_compensaciones/ejecuciones/FINANZAS-CONCILIACION-2026-10-22T04-34-08-828Z/resultado.json`, confirmó el período real ID 30 con **0 liquidaciones, S/ 0.00 calculados y S/ 0.00 pagados**. Las 17 jornadas y 6 decisiones se revirtieron; no se cambió su estado persistente. Pasaron además 9 pruebas de frontend y 1 prueba de integración backend existente; estas últimas también revierten sus datos.

| Caso | Estado al cierre de esta reanudación |
|---|---|
| SC-01/SC-02 | PASS en RPC transaccional con fuente real aprobada ID 343; falta persistencia/DOM. |
| SC-03/SC-04/SC-05 | PASS en RPC transaccional con dos administradores; DOM pendiente. |
| SC-06 | BLOCKED: sin liquidación persistida no existe descarga HTML personal verificable. |
| SC-07/SC-08 | PASS de acceso por RPC para `atc_ivonne` y segunda ATC; DOM propio sin acciones admin, sin registro ajeno persistido para verificar visualmente. |
| SC-09 | PASS en pruebas focalizadas. |
| SC-10 | PASS de conciliación financiera posterior sin residuos; conciliación de un caso persistido pendiente. |

**No declarar cierre integral todavía.** La cuenta ATC ya no es el impedimento; faltan un caso salarial de prueba persistido y el recorrido DOM/archivo sobre ese mismo ID. No completar octubre con 17 marcaciones sintéticas ni rechazar 6 eventos reales de la cuenta solo para habilitar un pago visual. Preparar un mes aislado con datos de prueba identificables y retirada verificable, o esperar a que la asistencia y los eventos del período de negocio se resuelvan por el flujo legítimo.
