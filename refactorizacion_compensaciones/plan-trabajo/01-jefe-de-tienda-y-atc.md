# Plan de trabajo 01 · Jefe de Tienda y su efecto en Atención al Cliente

Estado: **planificación. Nada de este documento está implementado.**
Creado: 13/11/2026. Fuente de las decisiones: `compensaciones-respuestas.xlsx` (22 consultas, columna "Mis respuesta (humano)"), contrastado con ESQUEMA 12 (`contexto-actual/fuentes/roles/01` y `02`) y con la lectura de SQL 23, 27, 29, 30, 53, 70, 71, 96 y 115.

Leyenda de estado de cada decisión:

- **Confirmada**: la respuesta es clara y coincide con lo que el PDF dice.
- **Interpretación**: la respuesta admite más de una lectura; se anota la lectura elegida y debe confirmarse antes de implementar.
- **Abierta**: la respuesta no contesta la pregunta o deja un dato sin definir.

---

## 1. Decisiones registradas

| # | Concepto (fila PDF) | Decisión | Estado |
|---|---|---|---|
| 1 | Meta de Sede, fila 23 (Jefe) | La meta de sede se mide por **monto de operaciones**. Los mensajes/respuestas de la cuota diaria **no están definidos**, por lo que no deben decidir el bono. El bono se bloquea por incumplimiento de ATC, y solo cuando Administración aprueba la observación (ver 4 y 5). | Interpretación: "incumplimiento de ATC" = descuido de chats aprobado por Administración |
| 2 | Meta de Sede, fila 23 | El **margen de 10 a 15 mensajes** no se aplica: depende de mensajes, que no están definidos. | Confirmada |
| 3 | Meta de Sede, fila 23 | Las sedes futuras tendrán su propia cuota y la edita el **administrador** en Compensaciones › Configuración. | Confirmada |
| 4 | Meta de Sede, fila 23 | Descuido o "filtrado" de chats: lo registra el Jefe de Sede y/o el Administrador. **ATC no lo aprueba; lo aprueba el administrador.** Si no lo aprueba, el bono se sigue ganando. | Confirmada |
| 5 | Meta de Sede (fila 23) y Abandono Chat (fila 35) | **Un solo abandono aprobado** por el administrador anula el bono de SafetyPay. Sin porcentajes ni tope. | Confirmada |
| 6 | Meta de Área ATC, fila 7 | El abandono de chat aprobado **solo anula el bono de Meta de Sede del Jefe**. La bolsa de ATC (80 %) no se ve afectada. Resuelto el 13/11/2026 en el chat. | Confirmada |
| 7 | Innovación, fila 24 (Jefe) | Meta de Sede (S/ 200) + Innovación **suman hasta S/ 400**, como dice el PDF. La innovación es **variable** (la tabla del PDF muestra S/ 50 como referencia). La respuesta inicial del Excel (S/ 200 total) queda reemplazada por esta, resuelta el 13/11/2026 en el chat. | Confirmada; falta definir quién fija el monto (ver 3.2) |
| 8 | Liderazgo, fila 26 | "Mes pactado" = **mes actual** (el bono se gana en el periodo en que se cumple). El mes siguiente es otro periodo. | Interpretación |
| 9 | Liderazgo, fila 26 | El bono se **va sumando durante el mes** y se valida al cierre (por ejemplo el 1 de diciembre se cierra noviembre). Un integrante que pierde su bono **sale del cálculo**; los demás siguen sumando S/ 30 cada uno. Resuelto el 13/11/2026 en el chat. | Confirmada |
| 10 | Error Supervisión, fila 34 | **Siempre decide Administración**. Facturación puede detectarlo y registrarlo para que Administración apruebe. | Confirmada |
| 11 | Abandono Chat, fila 35 | La penalidad solidaria del Jefe es **acumulativa, sin tope**. | Confirmada |
| 12 | Caza-Errores, fila 29 (Jefe) y filas 14, 16–18 (ATC) | Si el Jefe corrige a tiempo, **ATC sigue pagando su penalidad** (él no resolvió el error). La comisión del Jefe y la penalidad de ATC coexisten. | Confirmada |
| 13 | Queja Tardía, fila 36 | La **registra Administración y la aprueba el mismo**. "Antigua" = cualquier fecha. | Confirmada, con excepción de independencia (ver 3.3) |
| 14 | Puntualidad (fila 22) y Tardanza (fila 33) | La **tolerancia es por cargo**, no por sede. | Confirmada |
| 15 | Uniforme (fila 37) e Indisciplina (fila 41) | Una incidencia pendiente **no retiene** el bono. El bono se pierde cuando el administrador **aprueba** la falta, como en el sistema anterior (botón "Aprobar"). | Confirmada |
| 16 | Error en Cuadro, filas 38–40 | "Lo dejo a tu interpretación." Interpretación propuesta: **1 error confirmado en el mes = 30 %, 2 = 60 %, 3 o más = 90 %**, sobre las comisiones del mes. | Interpretación (a validar) |
| 17 | Atención Presencial, fila 25 y Calificada, fila 28 | El Jefe actúa como ATC cuando hay alta demanda, así que **puede ganar** el bono de atención. Se excluyen tasas preferenciales: solo efectivizaciones de comunidad al 1 % o 2 % y pagos de deuda. | Interpretación: ambos conceptos aplican al Jefe con la misma elegibilidad |
| 18 | Registro Nuevo, fila 27 y TikTok, fila 32 (Jefe) | El Jefe cobra solo por los clientes que **él mismo registra**, no por los de su equipo. | Confirmada |
| 19 | Referido, filas 31 (Jefe) y 10 (ATC) | Entendimiento del usuario: la comisión general es el 1 % de la efectivización y el referido recibe el **0,4 %** (equivale al 40 % de esa comisión). Sus cifras de ejemplo están desplazadas un decimal (ver 3.4). | Interpretación |
| 20 | Llamada / Contacto, fila 30 | **Siempre la aprueba el administrador.** Sin tope diario por ahora. | Confirmada |
| 21 | Colaborador del Mes, filas 3–4 (ATC) | Nueva opción para **registrar chats atendidos por DNI** de cliente (cada chat de Pancake es un cliente y no se repite). Modal nuevo; consulta clientes existentes y **no inserta clientes**. | Confirmada; empates y alcance por sede quedan **abiertos** |
| 22 | Tolerancia Cero Digital, fila 21 (ATC) | **Nueva opción** para que la registre el administrador. Se verá en el dashboard de ATC o Jefe de Sede, únicos roles con interacción con el cliente. | Confirmada; descargo y momento de aplicación quedan **abiertos** |
| 23 | Paquete K · Menú del Jefe | El menú del Jefe debe ser simple: **Centro de Trabajo, Dashboard, Registros** (Registro Nuevo, Llamadas, Referidos, TikTok Live, Atención Calificada, Propuesta de Innovación, SafetyPay), **Asistencia** y **una sola opción "Incidencias del equipo"**. Bonos, comisiones y penalidades se consultan desde el Dashboard. | Confirmada (13/11/2026) |
| 24 | Paquete K · Incidencias del equipo | Una sola tabla con filtro **Recibidas / Enviadas** (enviada = la registró el Jefe; recibida = la registró otro perfil contra su personal). Modal de registro **siempre visible**, sin pestañas. Tipos: Error de datos, Abandono chat, Mal flujo CMR/Safety, Dejar conversación/proceso al aire, Error en registro manual o código, Falta de uniforme completo **e Indisciplina Recurrente Activa** (esta para Jefe de Sede y Administrador). | Confirmada (13/11/2026) |
| 25 | Paquete K · Quién aprueba | Lo que el Jefe **envía** a su equipo lo **aprueba el Administrador**. Una incidencia **contra el propio Jefe** pasa **directo a Administración**. En Indisciplina la aprobación es **por jerarquía**. | Confirmada; ver punto abierto sobre "Recibidas" |
| 26 | Paquete K · Plus del modal | Al escribir el **DNI** se consulta la base de clientes y se rellena el nombre. Botón **"Adjuntar operación"** con pop-up de casillas: operaciones recientes del cliente (efectivización y pago de deuda) con tipo, código, monto y fecha. No aplica a Falta de uniforme. | Confirmada (13/11/2026) |
| 27 | Paquete K · Dashboard | Tabla por periodo con "Ver detalle" que abre un visor con pestañas: **Resumen** (agrupado por concepto), **Bonos, Comisiones, Penalidades**; solo consulta. **Asistencia** se queda como opción del menú (el Jefe envía la justificación de su personal al Administrador). | Confirmada (13/11/2026) |
| 29 | Paquete K · Operaciones | **No se modifica nada de `/operaciones/*`** (funciones, pantallas ni tablas de operación): funcionan correctamente. Las pantallas `pagodeuda` y `bcp` sirven solo de referencia para la búsqueda por DNI y código. El amarre de operaciones se hace en tablas y funciones de Compensaciones. | Confirmada (13/11/2026) |
| 28 | Paquete K · Colaboradores y "Recibidas" | Colaboradores se mantiene en el menú del Jefe solo con **KPIs y datatable** de lo más relevante para su organigrama de trabajo; **sin ficha**. En "Recibidas" el Jefe da conformidad o descargo y **aprueba siempre el Administrador**. | Confirmada (13/11/2026) |

---

## 2. Qué cambia respecto de lo implementado

| Tema | Hoy en la web | Con la decisión | Impacto |
|---|---|---|---|
| Cuota diaria (decisiones 1–3) | SQL 115 guarda mensajes/respuestas por ATC y día. Las cuotas están escritas por nombre de sede (Lince 300/150, Norte y Sur 350/175). No influyen en el bono. | Se mantiene como control informativo. La cuota pasa a **configuración por sede**. | Bajo. Quitar texto fijo del SQL. |
| Chats descuidados (4–5) | SQL 70 cuenta abandonos pendientes y confirmados. El bono sigue "en revisión" con pendientes y "no aplica" con confirmados. | Sin cambio de política. Verificar quién puede registrar y que solo el administrador apruebe. | Bajo, depende de la verificación. |
| Innovación (7) | Evento aprobable sin tope conjunto con la meta que yo haya visto. | Tope combinado propuesto de S/ 200. | Medio. Necesita confirmación. |
| Liderazgo (8–9) | SQL 29 usa el bono de puntualidad **del mes anterior**. SQL 115 hace seguimiento diario separado de esa base. El dossier dice expresamente que el equipo diario no cambia el contrato del mes anterior. | Evaluar el **mes actual** y acumular durante el mes. | **Alto.** Revierte una decisión documentada. |
| Tolerancia de tardanza (14) | 5 minutos escrito en funciones. | Parámetro por cargo en configuración. | Medio. |
| Queja Tardía (13) | Penalidad manual vía Administración con revisión independiente. | Registra y aprueba la misma persona. | Medio. Excepción de independencia. |
| Referido (19) | Fuente al 1 % por confirmar. | Definir la base de cálculo con ejemplo numérico. | Medio. |
| Colaborador del Mes (21) | Abierto, depende de Pancake. | Captura manual de chats por DNI. | Alto. Módulo nuevo. |
| Tolerancia Cero Digital (22) | Sin ejecución integral certificada. | Opción nueva de registro administrativo. | Alto. Módulo nuevo. |

---

## 3. Puntos que necesitan confirmación

### 3.1 Bloqueantes: resueltos el 13/11/2026
1. **Abandono de chat y Meta de Área de ATC** (decisión 6): solo anula el bono del Jefe.
2. **Innovación** (decisión 7): suma hasta S/ 400 con la Meta de Sede.
3. **Liderazgo** (decisiones 8–9): quien pierde su bono sale del cálculo y los demás siguen. El monto final se define al cierre del mes, con el avance diario como referencia.
4. **Error en Cuadro** (decisión 16): la siembra de SQL 17 (`JEFE_ERROR_CUADRO`, base `COMISIONES_MES`) ya trae 1 error = 30 %, 2 = 60 %, 3 o más = 90 %, marcada `confirmado_cliente`. Coincide con la interpretación; **no requiere cambio**, solo verificar la versión instalada en la base.

No queda ningún punto bloqueante.

### 3.2 No bloquea, pero hay que definirlo
5. Colaborador del Mes (filas 3–4 ATC): empates y si se otorga por sede o global.
6. Tolerancia Cero Digital (fila 21 ATC): ¿hay descargo antes del descuento? ¿La pérdida del 100 % se aplica al mes del hecho o al mes de aprobación? ¿Afecta al Jefe de la sede?
7. TikTok Live del Jefe (fila 32): el PDF habla de "cumplimiento de cuota de efectivización en sede". Se respondió quién cobra, pero no qué cuota debe cumplirse.
8. Innovación del Jefe (fila 24): **Administración fija el importe variable al aprobar** (resuelto el 13/11/2026). Queda por definir el máximo cuando la sede no ganó la meta: el PDF solo fija el total junto con la meta (S/ 400).

### 3.3 Excepción de independencia (decisión 13)
El sistema exige que registrar y aprobar sean personas distintas. Queja Tardía la registra y aprueba Administración. Debe quedar anotado como **excepción explícita solo para este concepto**, con motivo y comentario obligatorios, y sin extenderla a otros.

### 3.4 Aclaración numérica de Referido (decisión 19)
Con una efectivización de S/ 1 000, el 1 % es **S/ 10** (no S/ 100). El 0,4 % de S/ 1 000 es **S/ 4** (no S/ 40). Ambos cálculos son equivalentes a "el 40 % de la comisión general". Antes de implementar hay que confirmar con un ejemplo real cuál es la base y qué hace el SQL actual.

---

## 4. Plan por paquetes

Cada paquete empieza con una **lectura previa** del código que toca. No se implementa nada hasta cerrar sus puntos abiertos.

### Paquete A · Meta de Sede y chats descuidados
- **Objetivo:** dejar la cuota como control informativo, configurable por sede, y asegurar que solo el administrador anula el bono.
- **Lectura previa:** `safetypay-meta-page.tsx`, `meta-sede-revision-modal.tsx`, pruebas de Jefatura, SQL 85 y la configuración operativa (`configuracion-operativa.tsx`). Verificar quién puede **registrar** `ATC_ABANDONO_CHAT` y `JEFE_ABANDONO_SOLIDARIO`.
- **Cambios previstos:**
  - Base de datos: tabla o configuración versionada de cuota diaria por sede con vigencia; `f_get_compensacion_calidad_diaria` deja de leer nombres de sede.
  - Frontend: edición de la cuota en Configuración; aviso en el panel de Calidad y Cuota Diaria de que no decide el bono.
  - Sin cambio en la política `META_100_CHATS_V2`.
- **Aceptación:** una sede nueva con cuota configurada aparece en el control diario; el bono sigue dependiendo solo de 100 % de meta y chats aprobados.
- **Depende de:** decisiones 1–5 (listas).

### Paquete B · Innovación del Jefe
- **Objetivo:** permitir una innovación variable cuyo total con la Meta de Sede no pase de S/ 400.
- **Regla cerrada:** Administración fija el importe al aprobar; el total con la Meta de Sede no pasa de S/ 400. Sin la meta, el máximo queda por definir (3.2.8).
- **Lectura previa:** SQL 75, 81, 87 y 89 de innovación.

### Paquete C · Liderazgo del mes actual
- **Objetivo:** pasar de "mes anterior" a "mes actual con acumulación diaria y validación al cierre".
- **Regla cerrada:** quien pierde su bono sale del cálculo; los demás suman S/ 30 cada uno; monto final al cierre del mes.
- **Lectura previa:** SQL 29, 72, 109, 115; `dashboard-personal.tsx`; pruebas de liderazgo; cómo se congelan los snapshots de liquidaciones ya aprobadas.
- **Riesgo alto:** revierte una decisión documentada en `08-cierre-y-pendientes.md`. Registrar el cambio de contrato y su fecha de vigencia para no tocar periodos ya liquidados.

### Paquete D · Incidencias del Jefe
- **Objetivo:** cerrar el flujo de Error Supervisión (Facturación registra, Administración decide), Queja Tardía (excepción de independencia) y Abandono solidario acumulativo.
- **Lectura previa:** SQL 85, 97, 110–112 e `incidencia-detail-modal.tsx`. Verificar si Facturación puede hoy registrar Error Supervisión y si el abandono solidario nace vinculado al abandono de ATC.
- **Cambios previstos:** permisos de registro, vínculo con el expediente de ATC, motivo obligatorio en la excepción de Queja Tardía.

### Paquete E · Configuración por cargo y puntualidad
- **Objetivo:** mover la tolerancia de 5 minutos a un parámetro por cargo, sin cambiar la lógica cronológica de uniforme e indisciplina.
- **Lectura previa:** SQL 25–26, 65, 90 y 87 (funciones de descuento cronológico), pruebas de asistencia.
- **Aceptación:** misma cifra actual (5 min) para todos los cargos al migrar; el cambio de un cargo no altera a los demás.

### Paquete F · Atención presencial, Registro Nuevo y TikTok del Jefe
- **Objetivo:** confirmar que el Jefe cobra por los clientes que él atiende y registra, con las mismas exclusiones que ATC.
- **Lectura previa:** SQL 35–65, 73–81, 99–101 y `clientes-nuevos.service.ts`.
- **Verificar:** que el beneficiario sea el registrador y no se atribuya al equipo; que las tasas preferenciales queden fuera.

### Paquete G · Referido
- **Objetivo:** fijar la base de cálculo del 0,4 %.
- **Depende de:** ejemplo numérico del punto 3.4.
- **Lectura previa:** SQL 28, 99, 100 y `referidos.service.ts`.

### Paquete H · Error en Cuadro de Comisiones
- **Objetivo:** verificar que la versión instalada tenga los tramos 30/60/90 (1, 2 y 3 o más errores). La siembra de SQL 17 ya los trae; probablemente no haya cambio de código.
- **Depende de:** nada pendiente.
- **Lectura previa:** SQL 17 (siembra de tramos), 85, 90 y 98.

### Paquete I · Registro de chats por DNI (nuevo)
- **Objetivo:** módulo nuevo para sustentar Colaborador del Mes: registrar, por DNI de cliente, los chats atendidos; el DNI no puede repetirse; consulta clientes existentes y no los crea.
- **Cambios previstos:** tabla de atenciones por chat con DNI único por colaborador y periodo, RPC con la compuerta `f_private_compensacion_contexto`, modal y listado paginado del lado del servidor.
- **Abierto:** unicidad (por colaborador o global), empates y alcance por sede.
- **Seguir:** reglas de interfaz del dossier (`compensaciones-ui`).

### Paquete J · Tolerancia Cero Digital (nuevo)
- **Objetivo:** opción de registro administrativo con efecto en el dashboard de ATC y Jefe de Sede, y pérdida del 100 % de las comisiones del mes.
- **Decidido (13/11/2026):** hay descargo del colaborador con confirmación de Administración; la pérdida se aplica al **mes del hecho**; el Jefe **no** pierde comisiones (solo ve un aviso). Ver "Estado del Paquete J".

### Paquete K · Simplificación del Jefe de Sede (nuevo, definido el 13/11/2026; sin implementar)
- **Objetivo:** menú reducido y una sola pantalla de incidencias, con el Dashboard como centro de consulta (decisiones 23 a 27). Referencia visual: portal legacy `atkportal.app` (revisado solo en lectura) y `/operaciones/bcp` (pestañas con datatable).
- **Cambios previstos (frontend):** menú del Jefe por `jefatura-route-policy.ts` y `compensaciones-navigation.ts`; página "Incidencias del equipo" que reúne los formularios de `mal-flujo-safetypay`, `conversacion-al-aire`, `error-registro-codigo`, uniforme e indisciplina (`incidencias/*-form.tsx`); pop-up "Adjuntar operación" siguiendo `calificacion-operaciones-modal.tsx`; autocompletar de cliente por DNI (`cliente-autocompletar`); visor con pestañas en el Dashboard del Jefe (`jefatura-page.tsx`).
- **Restricción (decisión 29, 13/11/2026):** no se modifica ninguna función ni pantalla de `/operaciones/*` (`f_get_tb_operacion_proceso`, `f_get_tb_pago_deuda` y demás); funcionan bien y se usan solo como referencia de cómo se busca por DNI y código. El amarre se hace únicamente con tablas y funciones de Compensaciones.
- **Revisado en código (solo lectura):**
  - El amarre ya existe: `tb_compensacion_evento_referencia` admite `tipo_referencia='OPERACION'`, con `id_operacion` (FK a `tb_operacion_proceso`) y `datos_snapshot`. Hoy solo tiene filas de tipo CLIENTE; no hay que crear tabla.
  - El patrón ya existe: `f_get_compensacion_calificacion_operaciones` lee `tb_operacion_proceso` por DNI y guarda la selección en esa tabla, con su propia autorización. La ayuda `f_private_compensacion_calificacion_operacion` devuelve código, DNI, servicio, monto y fecha, pero **solo operaciones ya pagadas**; para una incidencia no sirve tal cual, porque el error puede ser de una operación pendiente.
  - Efectivización y Pago de Deuda son filas de `tb_operacion_proceso` (el pago de deuda se distingue por servicio y por filas hijas `id_operacion_padre`); el listado debe reducir cada operación a su raíz.
  - Las funciones de `/operaciones` autorizan por rol de operaciones (`f_get_tb_pago_deuda` distingue administrador y jefe de tienda por rol); no conviene llamarlas desde Compensaciones.
- **Conclusión:** hace falta un SQL nuevo **solo de Compensaciones**: (1) una consulta de lectura de operaciones recientes de un cliente por DNI y/o código (tipo, código, monto, fecha, estado), con autorización propia, solo lectura sobre `tb_operacion_proceso`; (2) guardar las operaciones elegidas en `tb_compensacion_evento_referencia` al registrar la incidencia; (3) ampliar el alcance del Jefe y las reglas de aprobación de la decisión 25. Los filtros de DNI y código imitan los de `/operaciones/pagodeuda` y `/operaciones/bcp`.
- **Cálculo:** no cambia. Solo cambia qué ve y qué registra el Jefe.
- **Cerrado (13/11/2026):** en "Recibidas" la acción del Jefe es su **conformidad o descargo de la sede**, con motivo; **la aprobación la hace siempre el Administrador** (coherente con las decisiones 4, 10 y 15). El Jefe no aprueba ni rechaza de forma definitiva.
- **Colaboradores (decisión 28):** se mantiene en el menú, pero **solo como consulta**: KPIs y un datatable con lo más relevante para ver su organigrama de trabajo (propuesta de columnas: nombre, cargo, sede, estado y vigencia, fecha de ingreso). **No muestra la ficha** del colaborador. Las columnas exactas se confirman al implementar.

---

### Estado del Paquete K (13/11/2026): implementado; SQL 124 instalado en desarrollo
- **SQL 124** (`124.compensaciones_incidencias_equipo_jefe.sql`, solo Compensaciones; las funciones de `/operaciones` no cambiaron, comprobado por huella antes y después): `f_get_compensacion_operaciones_cliente` (lectura de operaciones de Efectivización y Pago de Deuda por DNI y código, con autorización de Jefatura/Administración), `f_get_compensacion_equipo_incidencias` (lista única Enviadas/Recibidas del equipo del Jefe; excluye Tolerancia Cero Digital y las consecuencias vinculadas) y `f_post_compensacion_equipo_incidencia_respuesta` (conformidad o descargo del Jefe, guardado en `datos`; no aprueba ni cambia el estado). El guardado de las operaciones adjuntas reutiliza `f_post_tb_compensacion_incidencia`, que ya admitía referencias de tipo OPERACION.
- **Pruebas con rollback en desarrollo:** el Jefe lista operaciones y filtra por código; DNI inválido o inexistente se rechaza; un ATC no consulta; Administración registra una incidencia contra Ivonne y aparece en Recibidas del Jefe y no en Enviadas; comentario corto, postura inválida, ATC y aprobación por el Jefe se rechazan; el estado sigue pendiente tras el descargo.
- **Frontend:** `Incidencias del equipo` (`incidencias-equipo-page.tsx`, `incidencia-equipo-form.tsx`, `operaciones-adjuntar-dialog.tsx`): una tabla con filtro Recibidas/Enviadas, tarjetas, formulario siempre visible con los 7 tipos, búsqueda de cliente por DNI y pop-up "Adjuntar operación". El Jefe ve una sola opción en el menú (grupo "Incidencias"); las rutas de supervisión siguen existiendo pero salen del menú cuando tiene esta opción. El Dashboard del Jefe tiene las pestañas Resumen / Bonos / Comisiones / Penalidades; Colaboradores no abre la ficha del Jefe.
- **Verificado en pantalla (dev, perfil Jefe):** carga de Incidencias del equipo con datos reales, desplegable de tipos, validación de cliente por DNI y pop-up con operaciones reales; no se guardó ninguna incidencia.
- **Refinamiento de la pantalla (13/11/2026):** SQL 125 (`125.compensaciones_incidencias_equipo_filtros.sql`, instalado en desarrollo, probado con rollback) agrega a la lista del equipo los filtros por DNI (cliente o colaborador) y código de operación, y la búsqueda por nombre del cliente. En el formulario, los tipos con casillas pasan a un desplegable "Tipo de Error" y se quitó el enlace de evidencia para los tipos de Auditoría Activa; **Falta de uniforme e Indisciplina conservan el enlace porque el servidor lo exige para enviar** (pendiente decidir su reemplazo). La tabla usa la barra de filtros rápidos de Operaciones y muestra Colaborador (nombre completo), Sede, Cliente y Operación. En Colaboradores, el nombre se muestra completo para todos los perfiles. El color de la sede en Incidencias se asigna por nombre y puede no coincidir con el de Colaboradores.
- **Límites:** (1) cerrado el 13/11/2026: las pestañas Bonos, Comisiones y Penalidades del Dashboard muestran el desglose directo de todos los conceptos del tipo en una tabla (hasta 50 registros recientes por concepto, con aviso si hay más; verificado en pantalla con Comisiones); (2) el Centro de Trabajo del Jefe no tiene todavía un acceso a Incidencias del equipo; (3) el servidor no valida que la operación adjunta pertenezca al DNI del cliente (la lista solo ofrece las del cliente); (4) la respuesta del Jefe queda en el expediente pero el detalle de Administración todavía no la muestra; (5) Tolerancia Cero Digital sigue solo como aviso; (6) el breadcrumb de la ruta dice "Reportes de Penalidad"; (7) hay pruebas desactualizadas que ya fallaban antes de este paquete: `incidencia-formulario.test.tsx` (usa la etiqueta "Responsable" del panel anterior), `marketing-routing.test.tsx` y `cliente-autocompletar.test.tsx`.

### Estado del Paquete A (13/11/2026): implementado en local, sin instalar
- Verificado en código: solo Administración revisa y aprueba incidencias (`f_private_compensacion_incidencia_validar_alcance`, SQL 110: el alcance Sede no puede REVISAR ni APROBAR) y se exige un revisor independiente. Coincide con las decisiones 4 y 5.
- Cambio de diseño respecto de lo propuesto: la cuota no va en el JSON de la meta, sino como metas de sede con los indicadores `CALIDAD_MENSAJES_DIA` y `CALIDAD_RESPUESTAS_DIA` (unidad `UNIDAD`). Motivo: el guardado de parámetros ya edita cualquier meta por id, así que no hace falta tocar `f_post_compensacion_parametros_guardar`.
- Base de datos: `backend/backend_implementacion/116.compensaciones_calidad_diaria_cuota_configuracion.sql` reemplaza solo `f_get_compensacion_calidad_diaria`. **Instalado en desarrollo el 13/11/2026 (01:21 Lima)**, previa prueba revertida con cuotas temporales (herencia del mes anterior, sede sin cuota y sin filtrado a otras sedes). Propietario, `SECURITY DEFINER`, `search_path` y permisos quedaron iguales a los anteriores. Producción: no instalado. Hasta cargar las cuotas en Configuración, el control diario muestra "Cuota por definir".
- Verificado en el navegador de desarrollo el 13/11/2026: con sesión de administrador se cargaron, desde Configuración, las cuotas de noviembre 2026 de Sede Lince (300/150), Sede Norte y Sede Sur (350/175), en la versión BORRADOR; Sede Miraflores no tiene cuota definida. Con sesión del Jefe de Lince, el panel de Calidad y Cuota Diaria pasó de "Sin cuota" a "— / 300" y "— / 150" para su ATC. No se guardó ningún control diario.
- Carga inicial: la hace el administrador en Configuración (Lince 300/150 y Norte/Sur 350/175 dejan de estar en el SQL). Sin cuota se muestra "Cuota por definir".
- Frontend: `configuracion-cuota.ts`, sección "Cuota Diaria de Calidad por Sede" en `configuracion-operativa.tsx`, popup "Nueva Cuota Diaria de Calidad" en `configuracion-page.tsx` y texto informativo en `calidad-diaria-panel.tsx`.
- Pruebas locales con mocks: 82 aprobadas (configuración y SafetyPay). No se probó contra la base ni en el navegador con sesión de administrador.

### Estado del Paquete D (13/11/2026): instalado en desarrollo
- Verificado sin cambios necesarios: **Error Supervisión** (Facturación ya puede reportarlo con una operación real autorizada, y solo Administración decide) y **Abandono solidario** (Administración vincula una penalidad solidaria por hallazgo; acumulativo, sin tope).
- **Queja Tardía:** `backend/backend_implementacion/117.compensaciones_queja_tardia_excepcion_independencia.sql` agrega la única excepción al revisor independiente: concepto `JEFE_QUEJA_TARDIA`, registrado y decidido por Administración. El responsable y el reportante siguen excluidos; la decisión queda marcada con `excepcion_independencia='QUEJA_TARDIA_ADMIN'`. Reemplaza `f_private_compensacion_incidencia_validar_alcance`, `f_post_tb_compensacion_incidencia_resolver` y `f_private_compensacion_incidencia_revision_admin`, y agrega el helper privado `f_private_compensacion_queja_tardia_excepcion`.
- Instalación en desarrollo: seis pruebas con rollback (aprobación y rechazo con excepción, otro concepto sigue bloqueado, responsable administrador sigue bloqueado, queja registrada por otro usuario sin marca, el Jefe no accede) y después instalación confirmada. Permisos y `search_path` iguales a los anteriores. Producción: no instalado.
- Frontend: `incidencia-detail-modal.tsx` solo exime el bloqueo de "registro propio" cuando el servidor devuelve `excepcion_independencia`; 24 pruebas del modal aprobadas.
- Pendiente de decisión: el formulario de registro exige un reportante distinto del Jefe; para una queja de Gerencia no hay reportante natural. No se cambió.
- Fuera de este paquete: 5 pruebas de `incidencia-formulario.test.tsx` fallan; ese archivo prueba `IncidenciaPopup`, que no importa nada de lo modificado aquí. No se comparó contra la línea base.

### Estado del Paquete E (13/11/2026): instalado en desarrollo
- Hallazgo previo: el 5 estaba fijo en seis funciones y el campo Tolerancia de Jornadas no tenía efecto, porque `f_private_asistencia_minutos_tardanza` ignoraba su tercer parámetro.
- Estructura (SQL 17, debajo de `tb_compensacion_cargo`): columna nullable `minutos_tolerancia` en la tabla y en su espejo `_his`, restricción 0 a 1440 y valor inicial 5 para los ocho cargos.
- Funciones (`backend/backend_implementacion/118.compensaciones_tolerancia_tardanza_por_cargo.sql`): helper privado `f_private_compensacion_tolerancia_asignacion` (cargo, luego jornada, luego 5); `f_private_asistencia_minutos_tardanza` respeta la tolerancia recibida; los descuentos cronológicos de ATC, Facturación, Jefatura, Marketing y Pagos; consolidación y solicitudes de asistencia; liderazgo, simulador y puntualidad; lectura de cargos con la tolerancia; y `f_post_compensacion_parametros_guardar` con el tipo `TOLERANCIA_CARGO`.
- Verificación con rollback antes de instalar: paridad exacta con tolerancia 5 en 21 resultados reales (1 periodo, 10 colaboradores: simulador, puntualidad y liderazgo); minutos de tardanza con tolerancias 5, 10 y NULL; precedencia cargo/jornada/5; uniforme del Jefe con tardanza de 7 minutos descuenta con tolerancia 5 y no con 10; guardado por cargo con rechazo de referencia obsoleta, decimales, fuera de rango y cargo inexistente. Después se instaló y no queda ninguna función con el 5 fijo.
- No es retroactivo: las jornadas ya consolidadas conservan sus minutos de tardanza.
- Frontend: columna "Tolerancia de tardanza" en Valores por Cargo y nota en Jornadas; 67 pruebas de Configuración aprobadas. Comprobado en pantalla como administrador: los ocho cargos muestran 5 min.
- La paridad solo cubre el periodo que existe en desarrollo; no hay verificación con datos de otros meses.

### Estado del Paquete F (13/11/2026): instalado en desarrollo
- Verificado sin cambios necesarios: el Jefe tiene QR propio; por cada calificación aprobada de 4 o 5 estrellas la liquidación le genera la comisión de S/ 2.00 y el bono de S/ 0.30 (`f_private_compensacion_jefatura_registro_presencial`, SQL 63); Registro Nuevo y TikTok del Jefe pagan S/ 0.30 solo por los clientes que él mismo registró (la fuente atribuye por `tb_cliente.id_usuario`).
- Corrección a lo informado antes: el resolver ya exigía para el Jefe una efectivización de comisión general 1% o 2% sin comisión mínima, o Pago Deuda; lo que no existía era la restricción por comunidad ni la misma exigencia para ATC. Las claves `excluye_comunidades`, `excluye_tasa_preferencial` y `tasas_admitidas` de la regla siguen sin leerse.
- Cambio (`backend/backend_implementacion/119.compensaciones_calificacion_comunidades_elegibles.sql`): lista de comunidades elegibles en `tb_compensacion_evento_tipo.configuracion->'comunidades_elegibles'` del tipo `CALIFICACION_PRESENCIAL` (sin tabla nueva ni ALTER; sin la clave no se restringe). Funciones: `f_private_compensacion_calificacion_comunidad_elegible`, `f_private_compensacion_calificacion_elegible`, `f_get_compensacion_calificacion_comunidades`, `f_put_compensacion_calificacion_comunidades`; el resolver de eventos y la revisión administrativa exigen la elegibilidad para Jefatura y ATC. Una efectivización sin comunidad cuenta como general; Pago Deuda siempre cuenta; Pagos y el ranking de Colaborador del Mes no cambian.
- Instalado en desarrollo tras pruebas con rollback (lista y permisos, elegibilidad por operación, bloqueo y no bloqueo en aprobación de ATC y Jefe, Pagos sin efecto). Después, como administrador en pantalla, se configuró la lista con **solo ATK1** (comunidad 10).
- Límites: la aprobación completa de una calificación con comunidad elegible no se verificó de punta a punta (con datos de prueba se detiene después por "asignación y matriz publicada para la fecha del evento"); no se revisan calificaciones ya aprobadas; la lista no está versionada por plan. TikTok "cuota de sede" sigue abierta (punto 3.2.7).

### Estado del Paquete H (13/11/2026): verificado, sin cambios
- Instalado en desarrollo: `JEFE_ERROR_CUADRO` y las cuatro `PAG_*_ERROR_CUADRO` (Jefe Superior, Operador, Encargada y Asistente Virtual) tienen base `COMISIONES_MES` y tramos 1 error = 30 %, 2 = 60 %, 3 o más = 90 %, tanto en la versión borrador como en el snapshot de configuración efectiva vigente desde el 07/10/2026.
- Prueba con rollback sobre el periodo 2026-11 con comisiones de base S/ 1 000: con 1, 2, 3 y 4 errores confirmados por Administración, el Jefe (`f_private_compensacion_jefatura_cuadro`) y Pagos (`f_private_compensacion_pagos_cuadro`) devuelven 300, 600, 900 y 900. Confirma la decisión 16.
- No hubo cambio de código ni de base. No se probó el descuento con ajustes manuales previos ni a Facturación, que el PDF no incluye en este concepto.

### Estado del Paquete G (13/11/2026): verificado por lectura, sin cambios
- Regla instalada (todos los cargos, también en el snapshot efectivo desde el 07/10/2026): `COMISION_REFERIDO`, tipo `PORCENTAJE`, 0,4 %, con `tasa_cliente_requerida: 1`. El tipo de evento `REFERIDO` exige `tasa_operacion_requerida: 1`.
- Base y fórmula: la base es el **monto de la operación** del referido (`f_private_compensacion_referido_validar` rechaza una base distinta de `monto_deposito_cliente`) y el importe es `ROUND(base * porcentaje / 100, 2)`. Ejemplo: operación de S/ 1 000 → comisión S/ 4,00 (0,4 % del monto, equivalente al 40 % de la comisión general del 1 %, que es S/ 10).
- Elegibilidad (`f_private_compensacion_referido_elegible`): efectivización pagada del mismo cliente con comisión de servicio de exactamente 1 %, sin monto extra, no derivada ni padre, ni POS, Link, Pago Deuda o Comercial. Solo cuenta la primera operación elegible; coincidencia con la declaración dentro de siete días; una operación no se consume dos veces (`tb_compensacion_referido_operacion`); existe `f_post_compensacion_referido_revertir`.
- Corrección del ejemplo del Excel: con S/ 1 000, el 1 % es S/ 10 y el 0,4 % es S/ 4 (no S/ 100 y S/ 40).
- Confirmado por el usuario el 13/11/2026: S/ 4 por cada S/ 1 000 operados es el pago correcto; no se cambia la configuración.
- No verificado de punta a punta: `tb_compensacion_referido` no tiene filas en desarrollo, así que no se probó un referido real; la fórmula se leyó en el código.

### Estado del Paquete B (13/11/2026): instalado en desarrollo
- Hallazgo previo: el tope de Meta de Sede + Innovación de S/ 400 ya existía (`acumulado_maximo_con_meta` de la regla del Jefe, aplicado en el resolver). Lo que faltaba era que Administración fije el importe: la innovación del Jefe siempre pagaba la tarifa fija de S/ 50. El flujo real es: la propuesta se aprueba, luego Administración comprueba la implementación y recién ahí se calcula el bono.
- Cambio (`backend/backend_implementacion/120.compensaciones_innovacion_jefe_importe_variable.sql`): nueva sobrecarga de `f_post_compensacion_innovacion_implementar` con `p_importe` (6 argumentos; la de 5 queda intacta); `f_get_compensacion_innovacion_implementacion` devuelve `importe_variable` e `importe_fijado`; `f_post_tb_compensacion_evento_resolver` respeta el importe fijado solo para el Jefe. El importe se limita por el tope de la regla y por el margen mensual (400 menos meta e innovaciones previas), con estado `LIMITADO_POR_TOPE` o `SIN_MARGEN`. Sin importe se mantiene la tarifa (S/ 50). Los demás cargos no cambian.
- Máximo cuando la sede no ganó la meta: rige el mismo acumulado de S/ 400; no se definió otro (punto 3.2.8 queda resuelto por defecto).
- Instalado en desarrollo tras pruebas con rollback: lectura, importe omitido (50), importe fijado (120), reintento idéntico y con otro importe, margen mensual (acumulado 170, pedido 300, aprobado 230 con `LIMITADO_POR_TOPE`), margen agotado (0), importes inválidos, ATC rechazado, función de 5 argumentos operativa y el Jefe sin acceso. Se notificó la recarga del esquema de la API.
- Frontend: campo opcional "Importe de la innovación (S/)" en el detalle de la propuesta, solo si el beneficiario es Jefe; 3 pruebas nuevas.
- No verificado en pantalla ni mediante la API: no hay propuestas de Jefe aprobadas en desarrollo y crearlas escribiría datos de negocio. `cliente-autocompletar.test.tsx` falla (prueba formularios de Referido y Llamada, sin relación con este cambio); no se comparó con la línea base.

### Estado del Paquete C (13/11/2026): instalado en desarrollo
- Hallazgo previo: el seguimiento diario (SQL 115, `f_private_compensacion_liderazgo_seguimiento`) ya evaluaba el mes actual con la regla decidida (elegible, no elegible o pendiente por integrante, con importe provisional); el cálculo económico (`f_private_compensacion_liderazgo_mes`, SQL 29) seguía usando el sueldo confirmado del mes anterior y la tabla manual de equipo. En desarrollo ese cálculo daba `SIN_EQUIPO` y el Jefe no cobraba Liderazgo.
- Cambio (`backend/backend_implementacion/121.compensaciones_liderazgo_mes_actual.sql`): `f_private_compensacion_liderazgo_mes` ahora evalúa el mismo mes del periodo reutilizando el seguimiento diario, de modo que lo que ve el Jefe es lo que se liquida. Quien pierde su bono (tardanza sobre la tolerancia del cargo o uniforme/indisciplina aprobada) sale del cálculo y los demás suman S/ 30 cada uno. Mes abierto: línea provisional (estado `EN_CURSO`). Mes cerrado: se paga solo a los elegibles. Los integrantes pendientes (sin datos o con una incidencia por resolver) no bloquean ni suman, y se informan en `pendientes` (decisión del usuario del 13/11/2026: no bloquear). Sin `ALTER TABLE`. La tabla manual `tb_compensacion_equipo_liderazgo` y `f_put_compensacion_equipo_liderazgo` dejan de intervenir en el cálculo económico.
- Instalado en desarrollo tras pruebas con rollback y un segundo ATC de prueba: dos puntuales = S/ 60; uno tarde = S/ 30; uniforme aprobada = S/ 30; incidencia pendiente o sin asistencia en mes cerrado = no bloquea, paga solo al elegible (S/ 30); mes abierto = provisional que sube y baja día a día; el simulador del Jefe incluye la línea (S/ 30); el simulador no cambia para los otros 8 colaboradores no Jefe.
- Frontend: solo textos (vista "Cálculo de Liquidación", leyendas del mes evaluado); 55 pruebas relacionadas aprobadas.
- Límites: no es retroactivo (las liquidaciones calculadas conservan sus líneas hasta recalcular); la paridad se probó en el único periodo de desarrollo; un integrante pendiente en un mes cerrado no suma hasta que se resuelva, y no se reabre automáticamente el cálculo ya liquidado.

### Estado del Paquete I (13/11/2026): instalado en desarrollo
- Cambio (`backend/backend_implementacion/122.compensaciones_chats_dni.sql`): tablas nuevas `tb_compensacion_chat_dni` (un registro por chat: DNI, ATC, fecha de atención, clave de envío) y `tb_compensacion_chat_dni_mes` (certificación del mes), con RLS y sin acceso directo. RPC con autorización propia: registrar (solo ATC con asignación vigente), anular con motivo (ATC lo propio, administración todo), consultar con paginación en servidor (ATC ve lo suyo; administración todo, con filtro por ATC), certificar el mes (administración, después del fin de mes, justificación de 20 caracteres, al menos un chat activo) y reabrirlo antes de adjudicar.
- Reglas: el DNI debe existir como cliente activo (no se crea ningún cliente); un DNI cuenta una sola vez por mes y el segundo ATC recibe el mensaje con el nombre de quien lo registró; no se registran fechas futuras; el reintento con la misma clave no duplica.
- Efecto en Colaborador del Mes por Atenciones: si el mes NO tiene fuente Pancake, `f_private_compensacion_mes_ranking` cuenta los chats activos por ATC; el mes queda `EN_REVISION` hasta que administración lo certifique. Si el mes tiene Pancake, se ignora el registro manual y no se permite registrar; configurar Pancake se rechaza si ya hay chats activos (no se mezclan). Mes certificado o adjudicado: no se registra ni se anula.
- Menú y rutas: opción "Chats por DNI" (`/compensaciones/chats-dni`, bajo Gestión comercial) concedida a los 2 ATC y al administrador que ya tenían "Mis atenciones"; la ruta se agregó a la lista permitida del ATC (frontend y SQL).
- Verificación: 35 comprobaciones con rollback en desarrollo (registro, duplicados entre ATC, DNI inexistente, fecha futura, lectura por perfil, paginación, anulación, certificación, reapertura, exclusión con Pancake, ranking y permisos); luego instalado. Frontend: página, diálogo, servicio, aviso de estado de la fuente; 7 pruebas nuevas y las de rutas ATC actualizadas. Vista de administración comprobada en el navegador.
- No verificado en pantalla: el flujo del ATC (registrar y anular) y la certificación de un mes cerrado con datos reales, porque no se escribieron datos de negocio en desarrollo; se probaron solo con rollback. Sin retroactividad: las adjudicaciones ya hechas conservan su snapshot.

### Estado del Paquete J (13/11/2026): instalado en desarrollo
- Hallazgo previo: la penalidad `ATC_FRAUDE_DIGITAL` (Tolerancia cero digital) ya existía con `requiere_respuesta=true` y porcentaje 100, pero al aprobarse descontaba S/ 0 y la pérdida dependía de un ajuste manual; no había registro exclusivo de Administración ni aviso en los dashboards.
- Cambio (`backend/backend_implementacion/123.compensaciones_tolerancia_cero_digital.sql`): (1) solo Administración la registra y la confirma, siempre con comentario; (2) no se aprueba sin descargo previo del colaborador y exige un revisor independiente del que la registró (regla general existente, sin excepción); (3) el simulador de liquidación agrega una línea de DESCUENTO igual al 100 % (`porcentaje_comisiones`) de las comisiones del **mes del hecho**, una sola vez aunque haya varios hechos, descontando ajustes aprobados que ya identifiquen el hecho; sueldo y bonos no cambian; (4) el dashboard del ATC incluye el concepto "Tolerancia Cero Digital" y su detalle; (5) el dashboard del Jefe muestra un aviso con los hechos de su equipo y esos hechos ya no cuentan como "Registros Pendientes" del Jefe, que no puede confirmarlos.
- Verificación con rollback en desarrollo (comisiones de prueba S/ 250): Jefe y otro ATC no la registran; registrada o pendiente no descuenta; no se aprueba sin descargo ni sin comentario; el Jefe no confirma; confirmada descuenta S/ 250; dos hechos del mes dan una sola línea; el Jefe y otros ATC no cambian; el simulador no cambia para los 12 colaboradores sin hechos; el detalle y el seguimiento del ATC y el aviso del Jefe aparecen. Frontend: aviso del Jefe y concepto ATC, con 1 prueba nueva; 387 pruebas relacionadas aprobadas.
- Límites: no es retroactivo; si el mes del hecho ya está cerrado o liquidado, el descargo y la confirmación quedan bloqueados por el periodo y se requiere un ajuste auditado; no verificado en pantalla con datos reales (no se escribieron datos de negocio); se descuenta solo categoría COMISION, no bonos.

## 5. Orden recomendado

1. Bloqueantes resueltos el 13/11/2026. Del punto 3.2.8 solo falta el máximo cuando no hay meta; no frena el paquete B.
2. Paquetes **A**, **D**, **E**, **F** y **H** (decisiones cerradas, riesgo bajo o medio).
3. Paquetes **C** (riesgo alto, revierte una decisión documentada) y **B** (cuando se defina quién fija el importe).
4. Paquete **G** con el ejemplo numérico.
5. Paquetes **I** y **J** como módulos nuevos, al final y con su propio diseño.

## 6. Reglas de trabajo para la implementación
- Leer solo el código que cada paquete toca justo antes de cambiarlo.
- No ejecutar SQL, migraciones ni limpiezas sin autorización expresa en el chat.
- No borrar ni aprobar los datos de prueba de Ivonne (`QA_IVONNE_HALLAZGOS_20261112:`).
- Archivos en kebab-case, importaciones de React Aria con prefijo `Aria*`, colores por tokens semánticos y paginación/filtros del lado del servidor.
- Los importes salen de configuración, nunca de texto en la pantalla.
- Para pruebas con otros perfiles, el usuario inicia sesión y avisa; nunca pedir contraseñas.

## 7. Historial del documento
- 13/11/2026: versión inicial a partir de las 22 respuestas del Excel. Sin cambios en código.
- 13/11/2026: resueltos los 4 puntos bloqueantes (decisiones 6, 7 y 9; Error en Cuadro verificado contra SQL 17). Se añade el punto 3.2.8.
- 13/11/2026: Administración fija el importe de Innovación del Jefe al aprobar.
- 13/11/2026: Paquete I (chats por DNI) instalado en desarrollo.
- 13/11/2026: Paquete J (Tolerancia Cero Digital) decidido e instalado en desarrollo.
- 13/11/2026: TikTok "cuota de sede" (punto 3.2.7) cerrado por decisión del usuario: no hay cuota adicional; el Jefe cobra S/ 0.30 por cada cliente TikTok que él registra y que paga dentro de 7 días (ya vigente). Solo se corrigió el texto del concepto en el dashboard del Jefe; sin cambios de SQL. Con esto el plan 01 no tiene puntos abiertos.
- 13/11/2026: se define el Paquete K (simplificación del Jefe de Sede, decisiones 23 a 27) a partir de lo pedido por el administrador y el portal legacy. Sin cambios en código ni SQL. Cerrado el punto de "Recibidas" (aprueba el Administrador) y definido Colaboradores como solo consulta, sin ficha (decisión 28).
- 13/11/2026: restricción de no tocar `/operaciones/*` (decisión 29) y revisión en solo lectura del amarre de operaciones: se reutiliza `tb_compensacion_evento_referencia`; el SQL nuevo es solo de Compensaciones.

- **Enlace de evidencia en Uniforme/Indisciplina (13/11/2026):** el formulario ya no lo pide. SQL 126 (sin instalar) quita la exigencia en el servidor, pero la prueba mostro que el SQL 110 ya rechaza Uniforme/Indisciplina del Jefe ("El tipo de incidencia no corresponde a Jefatura"), con o sin enlace. Pendiente decidir como habilitarlos para el Jefe antes de instalar 126.
